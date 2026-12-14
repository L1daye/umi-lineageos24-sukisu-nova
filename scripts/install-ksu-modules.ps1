param(
    [string]$Serial = "",
    [string]$Adb = "",
    [switch]$Reboot
)

# 一次性把 ksu-modules/ 下全部 8 个 KernelSU 模块推到设备并安装。
# 用法：pwsh -File scripts/install-ksu-modules.ps1 [-Serial <sn>] [-Adb <path>] [-Reboot]

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$moduleDir = Join-Path $repo "ksu-modules"

if (-not $Adb) {
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { $Adb = $cmd.Source }
}
if (-not $Adb) { $Adb = $env:ADB }
if (-not $Adb -or -not (Test-Path $Adb)) { throw "adb not found; pass -Adb <path> or set `$env:ADB" }

function Invoke-Adb {
    param([Parameter(ValueFromRemainingArguments = $true)][string[]]$AdbArgs)
    $base = @($Adb)
    if ($Serial) { $base += @("-s", $Serial) }
    $out = & $base @AdbArgs 2>&1
    if ($LASTEXITCODE -ne 0) { throw "adb $($AdbArgs -join ' ') failed: $out" }
    return ($out -join "`n").Trim()
}

if (-not $Serial) {
    $devices = (& $Adb devices) | Select-String "`tdevice$"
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

if (-not (Test-Path (Join-Path $moduleDir "manifest.txt"))) { throw "manifest.txt not found in $moduleDir" }
$entries = Get-Content (Join-Path $moduleDir "manifest.txt") |
    Where-Object { $_ -and -not $_.StartsWith("#") } |
    ForEach-Object { $p = $_ -split "`t"; [pscustomobject]@{ id = $p[0]; version = $p[1]; sha256 = $p[3]; file = $p[4] } }
if (-not $entries -or $entries.Count -eq 0) { throw "manifest.txt is empty" }

$remoteDir = "/data/local/tmp/ksu-modules"
Invoke-Adb shell "mkdir -p $remoteDir" | Out-Null

foreach ($e in $entries) {
    $local = Join-Path $moduleDir $e.file
    if (-not (Test-Path $local)) { throw "missing $local" }
    $hash = (Get-FileHash -Algorithm SHA256 $local).Hash.ToLower()
    if ($hash -ne $e.sha256) { throw "sha256 mismatch for $($e.file)" }

    Write-Host "==> $($e.file)"
    Invoke-Adb push $local "$remoteDir/$($e.file)" | Out-Null
    $res = Invoke-Adb shell "/data/adb/ksud module install $remoteDir/$($e.file)"
    if ($res -match "failed|error|not found") { throw "install failed for $($e.file): $res" }
}

Write-Host ""
Write-Host "已安装 $($entries.Count) 个模块。"
if ($Reboot) {
    Invoke-Adb reboot | Out-Null
    Write-Host "设备重启中…"
} else {
    Write-Host "重启后生效：adb reboot"
}
