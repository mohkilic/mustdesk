@echo off
setlocal
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
set /p ALAN=DuckDNS alan adi (ornek: mustdesk-firma):
set /p TOKEN=DuckDNS token (duckdns.org sayfasinin ustunde yazar):
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0DuckDNS-Kur.ps1" -Alan "%ALAN%" -Token "%TOKEN%"
pause
