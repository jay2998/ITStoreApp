<#
.SYNOPSIS
  Regenerates the screen-by-screen screenshots in ./screenshots.

.DESCRIPTION
  Boots the real app against deterministic fixtures and captures every screen
  from the splash screen through to a placed order, plus the auth, info and
  empty-state pages.

  The capture relies on three things the plain test environment cannot provide,
  so this script primes them first:
    * assets/fonts/    - Inter and Playfair Display, so type renders as glyphs
                         rather than tofu boxes.
    * tool/images/     - product photography served over loopback HTTP.
    * a cleared asset bundle, so renamed or added assets are picked up.

.PARAMETER Clean
  Remove the existing ./screenshots folder before capturing.

.PARAMETER Open
  Open the output folder in Explorer when finished.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tool/capture_screens.ps1
  powershell -ExecutionPolicy Bypass -File tool/capture_screens.ps1 -Clean
#>
[CmdletBinding()]
param(
  [switch] $Clean,
  [switch] $Open
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

$outputDir = Join-Path $projectRoot 'screenshots'
$tests = @(
  'test/journey_capture_test.dart',
  'test/secondary_capture_test.dart',
  'test/curved_nav_capture_test.dart'
)

function Write-Step($message) {
  Write-Host "==> $message" -ForegroundColor Cyan
}

if ($Clean -and (Test-Path $outputDir)) {
  Write-Step 'Removing previous screenshots'
  Remove-Item -Recurse -Force $outputDir
}

# The test asset bundle is cached under build/ and .dart_tool/flutter_build.
# Stale copies make newly added or renamed fonts and images invisible.
Write-Step 'Clearing cached asset bundle'
Remove-Item -Recurse -Force 'build/unit_test_assets' -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force '.dart_tool/flutter_build' -ErrorAction SilentlyContinue

foreach ($asset in @('assets/fonts', 'tool/images')) {
  if (-not (Test-Path $asset)) {
    throw "Missing required asset directory: $asset"
  }
}

Write-Step 'Resolving dependencies'
flutter pub get | Out-Null

$failed = @()
foreach ($test in $tests) {
  Write-Step "Capturing: $test"
  flutter test --no-pub --reporter expanded $test
  if ($LASTEXITCODE -ne 0) {
    $failed += $test
  }
}

$frames = @(Get-ChildItem $outputDir -Filter '*.png' -ErrorAction SilentlyContinue)
Write-Host ''
if ($failed.Count -gt 0) {
  Write-Warning "Failed: $($failed -join ', ')"
}

if ($frames.Count -eq 0) {
  throw "No screenshots were produced in $outputDir"
}

Write-Host "Captured $($frames.Count) screenshots:" -ForegroundColor Green
$frames | Sort-Object Name | ForEach-Object {
  $kb = [math]::Round($_.Length / 1KB)
  Write-Host ("  {0,-42} {1,5} KB" -f $_.Name, $kb)
}

if ($Open) {
  Invoke-Item $outputDir
}
