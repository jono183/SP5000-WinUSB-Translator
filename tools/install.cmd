@echo off
chcp 65001 >nul
title SP5000 WinUSB Translator - installer
echo.
echo   SP5000 WinUSB Translator - one-click installer
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
echo.
pause
