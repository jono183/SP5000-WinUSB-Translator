# 西尔特 XELTEK SUPERPRO/5000（SP5000）在 Windows 11 / 10 上重新可用 —— WinUSB 免驱方案

**替代 2013 年过期签名驱动 `Xeusb5.sys` · USB `6022:5000` · Win10 / Win11 64 位 · 已实测整片烧写 + 校验通过**

## ⚠️ 开装之前：你需要自备这些东西（含下载地址）

> 本仓库**不含任何西尔特软件、驱动或算法库**（版权原因，放进来就是侵权下架）。它只提供**转译层代码 + 一键安装器 + 文档**。
> 下面这些必须你自己准备，缺一件都跑不起来。

| # | 你需要 | 下载 / 获取地址 | 备注 |
|---|---|---|---|
| 1 | 一台 **SUPERPRO/5000 或 5000E** 编程器（USB `6022:5000`） | [西尔特官网](https://www.xeltek.com/)（已停产，多在二手市场） | 别的型号协议不同，本仓库不支持 |
| 2 | 西尔特 **官方 SP5000 软件**（`SP5000.EXE`，2014 版 V1.0） | [⬇ 直链 `nsp5kw.zip`](http://www.xeltek.com/software/sp5000/sp5Ksw/nsp5kw.zip)（约 4 MB）<br>[Legacy 下载中心](https://www.xeltek.com/superpro-software-download-center-en-en/legacy-programer-download-centerm/)（按型号查）<br>[新版下载中心](https://www.xeltek.com/superpro-software-download-center-en-en/)（需注册并绑定已授权设备） | 装到默认 `C:\SP5000`；装完 `bin\SP5000.EXE` 版本应为 `V1.0`、日期 `08/12/2014` |
| 3 | **Python 3.9+**（建议 3.13） | [⬇ python.org Windows 下载页](https://www.python.org/downloads/windows/) | 安装时务必勾选 **Add python.exe to PATH** |
| 4 | **Zadig**（换 WinUSB 驱动用，绿色免安装） | [⬇ 直链 `zadig-2.9.exe`](https://github.com/pbatard/libwdi/releases/download/v1.5.1/zadig-2.9.exe)（5.3 MB）<br>[官方主页](http://zadig.akeo.ie/) | 把 `6022:5000` 绑成 WinUSB，见 4.3 节 |

> 上述地址于 **2026-12-22 实测可访问**（`nsp5kw.zip` 与 `zadig-2.9.exe` 均返回 HTTP 200）。
> 前 3 项缺一不可，第 4 项是换驱动用的工具。

备齐后直接看下面的 **🚀 三步上手**。

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6.svg)]()
[![Device](https://img.shields.io/badge/SUPERPRO%2F5000-6022%3A5000-orange.svg)]()
[![Python](https://img.shields.io/badge/python-3.9%2B-3776AB.svg)]()
[![Status](https://img.shields.io/badge/%E5%AE%9E%E6%B5%8B-%E6%95%B4%E7%89%87%E7%83%A7%E5%86%99%20%2B%20%E6%A0%A1%E9%AA%8C%E9%80%9A%E8%BF%87-success.svg)]()

> **别名 / 可搜关键词**：西尔特编程器、西尔特烧录器、XELTEK SUPERPRO 5000、SUPERPRO/5000、SP5000、万用编程器、通用编程器、
> Win11 装不上驱动、此驱动程序已被阻止、Xeusb5.sys 蓝屏 0x7E、驱动签名过期、WinUSB、Zadig、Frida、USB 协议逆向。

> 纯用户态 USB API 转译层：**WinUSB + Frida 注入**，把老软件的 SetupAPI / CreateFile / ReadFile / WriteFile
> 翻译成 libusb 调用。已在真机上完成 1 Gbit NAND 的整片烧写 + 校验（**2'02"68**，492.6 MB，0 次超时）。

---

## 🚀 三步上手（绝大多数人只需要这一段）

**前提**：你手上有一台 SUPERPRO/5000（USB `6022:5000`），并且已经（或将安装）西尔特官方软件。
官方安装包不在本仓库，下载渠道见 **[第 8 节](#8-官方软件从哪里下载官方渠道)**。

| 步骤 | 你要做的 | 怎么做 |
|---|---|---|
| **1** | 下载本仓库 | [⬇ 点这里下载 ZIP](https://github.com/jono183/SP5000-WinUSB-Translator/archive/refs/heads/main.zip)（或 `git clone`） |
| **2** | 装官方软件 + 换驱动 | 装 SP5000（默认 `C:\SP5000`）；用 [Zadig](http://zadig.akeo.ie/) 把 `6022:5000` 绑成 **WinUSB** |
| **3** | 双击一键安装 | 解压后双击 `tools\install.cmd` —— 自动找 Python、装依赖、把转译层铺进 `C:\SP5000\tools\shim`、建桌面快捷方式并启动 |

装完桌面会多一个 **`SUPERPRO 5000 (WinUSB)`** 图标：以后就双击它。

> ❗ **两条铁律**（90% 的“又不行了”都是踩了这两条）
> 1. **永远不要直接双击 `SP5000.EXE`**，它不走转译层，必然显示「编程器未连接」；
> 2. 用有控制台的方式启动时，**那个黑窗口不能关**（它就是转译层本体）。

---

## 🧭 你是哪种人

| 你的情况 | 直接看 |
|---|---|
| 我只想把芯片烧了，不想看原理 | 上面三步 + [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) |
| 我还没有官方安装包 | [`docs/GET-THE-SOFTWARE.md`](docs/GET-THE-SOFTWARE.md)（四条获取路线 + 可直接发的索取邮件） |
| 它报「编程器未连接」/ 烧到一半掉线 | [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) |
| 我想改代码 / 适配别的型号 | [`docs/PROTOCOL.md`](docs/PROTOCOL.md) + `src/` |
| 我想先看它到底跑通没有 | [`docs/EVIDENCE.md`](docs/EVIDENCE.md) |

---

## 1. 它解决什么问题

西尔特 SUPERPRO/5000 的软件 `SP5000.EXE` 是 2014 年的 32 位程序，依赖自家内核驱动 `Xeusb5.sys`
（2012-12-17 签名，2014 年就已过期）。在 Windows 11 24H2 上：

- 驱动加载不上（签名策略 / WDAC 拦截），设备管理器直接报「此驱动程序已被阻止」；
- 强上（关 HVCI、关 Secure Boot、自签名 + 测试模式）能加载，但一插设备就 **蓝屏 0x7E**；
- 无 Catalog 的 x64 INF 会被 `pnputil` 拒收（`0xe0000234`）。

**结论：内核驱动这条路在 24H2 上无解。** 本项目的做法是绕开内核态：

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

| 项 | 结论 |
|---|---|
| 编程器型号 | 西尔特 XELTEK **SuperPro 5000 / 5000E**（USB `VID_6022 / PID_5000`）| 
| Windows 版本 | Windows 10 x64、**Windows 11 24H2（build 26100）已验证** |
| 已验证场景 | 1 Gbit NAND（`MT29F1G08ABAE` @TSOP48，适配器 `CX1004-3`）整片烧写 + 校验 |
| 不保证 | 其它型号编程器（VID/PID、端点布局、协议都可能不同），换型号需重新抓包 |

协议层与端点映射是针对 `6022:5000` 逆向得到的，详见 [`docs/PROTOCOL.md`](docs/PROTOCOL.md)。

---

## 3. 前置条件

| 项 | 要求 |
|---|---|
| 操作系统 | Windows 10 / 11 x64 |
| Python | 3.9+（建议 3.13），需能 `pip install` |
| 依赖 | `frida`、`pyusb`、`libusb-package`（`install.cmd` 会自动装） |
| 驱动工具 | [Zadig](http://zadig.akeo.ie/)（把设备绑成 WinUSB） |
| 厂商软件 | **需自行准备** —— 下载渠道见第 8 节（本仓库不包含） |

手动安装依赖（不用一键脚本时）：

```bat
pip install frida pyusb libusb-package
```

---

## 4. 安装步骤

### 4.1 一键安装（推荐）

解压仓库后双击 **`tools\install.cmd`**。它会依次：

1. 找一个可用的 Python（PATH、`py` 启动器、注册表、`Programs\Python` 递归扫描，都失败会请你粘贴路径）；
2. 检查并安装 `frida / pyusb / libusb-package`（默认源失败自动换清华镜像）；
3. 把 `shim.js`、`run_sp5000.py` 和两个启动器拷到 `C:\SP5000\tools\shim`；
4. 校验 `C:\SP5000\bin\SP5000.EXE` 是否存在，并打印其版本；
5. 在桌面建 `SUPERPRO 5000 (WinUSB)` 快捷方式（图标沿用原 exe）；
6. 直接启动一次。

可用参数：`-Root D:\SP5000`（非默认安装目录）、`-NoShortcut`、`-NoLaunch`。

> 没装 Python 也不会白跑：**文件会先铺好**，装完 Python 再双击一次 `install.cmd` 即可。

### 4.2 手动铺文件（脚本不适用时）

```
C:\SP5000\
├─ bin\SP5000.EXE              ← 厂商软件（第 8 节自行安装）
└─ tools\shim\
   ├─ shim.js                  ← src/shim.js
   ├─ run_sp5000.py            ← src/run_sp5000.py
   ├─ start-SP5000.bat         ← tools/start-SP5000.bat
   └─ start-SP5000-silent.vbs  ← tools/start-SP5000-silent.vbs
```

> `run_sp5000.py` 默认从**脚本所在目录的上两级**找 `bin\SP5000.EXE`；
> 目录结构不同时，设环境变量 `SP5000_EXE` 指向实际 exe 即可。

### 4.3 用 Zadig 把设备绑成 WinUSB

1. 编程器上电、插 USB。
2. 打开 Zadig → `Options` → 勾选 `List All Devices`。
3. 下拉列表里选 `6022:5000`（可能显示为 `USB2.0 programmer`）。
4. 右侧驱动选 **WinUSB**，点 `Replace Driver`。
5. 设备管理器里应出现一个无黄色感叹号的 USB 设备。

### 4.4 启动

双击桌面 `SUPERPRO 5000 (WinUSB)`（无窗口），或 `start-SP5000.bat`（有控制台，便于排错）。
软件日志区出现 `Algo: <算法名>` 和 `已准备好。` 即成功。

---

## 5. 验证过的结果（真实机器）

| 项目 | 实测值 |
|---|---|
| 芯片 | Micron `MT29F1G08ABAE(ST273)@TSOP48`（1 Gbit NAND） |
| 适配器 / 算法 | `CX1004-3` / `SY084LFA` |
| 整片烧写 + 校验 | `烧录芯片成功!` → `校验芯片成功!`，耗时 **0:02'02"68** |
| 计数 | 成功 5 / 失败 0（连续多次） |
| 单轮累计传输 | **492.6 MB**（15,006 个数据块），0 次超时 |
| 吞吐 / 稳定性 | 约 4–5 MB/s（16384 B 分块）；连续 13 分钟无掉线 |

详细数据见 [`docs/EVIDENCE.md`](docs/EVIDENCE.md)。

---

## 6. 遇到问题

**先查一件事**：任务管理器里有没有 `python.exe` / `pythonw.exe`。没有 → 没走转译层，关掉软件用快捷方式重开。

其余症状与处置见 [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md)，最重要的三条：

- `03 00` **不是错误**，是「数据已收下」的正常 ACK；
- 长烧写中途报「编程器未连接」多半是**读超时太短**（本仓库已放宽到 25/30 秒），不是设备坏了；
- 设备真卡死后**唯一**的恢复手段：断电 ≥40 秒 → 重上电 → **换一个 USB 口**重插。

---

## 7. 目录结构

```
src/shim.js                Frida 注入脚本（拦截 7 类 Win32 API，伪造设备枚举与句柄）
src/run_sp5000.py          启动器 + libusb 后端（同步 RPC、分块写入、长超时读）
tools/install.cmd          ← 一键安装（双击）
tools/install.ps1          安装器本体
tools/start-SP5000.bat     有控制台启动（排错用）
tools/start-SP5000-silent.vbs  无窗口启动
docs/GET-THE-SOFTWARE.md   官方软件获取（四条路线、注册、索取邮件、合法边界）
docs/PROTOCOL.md           设备协议速查（命令帧、回复、端点映射）
docs/TROUBLESHOOTING.md    踩坑与恢复清单
docs/EVIDENCE.md           实测数据与验证记录
NOTICE.md                  版权与免责声明
```

---

## 8. 官方软件从哪里下载（官方渠道）

本仓库**不托管、不镜像、不转存**任何西尔特（XELTEK）二进制。下列地址全部指向 **XELTEK 自己的服务器**。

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

> 上述链接于 2026-12-22 实测均返回 HTTP 200（`nsp5kw.zip` 为 `application/zip`）。
> 厂商会调整目录结构，失效时请回到第一行的 Legacy 页面，找 `SuperPro 5000` 那一行的 **Software** 按钮。

**厂商自己的说明（如实转述）：** 新版 Download Center 写明「SuperPro 软件免费，但仅对在 XELTEK 或
其授权代理处购买并注册的编程器开放，未授权设备会被拒绝，需使用注册账号下载」。

**拿到包后先对版本**：`bin\SP5000.EXE` 属性里版本应为 `V1.0`、日期 `08/12/2014`（与本项目验证环境一致）。

---

## 9. 版权与再分发边界

本仓库**不包含**也不分发西尔特（XELTEK）的任何二进制：`SP5000.EXE`、`Xeusb5.sys`、驱动 INF、算法文件、
器件库等均为 XELTEK 版权作品（© 2005–2015 Xeltek）。

本仓库只包含：**自己写的转译层代码**、**自己逆向并整理的接口说明**、**实测记录**。
目的只有一个：让你手上这台已经停止获得驱动支持的老设备，能在新系统上继续发挥余热（互操作性）。

如果你是该硬件的厂商并认为本仓库有不妥之处，请开 issue，我会配合调整。

---

## 10. License

本仓库**自有代码与文档**采用 MIT License，见 [`LICENSE`](LICENSE)。
第三方组件（Frida、pyusb、libusb、Zadig）遵循各自许可协议。

---

## 11. 已知限制

- 只针对 `6022:5000` 验证过；其它型号需自行适配端点映射与协议。
- Windows 大版本功能更新后，WinUSB 绑定**可能被系统重新匹配**，届时重跑一次 Zadig。
- 数小时级的连续多片作业未做长跑测试；单轮 13 分钟 / 492 MB 已验证。
- 芯片级「操作按钮」是无文字图标，自动化点击需按坐标；本仓库不提供 GUI 自动化。

---

## ⭐ 如果有用

给个 Star，让更多手里还压着这台老设备的西尔特用户能搜到它。其它型号适配成功，欢迎开 issue 报型号与结论。
