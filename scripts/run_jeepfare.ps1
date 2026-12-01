param([string]$Device = 'chrome')
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
& (Join-Path $PSScriptRoot 'prepare_dart_defines.ps1')
& flutter run -d $Device --dart-define-from-file=.dart_defines.json
exit $LASTEXITCODE
