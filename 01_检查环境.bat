@echo off
setlocal
chcp 65001 >nul
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0cinema.ps1" Check
set "rc=%errorlevel%"
if /i not "%~1"=="--batch" pause
exit /b %rc%
