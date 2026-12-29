@echo off
rem Eski adresin IP guncelleme gorevini siler. Butun musteriler yenilendikten sonra calistirin.
setlocal
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
echo Yenilenmemis musteriler bir sure sonra sunucuya baglanamaz hale gelir.
choice /c EH /m "Butun musteriler yeni programa gecti mi (E/H)"
if errorlevel 2 exit /b
schtasks /delete /tn "\MustDesk\duckdns" /f
del /q "C:\MustDesk-Sunucu\duckdns-guncelle.ps1" "C:\MustDesk-Sunucu\duckdns.log" 2>nul
echo Eski adres kapatildi.
pause
