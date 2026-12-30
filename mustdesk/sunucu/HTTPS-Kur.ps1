#Requires -Version 5.1
<#
.SYNOPSIS
    Web paneli ve adres defterini HTTPS (443) üzerinden açar. Sertifika Let's Encrypt'ten
    ücretsiz alınır ve kendiliğinden yenilenir (Caddy).

.DESCRIPTION
    Modemde TCP 443 bu makineye yönlendirilmiş olmalı. Kurulumdan sonra:
    - Panel adresi: https://<alan adı>/_admin/
    - Müşteri şifreleri yalnızca bu şifreli bağlantıyla listeye gönderilir.

.EXAMPLE
    .\HTTPS-Kur.ps1 -Alan destek.mustdesk.com.tr
#>
param(
    [Parameter(Mandatory)][string]$Alan,
    [string]$KurulumDizini = 'C:\MustDesk-Sunucu'
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'

function Write-Adim($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Write-Tamam($m) { Write-Host "    [OK] $m" -ForegroundColor Green }
function Write-Uyari($m) { Write-Host "    [!]  $m" -ForegroundColor Yellow }

$p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Yönetici olarak çalıştırın (HTTPS-Kur.bat).' }

$Alan = $Alan.Trim() -replace '^https?://', '' -replace '/.*$', ''
$ApiDir = Join-Path $KurulumDizini 'api'
$apiCmd = Join-Path $ApiDir 'mustdesk-api-baslat.cmd'
if (-not (Test-Path $apiCmd)) { throw "Önce sunucu kurulumunu yapın (Sunucu-Kur.bat). Bulunamadı: $apiCmd" }
$CaddyDir = Join-Path $KurulumDizini 'caddy'
$caddy = Join-Path $CaddyDir 'caddy.exe'
New-Item -ItemType Directory -Force -Path $CaddyDir | Out-Null

Write-Adim 'Caddy (HTTPS sunucusu) indiriliyor'
$yerel = Join-Path $PSScriptRoot 'caddy.exe'
if (Test-Path $yerel) {
    # Çalışan caddy.exe kilitlidir; üzerine yazmadan önce kapanması beklenir.
    Stop-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'caddy' -ErrorAction SilentlyContinue
    $calisan = Get-Process caddy -ErrorAction SilentlyContinue
    if ($calisan) {
        $calisan | Stop-Process -Force
        $calisan | Wait-Process -Timeout 15
    }
    Copy-Item $yerel $caddy -Force
    Write-Tamam "Yerel dosya kullanıldı: $yerel"
} elseif (-not (Test-Path $caddy)) {
    $url = 'https://caddyserver.com/api/download?os=windows&arch=amd64'
    try { Invoke-WebRequest -Uri $url -OutFile $caddy -UseBasicParsing }
    catch { throw "Caddy indirilemedi ($($_.Exception.Message)). $url adresinden indirip caddy.exe adıyla bu betiğin yanına koyun." }
    Write-Tamam $caddy
} else {
    Write-Tamam 'Zaten var'
}

Write-Adim 'HTTPS ayarları yazılıyor'
$caddyfile = Join-Path $CaddyDir 'Caddyfile'
@"
$Alan {
	reverse_proxy 127.0.0.1:21114
}
"@ | Set-Content -Path $caddyfile -Encoding ASCII
# Sertifikalar SYSTEM profili yerine kurulum klasöründe tutulur.
$baslat = Join-Path $CaddyDir 'caddy-baslat.cmd'
@(
    '@echo off'
    "set `"XDG_DATA_HOME=$CaddyDir\data`""
    "set `"XDG_CONFIG_HOME=$CaddyDir\config`""
    "`"$caddy`" run --config `"$caddyfile`" --adapter caddyfile"
) | Set-Content -Path $baslat -Encoding ASCII
Write-Tamam $caddyfile

Write-Adim 'Güvenlik duvarı (TCP 443) açılıyor'
Get-NetFirewallRule -DisplayName 'MustDesk HTTPS' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName 'MustDesk HTTPS' -Direction Inbound -Protocol TCP -LocalPort 443 -Action Allow | Out-Null
Write-Tamam 'TCP 443 açıldı'

Write-Adim 'HTTPS servisi kaydediliyor'
$cmdExe = "$env:SystemRoot\System32\cmd.exe"
$log = Join-Path $CaddyDir 'caddy.log'
Unregister-ScheduledTask -TaskName 'caddy' -TaskPath '\MustDesk\' -Confirm:$false -ErrorAction SilentlyContinue
$eylem = New-ScheduledTaskAction -Execute $cmdExe -Argument "/c `"`"$baslat`" >> `"$log`" 2>&1`"" -WorkingDirectory $CaddyDir
$ayar = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
    -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName 'caddy' -TaskPath '\MustDesk\' -Action $eylem -Trigger (New-ScheduledTaskTrigger -AtStartup) `
    -Principal (New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest) `
    -Settings $ayar -Description 'MustDesk HTTPS (Caddy)' | Out-Null
Get-Process caddy -ErrorAction SilentlyContinue | Stop-Process -Force
Start-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'caddy'
Write-Tamam 'Başlatıldı'

Write-Adim 'Panel HTTPS adresine geçiriliyor'
$yeni = (Get-Content $apiCmd) -replace '^set "RUSTDESK_API_RUSTDESK_API_SERVER=.*"$', "set `"RUSTDESK_API_RUSTDESK_API_SERVER=https://$Alan`""
Set-Content -Path $apiCmd -Value $yeni -Encoding ASCII
Stop-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'api' -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($ApiDir, 'OrdinalIgnoreCase') } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 2
Start-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'api'
$ini = Join-Path (Split-Path -Parent $PSScriptRoot) 'istemci\ayarlar.ini'
if (Test-Path $ini) {
    (Get-Content $ini) -replace '^Api=.*$', "Api=https://$Alan" | Set-Content -Path $ini -Encoding UTF8
    Write-Tamam "ayarlar.ini: Api=https://$Alan"
}

Write-Adim 'Sertifika bekleniyor (en fazla 2 dakika)'
# Günlükte eski adresin kayıtları da durur; bu yüzden yeni adresin sertifika dosyasına bakılır.
$sertifika = Join-Path $CaddyDir "data\caddy\certificates\*\$Alan\$Alan.crt"
$tamam = $false
for ($i = 0; $i -lt 60 -and -not $tamam; $i++) {
    Start-Sleep -Seconds 2
    $tamam = [bool](Get-Item $sertifika -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch 'staging' })
}
if ($tamam) {
    Write-Tamam 'Sertifika alındı'
    Write-Host "`n  Panel adresi: https://$Alan/_admin/" -ForegroundColor Green
} else {
    Write-Uyari "Sertifika alınamadı. $Alan bu sunucuyu gösteriyor mu, modemde TCP 443 bu makineye yönlendirildi mi?"
    Write-Uyari "Ayrıntı: $log"
    Get-Content $log -Tail 15 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "    $_" }
}
