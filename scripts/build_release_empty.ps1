# Release APK + AAB without demo events/schedules/booking samples.
# Obfuscates Dart and writes symbols to build/debug-info (keep that folder to decode crash stacks).
# Output:
#   build/app/outputs/flutter-apk/almanac-release-empty.apk
#   build/app/outputs/bundle/release/almanac-release-empty.aab
# Never pass ALMANAC_FAKE_OWNER_SUB — that would fake a Play subscription in the store build.
#
# Cloud: phone uses native Firebase when android/app/google-services.json is present.
# Without that file the APK stays on MemorySpaceCloud and will not sync with Windows.
# Windows itself is not built here (C++ Firestore is stubbed; runtime is RestSpaceCloud
# via firebase/client.json). Use: flutter build windows --release
#
# Usage:
#   .\scripts\build_release_empty.ps1
#   .\scripts\build_release_empty.ps1 -SkipTests
#   .\scripts\build_release_empty.ps1 -RequireCloud

[CmdletBinding()]
param(
  [switch]$SkipTests,
  [switch]$RequireCloud
)

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

if (-not ${env:PROGRAMFILES(X86)}) {
  ${env:PROGRAMFILES(X86)} = "C:\Program Files (x86)"
}

function Invoke-Flutter {
  param([Parameter(Mandatory = $true)][string[]]$FlutterArgs)
  Write-Host ("flutter " + ($FlutterArgs -join " ")) -ForegroundColor DarkGray
  & flutter @FlutterArgs
  if ($LASTEXITCODE -ne 0) {
    throw "flutter $($FlutterArgs -join ' ') failed (exit $LASTEXITCODE)"
  }
}

function Test-PlaceholderFile {
  param([string]$Path)
  if (-not (Test-Path $Path)) { return $true }
  $raw = Get-Content -Raw -Path $Path
  return $raw -match "replace-me|your-almanac-project|CHANGE_ME"
}

$googleServices = "android\app\google-services.json"
$hasCloud = (Test-Path $googleServices) -and -not (Test-PlaceholderFile $googleServices)
if ($hasCloud) {
  Write-Host "Cloud: native Firebase ($googleServices)" -ForegroundColor Cyan
} else {
  $hint = "Cloud: MemorySpaceCloud (no real $googleServices) — phone will not sync with Windows. Copy from Firebase Console; template: android/app/google-services.json.example"
  if ($RequireCloud) { throw $hint }
  Write-Host $hint -ForegroundColor Yellow
}

$keyProperties = "android\key.properties"
if (Test-Path $keyProperties) {
  Write-Host "Signing: release keystore ($keyProperties)" -ForegroundColor Cyan
} else {
  Write-Host "Signing: debug key (no android/key.properties). Template: android/key.properties.example" -ForegroundColor Yellow
}

Write-Host "Building release APK and AAB (empty start, SEED_DEMO_DATA=false)..." -ForegroundColor Cyan

Invoke-Flutter -FlutterArgs @("pub", "get")
if (-not $SkipTests) {
  Invoke-Flutter -FlutterArgs @("test")
}

Invoke-Flutter -FlutterArgs @(
  "build", "apk",
  "--release",
  "--obfuscate",
  "--split-debug-info=build/debug-info",
  "--dart-define=SEED_DEMO_DATA=false"
)

$source = "build\app\outputs\flutter-apk\app-release.apk"
$target = "build\app\outputs\flutter-apk\almanac-release-empty.apk"

if (-not (Test-Path $source)) {
  throw "APK not found: $source"
}

Copy-Item -Force $source $target
$apk = (Resolve-Path $target).Path

Invoke-Flutter -FlutterArgs @(
  "build", "appbundle",
  "--release",
  "--obfuscate",
  "--split-debug-info=build/debug-info",
  "--dart-define=SEED_DEMO_DATA=false"
)

$aabSource = "build\app\outputs\bundle\release\app-release.aab"
$aabTarget = "build\app\outputs\bundle\release\almanac-release-empty.aab"
if (-not (Test-Path $aabSource)) {
  throw "AAB not found: $aabSource"
}
Copy-Item -Force $aabSource $aabTarget
$aab = (Resolve-Path $aabTarget).Path

Write-Host ""
Write-Host "Done: $apk" -ForegroundColor Green
Write-Host "AAB:  $aab"
Write-Host "Install: adb install -r `"$apk`""
Write-Host "Symbols: build/debug-info"
if ($hasCloud) {
  Write-Host "Install on a phone with the same Firebase project as Windows firebase/client.json."
} else {
  Write-Host "This APK is local-only until google-services.json is in place."
}
