#Requires -Version 5.1
<#
.SYNOPSIS
    MustDesk sunucusunu (hbbs + hbbr + API/adres defteri) bu Windows makineye kurar.

.DESCRIPTION
    - RustDesk Server (hbbs/hbbr) ve MustDesk paneli (ortak adres defteri + Türkçe web panel) indirir.
    - Zaten kuruluysa günceller: anahtar, veritabanı ve yönetici şifresi korunur.
    - Uçlarını Windows Görev Zamanlayıcı ile SYSTEM olarak, açılışta otomatik ve
      çökerse yeniden başlayacak şekilde çalıştırır.
    - Güvenlik duvarı kurallarını ekler.
    - İstemci kurulum paketi için ..\istemci\ayarlar.ini dosyasını üretir.

.PARAMETER YerelIP
    Bu makinenin ofis ağındaki IP adresi.

.PARAMETER DisAdres
    Müşterilerin internetten ulaşacağı adres (sabit IP veya DDNS, ör. destek.firma.com).
    Boş bırakılırsa sadece ofis ağı içinden bağlanılabilir.

.EXAMPLE
    .\MustDesk-Sunucu-Kur.ps1 -DisAdres destek.firmaniz.com
#>
param(
    [string]$YerelIP = '192.168.10.216',
    [string]$DisAdres = '',
    [string]$KurulumDizini = 'C:\MustDesk-Sunucu'
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'

function Write-Adim($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Write-Tamam($m) { Write-Host "    [OK] $m" -ForegroundColor Green }
function Write-Uyari($m) { Write-Host "    [!]  $m" -ForegroundColor Yellow }

function Test-Yonetici {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# GitHub API kullanılmaz (saatte 60 istek sınırı): sürüm adı içermeyen dosyalar için
# releases/latest/download adresi doğrudan son sürüme yönlenir.
# Dosya betiğin yanında duruyorsa hiç indirme yapılmaz.
function Install-Zip([string]$Repo, [string]$DosyaAdi, [string]$HedefExe, [string]$Hedef) {
    $tmp = Join-Path $env:TEMP ("mustdesk-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $yerel = Join-Path $PSScriptRoot $DosyaAdi
        if (Test-Path $yerel) {
            Write-Host "    Yerel dosya kullanılıyor: $yerel"
            $zip = $yerel
        } else {
            $url = "https://github.com/$Repo/$DosyaAdi"
            Write-Host "    İndiriliyor: $url"
            $zip = Join-Path $tmp $DosyaAdi
            try { Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing }
            catch { throw "$DosyaAdi indirilemedi ($($_.Exception.Message)). Dosyayı tarayıcıyla indirip bu betiğin yanına koyun: $url" }
        }
        $acik = Join-Path $tmp 'acik'
        Expand-Archive -Path $zip -DestinationPath $acik -Force
        $exe = Get-ChildItem -Path $acik -Recurse -Filter $HedefExe | Select-Object -First 1
        if (-not $exe) { throw "$DosyaAdi içinde $HedefExe bulunamadı." }
        New-Item -ItemType Directory -Force -Path $Hedef | Out-Null
        Copy-Item -Path (Join-Path $exe.DirectoryName '*') -Destination $Hedef -Recurse -Force
    } finally {
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }
}

function Register-MustDeskGorev([string]$Ad, [string]$Exe, [string]$Argumanlar, [string]$Dizin) {
    Unregister-ScheduledTask -TaskName $Ad -Confirm:$false -ErrorAction SilentlyContinue
    $eylem = if ($Argumanlar) {
        New-ScheduledTaskAction -Execute $Exe -Argument $Argumanlar -WorkingDirectory $Dizin
    } else {
        New-ScheduledTaskAction -Execute $Exe -WorkingDirectory $Dizin
    }
    $tetik = New-ScheduledTaskTrigger -AtStartup
    $kullanici = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $ayar = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -StartWhenAvailable -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) `
        -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $Ad -TaskPath '\MustDesk\' -Action $eylem -Trigger $tetik `
        -Principal $kullanici -Settings $ayar -Description 'MustDesk sunucu bileseni' | Out-Null
}

function New-RastgeleSifre([int]$Uzunluk = 14) {
    $k = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789'
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $b = New-Object byte[] $Uzunluk
    $rng.GetBytes($b)
    return -join ($b | ForEach-Object { $k[$_ % $k.Length] })
}

# ---------------------------------------------------------------------------

if (-not (Test-Yonetici)) { throw 'Bu betik yönetici olarak çalıştırılmalı (Sunucu-Kur.bat dosyasını kullanın).' }

$Adres = if ($DisAdres) { $DisAdres } else { $YerelIP }
$RsDir = Join-Path $KurulumDizini 'rustdesk-server'
$ApiDir = Join-Path $KurulumDizini 'api'
# HTTPS-Kur.ps1 kurulduysa istemciler panele HTTPS ile (443) bağlanır; tekrar kurulumda korunur.
$ApiUrl = if (Test-Path (Join-Path $KurulumDizini 'caddy\caddy.exe')) { "https://$Adres" } else { "http://${Adres}:21114" }

Write-Host '================================================' -ForegroundColor Magenta
Write-Host '          MustDesk Sunucu Kurulumu' -ForegroundColor Magenta
Write-Host '================================================' -ForegroundColor Magenta
Write-Host "  Yerel IP     : $YerelIP"
Write-Host "  İstemci adresi: $Adres"
Write-Host "  Kurulum yeri : $KurulumDizini"
if (-not $DisAdres) {
    Write-Uyari 'Dış adres verilmedi: müşteriler sadece ofis ağı içinden bağlanabilir.'
    Write-Uyari 'İnternetten erişim için: -DisAdres <sabit IP veya DDNS> ile tekrar çalıştırın.'
}

Write-Adim 'Eski görevler durduruluyor'
Get-ScheduledTask -TaskPath '\MustDesk\' -ErrorAction SilentlyContinue | ForEach-Object {
    Stop-ScheduledTask -TaskName $_.TaskName -TaskPath '\MustDesk\' -ErrorAction SilentlyContinue
}
Get-Process hbbs, hbbr -ErrorAction SilentlyContinue | Stop-Process -Force
Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
    Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($ApiDir, 'OrdinalIgnoreCase') } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 2
Write-Tamam 'Hazır'

Write-Adim 'RustDesk Server (hbbs/hbbr) indiriliyor'
Install-Zip 'mohkilic/mustdesk/releases/download/kaynaklar-1' 'rustdesk-server-windows-x86_64-unsigned.zip' 'hbbs.exe' $RsDir
Write-Tamam "Kuruldu: $RsDir"

Write-Adim 'API sunucusu (ortak adres defteri + web panel) indiriliyor'
$apiYeni = -not (Test-Path (Join-Path $ApiDir 'conf'))
Install-Zip 'mohkilic/mustdesk-panel-api/releases/latest/download' 'windows-amd64.zip' '*.exe' $ApiDir
$apiExe = Get-ChildItem -Path $ApiDir -Filter '*.exe' | Sort-Object { $_.Name -notmatch 'api' } | Select-Object -First 1
if (-not $apiExe) { throw "API sunucusu exe dosyası bulunamadı: $ApiDir" }
Write-Tamam "Kuruldu: $($apiExe.FullName)"

Write-Adim 'Güvenlik duvarı kuralları ekleniyor'
Get-NetFirewallRule -DisplayName 'MustDesk TCP', 'MustDesk UDP' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName 'MustDesk TCP' -Direction Inbound -Protocol TCP -LocalPort 21114-21119 -Action Allow | Out-Null
New-NetFirewallRule -DisplayName 'MustDesk UDP' -Direction Inbound -Protocol UDP -LocalPort 21116 -Action Allow | Out-Null
Write-Tamam 'TCP 21114-21119, UDP 21116 açıldı'

Write-Adim 'hbbs / hbbr servis olarak kaydediliyor'
$cmdExe = "$env:SystemRoot\System32\cmd.exe"
Register-MustDeskGorev 'hbbr' $cmdExe "/c `"`"$RsDir\hbbr.exe`" >> `"$RsDir\hbbr.log`" 2>&1`"" $RsDir
Register-MustDeskGorev 'hbbs' $cmdExe "/c `"`"$RsDir\hbbs.exe`" -r ${Adres}:21117 >> `"$RsDir\hbbs.log`" 2>&1`"" $RsDir
Start-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'hbbr'
Start-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'hbbs'

$pubDosya = Join-Path $RsDir 'id_ed25519.pub'
for ($i = 0; $i -lt 30 -and -not (Test-Path $pubDosya); $i++) { Start-Sleep -Seconds 1 }
if (-not (Test-Path $pubDosya)) { throw "hbbs başlamadı, anahtar oluşmadı: $pubDosya" }
$Anahtar = (Get-Content -Raw $pubDosya).Trim()
Write-Tamam "Sunucu anahtarı: $Anahtar"

Write-Adim 'API sunucusu yapılandırılıyor'
$apiOrtam = [ordered]@{
    RUSTDESK_API_RUSTDESK_ID_SERVER    = "${Adres}:21116"
    RUSTDESK_API_RUSTDESK_RELAY_SERVER = "${Adres}:21117"
    RUSTDESK_API_RUSTDESK_API_SERVER   = $ApiUrl
    RUSTDESK_API_RUSTDESK_KEY          = $Anahtar
    RUSTDESK_API_LANG                  = 'tr'
    RUSTDESK_API_ADMIN_TITLE           = 'MustDesk'
    # Güvenlik: tekrarlanan hatalı girişte IP 30 dk engellenir; bu sayım yalnızca
    # Caddy'nin (aynı makine) bildirdiği gerçek IP'ye göre yapılır.
    RUSTDESK_API_APP_BAN_THRESHOLD     = '10'
    RUSTDESK_API_GIN_TRUST_PROXY       = '127.0.0.1'
    # Herkese açık tarayıcı istemcisi ve kullanılmayan Webauth girişi kapalı.
    RUSTDESK_API_APP_WEB_CLIENT        = '0'
    RUSTDESK_API_APP_WEB_SSO           = 'false'
}
$cmdSatirlari = @('@echo off', "cd /d `"$ApiDir`"")
foreach ($k in $apiOrtam.Keys) { $cmdSatirlari += "set `"$k=$($apiOrtam[$k])`"" }
$cmdSatirlari += "`"$($apiExe.FullName)`""
$apiCmd = Join-Path $ApiDir 'mustdesk-api-baslat.cmd'
Set-Content -Path $apiCmd -Value $cmdSatirlari -Encoding ASCII

Register-MustDeskGorev 'api' $cmdExe "/c `"`"$apiCmd`" >> `"$ApiDir\api.log`" 2>&1`"" $ApiDir
Start-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'api'
# HTTPS-Kur ile kurulan görev yukarıda durduruldu; yalnızca açılışta tetiklendiği için burada başlatılır.
if (Get-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'caddy' -ErrorAction SilentlyContinue) {
    Start-ScheduledTask -TaskPath '\MustDesk\' -TaskName 'caddy'
}

$apiHazir = $false
for ($i = 0; $i -lt 30 -and -not $apiHazir; $i++) {
    Start-Sleep -Seconds 1
    $apiHazir = (Test-NetConnection -ComputerName 127.0.0.1 -Port 21114 -WarningAction SilentlyContinue).TcpTestSucceeded
}
if ($apiHazir) { Write-Tamam 'API sunucusu 21114 portunda çalışıyor' }
else { Write-Uyari "API sunucusu 30 sn içinde açılmadı. Elle deneyin: $apiCmd" }

$bilgiDosya = Join-Path $KurulumDizini 'BILGILER.txt'
$adminSifre = $null
if ($apiYeni -and $apiHazir) {
    Write-Adim 'Web panel yönetici şifresi belirleniyor'
    $adminSifre = New-RastgeleSifre
    foreach ($k in $apiOrtam.Keys) { Set-Item -Path "env:$k" -Value $apiOrtam[$k] }
    $p = Start-Process -FilePath $apiExe.FullName -ArgumentList 'reset-admin-pwd', $adminSifre `
        -WorkingDirectory $ApiDir -Wait -PassThru -WindowStyle Hidden
    if ($p.ExitCode -eq 0) { Write-Tamam "Şifre $bilgiDosya dosyasına yazıldı" }
    else {
        $adminSifre = $null
        Write-Uyari 'Şifre otomatik belirlenemedi. Panele admin/admin ile girip hemen değiştirin.'
    }
}

Write-Adim 'İstemci paketi ayarları yazılıyor'
$istemciDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'istemci'
New-Item -ItemType Directory -Force -Path $istemciDir | Out-Null
$ini = @(
    '; MustDesk istemci ayarları - MustDesk-Sunucu-Kur.ps1 tarafından üretildi'
    "Sunucu=$Adres"
    "Anahtar=$Anahtar"
    "Api=$ApiUrl"
)
Set-Content -Path (Join-Path $istemciDir 'ayarlar.ini') -Value $ini -Encoding UTF8
Write-Tamam (Join-Path $istemciDir 'ayarlar.ini')

$bilgi = @(
    "MustDesk Sunucu Bilgileri - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    ''
    "ID sunucusu    : ${Adres}:21116"
    "Relay sunucusu : ${Adres}:21117"
    "API / Web panel: $ApiUrl/_admin/"
    "Anahtar        : $Anahtar"
    ''
    'Web panel kullanıcısı: admin'
    $(if ($adminSifre) { "Web panel şifresi    : $adminSifre" } else { 'Web panel şifresi    : (değişmedi)' })
    ''
    'Modemde yönlendirilecek portlar (bu makineye):'
    "  TCP 21114, 21115, 21116, 21117  ->  $YerelIP"
    "  UDP 21116                       ->  $YerelIP"
)
Set-Content -Path $bilgiDosya -Value $bilgi -Encoding UTF8
icacls $bilgiDosya /inheritance:r /grant:r 'Administrators:F' 'SYSTEM:F' | Out-Null

Write-Host "`n================================================" -ForegroundColor Green
Write-Host '   Kurulum tamamlandı' -ForegroundColor Green
Write-Host '================================================' -ForegroundColor Green
$bilgi | Where-Object { $_ -notmatch 'şifresi' } | ForEach-Object { Write-Host "  $_" }
Write-Host "`n  Web panel şifresi: $bilgiDosya (sadece yöneticiler okuyabilir)"
Write-Host "  Müşteri paketi   : $istemciDir klasörünü müşteriye kopyalayın."
