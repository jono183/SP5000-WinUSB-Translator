# SP5000 WinUSB Translator — 让 2014 年的 XELTEK SUPERPRO/5000 在 Windows 11 24H2 上重新能用

> 一个**纯用户态**的 USB API 转译层：不需要那张 2013 年签名、早就过期的内核驱动 `Xeusb5.sys`，
> 用 **WinUSB + Frida 注入** 把老软件的设备 I/O 接到 libusb 上，从而在 Win11 24H2 上正常识别编程器、
> 读片、擦除、烧写、校验。

本仓库记录的是**在一台真实机器上跑通并验证过整片烧写 + 校验**的完整方案、代码和踩坑清单。

---

## 1. 它解决什么问题

XELTEK SUPERPRO/5000（USB `VID_6022 / PID_5000`）配套软件 `SP5000.EXE` 是 2014 年的 32 位程序，
依赖自家内核驱动 `Xeusb5.sys`（2012-12-17 签名，2014 年就过期）。在 Windows 11 24H2 上：

- 驱动加载不上（签名策略 / WDAC 拦截），设备管理器直接报「此驱动程序已被阻止」；
- 强上（关 HVCI、关 Secure Boot、自签名 + 测试模式）能加载，但一插设备就 **蓝屏 0x7E**；
- 无 Catalog 的 x64 INF 会被 `pnputil` 拒收（`0xe0000234`）。

**结论：内核驱动这条路在 24H2 上无解。**

本项目的思路是绕开内核态：**把设备的 USB 接口换成微软自带的 WinUSB 驱动，再在用户态把老软件发出的
Windows API 调用翻译成 libusb 调用。**

```
SP5000.EXE (32-bit, 2014)
      │  普通 Windows API：SetupDiGetClassDevsA / CreateFileA / ReadFile / WriteFile / DeviceIoControl
      ▼
[ Frida 注入 shim.js ]  ← 拦截上述 API，伪造枚举结果与句柄
      │  RPC（同步）
      ▼
run_sp5000.py (CPython + pyusb/libusb)
      │  bulk / interrupt 读写
      ▼
WinUSB 驱动 (Zadig 安装) → 编程器硬件
```

**关键点：编程器固件、序列号、校准数据都没被改动**，只换了 Windows 侧的 USB 驱动。

---

## 2. 适用范围

**可用**：Windows 10 / 11（含 24H2 26100）x64，XELTEK SUPERPRO/5000 系列（`6022:5000`）。
本方案已在 Win11 24H2 上完成真实 NAND 芯片的整片烧写 + 校验。

**不保证**：其它型号编程器（VID/PID、端点布局、协议都可能不同）。协议层与端点映射是针对
`6022:5000` 逆向得到的，换型号需要重新抓包。

---

## 3. 前置条件

| 项 | 要求 |
|---|---|
| 操作系统 | Windows 10 / 11 x64 |
| Python | 3.9+（建议 3.13），需能 `pip install` |
| 依赖 | `frida`、`pyusb`、`libusb-package` |
| 驱动工具 | [Zadig](https://zadig.akeo.ie/)（把设备绑成 WinUSB） |
| 厂商软件 | **需自行准备** XELTEK 官方 SP5000 安装包 —— **下载地址见第 8 节**（本仓库不包含） |

安装依赖：

```bat
pip install frida pyusb libusb-package
```

---

## 4. 安装步骤

### 4.1 部署转译层

把本仓库的 `src/` 和 `tools/` 内容放到厂商软件目录下（示例约定 `C:\SP5000`）：

```
C:\SP5000\
├─ bin\SP5000.EXE          ← 厂商软件（第 8 节自行下载安装）
└─ tools\shim\
   ├─ shim.js              ← src/shim.js
   ├─ run_sp5000.py        ← src/run_sp5000.py
   ├─ start-SP5000.bat     ← tools/start-SP5000.bat（可选）
   └─ start-SP5000-silent.vbs ← tools/start-SP5000-silent.vbs（可选）
```

> `run_sp5000.py` 默认从**脚本所在目录的上两级**找 `bin\SP5000.EXE`；
> 如果你的目录结构不同，设置环境变量 `SP5000_EXE` 指向实际 exe 路径即可。

### 4.2 用 Zadig 把设备绑成 WinUSB

1. 编程器上电、插 USB。
2. 打开 Zadig → `Options` → 勾选 `List All Devices`。
3. 在下拉列表里选中 `6022:5000`（可能显示为 `USB2.0 programmer`）。
4. 右侧驱动选 **WinUSB**，点 `Replace Driver` / `Install Driver`。
5. 设备管理器里应出现一个「USB 设备」，无黄色感叹号。

### 4.3 启动

```bat
python run_sp5000.py --mode usb --log sp5000_usb.log
```

或双击 `start-SP5000.bat`（有控制台，便于排错）/ `start-SP5000-silent.vbs`（无窗口）。

启动器会：拉起转译层 → 以挂起方式启动 `SP5000.EXE` → 注入 `shim.js` → 放行。
软件界面日志区出现 `Algo: <算法名>` 和 `已准备好。` 即成功。

### 4.4 ⚠️ 两条铁律

1. **只能通过启动器启动**。直接双击 `SP5000.EXE` 不走转译层，软件必然显示「编程器未连接」。
   建议把桌面/开始菜单快捷方式指向启动脚本，而不是指向 exe。
2. **有控制台模式时，那个黑窗口不能关** —— 它就是转译层宿主。关掉等于拔掉虚拟驱动。
   无窗口模式（`pythonw`）下直接关软件即可，python 会自行退出。

---

## 5. 验证过的结果（真实机器）

| 项目 | 实测值 |
|---|---|
| 芯片 | Micron `MT29F1G08ABAE(ST273)@TSOP48`（1 Gbit NAND） |
| 适配器 | `CX1004-3` |
| 算法 | `SY084LFA` |
| 整片烧写 + 校验 | `烧录芯片成功!` → `校验芯片成功!`，耗时 **0:02'02"68** |
| 计数 | 成功 5 / 失败 0（连续多次） |
| 单轮累计传输 | **492.6 MB**（15,006 个数据块），0 次超时 |
| 大块写入吞吐 | 约 4–5 MB/s（16384 字节分块） |
| 持续运行 | 连续 13 分钟无掉线 |

详细数据见 [`docs/EVIDENCE.md`](docs/EVIDENCE.md)。

---

## 6. 遇到问题先看这里

**90% 的「又不行了」是启动方式错了**：任务管理器里看不到 `python.exe` / `pythonw.exe`，就说明没走转译层。

其余症状与处置见 [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md)，其中最重要的三条：

- `03 00` **不是错误**，是「数据已收下」的正常 ACK；
- 长烧写中途报「编程器未连接」多半是**读超时太短**（本仓库已放宽到 25/30 秒），不是设备坏了；
- 设备真卡死后**唯一**的恢复手段：断电 ≥40 秒 → 重上电 → **换一个 USB 口**重插。

---

## 7. 目录结构

```
src/shim.js             Frida 注入脚本（拦截 7 类 Win32 API，伪造设备枚举与句柄）
src/run_sp5000.py       启动器 + libusb 后端（同步 RPC、分块写入、长超时读）
tools/start-SP5000.bat          有控制台的启动脚本（排错用）
tools/start-SP5000-silent.vbs   无窗口启动脚本
docs/PROTOCOL.md        设备协议速查（命令帧、回复、端点映射）
docs/TROUBLESHOOTING.md 踩坑与恢复清单
docs/EVIDENCE.md        实测数据与验证记录
docs/GET-THE-SOFTWARE.md 官方软件获取（四条路线、注册流程、索取邮件、合法边界）
NOTICE.md               版权与免责声明
```

---

## 8. 官方软件从哪里下载（官方渠道）

本仓库**不托管、不镜像、不转存**任何 XELTEK 二进制。下列地址全部指向 **XELTEK 自己的服务器**，
本项目只做指路。

| 用途 | 链接 |
|---|---|
| **Legacy 下载中心（推荐入口，按型号查）** | https://www.xeltek.com/superpro-software-download-center-en-en/legacy-programer-download-centerm/ |
| **SuperPro 5000 软件包直链**（页面标注 09/22/14，OS: XP/Vista/7/8/10 32/64bit） | http://www.xeltek.com/software/sp5000/sp5Ksw/nsp5kw.zip |
| 同型号旧版 exe（2013-10-16） | http://www.xeltek.com/software/nsp5kw.exe |
| SuperPro 5000 用户手册 PDF（03/24/08） | http://www.xeltek.com/software/sp5000/sp5000manual.pdf |
| SuperPro 5000 器件支持列表 | http://www.xeltek.com/Files/device_lists/sp5000.pdf |
| 新版 Download Center（需注册账号） | https://www.xeltek.com/superpro-software-download-center-en-en/ |
| 软件目录索引（用于比对文件名/日期） | http://www.xeltek.com/software/ |

> **详细步骤**（注册账号流程、中英索取邮件模板、拿到包后的 4 项校验、合法再分发边界）
> 见 [`docs/GET-THE-SOFTWARE.md`](docs/GET-THE-SOFTWARE.md)。

> 上述链接于 2026-12-22 实测均返回 HTTP 200（`nsp5kw.zip` 为 `application/zip`，
> `sp5000manual.pdf` 为 `application/pdf`）。厂商会调整目录结构，失效时请回到第一行的 Legacy 页面，
> 找 `SuperPro 5000` 那一行的 **Software** 按钮。

**厂商自己的说明（如实转述）：** 新版 Download Center 页面写明「SuperPro 软件免费，但仅对在 XELTEK 或
其授权代理处购买并注册的编程器开放，未授权设备会被拒绝，需使用注册账号下载」。请自行判断你的设备
是否属于授权范围；本项目无法也不应影响厂商的授权策略。

**拿到包后先对一下版本**：安装后 `bin\SP5000.EXE` 属性里的版本应为 `V1.0`、日期 `D/C 08/12/2014`
（与本项目验证环境一致）。若是别的年份，协议差异需自行重新抓包验证。

---

## 9. 版权与再分发边界

本仓库**不包含**也不分发 XELTEK 的任何二进制内容：`SP5000.EXE`、`Xeusb5.sys`、驱动 INF、
算法文件、器件库等均为 XELTEK 版权作品（© 2005–2015 Xeltek）。请通过第 8 节的官方渠道自行获取。

本仓库只包含：**自己写的转译层代码**、**自己逆向并整理的接口说明**、以及**实测记录**。
目的只有一个：让你手上这台已经停止获得驱动支持的老设备，能在新系统上继续发挥余热（互操作性）。

如果你是该硬件的厂商并认为本仓库有不妥之处，请开 issue，我会配合调整。

---

## 10. License

本仓库**自有代码与文档**采用 MIT License，见 [`LICENSE`](LICENSE)。
第三方组件（Frida、pyusb、libusb、Zadig）遵循各自许可协议。

---

## 11. 已知限制

- 只针对 `6022:5000` 验证过；其它型号需自行适配端点映射与协议。
- Windows 大版本功能更新后，WinUSB 绑定**可能被系统重新匹配**，届时需重跑一次 Zadig。
- 数小时级的连续多片作业未做长跑测试；单轮 13 分钟 / 492 MB 已验证。
- 芯片级「操作按钮」是无文字图标，自动化点击需按坐标；本仓库不提供 GUI 自动化。
