# Web build for GitHub Pages:
#   https://discrutans.github.io/almanac/
# Output: build/web
# Publish: copy build/web to the gh-pages branch (or Settings → Pages → /docs after copying).

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

Write-Host "Building web for GitHub Pages (base href /almanac/)..." -ForegroundColor Cyan

flutter pub get
if ($LASTEXITCODE -ne 0) {
  throw "flutter pub get failed (exit $LASTEXITCODE)"
}

$flutterArgs = @(
  "build", "web",
  "--release",
  "--base-href", "/almanac/",
  "--dart-define=SEED_DEMO_DATA=false"
)

$clientPath = "firebase\client.json"
$definesPath = "build\firebase_web_defines.json"
if (Test-Path $clientPath) {
  $raw = Get-Content -Raw -Path $clientPath
  if ($raw -notmatch "replace-me|your-almanac-project|CHANGE_ME") {
    $cfg = $raw | ConvertFrom-Json
    $defines = [ordered]@{
      FIREBASE_API_KEY              = [string]$cfg.apiKey
      FIREBASE_PROJECT_ID           = [string]$cfg.projectId
      FIREBASE_APP_ID               = [string]$cfg.appId
      FIREBASE_MESSAGING_SENDER_ID  = [string]$cfg.messagingSenderId
      FIREBASE_AUTH_DOMAIN          = [string]$cfg.authDomain
      FIREBASE_STORAGE_BUCKET       = [string]$cfg.storageBucket
      GOOGLE_CLIENT_ID              = [string]$cfg.googleClientId
      GOOGLE_SERVER_CLIENT_ID       = [string]$cfg.googleServerClientId
    }
    New-Item -ItemType Directory -Force -Path "build" | Out-Null
    $json = $defines | ConvertTo-Json
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText((Join-Path (Get-Location) $definesPath), $json, $utf8)
    $flutterArgs += "--dart-define-from-file=$definesPath"
    Write-Host "Cloud: Firebase project $($cfg.projectId), same as the Android config." -ForegroundColor Cyan
  }
}
if ($flutterArgs -notcontains "--dart-define-from-file=$definesPath") {
  Write-Host "Cloud: local only. Copy firebase/client.json so the site uses the APK project." -ForegroundColor Yellow
}

& flutter @flutterArgs
if ($LASTEXITCODE -ne 0) {
  throw "Web build failed (exit $LASTEXITCODE). APK: scripts/build_release_empty.ps1"
}

Write-Host ""
Write-Host "Done: build/web" -ForegroundColor Green
Write-Host "GitHub Pages: https://discrutans.github.io/almanac/"
Write-Host "Deploy: workflow .github/workflows/github-pages.yml or push build/web to gh-pages."
