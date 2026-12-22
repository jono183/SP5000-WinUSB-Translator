# 获取官方 SP5000 软件：四条正路 + 一封可直接发的邮件

> 本文件只解决一件事：**在不侵权的前提下，让你把官方 2014 版安装包弄到手**。
> 本仓库永远不托管、不镜像、不转存任何 XELTEK 二进制。

---

## 0. 先确认要的是哪一个

- **型号必须对得上**。官方手册里明确写着：每个型号有各自的软件，**互不兼容**（`Each model has its own software and they are NOT compatible`）。
  所以：`SuperPro 5000` ≠ `5000E` ≠ `501S` ≠ `500P`，下载时别拿错。
- **版本目标是 `V1.0 / D/C 08/12/2014`**。这是本项目验证过的版本，协议与端点映射都是对它逆出来的。
- 拿到包后，`bin\SP5000.EXE` 右键属性 → 详细信息里的“文件版本 / 产品版本”应该是 `V1.0`，日期 `08/12/2014`。

---

## 1. 路线 A：官方 CDN 直链（最快）

| 文件 | 链接 | 说明 |
|---|---|---|
| 软件包（页面标注 09/22/14） | `http://www.xeltek.com/software/sp5000/sp5Ksw/nsp5kw.zip` | `application/zip` |
| 旧版 exe（2013-10-16） | `http://www.xeltek.com/software/nsp5kw.exe` | 备份路线，版本更旧 |
| 用户手册 PDF | `http://www.xeltek.com/software/sp5000/sp5000manual.pdf` | 安装/操作说明 |
| 器件支持列表 | `http://www.xeltek.com/Files/device_lists/sp5000.pdf` | 查你的芯片在不在列 |

（上述链接于 2026-12-22 在本机 HEAD 实测均返 200。）

---

## 2. 路线 B：官网 Legacy 页面（直链失效时用）

https://www.xeltek.com/superpro-software-download-center-en-en/legacy-programer-download-centerm/

页面上是 37 个型号的表格。找到 `SuperPro 5000` 那一行，点 `Software` 按钮。
另：英国家目录索引 `http://www.xeltek.com/software/` 可用来比对文件名与日期。

---

## 3. 路线 C：注册账号（官方推荐的正式流程）

官方新版 Download Center 页面写的流程是：

1. 提交 **Registration Form**，登记你的编程器序列号（设备背面/底部标签上的 S/N）；
2. 创建一个 XELTEK 账号；
3. 登录后进入 **Authorized Access** 页面下载。

官方原话是：软件免费，但只对在 XELTEK 或其授权代理处购买并注册的编程器开放，未授权设备会被拒绝。
如果你的机器是二手/别人给的，这条路可能走不通 —— 那就走路线 D。

---

## 4. 路线 D：直接问人（最可靠，也最快有人情味）

### 4.1 联系方式

| 渠道 | 信息 | 来源与可靠性 |
|---|---|---|
| XELTEK 美国技术支持 | `techsupport@xeltek.com`，电话 +1-408-530-8080 | 官方用户手册 Contact Information 页 |
| XELTEK 美国销售 | `sales@xeltek.com`；总询 `info@xeltek.com` | 官方手册 + 官方分销商支持页 |
| 南京西尔特（中国） | 电话 025-68161233 / 025-68161229；邮箱 `sales02@xeltek-cn.com` | 官方手册、企业信息平台（**号码可能变更，打前先查官网**） |
| 南京西尔特其他邮箱 | `clwxel@xeltek-cn.com`、`z_j@xeltek-cn.com` | 第三方公开页面（Nuvoton 合作伙伴页、企查查）——**不确定，需自行验证** |
| 官网 | https://www.xeltek.com / https://www.xeltek-cn.com | — |

支持时间（美国太平洋时间）：Mon–Fri 7:00–12:00 与 13:00–16:00。中国时间大约是晚上 23:00 到次日中午，发邮件比打电话实际。

### 4.2 英文邮件模板（直接复制，改号即用）

```
Subject: Software package request - SuperPro 5000 (S/N: <你的序列号>)

Hello XELTEK Support,

I own a SUPERPRO 5000 universal programmer, serial number <S/N>, purchased in <year>.
It has been working fine on Windows 7, but the bundled kernel driver (Xeusb5.sys,
signed 2012-12-17) cannot load on Windows 11 24H2 because the signature expired and
is now blocked by the OS.

I am NOT asking you to support Windows 11. I only need the last released installation
package for this model, i.e. the build dated 2014-09-22 (I believe the file is
nsp5kw.zip, about 157 MB), so that I can install the software on this machine.

Could you please either:
  1) confirm the current download URL for SuperPro 5000 software, or
  2) send me the installer / grant me access to it,
  3) or advise whether a WinUSB-based interface is available for this model.

I am happy to provide proof of purchase or a photo of the serial label if needed.

Thank you very much.

Best regards,
<你的名字>
<公司/个人> | <电话> | <国家/城市>
```

### 4.3 中文邮件模板（发南京）

```
主题：SuperPro 5000 软件包获取咨询（序列号：<S/N>）

西尔特技术支持，你们好：

我手上有一台 SUPERPRO 5000 通用编程器，序列号 <S/N>，约 <年份> 年购入。
它在 Windows 7 上一直正常，但随机光盘里的内核驱动 Xeusb5.sys（2012-12-17 签名）
在 Windows 11 24H2 上已无法加载（签名过期，被系统策略拦截）。

我不是要求你们适配 Windows 11，只想拿到该型号最后一个正式发布版本的安装包
（据了解是 2014-09-22 那版，文件名可能为 nsp5kw.zip，约 157 MB）。

请问能否：
  1）告知目前 SuperPro 5000 软件的有效下载地址；或
  2）直接提供安装包 / 开通下载权限；
  3）如果该型号已有 USB 接口层面的更新方案，也请告知。

如需购买凭证或设备铭牌照片，我可以随时提供。

谢谢！

<姓名>
<电话> | <邮箱> | <城市>
```

---

## 5. 拿到包后先做这 4 项检查

| 检查项 | 预期 | 不对时 |
|---|---|---|
| `bin\SP5000.EXE` 版本 | `V1.0` / `08/12/2014` | 版本不同 → 协议需重新抓包，本仓库的参数不保证适用 |
| `bin\Init_LAN.ini` | 存在（语言配置） | 缺了界面语言会异常，安装后别删 |
| `drv64\` 目录 | 存在但有 `Xeusb5.sys` | **不要去安装它**，本项目就是要绕开它 |
| 安装包大小 | 约 150–160 MB | 明显偏小 → 下蝪了/被杀软吃了 |

---

## 6. 你能合法做什么、不能做什么

依据：XELTEK 官方用户手册末尾的 License Agreement（原文摘要）。

| 行为 | 是否允许 | 条款依据 |
|---|---|---|
| 在自己一台电脑上安装使用 | ✅ | 正常授权使用 |
| 做一份**备份**副本 | ✅ | `Copy the program for back-up purposes ONLY in support of its use on a single computer` |
| 把设备和软件**一起转让**给别人 | ✅ | `Transfer the program and license to another party if the other party agrees to accept the terms` |
| 把安装包传到公开网盘/GitHub/论坛 | ❌ | 超出上述授权；且手册声明未经书面同意不得复制、翻译、转为任何电子媒介形式 |
| 做成镜像站/“绿色版”分发 | ❌ | 同上 |
| 把它打包进自己发布的项目 | ❌ | 同上（本仓库因此只放链接） |

> 一句话：**转卖设备时连同软件一起交是合法的，公开上传不合法。**
> 这条也是本项目只做“指路”而不做“镜像”的法律依据。

---

## 7. 常见拒答与应答

| 对方说法 | 你可以回 |
|---|---|
| “该型号已停产，不再支持” | 我只需要已购许可范围内的最后一个发布版（2014-09-22），不需要技术支持和适配 |
| “需要注册才能下载” | 我提供序列号和购买凭证，请帮我完成登记 |
| “不支持 Windows 11” | 我并没有要你们支持 Win11，只需要安装包本体；驱动层问题我自己解决 |
| 没有回应 | 隔 5 个工作日再发一次，同时发 sales@ 和 techsupport@；再不行找国内代理 |

---

## 8. 信心指数

| 结论 | 信心 |
|---|---|
| 四个下载链接与 2014-09-22 版本对应关系 | 9/10（页面标注 + 实测 200） |
| `techsupport@xeltek.com` / `sales@xeltek.com` / +1-408-530-8080 | 9/10（官方手册 Contact Information） |
| 南京电话号码与 `sales02@xeltek-cn.com` | **7/10 — 不确定，需本人验证**（来自手册与第三方企业库，可能已变更） |
| 许可条款允许“备份”与“连同设备转让” | 8/10（基于官方手册 License Agreement 摘要；完整法律效力需看安装时那份协议原文） |
