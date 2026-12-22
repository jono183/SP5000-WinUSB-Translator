'use strict';
// SP5000 WinUSB 用户态转译层 v3
// 思路：不依赖系统枚举，直接对 XELTEK 私有 GUID 的 SetupAPI 调用返回一台"虚拟设备"，
//       再把 CreateFileW/A 上的 \PIPE0x 打开映射成自造句柄，读写走 Python(pyusb)。
(function () {

  function exp(mod, fn) {
    try { var m = Process.getModuleByName(mod); if (m) { var a = m.getExportByName(fn); if (a) return a; } } catch (e) {}
    try { return Module.getGlobalExportByName(fn); } catch (e) {}
    try { return Module.findExportByName(null, fn); } catch (e) {}
    return null;
  }
  function LOG(s) { try { send({ t: 'log', m: s }); } catch (e) {} }
  function guidHex(p) {
    try { return Array.prototype.slice.call(new Uint8Array(p.readByteArray(16))).map(function (b) { return (b < 16 ? '0' : '') + b.toString(16); }).join(''); } catch (e) { return '?'; }
  }

  var XELTEK_GUID = [0x7e, 0x10, 0x68, 0x7b, 0xed, 0x5c, 0x55, 0x4a, 0xbf, 0xc3, 0x7e, 0xcd, 0xbc, 0xa3, 0xad, 0xf9];
  var XELTEK_HEX = '7e10687bed5c554abfc37ecdbca3adf9';
  // 下面路径里的 instance 段（5&165ecdda&0&6）是任意占位符：软件只拿它当字符串匹配，
  // 不会去系统里核对真实设备实例，所以保持原样即可，与你机器上的真实实例 ID 无关。
  var DEV_PATH = '\\\\?\\usb#vid_6022&pid_5000#5&165ecdda&0&6#{7b68107e-5ced-4a55-bfc3-7ecdbca3adf9}';

  function fromHex(s) {
    var n = s.length >> 1, u = new Uint8Array(n);
    for (var i = 0; i < n; i++) u[i] = parseInt(s.substr(i * 2, 2), 16);
    return u;
  }
  function callUsb(msg, data) {
    send(msg, data || null);
    var res = null;
    var op = recv('usb_ret', function (m) { res = m; });
    op.wait();
    return res;
  }

  var HBASE = 0x0000A100;
  var pipeOf = {};
  var stats = { cf: 0, rd: 0, wr: 0, io: 0 };
  var fakeSets = {};       // HDEVINFO -> true（我们返回的虚拟设备集）
  var fakePending = false; // 下一次 Detail 调用要返回我们的路径

  // ---------- 1. SetupDiGetClassDevsA/W/Ex：标记虚拟设备集 ----------
  ['SetupDiGetClassDevsA', 'SetupDiGetClassDevsW', 'SetupDiGetClassDevsExA', 'SetupDiGetClassDevsExW'].forEach(function (nm) {
    var a = exp('setupapi.dll', nm);
    if (!a) { LOG('MISS ' + nm); return; }
    try {
      Interceptor.attach(a, {
        onEnter: function (ar) {
          this.g = ar[0].isNull() ? 'null' : guidHex(ar[0]);
          this.flags = ar[3].toInt32() >>> 0;
        },
        onLeave: function (r) {
          var h = r.toInt32();
          var mine = (this.g === XELTEK_HEX);
          if (mine && h !== 0) { fakeSets[(h >>> 0)] = true; }
          LOG(nm + ' guid=' + this.g + ' flags=0x' + this.flags.toString(16) + ' -> h=' + (h >>> 0) + (mine ? ' [FAKE SET]' : ''));
        }
      });
    } catch (e) { LOG('FAIL ' + nm + ' ' + e); }
  });

  // ---------- 2. SetupDiEnumDeviceInterfaces：只给一台设备 ----------
  var edi = exp('setupapi.dll', 'SetupDiEnumDeviceInterfaces');
  if (edi) Interceptor.attach(edi, {
    onEnter: function (ar) {
      this.set = ar[0].toInt32() >>> 0;
      this.g = ar[2].isNull() ? 'null' : guidHex(ar[2]);
      this.idx = ar[3].toInt32();
      this.did = ar[4];
      this.ours = (this.g === XELTEK_HEX) && fakeSets[this.set];
    },
    onLeave: function (r) {
      if (!this.ours) { LOG('EDI(pass) ret=' + r.toInt32()); return; }
      if (this.idx !== 0) { LOG('EDI idx=' + this.idx + ' -> no more'); r.replace(ptr(0)); return; }
      try {
        var did = this.did;
        did.add(4).writeByteArray(XELTEK_GUID);          // InterfaceClassGuid
        did.add(20).writeU32(1);                          // Flags = SPINT_ACTIVE
        did.add(24).writeU32(0);                          // Reserved
        fakePending = true;
        LOG('EDI idx=0 -> SYNTHETIC interface OK');
        r.replace(ptr(1));
      } catch (e) { LOG('EDI fill fail ' + e); r.replace(ptr(0)); }
    }
  });

  // ---------- 3. SetupDiGetDeviceInterfaceDetailA/W：回填设备路径 ----------
  function hookDetail(nm, wide) {
    var a = exp('setupapi.dll', nm);
    if (!a) { LOG('MISS ' + nm); return; }
    try {
      Interceptor.attach(a, {
        onEnter: function (ar) {
          this.buf = ar[2];
          this.size = ar[3].toInt32();
          this.req = ar[4];
          this.ours = fakePending;
        },
        onLeave: function (r) {
          if (!this.ours) { LOG(nm + '(pass) ret=' + r.toInt32()); return; }
          try {
            var cb = wide ? 8 : 6;
            var need = cb + (DEV_PATH.length + 1) * (wide ? 2 : 1);
            if (this.req && !this.req.isNull()) this.req.writeU32(need);
            if (this.buf && !this.buf.isNull() && this.size >= need) {
              this.buf.writeU32(cb);
              if (wide) this.buf.add(4).writeUtf16String(DEV_PATH + '\u0000');
              else this.buf.add(4).writeAnsiString(DEV_PATH);
              LOG(nm + ' -> ' + DEV_PATH);
              r.replace(ptr(1));
              return;
            }
            LOG(nm + ' buffer too small size=' + this.size + ' need=' + need);
            r.replace(ptr(0));
          } catch (e) { LOG(nm + ' fill fail ' + e); r.replace(ptr(0)); }
        }
      });
    } catch (e) { LOG('FAIL ' + nm + ' ' + e); }
  }
  hookDetail('SetupDiGetDeviceInterfaceDetailW', true);
  hookDetail('SetupDiGetDeviceInterfaceDetailA', false);

  // ---------- 4. 其它可能被调用的 SetupAPI：只记录 ----------
  ['SetupDiGetDeviceRegistryPropertyA', 'SetupDiGetDeviceRegistryPropertyW',
    'SetupDiGetDeviceInstanceIdA', 'SetupDiGetDeviceInstanceIdW',
    'SetupDiOpenDeviceInterfaceA', 'SetupDiOpenDeviceInterfaceW',
    'SetupDiDestroyDeviceInfoList', 'SetupDiEnumDeviceInfo', 'SetupDiGetDeviceInterfaceDetailExW'].forEach(function (nm) {
    var a = exp('setupapi.dll', nm);
    if (!a) return;
    try {
      var wide = /W$/.test(nm);
      Interceptor.attach(a, {
        onEnter: function (ar) {
          var extra = '';
          try { if (/Property/.test(nm)) extra = ' prop=0x' + (ar[2].toInt32() >>> 0).toString(16); } catch (e) {}
          LOG('CALL ' + nm + extra);
        },
        onLeave: function (r) { LOG('RET  ' + nm + ' = ' + r.toInt32()); }
      });
    } catch (e) {}
  });

  // ---------- 5. CreateFileW/A：冒充 \PIPE0x 句柄 ----------
  function hookCreate(nm, wide) {
    var a = exp('kernelbase.dll', nm) || exp('kernel32.dll', nm);
    if (!a) { LOG('MISS ' + nm); return; }
    try {
      Interceptor.attach(a, {
        onEnter: function (ar) {
          var p = '';
          try { p = wide ? (ar[0].readUtf16String() || '') : (ar[0].readAnsiString() || ''); } catch (e) {}
          this.path = p;
        },
        onLeave: function (r) {
          var p = this.path;
          if (!p || p.indexOf('vid_6022') < 0 || p.indexOf('pid_5000') < 0) return;
          var m = /\\PIPE(\d\d)/i.exec(p);
          var idx = m ? parseInt(m[1], 10) : -1;
          var hv = HBASE + (idx + 1);
          pipeOf[hv] = idx;
          stats.cf++;
          LOG('FAKE CreateFile ' + nm + ' pipe=' + idx + ' h=' + hv);
          r.replace(ptr(hv));
        }
      });
    } catch (e) { LOG('FAIL ' + nm + ' ' + e); }
  }
  hookCreate('CreateFileW', true);
  hookCreate('CreateFileA', false);

  // ---------- 6. WriteFile ----------
  var wf = exp('kernelbase.dll', 'WriteFile') || exp('kernel32.dll', 'WriteFile');
  if (wf) Interceptor.attach(wf, {
    onEnter: function (a) {
      this.h = a[0].toInt32() >>> 0;
      this.buf = a[1];
      this.n = a[2].toInt32();
      this.pW = a[3];
      this.pipe = pipeOf.hasOwnProperty(this.h) ? pipeOf[this.h] : null;
    },
    onLeave: function (r) {
      if (this.pipe === null) return;
      var ab = null;
      try { ab = this.buf.readByteArray(this.n); } catch (e) {}
      var res = callUsb({ t: 'usb', op: 'write', pipe: this.pipe, len: this.n }, ab);
      var ok = (res && res.ok) ? 1 : 0;
      if (this.pW && !this.pW.isNull()) { try { this.pW.writeU32(ok ? this.n : 0); } catch (e) {} }
      stats.wr++;
      if (stats.wr <= 60 || stats.wr % 500 === 0) LOG('WR pipe=' + this.pipe + ' n=' + this.n + ' ok=' + ok + ' #' + stats.wr);
      r.replace(ptr(ok));
    }
  });

  // ---------- 7. ReadFile ----------
  var rf = exp('kernelbase.dll', 'ReadFile') || exp('kernel32.dll', 'ReadFile');
  if (rf) Interceptor.attach(rf, {
    onEnter: function (a) {
      this.h = a[0].toInt32() >>> 0;
      this.buf = a[1];
      this.n = a[2].toInt32();
      this.pR = a[3];
      this.pipe = pipeOf.hasOwnProperty(this.h) ? pipeOf[this.h] : null;
    },
    onLeave: function (r) {
      if (this.pipe === null) return;
      var res = callUsb({ t: 'usb', op: 'read', pipe: this.pipe, len: this.n });
      var got = 0;
      if (res && res.hex) {
        try {
          var u = fromHex(res.hex);
          got = u.length > this.n ? this.n : u.length;
          if (got > 0) this.buf.writeByteArray(u.subarray(0, got));
        } catch (e) { got = 0; }
      }
      if (this.pR && !this.pR.isNull()) { try { this.pR.writeU32(got); } catch (e) {} }
      stats.rd++;
      if (stats.rd <= 60 || stats.rd % 200 === 0) LOG('RD pipe=' + this.pipe + ' ask=' + this.n + ' got=' + got + ' #' + stats.rd);
      r.replace(ptr(1));
    }
  });

  // ---------- 8. DeviceIoControl ----------
  var dio = exp('kernelbase.dll', 'DeviceIoControl') || exp('kernel32.dll', 'DeviceIoControl');
  if (dio) Interceptor.attach(dio, {
    onEnter: function (a) {
      this.h = a[0].toInt32() >>> 0;
      this.code = a[1].toInt32() >>> 0;
      this.pret = a[6];
      this.ob = a[4];
      this.outsz = a[5].toInt32();
      this.fake = pipeOf.hasOwnProperty(this.h);
    },
    onLeave: function (r) {
      if (!this.fake) return;
      stats.io++;
      LOG('IOCTL(fake) h=' + this.h + ' code=0x' + this.code.toString(16) + ' out=' + this.outsz + ' #' + stats.io);
      if (this.ob && !this.ob.isNull() && this.outsz > 0) { try { this.ob.writeByteArray(new Uint8Array(this.outsz)); } catch (e) {} }
      if (this.pret && !this.pret.isNull()) { try { this.pret.writeU32(0); } catch (e) {} }
      r.replace(ptr(1));
    }
  });

  // ---------- 9. CloseHandle ----------
  var ch = exp('kernelbase.dll', 'CloseHandle') || exp('kernel32.dll', 'CloseHandle');
  if (ch) Interceptor.attach(ch, {
    onEnter: function (a) {
      this.h = a[0].toInt32() >>> 0;
      this.fake = pipeOf.hasOwnProperty(this.h);
    },
    onLeave: function (r) {
      if (!this.fake) return;
      LOG('FAKE CloseHandle pipe=' + pipeOf[this.h]);
      delete pipeOf[this.h];
      r.replace(ptr(1));
    }
  });

  LOG('SHIM v3 READY pid=' + Process.id + ' arch=' + Process.arch);
})();
