<#
  SP5000 WinUSB Translator - 一键安装器 (v2)

  用法（两种都可以）：
    1. 双击同目录下的 install.cmd
    2. powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1

  参数：
    -Root <目录>  厂商软件安装目录，默认 C:\SP5000
    -NoShortcut   不创建桌面快捷方式
    -NoLaunch     装完不自动启动

  设计原则：**先铺文件，再找 Python**。哪怕这台机器上没有 Python，转译层也已经装好，
  之后装完 Python 再重跑一次即可，不用从头来。
#>
param(
  [string]$Root = 'C:\SP5000',
  [switch]$NoShortcut,
  [switch]$NoLaunch
)

$ErrorActionPreference = 'Continue'
function Info($m) { Write-Host "[ OK ] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "[WARN] $m" -ForegroundColor Yellow }
function Bad($m)  { Write-Host "[FAIL] $m" -ForegroundColor Red }

Write-Host ''
Write-Host '=== SP5000 WinUSB Translator - 安装器 ===' -ForegroundColor Cyan
Write-Host ''

$here   = $PSScriptRoot
$srcDir = Join-Path (Split-Path $here -Parent) 'src'
if (-not (Test-Path (Join-Path $srcDir 'shim.js'))) {
  Bad "找不到 src\shim.js。请把**整个仓库**解压后，从 tools\install.cmd 启动。"
  if ($Host.Name -eq 'ConsoleHost') { Write-Host '按回车退出…'; [void][Console]::ReadLine() }
  exit 1
}
Info "仓库文件: $srcDir"

# ============ 1. 先铺文件（不依赖 Python） ============
$dest = Join-Path $Root 'tools\shim'
if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
$pairs = @(
  @{ s = (Join-Path $srcDir 'shim.js');                d = 'shim.js' },
  @{ s = (Join-Path $srcDir 'run_sp5000.py');          d = 'run_sp5000.py' },
  @{ s = (Join-Path $here   'start-SP5000.bat');       d = 'start-SP5000.bat' },
  @{ s = (Join-Path $here   'start-SP5000-silent.vbs'); d = 'start-SP5000-silent.vbs' }
)
$copied = 0
foreach ($p in $pairs) {
  if (Test-Path $p.s) { Copy-Item -LiteralPath $p.s -Destination (Join-Path $dest $p.d) -Force; $copied++ }
  else { Warn "缺少文件（跳过）：$($p.s)" }
}
Info "转译层已铺到: $dest  （$copied/4 个文件）"

# ============ 2. 找 Python（多策略） ============
function Find-Python {
  $found = @()
  if ($env:SP5000_PYTHON -and (Test-Path $env:SP5000_PYTHON)) { $found += $env:SP5000_PYTHON }
  foreach ($n in @('python', 'python3')) {
    $g = Get-Command $n -ErrorAction SilentlyContinue
    if ($g -and $g.Source) { $found += $g.Source }
  }
  $gpy = Get-Command py -ErrorAction SilentlyContinue
  if ($gpy -and $gpy.Source) {
    try {
      $o = & $gpy.Source -3 -c "import sys;print(sys.executable)" 2>$null
      if ($LASTEXITCODE -eq 0 -and $o) { $found += ([string]$o[0]).Trim() }
    } catch { }
  }
  $roots = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\Python'),
    'C:\Program Files',
    'C:\Program Files (x86)',
    'C:\'
  )
  foreach ($r in $roots) {
    if ($r -and (Test-Path $r)) {
      Get-ChildItem -Path $r -Filter 'python.exe' -File -Recurse -Depth 3 -ErrorAction SilentlyContinue |
        ForEach-Object { $found += $_.FullName }
    }
  }
  foreach ($hive in @('HKLM:\SOFTWARE\Python\PythonCore', 'HKCU:\SOFTWARE\Python\PythonCore', 'HKLM:\SOFTWARE\WOW6432Node\Python\PythonCore')) {
    if (Test-Path $hive) {
      Get-ChildItem -Path $hive -ErrorAction SilentlyContinue | ForEach-Object {
        $ip = Join-Path $_.PSPath 'InstallPath'
        if (Test-Path $ip) {
          $ipv = (Get-ItemProperty -Path $ip -ErrorAction SilentlyContinue).'(default)'
          if ($ipv) { $found += (Join-Path $ipv 'python.exe') }
        }
      }
    }
  }
  foreach ($c in ($found | Select-Object -Unique)) {
    if ($c -and (Test-Path $c)) {
      try {
        $v = (& $c -c "import sys;print(sys.version_info[0]*100+sys.version_info[1])" 2>$null)
        if ($LASTEXITCODE -eq 0 -and [int]$v -ge 309) { return $c }
      } catch { }
    }
  }
  return $null
}

$py = Find-Python
if (-not $py) {
  Warn '没自动找到 Python（>=3.9）。'
  try {
    Write-Host '请粘贴 python.exe 的完整路径（直接回车跳过）：' -ForegroundColor Cyan
    $manual = Read-Host
    if ($manual -and (Test-Path ($manual -replace '"', ''))) { $py = ($manual -replace '"', '') }
  } catch { }
}

if ($py) {
  $ver = ((& $py -V 2>&1) -join '').Trim()
  Info "Python: $py  ($ver)"
  # ---- 依赖 ----
  & $py -c "import frida, usb, libusb_package" 2>$null
  if ($LASTEXITCODE -ne 0) {
    Warn '缺依赖，开始安装 frida / pyusb / libusb-package …（约 30–60 MB，可能要 1–3 分钟）'
    & $py -m pip install --upgrade pip *> $null
    & $py -m pip install frida pyusb libusb-package
    if ($LASTEXITCODE -ne 0) {
      Warn '默认源失败，换清华镜像重试…'
      & $py -m pip install -i https://pypi.tuna.tsinghua.edu.cn/simple frida pyusb libusb-package
    }
    & $py -c "import frida, usb, libusb_package" 2>$null
    if ($LASTEXITCODE -ne 0) {
      Bad "依赖仍装不上。请手动执行：`n      `"$py`" -m pip install frida pyusb libusb-package`n    （国内网络加： -i https://pypi.tuna.tsinghua.edu.cn/simple）"
    } else { Info '依赖已就绪: frida / pyusb / libusb-package' }
  } else { Info '依赖已就绪: frida / pyusb / libusb-package' }
} else {
  Bad '未安装 Python，转译层暂时跑不起来（文件已经铺好了）。'
  Write-Host '  1. 装 Python 3.11–3.13: https://www.python.org/downloads/  （安装时勾选 Add python.exe to PATH）'
  Write-Host '  2. 重新双击 tools\install.cmd 即可，不用删任何东西。'
}

# ============ 3. 检查官方软件 ============
$exe = Join-Path $Root 'bin\SP5000.EXE'
if (Test-Path $exe) {
  $vi = (Get-Item $exe).VersionInfo
  Info "官方软件: $exe  (版本 $($vi.FileVersion))"
  if ($vi.FileVersion -and $vi.FileVersion -notmatch '^1\.0') {
    Warn "版本不是 V1.0，本项目的协议参数可能不适用，建议用 2014-09-22 那版（见 README 第 8 节）"
  }
} else {
  Warn "未找到 $exe"
  Write-Host '  请先安装 XELTEK 官方 SP5000 软件（下载渠道见 README 第 8 节），装完重跑一下本脚本。' -ForegroundColor Yellow
}

# ============ 4. 桌面快捷方式 ============
$vbs = Join-Path $dest 'start-SP5000-silent.vbs'
if ((-not $NoShortcut) -and (Test-Path $vbs)) {
  try {
    $lnkPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'SUPERPRO 5000 (WinUSB).lnk'
    $ws  = New-Object -ComObject WScript.Shell
    $lnk = $ws.CreateShortcut($lnkPath)
    $lnk.TargetPath       = 'C:\Windows\System32\wscript.exe'
    $lnk.Arguments        = "`"$vbs`""
    $lnk.WorkingDirectory = $dest
    $lnk.Description      = 'SP5000 via WinUSB translator (no console)'
    if (Test-Path $exe) { $lnk.IconLocation = "$exe,0" }
    $lnk.Save()
    Info "桌面快捷方式: $lnkPath"
  } catch { Warn "建快捷方式失败（不影响使用）：$($_.Exception.Message)" }
}

# ============ 5. 下一步提示 ============
Write-Host ''
Write-Host '--- 还差最后一步：把驱动换成 WinUSB ---' -ForegroundColor Cyan
Write-Host '  1. 编程器上电、插 USB；装并打开 Zadig（https://zadig.akeo.ie/）'
Write-Host '  2. Options -> 勾选 List All Devices'
Write-Host '  3. 选 6022:5000（或 USB2.0 programmer）-> 驱动选 WinUSB -> Replace Driver'
Write-Host ''
Write-Host '然后双击桌面 “SUPERPRO 5000 (WinUSB)”。铁律：' -ForegroundColor Green
Write-Host '  * 永远不要直接双击 SP5000.EXE（不走转译层，必然报未连接）'
Write-Host '  * 用有控制台方式启动时，黑窗口不能关'
Write-Host ''

# ============ 6. 启动 ============
if ((-not $NoLaunch) -and $py -and (Test-Path $vbs) -and (Test-Path $exe)) {
  Write-Host '正在启动…' -ForegroundColor Cyan
  Start-Process -FilePath 'C:\Windows\System32\wscript.exe' -ArgumentList "`"$vbs`"" -WorkingDirectory $dest
  Write-Host '已拉起，等 3–5 秒看软件日志区是否出现 “已准备好。”' -ForegroundColor Green
}
Write-Host ''
Write-Host "日志文件: $(Join-Path $dest 'sp5000_usb.log')"
Write-Host ''
