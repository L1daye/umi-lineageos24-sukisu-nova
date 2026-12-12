param(
    [string]$Serial = "",
    [string]$BootImage = "",
    [switch]$SkipFlash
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

$device = Invoke-Adb shell getprop ro.product.device
$android = Invoke-Adb shell getprop ro.build.version.release
$lineage = Invoke-Adb shell getprop ro.lineage.version
if ($device -ne "umi") { throw "wrong device: $device (expected umi)" }
if ($android -ne "17") { throw "wrong Android: $android (expected 17)" }
if ($lineage -notmatch "^24") { throw "wrong LineageOS: $lineage (expected 24.x)" }

Invoke-Adb root | Out-Null
Start-Sleep -Seconds 2
$id = Invoke-Adb shell id
if ($id -notmatch "uid=0") { throw "adb root failed: $id" }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupDir = Join-Path $repo "backup"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$remoteBackup = "/data/local/tmp/boot-backup-$stamp.img"
$localBackup = Join-Path $backupDir "boot-backup-$stamp.img"
Invoke-Adb shell "dd if=/dev/block/by-name/boot of=$remoteBackup bs=4096" | Out-Null
Invoke-Adb pull $remoteBackup $localBackup | Out-Null
$hash = (Get-FileHash -Algorithm SHA256 $localBackup).Hash.ToLower()
"boot backup: $localBackup"
"sha256: $hash"

if (-not $SkipFlash) {
    if (-not $BootImage) {
        $BootImage = Join-Path $repo "boot\boot_kp_sukisu2.img"
    }
    if (-not (Test-Path $BootImage)) { throw "boot image not found: $BootImage" }
    Invoke-Adb push $BootImage /data/local/tmp/boot_kp_sukisu2.img | Out-Null
    Invoke-Adb shell "dd if=/data/local/tmp/boot_kp_sukisu2.img of=/dev/block/by-name/boot bs=4096 && sync" | Out-Null
    "boot flashed; rebooting"
    Invoke-Adb reboot | Out-Null
    Start-Sleep -Seconds 60
    & $adb -s $Serial wait-for-device | Out-Null
    Invoke-Adb root | Out-Null
    Start-Sleep -Seconds 8
}

$modules = @(
    "modules\selinux_MAF_fork.kpm",
    "modules\fgetpriority.kpm",
    "modules\clean_policy.bin",
    "modules\zz_kpm_load.sh"
)
foreach ($m in $modules) {
    $path = Join-Path $repo $m
    if (-not (Test-Path $path)) { throw "missing $path" }
}
Invoke-Adb shell "mkdir -p /data/adb/kpm" | Out-Null
Invoke-Adb push (Join-Path $repo "modules\selinux_MAF_fork.kpm") /data/adb/kpm/ | Out-Null
Invoke-Adb push (Join-Path $repo "modules\fgetpriority.kpm") /data/adb/kpm/ | Out-Null
Invoke-Adb push (Join-Path $repo "modules\clean_policy.bin") /data/adb/clean_policy.bin | Out-Null
Invoke-Adb push (Join-Path $repo "modules\zz_kpm_load.sh") /data/adb/service.d/zz_kpm_load.sh | Out-Null
Invoke-Adb shell "chmod 644 /data/adb/clean_policy.bin /data/adb/kpm/*.kpm; chmod 755 /data/adb/service.d/zz_kpm_load.sh" | Out-Null
Invoke-Adb shell "/data/adb/ksud kpm load /data/adb/kpm/selinux_MAF_fork.kpm" | Out-Null
Invoke-Adb shell "/data/adb/ksud kpm load /data/adb/kpm/fgetpriority.kpm" | Out-Null
$list = Invoke-Adb shell "/data/adb/ksud kpm list"
"kpm list:`n$list"
if ($list -notmatch "selinux_MAF_fork" -or $list -notmatch "fgetpriority") {
    throw "KPM verification failed"
}
"install complete: reboot and run scripts/verify.ps1, then scan 春秋"
