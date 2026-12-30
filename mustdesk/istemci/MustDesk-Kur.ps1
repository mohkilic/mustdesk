#Requires -Version 5.1
<#
.SYNOPSIS
    MustDesk istemcisini kurar ve firmanın sunucusuna bağlar.

.DESCRIPTION
    Müşteri rolü : Sessiz kurulum, sunucu ayarları, firma/bilgisayar adından okunur ID
                   ve gözetimsiz erişim için kalıcı şifre.
    Teknisyen rolü: Sessiz kurulum ve sunucu ayarları. Sonra ortak adres defteri için
                   programda kendi hesabınızla giriş yaparsınız.

    Sunucu bilgileri aynı klasördeki ayarlar.ini dosyasından okunur.
    Müşteriye MustDesk-x.y.z-x86_64.exe, teknisyene MustDesk-Teknik-x.y.z-x86_64.exe kurulur
    (sunucu ayarları içine gömülü). Teknik programa kimse bağlanamaz; müşteri programı sadece
    bağlantı kabul eder ve teknisyenlerin ortak listesine kendiliğinden düşer.
    Klasörde MustDesk kurulum dosyası yoksa rustdesk-*.exe ya da son RustDesk sürümü kurulur.

.EXAMPLE
    .\MustDesk-Kur.ps1 -Rol Musteri -Firma "ABC Ltd" -Bilgisayar Muhasebe1
#>
param(
    [ValidateSet('Musteri', 'Teknisyen')]
    [string]$Rol = 'Musteri',
    [string]$Firma,
    [string]$Bilgisayar,
    [string]$Sifre
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'

# MustDesk kurulum dosyası (mustdesk-*.exe) klasördeyse ya da MustDesk zaten kuruluysa o kullanılır;
# yoksa standart RustDesk istemcisi kurulur. Kurulum klasörü, exe ve servis adı uygulama adıdır.
$KurucuDeseni = if ($Rol -eq 'Teknisyen') { '^mustdesk-teknik-\d' } else { '^mustdesk-\d' }
$MustDeskKurucu = Get-ChildItem -Path $PSScriptRoot -Filter 'mustdesk-*.exe' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match $KurucuDeseni } | Sort-Object Name -Descending | Select-Object -First 1
$Uygulama = if ($MustDeskKurucu -or (Test-Path (Join-Path $env:ProgramFiles 'MustDesk\MustDesk.exe'))) { 'MustDesk' } else { 'RustDesk' }
$KuruluExe = Join-Path $env:ProgramFiles "$Uygulama\$Uygulama.exe"

function Write-Adim($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Write-Tamam($m) { Write-Host "    [OK] $m" -ForegroundColor Green }
function Write-Uyari($m) { Write-Host "    [!]  $m" -ForegroundColor Yellow }

function Test-Yonetici {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Read-Ayarlar([string]$Yol) {
    if (-not (Test-Path $Yol)) { throw "ayarlar.ini bulunamadı: $Yol (önce sunucuda MustDesk-Sunucu-Kur.ps1 çalıştırın)" }
    $h = @{}
    Get-Content $Yol | Where-Object { $_ -match '^\s*([^;#=]+?)\s*=\s*(.*?)\s*$' } |
        ForEach-Object { $h[$Matches[1]] = $Matches[2] }
    foreach ($k in 'Sunucu', 'Anahtar', 'Api') {
        if (-not $h[$k]) { throw "ayarlar.ini içinde '$k' eksik." }
    }
    return $h
}

# rustdesk.exe GUI uygulaması olduğu için çıktısı ancak yönlendirilerek okunur.
function Invoke-RustDesk([string[]]$Argumanlar) {
    $out = [IO.Path]::GetTempFileName()
    try {
        $p = Start-Process -FilePath $KuruluExe -ArgumentList $Argumanlar -PassThru `
            -WindowStyle Hidden -RedirectStandardOutput $out
        [void]$p.Handle
        if (-not $p.WaitForExit(60000)) { $p.Kill(); throw "rustdesk.exe $($Argumanlar[0]) yanıt vermedi." }
        $metin = (Get-Content -Raw $out -ErrorAction SilentlyContinue)
        if ($null -eq $metin) { $metin = '' }
        return [pscustomobject]@{ Kod = $p.ExitCode; Cikti = $metin.Trim() }
    } finally {
        Remove-Item $out -Force -ErrorAction SilentlyContinue
    }
}

function Set-RustDeskAyar([string]$Anahtar, [string]$Deger) {
    $r = Invoke-RustDesk @('--option', $Anahtar, "`"$Deger`"")
    if ($r.Cikti -match 'disabled|required') { throw "$Anahtar ayarlanamadı: $($r.Cikti)" }
}

function ConvertTo-Ascii([string]$s) {
    $tr = 'çÇğĞıİöÖşŞüÜ'
    $en = 'cCgGiIoOsSuU'
    $sb = New-Object Text.StringBuilder
    foreach ($c in $s.ToCharArray()) {
        $i = $tr.IndexOf($c)
        if ($i -ge 0) { [void]$sb.Append($en[$i]) } else { [void]$sb.Append($c) }
    }
    return $sb.ToString()
}

# RustDesk özel ID kuralı: harfle başlar, 6-16 karakter, sadece harf/rakam/alt çizgi.
function New-OzelId([string]$FirmaAdi, [string]$PcAdi) {
    $temizle = {
        param($t)
        $t = ConvertTo-Ascii $t
        $t = ($t -replace '[^A-Za-z0-9]+', '_').Trim('_')
        return $t
    }
    $ekler = '^(ltd|sti|as|a|s|san|tic|ve|inc|co|gmbh|llc)$'
    $kelimeler = (ConvertTo-Ascii $FirmaAdi) -split '[^A-Za-z0-9]+' | Where-Object { $_ -and $_ -notmatch $ekler }
    $f = if ($kelimeler) { $kelimeler -join '_' } else { & $temizle $FirmaAdi }
    $b = & $temizle $PcAdi
    if ($b.Length -gt 10) { $b = $b.Substring(0, 10).Trim('_') }
    $maxF = 16 - $b.Length - 1
    if ($maxF -lt 1) { $maxF = 1 }
    if ($f.Length -gt $maxF) { $f = $f.Substring(0, $maxF).Trim('_') }
    $id = if ($b) { "${f}_$b" } else { $f }
    if ($id -notmatch '^[A-Za-z]') { $id = "M$id" }
    if ($id.Length -gt 16) { $id = $id.Substring(0, 16).Trim('_') }
    while ($id.Length -lt 6) { $id += '0' }
    return $id
}

function Test-OzelId([string]$Id) { return $Id -cmatch '^[A-Za-z][A-Za-z0-9_]{5,15}$' }

function New-RastgeleSifre([int]$Uzunluk = 10) {
    $k = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789'
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $b = New-Object byte[] $Uzunluk
    $rng.GetBytes($b)
    return -join ($b | ForEach-Object { $k[$_ % $k.Length] })
}

function Get-Kurucu {
    if ($MustDeskKurucu) { return $MustDeskKurucu.FullName }
    $yerel = Get-ChildItem -Path $PSScriptRoot -Filter 'rustdesk-*x86_64*.exe' -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -First 1
    if ($yerel) { return $yerel.FullName }
    Write-Host '    Klasörde kurulum dosyası yok, son sürüm indiriliyor...'
    # GitHub API yerine (saatte 60 istek sınırı) releases/latest yönlendirmesinden sürüm okunur.
    $sayfa = 'https://github.com/rustdesk/rustdesk/releases'
    try {
        $istek = [Net.WebRequest]::Create("$sayfa/latest")
        $istek.Method = 'HEAD'
        $yanit = $istek.GetResponse()
        $surum = ($yanit.ResponseUri.AbsoluteUri -split '/tag/')[-1]
        $yanit.Close()
    } catch { $surum = $null }
    if ($surum -notmatch '^\d+(\.\d+)+$') {
        throw "Son sürüm belirlenemedi. $sayfa adresinden rustdesk-x.y.z-x86_64.exe dosyasını indirip bu klasöre koyun."
    }
    $ad = "rustdesk-$surum-x86_64.exe"
    $hedef = Join-Path $env:TEMP $ad
    Write-Host "    İndiriliyor: $ad"
    try { Invoke-WebRequest -Uri "$sayfa/download/$surum/$ad" -OutFile $hedef -UseBasicParsing }
    catch { throw "$ad indirilemedi ($($_.Exception.Message)). Dosyayı $sayfa adresinden indirip bu klasöre koyun." }
    return $hedef
}

# ---------------------------------------------------------------------------

if (-not (Test-Yonetici)) { throw 'Bu betik yönetici olarak çalıştırılmalı (.bat dosyasını kullanın).' }

$ayar = Read-Ayarlar (Join-Path $PSScriptRoot 'ayarlar.ini')

Write-Host '================================================' -ForegroundColor Magenta
Write-Host "        MustDesk Kurulumu ($Rol)" -ForegroundColor Magenta
Write-Host '================================================' -ForegroundColor Magenta

$ozelId = $null
if ($Rol -eq 'Musteri') {
    if (-not $Firma) { $Firma = Read-Host 'Firma adı (ör. ABC Ltd)' }
    if (-not $Bilgisayar) {
        $Bilgisayar = Read-Host "Bilgisayar adı (ör. Muhasebe1) [Enter = $env:COMPUTERNAME]"
        if (-not $Bilgisayar) { $Bilgisayar = $env:COMPUTERNAME }
    }
    $ozelId = New-OzelId $Firma $Bilgisayar
    $giris = Read-Host "Bağlantı ID'si: $ozelId  [Enter = kabul, ya da yeni ID yazın]"
    if ($giris) { $ozelId = $giris.Trim() }
    if (-not (Test-OzelId $ozelId)) {
        throw "Geçersiz ID '$ozelId': harfle başlamalı, 6-16 karakter, sadece harf/rakam/_ (Türkçe karakter ve boşluk yok)."
    }
}

Write-Adim 'Program kuruluyor'
if ((Test-Path $KuruluExe) -and -not $MustDeskKurucu) {
    Write-Tamam 'Zaten kurulu, ayarlar güncellenecek'
} else {
    $bosMb = [math]::Floor((Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free / 1MB)
    if ($bosMb -lt 500) { throw "$env:SystemDrive diskinde yeterli boş alan yok ($bosMb MB). En az 500 MB boşaltıp tekrar deneyin." }
    $kurucu = Get-Kurucu
    # Eski sürüm varsa kurucu onu silip klasörü yeniden oluşturur; bittiği dosyanın oluşma zamanından anlaşılır.
    $baslangic = Get-Date
    # -Wait kullanılmaz: kurulumdan sonra açık kalan RustDesk alt işlemlerini de bekler.
    $p = Start-Process -FilePath $kurucu -ArgumentList '--silent-install' -PassThru
    [void]$p.WaitForExit(180000)
    # Teknik program yalnızca bağlantı başlatır, servis kurmaz.
    $servisGerekli = $Rol -eq 'Musteri' -or $Uygulama -eq 'RustDesk'
    for ($i = 0; $i -lt 90 -and -not (((Get-Item $KuruluExe -ErrorAction SilentlyContinue).CreationTime -gt $baslangic) -and (-not $servisGerekli -or (Get-Service $Uygulama -ErrorAction SilentlyContinue))); $i++) {
        Start-Sleep -Seconds 1
    }
    if (-not ((Get-Item $KuruluExe -ErrorAction SilentlyContinue).CreationTime -gt $baslangic)) { throw 'Kurulum tamamlanamadı.' }
    Start-Sleep -Seconds 5
    Write-Tamam 'Kuruldu'
}

# Şirket politikası reg.exe'yi yasaklarsa kurulum sürüm kaydını yazamaz; program da kendini "alt sürüm" sanır.
$surumKaydi = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\$Uygulama"
$derlemeTarihi = (Invoke-RustDesk @('--build-date')).Cikti
if ($derlemeTarihi -and (Test-Path $surumKaydi) -and (Get-ItemProperty $surumKaydi).BuildDate -ne $derlemeTarihi) {
    Set-ItemProperty -Path $surumKaydi -Name BuildDate -Value $derlemeTarihi
    Write-Tamam 'Sürüm kaydı düzeltildi'
}

Write-Adim 'Sunucu ayarları yapılıyor'
Write-Tamam "Uygulama: $Uygulama ($KuruluExe)"
if ($Rol -eq 'Teknisyen' -and $Uygulama -eq 'MustDesk') {
    # Sunucu ayarları programın içinde; teknik programda servis olmadığı için --option da çalışmaz.
    Write-Tamam 'Sunucu ayarları programın içinde hazır'
} else {
$svc = Get-Service $Uygulama -ErrorAction SilentlyContinue
if ($svc -and $svc.Status -ne 'Running') { Start-Service $Uygulama; Start-Sleep -Seconds 3 }
Set-RustDeskAyar 'custom-rendezvous-server' $ayar.Sunucu
Set-RustDeskAyar 'relay-server' $ayar.Sunucu
Set-RustDeskAyar 'api-server' $ayar.Api
Set-RustDeskAyar 'key' $ayar.Anahtar
$kontrol = (Invoke-RustDesk @('--option', 'custom-rendezvous-server')).Cikti
if ($kontrol -and $kontrol -ne $ayar.Sunucu) { Write-Uyari "Sunucu ayarı doğrulanamadı (okunan: '$kontrol')" }
else { Write-Tamam "Sunucu: $($ayar.Sunucu)" }
}

if ($Rol -eq 'Musteri') {
    Write-Adim 'Bağlantı ID''si ayarlanıyor'
    Start-Sleep -Seconds 3
    $r = Invoke-RustDesk @('--set-id', $ozelId)
    if ($r.Cikti -match 'Done') {
        # Sunucu ID'yi servis kaydolurken onaylar; başka bilgisayarın ID'siyse servis yeni bir ID'ye döner.
        Start-Sleep -Seconds 20
        $mevcut = (Invoke-RustDesk @('--get-id')).Cikti
        if ($mevcut -eq $ozelId) { Write-Tamam "ID: $ozelId" }
        else {
            Write-Uyari "ID '$ozelId' başka bir bilgisayarda kullanılıyor."
            Write-Uyari "Mevcut ID: $mevcut  - betiği farklı bir ID ile tekrar çalıştırın."
            $ozelId = $mevcut
        }
    } else {
        $mevcut = (Invoke-RustDesk @('--get-id')).Cikti
        if ($mevcut -eq $ozelId) { Write-Tamam "ID: $ozelId" }
        else {
            Write-Uyari "ID değiştirilemedi ($($r.Cikti)). Bu ID başka bilgisayarda kullanılıyor olabilir."
            Write-Uyari "Mevcut ID: $mevcut  - betiği farklı bir ID ile tekrar çalıştırın."
            $ozelId = $mevcut
        }
    }

    Write-Adim 'Gözetimsiz erişim şifresi ayarlanıyor'
    if (-not $Sifre) { $Sifre = New-RastgeleSifre }
    $r = Invoke-RustDesk @('--password', "`"$Sifre`"")
    if ($r.Cikti -match 'Done') { Write-Tamam 'Kalıcı şifre ayarlandı' }
    else { throw "Şifre ayarlanamadı: $($r.Cikti)" }

    Write-Adim 'Teknisyen listesine ekleniyor'
    Set-RustDeskAyar 'preset-address-book-alias' "$Firma - $Bilgisayar"
    # Teknisyen listesi firmaya göre gruplanır; aynı firma farklı yazılsa da tek etiket olsun.
    Set-RustDeskAyar 'preset-address-book-tag' (($Firma.Trim() -replace '\s+', ' ').ToUpperInvariant() -creplace '[İı]', 'I')
    # Teknisyen listeden şifresiz bağlansın diye; program bunu yalnızca HTTPS sunucuya gönderir.
    Set-RustDeskAyar 'preset-address-book-password' $Sifre
    # Cihaz bilgisi servis her başladığında bir kez gönderilir; yeni ad ve etiketle gitsin diye yeniden başlatılır.
    if (Get-Service $Uygulama -ErrorAction SilentlyContinue) { Restart-Service $Uygulama -Force }
    Write-Tamam "Listede görünecek ad: $Firma - $Bilgisayar"

    Write-Host "`n================================================" -ForegroundColor Green
    Write-Host '   Kurulum tamamlandı - adres defterine ekleyin:' -ForegroundColor Green
    Write-Host '================================================' -ForegroundColor Green
    Write-Host "   Firma  : $Firma"
    Write-Host "   ID     : $ozelId" -ForegroundColor White
    Write-Host "   Şifre  : $Sifre" -ForegroundColor White
    Write-Host '   (Şifre bu bilgisayarda düz metin olarak saklanmaz. Ekran kapanmadan not alın.)'
} else {
    Write-Host "`n================================================" -ForegroundColor Green
    Write-Host '   Teknisyen kurulumu tamamlandı' -ForegroundColor Green
    Write-Host '================================================' -ForegroundColor Green
    Write-Host '   Programı açın, sağ üstteki hesap simgesinden kendi kullanıcı adınızla giriş yapın.'
    Write-Host '   Ortak müşteri listesi "Müşteriler" sekmesinde görünecek.'
}
