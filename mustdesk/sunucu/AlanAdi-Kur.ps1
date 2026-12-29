<#
.SYNOPSIS
    Kendi alan adınızı (ör. destek.mustdesk.com.tr) bu ağın dış IP'sine bağlı tutar.
    Açılışta ve her 5 dakikada bir IP'yi denetleyip Cloudflare'deki kaydı güncelleyen bir görev kurar.

.DESCRIPTION
    Sabit IP'li sunucuda gerekmez; orada A kaydını bir kez elle yazmak yeterlidir.
    Cloudflare API anahtarı gerekir (izinler: Zone / Zone / Read ve Zone / DNS / Edit).

.EXAMPLE
    .\AlanAdi-Kur.ps1 -Alan destek.mustdesk.com.tr
#>
param(
    [Parameter(Mandatory)][string]$Alan,
    [string]$KurulumDizini = 'C:\MustDesk-Sunucu'
)

$ErrorActionPreference = 'Stop'
$p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Yönetici olarak çalıştırın (AlanAdi-Kur.bat).' }

$Alan = ($Alan.Trim() -replace '^https?://', '' -replace '/.*$', '').ToLowerInvariant()
$gizli = Read-Host 'Cloudflare API anahtarını yapıştırın (ekranda görünmez)' -AsSecureString
$anahtar = (New-Object Net.NetworkCredential('', $gizli)).Password.Trim()
if (-not $anahtar) { throw 'API anahtarı boş.' }

$dizin = Join-Path $KurulumDizini 'alanadi'
New-Item -ItemType Directory -Force -Path $dizin | Out-Null
# Anahtar bu klasörde durur: sadece yöneticiler ve SYSTEM okuyabilsin (SID: dil bağımsız).
icacls $dizin /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Klasör izinleri ayarlanamadı: $dizin" }
$tokenDosya = Join-Path $dizin 'anahtar.txt'
Set-Content -Path $tokenDosya -Value $anahtar -Encoding ASCII
$guncelle = Join-Path $dizin 'AlanAdi-Guncelle.ps1'
Copy-Item (Join-Path $PSScriptRoot 'AlanAdi-Guncelle.ps1') $guncelle -Force

& $guncelle -Alan $Alan -TokenDosya $tokenDosya

$eylem = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$guncelle`" -Alan $Alan -TokenDosya `"$tokenDosya`""
$tetik = @(
    (New-ScheduledTaskTrigger -AtStartup),
    (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5) -RepetitionDuration (New-TimeSpan -Days 3650))
)
Unregister-ScheduledTask -TaskName 'alanadi' -TaskPath '\MustDesk\' -Confirm:$false -ErrorAction SilentlyContinue
Register-ScheduledTask -TaskName 'alanadi' -TaskPath '\MustDesk\' -Action $eylem -Trigger $tetik `
    -Principal (New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest) `
    -Settings (New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries) -Description 'MustDesk alan adı IP güncelleme' | Out-Null

Write-Host "`n[OK] $Alan bu sunucuya bağlandı. IP değişirse en geç 5 dakikada güncellenir." -ForegroundColor Green
