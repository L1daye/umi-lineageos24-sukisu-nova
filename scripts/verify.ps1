param(
    [string]$Serial = "",
    [string]$ScanPackage = "com.chunqiunativecheck"
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$adb = $env:ADB
if (-not $adb) {
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { $adb = $cmd.Source }
}
if (-not $adb) {
    $adb = "C:\Users\ldy16\.dsh\plugins-data\rust-anything\platform-tools\adb.exe"
}
if (-not (Test-Path $adb)) { throw "adb not found; set `$env:ADB" }

function Invoke-Adb {
    param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Args)
    $base = @($adb)
    if ($Serial) { $base += @("-s", $Serial) }
    $out = & $base @Args 2>&1
    if ($LASTEXITCODE -ne 0) { throw "adb $($Args -join ' ') failed: $out" }
    return ($out -join "`n").Trim()
}

if (-not $Serial) {
    $devices = (& $adb devices) | Select-String "`tdevice$"
    if ($devices.Count -ne 1) { throw "connect exactly one device or pass -Serial" }
    $Serial = ($devices.Line -split "`t")[0]
}

"device: " + (Invoke-Adb shell getprop ro.product.device)
"android: " + (Invoke-Adb shell getprop ro.build.version.release)
"lineage: " + (Invoke-Adb shell getprop ro.lineage.version)
$list = Invoke-Adb shell "/data/adb/ksud kpm list"
"kpm list:`n$list"
if ($list -notmatch "selinux_MAF_fork" -or $list -notmatch "fgetpriority") {
    throw "missing KPM: expected selinux_MAF_fork + fgetpriority"
}

Invoke-Adb shell "am force-stop $ScanPackage" | Out-Null
Invoke-Adb shell "am start -n $ScanPackage/.SplashActivity" | Out-Null
"scan started; wait 2-3 minutes, then run uiautomator dump and check for Normal"
