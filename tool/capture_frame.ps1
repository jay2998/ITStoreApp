param(
  [Parameter(Mandatory = $true)][string]$Name,
  [int]$SettleMs = 2200,
  [switch]$NoWake
)

$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$dir = "$PWD\screenshots\emulator_pixel9pro"
$tmp = "$env:LOCALAPPDATA\Temp\opencode\shot.png"

# adb writes progress to stderr; PowerShell turns that into a terminating
# error under ErrorActionPreference=Stop, so keep it non-fatal here.
$ErrorActionPreference = 'Continue'

if (-not $NoWake) {
  & $adb shell input keyevent KEYCODE_WAKEUP *> $null
  & $adb shell input keyevent KEYCODE_MENU *> $null
}
Start-Sleep -Milliseconds $SettleMs

& $adb shell screencap -p /sdcard/_shot.png *> $null
& $adb pull /sdcard/_shot.png $tmp *> $null
& $adb shell rm -f /sdcard/_shot.png *> $null

if (-not (Test-Path $tmp)) { Write-Output "FAILED to pull $Name"; exit 1 }

$dest = Join-Path $dir "$Name.png"
Copy-Item -LiteralPath $tmp -Destination $dest -Force
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($dest)
$probe = $bmp.GetPixel(640, 400)
$bmp.Dispose()
$kb = [math]::Round((Get-Item $dest).Length / 1KB)
$hex = "#{0:x2}{1:x2}{2:x2}" -f $probe.R, $probe.G, $probe.B
Write-Output "captured $Name.png ($kb KB) probe=$hex"