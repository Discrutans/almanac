# Web build for GitHub Pages:
#   https://discrutans.github.io/almanac/
# Output: build/web
# Publish: copy build/web to the gh-pages branch (or Settings → Pages → /docs after copying).

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

Write-Host "Building web for GitHub Pages (base href /almanac/)..." -ForegroundColor Cyan

flutter pub get
flutter build web `
  --release `
  --base-href /almanac/ `
  --dart-define=SEED_DEMO_DATA=false
if ($LASTEXITCODE -ne 0) {
  throw "Web build failed (exit $LASTEXITCODE). APK: scripts/build_release_empty.ps1"
}

Write-Host ""
Write-Host "Done: build/web" -ForegroundColor Green
Write-Host "GitHub Pages: https://discrutans.github.io/almanac/"
Write-Host "Deploy: workflow .github/workflows/github-pages.yml or push build/web to gh-pages."
