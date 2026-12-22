@echo off
chcp 65001 >nul
title SP5000 WinUSB Translator
setlocal
set "HERE=%~dp0"
if "%HERE:~-1%"=="\" set "HERE=%HERE:~0,-1%"

rem ---- 找一个装了 frida + pyusb 的 python ----
set "PY="
for %%P in (
  "%LOCALAPPDATA%\Programs\Python\Python313\python.exe"
  "%LOCALAPPDATA%\Programs\Python\Python312\python.exe"
  "%LOCALAPPDATA%\Programs\Python\Python311\python.exe"
  "C:\Python313\python.exe"
  "C:\Python312\python.exe"
  "C:\Python311\python.exe"
  "C:\Python310\python.exe"
) do (
  if not defined PY if exist %%P set "PY=%%~P"
)
if not defined PY (
  for /f "delims=" %%Q in ('where python 2^>nul') do if not defined PY set "PY=%%Q"
)
if not defined PY (
  echo [ERROR] 找不到 python。请先安装 Python 3.9+ 并执行:
  echo         pip install frida pyusb libusb-package
  pause
  exit /b 1
)

echo Python: %PY%
"%PY%" -c "import frida, usb, libusb_package" 2>nul
if errorlevel 1 (
  echo [ERROR] 这个 python 缺依赖，请执行:
  echo         "%PY%" -m pip install frida pyusb libusb-package
  pause
  exit /b 1
)

echo Translator : %HERE%\run_sp5000.py
echo Log        : %HERE%\sp5000_usb.log
echo.
echo 启动后请等软件日志区出现 “已准备好。”。本窗口不要关，关掉即断连。
echo.

"%PY%" "%HERE%\run_sp5000.py" --mode auto
echo.
echo Translator exited (code %errorlevel%)
pause
