$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "android-env.ps1")

Write-Host ""
Write-Host "======================================"
Write-Host " KyouNime Android APK Build"
Write-Host "======================================"

flutter doctor -v
if ($LASTEXITCODE -ne 0) { throw "flutter doctor failed with exit code $LASTEXITCODE" }

Write-Host ""
Write-Host "Starting APK build..."
flutter build apk --split-per-abi @args
if ($LASTEXITCODE -ne 0) { throw "Flutter APK build failed with exit code $LASTEXITCODE" }

Write-Host ""
Write-Host "======================================"
Write-Host " APK build completed"
Write-Host "======================================"

$outputDir = Join-Path (Resolve-Path (Join-Path $PSScriptRoot "..")).Path "build\app\outputs\flutter-apk"
Get-ChildItem $outputDir -Filter "*.apk" -File | Format-Table Name, Length, LastWriteTime
