#Requires -Version 5.1
<#
.SYNOPSIS
    DuckDNS adını (ör. mustdesk-firma.duckdns.org) bu ağın dış IP'sine bağlı tutar.
    Her 5 dakikada bir ve açılışta IP'yi DuckDNS'e bildiren bir görev kurar.

.EXAMPLE
    .\DuckDNS-Kur.ps1 -Alan mustdesk-firma -Token xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
#>
param(
    [Parameter(Mandatory)][string]$Alan,
    [Parameter(Mandatory)][string]$Token
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Alan = $Alan -replace '\.duckdns\.org$', ''
$p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Yönetici olarak çalıştırın (DuckDNS-Kur.bat).' }

$dizin = 'C:\MustDesk-Sunucu'
New-Item -ItemType Directory -Force -Path $dizin | Out-Null
$guncelle = Join-Path $dizin 'duckdns-guncelle.ps1'
@"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
`$c = (Invoke-WebRequest -UseBasicParsing -Uri 'https://www.duckdns.org/update?domains=$Alan&token=$Token&ip=').Content
if (`$c -is [byte[]]) { `$c = [Text.Encoding]::ASCII.GetString(`$c) }
Add-Content -Path '$dizin\duckdns.log' -Value ("{0:yyyy-MM-dd HH:mm} {1}" -f (Get-Date), `$c)
"@ | Set-Content -Path $guncelle -Encoding ASCII
# Token bu dosyada durur: sadece yöneticiler ve SYSTEM okuyabilsin.
icacls $guncelle /inheritance:r /grant:r 'Administrators:F' 'SYSTEM:F' | Out-Null

# DuckDNS düz metin döndürür; PowerShell 5.1 bunu bayt dizisi olarak verir.
$sonuc = (Invoke-WebRequest -UseBasicParsing -Uri "https://www.duckdns.org/update?domains=$Alan&token=$Token&ip=").Content
if ($sonuc -is [byte[]]) { $sonuc = [Text.Encoding]::ASCII.GetString($sonuc) }
if ($sonuc.Trim() -ne 'OK') { throw "DuckDNS güncellemesi başarısız ('$sonuc'). Alan adını ve token'ı kontrol edin." }

$eylem = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$guncelle`""
$tetik = @(
    (New-ScheduledTaskTrigger -AtStartup),
    (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5) -RepetitionDuration (New-TimeSpan -Days 3650))
)
$kullanici = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
Unregister-ScheduledTask -TaskName 'duckdns' -TaskPath '\MustDesk\' -Confirm:$false -ErrorAction SilentlyContinue
Register-ScheduledTask -TaskName 'duckdns' -TaskPath '\MustDesk\' -Action $eylem -Trigger $tetik -Principal $kullanici `
    -Settings (New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries) -Description 'MustDesk DuckDNS IP guncelleme' | Out-Null

$ip = Invoke-RestMethod https://api.ipify.org
Write-Host "`n[OK] $Alan.duckdns.org -> $ip" -ForegroundColor Green
Write-Host '     IP her 5 dakikada bir güncellenecek.'
Write-Host "     Sunucu kurulumunda dış adres olarak şunu kullanın: $Alan.duckdns.org" -ForegroundColor Cyan
