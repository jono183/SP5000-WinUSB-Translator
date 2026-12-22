<#
  SP5000 WinUSB Translator - 一键安装器

  用法（两种都可以）：
    1. 双击同目录下的 install.cmd
    2. powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1

  参数：
    -Root <目录>  厂商软件安装目录，默认 C:\SP5000
    -NoShortcut   不创建桌面快捷方式
    -NoLaunch     装完不自动启动

  它做四件事：找 Python → 装依赖 → 把转译层拷进厂商目录 → 建快捷方式。
  不会修改系统驱动，也不会动你的芯片。
#>
param(
  [string]$Root = 'C:\SP5000',
  [switch]$NoShortcut,
  [switch]$NoLaunch
)

$ErrorActionPreference = 'Stop'
function Info($m) { Write-Host "[ OK ] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "[WARN] $m" -ForegroundColor Yellow }
function Die($m)  { Write-Host "[FAIL] $m" -ForegroundColor Red; exit 1 }

Write-Host ''
Write-Host '=== SP5000 WinUSB Translator - 安装器 ===' -ForegroundColor Cyan
Write-Host ''

# ---------- 0. 定位仓库文件 ----------
$here   = $PSScriptRoot
$srcDir = Join-Path (Split-Path $here -Parent) 'src'
if (-not (Test-Path (Join-Path $srcDir 'shim.js'))) {
  Die "找不到 src\shim.js。请把整个仓库解压后，从 tools\install.cmd 启动（不要只拷这两个脚本）。"
}
Info "仓库文件: $srcDir"

# ---------- 1. 找 Python ----------
$py = $null
$cands = @()
$g = Get-Command python -ErrorAction SilentlyContinue
if ($g) { $cands += $g.Source }
$g2 = Get-Command python3 -ErrorAction SilentlyContinue
if ($g2) { $cands += $g2.Source }
$cands += @(
  (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python313\python.exe'),
  (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312\python.exe'),
  (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python311\python.exe'),
  'C:\Python313\python.exe', 'C:\Python312\python.exe', 'C:\Python311\python.exe', 'C:\Python310\python.exe'
)
foreach ($c in $cands) {
  if ($c -and (Test-Path $c)) { $py = $c; break }
}
if (-not $py) {
  Die "找不到 Python。请先安装 Python 3.9+（https://www.python.org/downloads/，安装时勾选 Add to PATH），再重跑本脚本。"
}
$ver = (& $py -V 2>&1) -join ''
Info "Python: $py ($ver)"

# ---------- 2. 依赖 ----------
& $py -c "import frida, usb, libusb_package" 2>$null
if ($LASTEXITCODE -ne 0) {
  Warn '缺依赖，正在安装 frida / pyusb / libusb-package …（约 30–60 MB）'
  & $py -m pip install --upgrade pip *> $null
  & $py -m pip install frida pyusb libusb-package
  if ($LASTEXITCODE -ne 0) {
    Die "依赖安装失败。请手动执行：`"$py`" -m pip install frida pyusb libusb-package`n（国内网络可加：-i https://pypi.tuna.tsinghua.edu.cn/simple）"
  }
  & $py -c "import frida, usb, libusb_package"
  if ($LASTEXITCODE -ne 0) { Die '依赖装完仍导入失败，请检查是否装到了别的 Python。' }
}
Info '依赖: frida / pyusb / libusb-package 已就绪'

# ---------- 3. 铺文件 ----------
$dest = Join-Path $Root 'tools\shim'
if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }

$pairs = @(
  @{ s = (Join-Path $srcDir 'shim.js');           d = 'shim.js' },
  @{ s = (Join-Path $srcDir 'run_sp5000.py');     d = 'run_sp5000.py' },
  @{ s = (Join-Path $here   'start-SP5000.bat');  d = 'start-SP5000.bat' },
  @{ s = (Join-Path $here   'start-SP5000-silent.vbs'); d = 'start-SP5000-silent.vbs' }
)
foreach ($p in $pairs) {
  if (Test-Path $p.s) { Copy-Item -LiteralPath $p.s -Destination (Join-Path $dest $p.d) -Force }
  else { Warn "缺少文件（跳过）：$($p.s)" }
}
Info "转译层已就位: $dest"

# ---------- 4. 检查官方软件 ----------
$exe = Join-Path $Root 'bin\SP5000.EXE'
if (Test-Path $exe) {
  $vi = (Get-Item $exe).VersionInfo
  Info "官方软件: $exe  (版本 $($vi.FileVersion) / $($vi.FileDescription))"
} else {
  Warn "未找到 $exe"
  Warn '请先安装 XELTEK 官方 SP5000 软件（下载渠道见 README 第 8 节 / docs\GET-THE-SOFTWARE.md），'
  Warn '装完再重跑一次本脚本即可。转译层本身已经铺好了。'
}

# ---------- 5. 桌面快捷方式 ----------
if (-not $NoShortcut) {
  $vbs = Join-Path $dest 'start-SP5000-silent.vbs'
  if (Test-Path $vbs) {
    try {
      $lnkPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'SUPERPRO 5000 (WinUSB).lnk'
      $ws  = New-Object -ComObject WScript.Shell
      $lnk = $ws.CreateShortcut($lnkPath)
      $lnk.TargetPath        = 'C:\Windows\System32\wscript.exe'
      $lnk.Arguments         = "`"$vbs`""
      $lnk.WorkingDirectory  = $dest
      $lnk.Description       = 'SP5000 via WinUSB translator (no console)'
      if (Test-Path $exe) { $lnk.IconLocation = "$exe,0" }
      $lnk.Save()
      Info "桌面快捷方式: $lnkPath"
    } catch { Warn "建快捷方式失败：$($_.Exception.Message)（不影响使用）" }
  }
}

# ---------- 6. 后续提示 ----------
Write-Host ''
Write-Host '--- 还没完成的最后一步 ---' -ForegroundColor Cyan
Write-Host '如果设备管理器里 6022:5000 还不是 WinUSB 驱动：' 
Write-Host '  1. 下载并打开 Zadig（https://zadig.akeo.ie/）'
Write-Host '  2. Options -> 勾选 List All Devices'
Write-Host '  3. 选 6022:5000 / USB2.0 programmer -> 驱动选 WinUSB -> Replace Driver'
Write-Host ''
Write-Host '然后双击桌面上的 “SUPERPRO 5000 (WinUSB)” 启动。' -ForegroundColor Green
Write-Host '两条铁律：永远不要直接双击 SP5000.EXE；有黑窗口时不要关它。'
Write-Host ''

# ---------- 7. 启动 ----------
$vbs2 = Join-Path $dest 'start-SP5000-silent.vbs'
if ((-not $NoLaunch) -and (Test-Path $vbs2) -and (Test-Path $exe)) {
  Write-Host '正在启动…' -ForegroundColor Cyan
  Start-Process -FilePath 'C:\Windows\System32\wscript.exe' -ArgumentList "`"$vbs2`"" -WorkingDirectory $dest
  Write-Host '已拉起。等 3–5 秒，看软件日志区是否出现 “已准备好。”' -ForegroundColor Green
}
Write-Host ''
Write-Host '完成。日志：' (Join-Path $dest 'sp5000_usb.log')
