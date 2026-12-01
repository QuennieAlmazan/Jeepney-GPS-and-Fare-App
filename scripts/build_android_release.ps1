param([string]$PublicUrl)
$ErrorActionPreference = 'Stop'
if ($PublicUrl) { $env:JEEFFARE_DOWNLOAD_PAGE_URL = $PublicUrl }
& (Join-Path $PSScriptRoot 'build_jeepfare_apk.ps1')
