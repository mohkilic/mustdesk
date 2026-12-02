@echo off
setlocal
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
set /p DIS=Dis adres (sabit IP veya DDNS; sadece ofis agi icin bos birakin):
if "%DIS%"=="" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0MustDesk-Sunucu-Kur.ps1"
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0MustDesk-Sunucu-Kur.ps1" -DisAdres "%DIS%"
)
pause
