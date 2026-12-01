$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $projectRoot '.env.local'
$pubspecFile = Join-Path $projectRoot 'pubspec.yaml'
$lockFile = Join-Path $projectRoot 'pubspec.lock'
$apkPath = Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-release.apk'

Set-Location -LiteralPath $projectRoot

# Prefer an explicitly supplied process variable, matching run_jeepfare.ps1.
$apiKey = $env:GEOAPIFY_API_KEY
if ([string]::IsNullOrWhiteSpace($apiKey) -and (Test-Path -LiteralPath $envFile -PathType Leaf)) {
  foreach ($line in [System.IO.File]::ReadLines($envFile)) {
    if ($line -match '^\s*GEOAPIFY_API_KEY\s*=\s*(.*?)\s*$') {
      $apiKey = $Matches[1].Trim().Trim('"').Trim("'")
      break
    }
  }
}

if ([string]::IsNullOrWhiteSpace($apiKey)) {
  throw 'GEOAPIFY_API_KEY is missing. Set it in the process environment or in .env.local.'
}

if (-not (Test-Path -LiteralPath $pubspecFile -PathType Leaf)) {
  throw "Could not find pubspec.yaml at $pubspecFile"
}

if (-not (Test-Path -LiteralPath $lockFile -PathType Leaf) -or
    (Get-Item -LiteralPath $pubspecFile).LastWriteTimeUtc -gt (Get-Item -LiteralPath $lockFile).LastWriteTimeUtc) {
  Write-Host 'Resolving Flutter packages...'
  & flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
}

& (Join-Path $PSScriptRoot 'prepare_dart_defines.ps1')

# Keep Flutter/Gradle output out of the console so build diagnostics cannot
# accidentally print the Dart define. Only sanitized diagnostics are shown on failure.
$buildLog = Join-Path $env:TEMP ("jeepfare-apk-build-{0}.log" -f [guid]::NewGuid().ToString('N'))
try {
  $ErrorActionPreference = 'Continue'
  & flutter build apk --release "--dart-define-from-file=.dart_defines.json" *> $buildLog
  $buildExitCode = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($buildExitCode -ne 0) {
    Get-Content -LiteralPath $buildLog -Tail 80 | ForEach-Object {
      $_ -replace [regex]::Escape($apiKey), '[redacted]' -replace '-Pdart-defines=[^\s]+', '-Pdart-defines=[redacted]'
    }
    throw 'Flutter release APK build failed. Build output above has secret values redacted.'
  }
}
finally {
  if (Test-Path -LiteralPath $buildLog) { Remove-Item -LiteralPath $buildLog -Force }
  $apiKey = $null
}

if (-not (Test-Path -LiteralPath $apkPath -PathType Leaf)) {
  throw "Flutter completed without producing the expected APK: $apkPath"
}

& python (Join-Path $PSScriptRoot 'verify_geoapify_apk.py') $apkPath
if ($LASTEXITCODE -ne 0) { throw 'APK verification failed. Do not upload this release.' }

$apk = Get-Item -LiteralPath $apkPath
$sizeText = if ($apk.Length -ge 1MB) {
  '{0:N2} MB' -f ($apk.Length / 1MB)
} else {
  '{0:N0} KB' -f ($apk.Length / 1KB)
}

Write-Host "Release APK created: $($apk.FullName)"
Write-Host "File size: $sizeText"

Copy-Item -LiteralPath $apkPath -Destination (Join-Path $projectRoot 'public/downloads/laguna-go.apk') -Force
& (Join-Path $PSScriptRoot 'configure_download.ps1')
