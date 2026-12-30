<#
.SYNOPSIS
    Alan adının Cloudflare'deki A kaydını bu ağın dış IP'sine eşitler.
    AlanAdi-Kur.ps1 bunu kurulum klasörüne kopyalar ve 5 dakikada bir çalıştırır.
#>
param(
    [Parameter(Mandatory)][string]$Alan,
    [Parameter(Mandatory)][string]$TokenDosya,
    [string]$Api = 'https://api.cloudflare.com/client/v4',
    [string]$IpAdresi = 'https://1.1.1.1/cdn-cgi/trace'
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$gunluk = Join-Path $PSScriptRoot 'alanadi.log'
function Write-Gunluk($m) { Add-Content -Path $gunluk -Encoding UTF8 -Value ('{0:yyyy-MM-dd HH:mm} {1}' -f (Get-Date), $m) }

try {
    $ip = [regex]::Match([string](Invoke-RestMethod -Uri $IpAdresi -TimeoutSec 20), '(?m)^ip=(\S+)').Groups[1].Value
    if ($ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { throw "Dış IP okunamadı: '$ip'" }

    $baslik = @{ Authorization = "Bearer $((Get-Content -Raw $TokenDosya).Trim())" }
    $bolge = (Invoke-RestMethod -Uri "$Api/zones?per_page=50" -Headers $baslik -TimeoutSec 20).result |
        Where-Object { $Alan -eq $_.name -or $Alan.EndsWith(".$($_.name)") } | Select-Object -First 1
    if (-not $bolge) { throw "API anahtarı $Alan alan adını göremiyor. Anahtarın izinlerini kontrol edin." }

    $kayitlar = "$Api/zones/$($bolge.id)/dns_records"
    $kayit = (Invoke-RestMethod -Uri "${kayitlar}?type=A&name=$Alan" -Headers $baslik -TimeoutSec 20).result | Select-Object -First 1
    if ($kayit -and $kayit.content -eq $ip -and -not $kayit.proxied) { return }

    # proxied=false: Cloudflare yalnızca web trafiğini aktarır, bağlantı portlarını (21115-21117) aktarmaz.
    $govde = @{ type = 'A'; name = $Alan; content = $ip; ttl = 60; proxied = $false } | ConvertTo-Json
    if ($kayit) {
        Invoke-RestMethod -Method Put -Uri "$kayitlar/$($kayit.id)" -Headers $baslik -Body $govde -ContentType 'application/json' -TimeoutSec 20 | Out-Null
    } else {
        Invoke-RestMethod -Method Post -Uri $kayitlar -Headers $baslik -Body $govde -ContentType 'application/json' -TimeoutSec 20 | Out-Null
    }
    Write-Gunluk "$Alan -> $ip"
} catch {
    Write-Gunluk "HATA: $($_.Exception.Message)"
    throw
}
