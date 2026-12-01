$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $projectRoot '.env.local'
$defineFile = Join-Path $projectRoot '.dart_defines.json'
$apiKey = $env:GEOAPIFY_API_KEY

if ([string]::IsNullOrWhiteSpace($apiKey) -and (Test-Path -LiteralPath $envFile)) {
  $keyLine = Get-Content -LiteralPath $envFile |
    Where-Object { $_ -match '^\s*GEOAPIFY_API_KEY\s*=' } |
    Select-Object -First 1
  if ($keyLine) {
    $apiKey = ($keyLine -replace '^\s*GEOAPIFY_API_KEY\s*=\s*', '').Trim().Trim('"').Trim("'")
  }
}

if ([string]::IsNullOrWhiteSpace($apiKey) -or $apiKey.Trim() -match '^(YOUR_.*|YOUR_KEY|CHANGE_ME)$') {
  throw 'GEOAPIFY_API_KEY is missing. Add it to .env.local or set it in the process environment.'
}

$defines = [ordered]@{ GEOAPIFY_API_KEY = $apiKey.Trim() }
$allowed = @('SUPABASE_URL', 'SUPABASE_ANON_KEY', 'JEEFFARE_DOWNLOAD_PAGE_URL', 'JEEFFARE_ANDROID_APK_URL', 'JEEFFARE_IOS_URL')
foreach ($name in $allowed) {
  $value = [Environment]::GetEnvironmentVariable($name, 'Process')
  if ([string]::IsNullOrWhiteSpace($value) -and (Test-Path -LiteralPath $envFile)) {
    $line = Get-Content -LiteralPath $envFile | Where-Object { $_ -match ('^\s*' + $name + '\s*=') } | Select-Object -First 1
    if ($line) { $value = ($line -replace ('^\s*' + $name + '\s*=\s*'), '').Trim().Trim('"').Trim("'") }
  }
  if (-not [string]::IsNullOrWhiteSpace($value)) { $defines[$name] = $value }
}
$json = $defines | ConvertTo-Json -Compress
[System.IO.File]::WriteAllText(
  $defineFile,
  $json,
  [System.Text.UTF8Encoding]::new($false)
)
Write-Host 'Prepared local Dart defines. Key value was not displayed.'
