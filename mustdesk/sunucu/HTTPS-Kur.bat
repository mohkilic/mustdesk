@echo off
setlocal
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
set ALAN=destek.mustdesk.com.tr
set /p ALAN=Alan adi [Enter = %ALAN%]:
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0HTTPS-Kur.ps1" -Alan "%ALAN%" -EskiAlan mustdesk.duckdns.org
pause
