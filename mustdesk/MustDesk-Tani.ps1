#Requires -Version 5.1
<#
.SYNOPSIS
    MustDesk bağlantı sorunlarını teşhis eder. Sunucuda da, müşteri/teknisyen bilgisayarında da çalışır.
    Sonuç masaüstüne mustdesk-tani.txt olarak kaydedilir.
#>
param([string]$Sunucu)

$ErrorActionPreference = 'Continue'
$rapor = New-Object Collections.Generic.List[string]
function Out-Satir([string]$m, [string]$Renk = 'Gray') { $rapor.Add($m); Write-Host $m -ForegroundColor $Renk }
function Out-Baslik([string]$m) { Out-Satir ''; Out-Satir "=== $m ===" 'Cyan' }
function Out-Iyi([string]$m) { Out-Satir "  [OK]   $m" 'Green' }
function Out-Kotu([string]$m) { Out-Satir "  [HATA] $m" 'Red' }
function Out-Bilgi([string]$m) { Out-Satir "         $m" }

function Read-Toml([string]$Yol) {
    $h = @{}
    if (Test-Path $Yol) {
        Get-Content $Yol -ErrorAction SilentlyContinue | Where-Object { $_ -match "^\s*'?([\w-]+)'?\s*=\s*'?(.*?)'?\s*$" } |
            ForEach-Object { $h[$Matches[1]] = $Matches[2] }
    }
    return $h
}

# hbbs, TCP bağlantısı açılınca hemen KeyExchange mesajı gönderir. Gelmiyorsa
# "Failed to secure tcp: deadline has elapsed" hatası bundandır.
function Test-ElSikisma([string]$HostAdi, [int]$Port) {
    $c = New-Object Net.Sockets.TcpClient
    try {
        $ar = $c.BeginConnect($HostAdi, $Port, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne(3000) -or -not $c.Connected) { return 'BAGLANAMADI' }
        $c.EndConnect($ar)
        $s = $c.GetStream(); $s.ReadTimeout = 5000
        $buf = New-Object byte[] 256
        try { $n = $s.Read($buf, 0, $buf.Length) } catch { return 'CEVAP_YOK' }
        if ($n -le 0) { return 'KAPATTI' }
        return "CEVAP_VAR ($n bayt)"
    } catch { return 'BAGLANAMADI' } finally { $c.Close() }
}

Out-Satir "MustDesk Tanı - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - $env:COMPUTERNAME"
$yerelIpler = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' }).IPAddress
Out-Satir "Bu makinenin IP'leri: $($yerelIpler -join ', ')"

$ini = @{}
$iniYol = Join-Path $PSScriptRoot 'istemci\ayarlar.ini'
if (-not (Test-Path $iniYol)) { $iniYol = Join-Path $PSScriptRoot 'ayarlar.ini' }
if (Test-Path $iniYol) {
    Get-Content $iniYol | Where-Object { $_ -match '^\s*([^;#=]+?)\s*=\s*(.*?)\s*$' } | ForEach-Object { $ini[$Matches[1]] = $Matches[2] }
}
if (-not $Sunucu) { $Sunucu = if ($ini.Sunucu) { $ini.Sunucu } else { '192.168.10.216' } }
Out-Satir "Test edilen sunucu: $Sunucu"

# --- Sunucu tarafı -----------------------------------------------------------
$sunucuDir = 'C:\MustDesk-Sunucu'
$sunucuAnahtar = $null
if (Test-Path $sunucuDir) {
    Out-Baslik 'SUNUCU BİLEŞENLERİ (bu makine sunucu)'
    foreach ($g in Get-ScheduledTask -TaskPath '\MustDesk\' -ErrorAction SilentlyContinue) {
        $i = $g | Get-ScheduledTaskInfo
        $m = "Görev $($g.TaskName): durum=$($g.State), son sonuç=$($i.LastTaskResult), son çalışma=$($i.LastRunTime)"
        if ($g.State -eq 'Running') { Out-Iyi $m } else { Out-Kotu $m }
        Out-Bilgi "komut: $($g.Actions[0].Execute) $($g.Actions[0].Arguments)"
    }
    foreach ($ad in 'hbbs', 'hbbr') {
        $p = Get-Process $ad -ErrorAction SilentlyContinue
        if ($p) { Out-Iyi "$ad çalışıyor (PID $($p.Id -join ','))" } else { Out-Kotu "$ad ÇALIŞMIYOR" }
    }
    Out-Satir ''
    Out-Satir '  Dinlenen portlar ve sahibi:'
    foreach ($port in 21114, 21115, 21116, 21117) {
        $t = Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($t) {
            $pn = (Get-Process -Id $t.OwningProcess -ErrorAction SilentlyContinue).ProcessName
            Out-Iyi "TCP $port -> $pn (PID $($t.OwningProcess)) $($t.LocalAddress)"
        } else { Out-Kotu "TCP $port dinlenmiyor" }
    }
    $u = Get-NetUDPEndpoint -LocalPort 21116 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($u) { Out-Iyi "UDP 21116 -> $((Get-Process -Id $u.OwningProcess -ErrorAction SilentlyContinue).ProcessName)" }
    else { Out-Kotu 'UDP 21116 dinlenmiyor' }

    $pub = Join-Path $sunucuDir 'rustdesk-server\id_ed25519.pub'
    if (Test-Path $pub) { $sunucuAnahtar = (Get-Content -Raw $pub).Trim(); Out-Iyi "Sunucu anahtarı: $sunucuAnahtar" }
    else { Out-Kotu "Anahtar dosyası yok: $pub" }

    foreach ($kural in 'MustDesk TCP', 'MustDesk UDP') {
        if (Get-NetFirewallRule -DisplayName $kural -ErrorAction SilentlyContinue) { Out-Iyi "Güvenlik duvarı kuralı: $kural" }
        else { Out-Kotu "Güvenlik duvarı kuralı yok: $kural" }
    }
    foreach ($log in Get-ChildItem $sunucuDir -Recurse -Filter '*.log' -ErrorAction SilentlyContinue) {
        Out-Satir ''
        Out-Satir "  Son satırlar: $($log.FullName)"
        Get-Content $log.FullName -Tail 15 -ErrorAction SilentlyContinue | ForEach-Object { Out-Bilgi $_ }
    }
}

# --- İstemci tarafı ----------------------------------------------------------
Out-Baslik 'RUSTDESK İSTEMCİ AYARLARI (bu makine)'
$tomllar = foreach ($uyg in 'MustDesk', 'RustDesk') {
    "$env:windir\ServiceProfiles\LocalService\AppData\Roaming\$uyg\config\${uyg}2.toml"
    "$env:APPDATA\$uyg\config\${uyg}2.toml"
}
$bulundu = $false
foreach ($t in $tomllar) {
    if (-not (Test-Path $t)) { continue }
    $bulundu = $true
    $o = Read-Toml $t
    $id = (Read-Toml ($t -replace '2\.toml$', '.toml'))['id']
    Out-Satir "  $t"
    Out-Bilgi "ID                      : $id"
    Out-Bilgi "custom-rendezvous-server: $($o['custom-rendezvous-server'])"
    Out-Bilgi "relay-server            : $($o['relay-server'])"
    Out-Bilgi "api-server              : $($o['api-server'])"
    Out-Bilgi "key                     : $($o['key'])"
    if (-not $o['custom-rendezvous-server']) { Out-Kotu 'Sunucu ayarı BOŞ: bu program RustDesk genel sunucusunu kullanıyor' }
    $beklenen = if ($sunucuAnahtar) { $sunucuAnahtar } else { $ini.Anahtar }
    if ($beklenen -and $o['key'] -and $o['key'] -ne $beklenen) { Out-Kotu 'Anahtar sunucununkiyle AYNI DEĞİL' }
    if ($beklenen -and -not $o['key']) { Out-Kotu 'Anahtar BOŞ' }
}
if (-not $bulundu) { Out-Bilgi 'RustDesk ayar dosyası bulunamadı (kurulu değil olabilir).' }
foreach ($s in Get-Service MustDesk, RustDesk -ErrorAction SilentlyContinue) { Out-Bilgi "$($s.Name) servisi: $($s.Status)" }

# --- Ağ ---------------------------------------------------------------------
Out-Baslik "AĞ TESTİ -> $Sunucu"
foreach ($port in 21114, 21115, 21116, 21117) {
    $ok = (Test-NetConnection -ComputerName $Sunucu -Port $port -WarningAction SilentlyContinue).TcpTestSucceeded
    if ($ok) { Out-Iyi "TCP $port açık" } else { Out-Kotu "TCP $port KAPALI" }
}
foreach ($port in 21116, 21115) {
    $r = Test-ElSikisma $Sunucu $port
    $m = "hbbs el sıkışma (TCP $port): $r"
    if ($port -eq 21116) { if ($r -like 'CEVAP_VAR*') { Out-Iyi $m } else { Out-Kotu "$m  <- 'Failed to secure tcp' hatasının kaynağı" } }
    else { Out-Bilgi $m }
}

$dosya = Join-Path ([Environment]::GetFolderPath('Desktop')) 'mustdesk-tani.txt'
$rapor | Set-Content -Path $dosya -Encoding UTF8
Write-Host "`nRapor kaydedildi: $dosya" -ForegroundColor Magenta
