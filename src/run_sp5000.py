"""
SP5000 WinUSB 转译层 —— 启动器
让 SP5000.EXE（32 位、2014 年软件）在 Win11 24H2 上通过
WinUSB + 用户态转译层直连 XELTEK SuperPro/5000 编程器，完全不需要那个 2013 年的内核驱动。

目录约定（可改，见 SP5000_EXE 环境变量）：
    <root>/bin/SP5000.EXE     厂商软件
    <root>/tools/shim/run_sp5000.py
    <root>/tools/shim/shim.js

用法：
    python run_sp5000.py                # 自动：有设备走 USB，没有就用 mock（只做管线自检）
    python run_sp5000.py --mode usb     # 强制 USB
    python run_sp5000.py --mode mock    # 强制 mock
    python run_sp5000.py --wait 60      # 等设备插上最多 60 秒
"""
import os
import sys
import time
import collections
import threading
import traceback

import frida

BASE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(BASE, '..', '..'))
EXE = os.environ.get('SP5000_EXE', os.path.join(ROOT, 'bin', 'SP5000.EXE'))
JS = os.path.join(BASE, 'shim.js')
LOG = os.path.join(BASE, 'sp5000_usb.log')

# pipe index -> endpoint address（由 Win10 上真实 API 抓包实测得出）
PIPE_EP = {0: 0x02, 1: 0x82, 2: 0x01, 3: 0x81, 4: 0x03, 5: 0x83}

MODE = 'auto'
WAIT = 30


def log_open(path):
    f = open(path, 'w', encoding='utf-8', buffering=1)
    return f


LOGF = None


def L(s):
    line = '%s %s' % (time.strftime('%H:%M:%S'), s)
    if LOGF:
        try:
            LOGF.write(line + '\n')
        except Exception:
            pass


# ---------------- 后端 ----------------
class MockDev:
    """没有硬件时的假设备：只为验证拦截管线通不通"""

    def __init__(self):
        self.q = collections.deque()

    def reply_for(self, data):
        op = data[0] if len(data) else 0
        if op == 0x07:
            return b'\x01\x00' + b'SY084LFA'
        if op == 0x14:
            return b'CX1004' + b'\xff' * 4 + b'140411'
        if op == 0x0A:
            return b'\x01\x00' + b'00001534'
        if op == 0x0F:
            return b'\x03\x00'
        return b'\x03\x00'

    def write(self, pipe, data):
        if pipe == 2:
            r = self.reply_for(data)
            self.q.append((r + b'\x00' * max(0, 64 - len(r)))[:64])
        return True

    def read(self, pipe, n, timeout=0.5):
        if pipe == 3:
            end = time.time() + timeout
            while time.time() < end:
                if self.q:
                    return self.q.popleft()[:n]
                time.sleep(0.002)
            return b''
        return b'\x00' * min(n, 4096)


class UsbDev:
    """真机后端：pyusb/libusb 直通编程器（需已用 Zadig 绑定 WinUSB）"""

    def __init__(self):
        import usb.core
        from usb.backend import libusb1
        import libusb_package
        self._usb = usb.core
        self._be = libusb1.get_backend(find_library=libusb_package.find_library)
        dev = usb.core.find(idVendor=0x6022, idProduct=0x5000, backend=self._be)
        if dev is None:
            raise RuntimeError('找不到 6022:5000 设备（驱动不是 WinUSB？线没插？）')
        self.dev = dev
        try:
            dev.set_configuration()
        except Exception as e:
            L('set_configuration: %s' % e)
        cfg = dev.get_active_configuration()
        self.eps = {}
        for intf in cfg:
            for ep in intf:
                self.eps[ep.bEndpointAddress] = ep
        L('USB 设备已打开 bus=%d addr=%d，端点: %s' % (
            dev.bus, dev.address, ', '.join('0x%02x' % a for a in sorted(self.eps))))
        self.chunk = 16384          # bulk OUT 单次提交上限（实测 65024 一次提交会 NAK 超时）
        self.inq = collections.deque()
        self.stop = False
        self.err = None
        # 不再用后台线程抢中断 IN 应答：改成软件 ReadFile 时同步阻塞读。
        # 后台线程与软件读竞争会把应答"吃掉"，导致软件收不到回包、设备也卡在等主机读取。

    def _reader(self):
        pass

    def _raw_write(self, ep, data, timeout):
        ep.write(data, timeout=timeout)

    def write(self, pipe, data):
        addr = PIPE_EP.get(pipe)
        ep = self.eps.get(addr)
        if ep is None:
            L('write: pipe %d 无对应端点 0x%02x' % (pipe, addr or 0))
            return False
        if pipe != 0 or len(data) <= self.chunk:
            # 命令/小块：直接写，失败重试一次
            for attempt in (1, 2):
                try:
                    self._raw_write(ep, data, 5000 if pipe == 2 else 4000)
                    if pipe == 2:
                        L('CMD  %s' % data[:16].hex(' '))
                    return True
                except Exception as e:
                    L('write pipe=%d n=%d 第%d次失败: %s' % (pipe, len(data), attempt, e))
                    if attempt == 1:
                        time.sleep(0.05)
            self.recover()
            return False
        # 大数据块：分块提交，块间失败就清 halt 重来一次
        total = len(data)
        for attempt in (1, 2):
            sent = 0
            ok = True
            t0 = time.time()
            while sent < total:
                piece = data[sent:sent + self.chunk]
                try:
                    self._raw_write(ep, piece, 5000)
                    sent += len(piece)
                except Exception as e:
                    L('bulk chunk 失败 at %d/%d (第%d次): %s' % (sent, total, attempt, e))
                    ok = False
                    break
            if ok:
                dt = time.time() - t0
                L('DATA %d B -> ep=0x%02x 完成 %.3fs (%.0f KB/s, %d B/块)' % (
                    total, addr, dt, total / 1024 / max(dt, 1e-6), self.chunk))
                return True
            if attempt == 1:
                self.recover()
        return False

    def recover(self):
        """传输失败后的收尾：只尝试清端点 halt，绝不 reset 设备
        —— 实测 dev.reset() / 端口重启会让 SP5000 固件挂死在"等设备描述符"状态，
        只能靠给编程器断电才能恢复，代价太大。"""
        ok = False
        for a in sorted(self.eps):
            try:
                self.dev.clear_halt(a)
                ok = True
            except Exception:
                pass
        if ok:
            L('已尝试清除端点 halt（未做设备复位）')
        else:
            L('清 halt 失败；若后续命令一直超时，需要给编程器断电 30 秒再上电')
        return ok

    def read(self, pipe, n, timeout=0.6):
        ep = self.eps.get(PIPE_EP.get(pipe))
        if ep is None:
            return b''
        # 长时间烧写 NAND 时，编程器会在页写窗口里“沉默”数秒才把应答放进 IN 缓冲。
        # 这里必须等得足够久（实测静默 >4 秒，应答随后就到），否则软件会误判“编程器未连接”。
        wait = 25.0 if pipe == 3 else 30.0
        t0 = time.time()
        try:
            b = bytes(ep.read(n, timeout=int(wait * 1000)))
            el = time.time() - t0
            if pipe == 3:
                L('RSP  %s%s' % (b[:16].hex(' '), ('  (等了 %.1fs)' % el) if el > 0.5 else ''))
            else:
                L('DATA in pipe=%d ep=0x%02x %d B%s' % (pipe, PIPE_EP[pipe], len(b),
                                                       ('  (等了 %.1fs)' % el) if el > 0.5 else ''))
            return b[:n]
        except Exception as e:
            msg = str(e)
            low = msg.lower()
            if ('timed out' in low or 'timeout' in low or '10060' in low):
                L('!! RD pipe=%d 等满 %.0f 秒仍无数据（这一下会被软件判定成掉线）' % (pipe, wait))
            else:
                L('read pipe=%d 失败: %s' % (pipe, msg))
            return b''


def device_present():
    try:
        import usb.core
        from usb.backend import libusb1
        import libusb_package
        be = libusb1.get_backend(find_library=libusb_package.find_library)
        return usb.core.find(idVendor=0x6022, idProduct=0x5000, backend=be) is not None
    except Exception:
        return False


def kill_running_app():
    """启动前清掉残留的 SP5000.EXE。
    否则用户已经手动开过一个实例（没走转译层、认不到设备），再双击启动脚本会出现双开，
    旧实例还会占着界面，看起来就像“又不行了”。"""
    try:
        import subprocess
        out = subprocess.run(['tasklist', '/fi', 'imagename eq SP5000.EXE', '/fo', 'csv', '/nh'],
                             capture_output=True, text=True, timeout=20).stdout or ''
        if 'SP5000' in out.upper():
            L('发现已在运行的 SP5000.EXE（未走转译层），先结束它再重启')
            subprocess.run(['taskkill', '/f', '/im', 'SP5000.EXE'],
                           capture_output=True, timeout=20)
            time.sleep(3)
    except Exception as e:
        L('清理残留 SP5000.EXE 失败: %s' % e)


def main():
    global MODE, WAIT, LOGF, LOG
    for i, a in enumerate(sys.argv):
        if a == '--mode':
            MODE = sys.argv[i + 1]
        if a == '--wait':
            WAIT = int(sys.argv[i + 1])
        if a == '--log':
            LOG = sys.argv[i + 1]

    LOGF = log_open(LOG)
    L('=== SP5000 WinUSB 转译层 ===')
    kill_running_app()

    if MODE == 'auto':
        MODE = 'usb' if device_present() else 'mock'
        L('自动选择模式: %s' % MODE)
    elif MODE == 'usb':
        end = time.time() + WAIT
        while time.time() < end and not device_present():
            L('等待编程器插入（Zadig 已绑定 WinUSB）…')
            time.sleep(3)
        if not device_present():
            L('!! 等了 %d 秒仍未检测到 6022:5000，退出' % WAIT)
            print('设备未就绪：请确认线插在本机、且已用 Zadig 把驱动换成 WinUSB')
            return 2

    if MODE == 'usb':
        try:
            dev = UsbDev()
        except Exception as e:
            L('打开设备失败: %s' % e)
            print('打开 USB 设备失败：%s' % e)
            return 3
    else:
        dev = MockDev()

    try:
        src = open(JS, 'r', encoding='utf-8').read()
        fdev = frida.get_local_device()
        pid = fdev.spawn([EXE], cwd=os.path.dirname(EXE))
        L('已挂起启动 SP5000.EXE pid=%d' % pid)
        session = fdev.attach(pid)
        script = session.create_script(src)

        def on_message(msg, data):
            if msg.get('type') == 'send':
                p = msg.get('payload') or {}
                t = p.get('t')
                if t == 'log':
                    L('[js] ' + str(p.get('m')))
                elif t == 'usb':
                    try:
                        if p.get('op') == 'write':
                            ok = dev.write(int(p.get('pipe', -1)), bytes(data) if data else b'')
                            script.post({'type': 'usb_ret', 'ok': bool(ok)})
                        else:
                            b = dev.read(int(p.get('pipe', -1)), int(p.get('len', 64)))
                            script.post({'type': 'usb_ret', 'ok': True, 'hex': b.hex() if b else ''})
                    except Exception:
                        L('handler error:\n' + traceback.format_exc())
                        script.post({'type': 'usb_ret', 'ok': False})
            elif msg.get('type') == 'error':
                L('!! js error: ' + str(msg.get('description')))

        script.on('message', on_message)
        script.load()
        fdev.resume(pid)
        L('软件已放行，进入运行状态')

        alive = True
        while alive:
            time.sleep(1.0)
            if getattr(dev, 'err', None):
                L('USB 读线程异常，可能已拔线')
            try:
                p = frida.get_local_device()
            except Exception:
                pass
            try:
                import ctypes
                h = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid)
                if h:
                    code = ctypes.c_ulong(0)
                    ctypes.windll.kernel32.GetExitCodeProcess(h, ctypes.byref(code))
                    if code.value != 259:  # STILL_ACTIVE
                        L('软件已退出，exitcode=%d' % code.value)
                        alive = False
                    ctypes.windll.kernel32.CloseHandle(h)
                else:
                    L('软件进程已不存在')
                    alive = False
            except Exception:
                pass
        try:
            session.detach()
        except Exception:
            pass
    finally:
        if isinstance(dev, UsbDev):
            dev.stop = True
        L('=== 结束 ===')
        try:
            LOGF.close()
        except Exception:
            pass
    print('日志: %s' % LOG)
    return 0


if __name__ == '__main__':
    sys.exit(main())
