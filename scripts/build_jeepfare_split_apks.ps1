$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $projectRoot '.env.local'
$buildDir = Join-Path $projectRoot 'build'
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

Set-Location -LiteralPath $projectRoot
& (Join-Path $PSScriptRoot 'prepare_dart_defines.ps1')
$logFile = Join-Path $env:TEMP ("jeepfare-split-build-{0}.log" -f [guid]::NewGuid().ToString('N'))
try {
  $flutterArgs = @(
    'build', 'apk', '--release', '--split-per-abi',
    '--dart-define-from-file=.dart_defines.json'
  )
  $ErrorActionPreference = 'Continue'
  & flutter @flutterArgs *> $logFile
  $exitCode = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($exitCode -ne 0) {
    Get-Content -LiteralPath $logFile -Tail 80 | ForEach-Object {
      $_ -replace [regex]::Escape($apiKey), '[redacted]' -replace '-Pdart-defines=[^\s]+', '-Pdart-defines=[redacted]'
    }
    throw 'Flutter split APK build failed. Build output above has secret values redacted.'
  }
}
finally {
  if (Test-Path -LiteralPath $logFile) { Remove-Item -LiteralPath $logFile -Force }
  $apiKey = $null
}

$apkDir = Join-Path $buildDir 'app\outputs\flutter-apk'
$variants = @('app-arm64-v8a-release.apk', 'app-armeabi-v7a-release.apk', 'app-x86_64-release.apk')
foreach ($variant in $variants) {
  $path = Join-Path $apkDir $variant
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
    throw "Expected split APK was not generated: $path"
  }
  & python (Join-Path $PSScriptRoot 'verify_geoapify_apk.py') $path
  if ($LASTEXITCODE -ne 0) { throw 'APK verification failed. Do not upload this release.' }
  $apk = Get-Item -LiteralPath $path
  Write-Host ("{0} ({1:N2} MB)" -f $apk.FullName, ($apk.Length / 1MB))
}
