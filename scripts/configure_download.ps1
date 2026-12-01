$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
& (Join-Path $PSScriptRoot 'prepare_dart_defines.ps1')
$defines = Get-Content -LiteralPath (Join-Path $projectRoot '.dart_defines.json') -Raw | ConvertFrom-Json
$release = [ordered]@{ name = 'JeepFare'; version = ''; qrPageUrl = '' }
$spec = Get-Content -LiteralPath (Join-Path $projectRoot 'pubspec.yaml') -Raw
if ($spec -match '(?m)^version:\s*(\S+)') { $release.version = $Matches[1] }
foreach ($key in @('JEEFFARE_DOWNLOAD_PAGE_URL', 'JEEFFARE_ANDROID_APK_URL', 'JEEFFARE_IOS_URL')) {
  $release[$key] = [string]$defines.$key
}
if ($release.JEEFFARE_DOWNLOAD_PAGE_URL) {
  & python (Join-Path $PSScriptRoot 'generate_download_qr.py') $release.JEEFFARE_DOWNLOAD_PAGE_URL
  if ($LASTEXITCODE -ne 0) { throw 'Download QR generation failed.' }
  $release.qrPageUrl = $release.JEEFFARE_DOWNLOAD_PAGE_URL
}
$release | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $projectRoot 'public/download/release.json') -Encoding utf8
Write-Host 'Prepared public download configuration (no secrets included).'
