# ============================================================
# keybox-autorenew 部署 / 运维脚本（PC 侧）
#
#   .\install.ps1 -Action install     # 部署到设备并立即跑一次
#   .\install.ps1 -Action check       # 查看设备侧状态
#   .\install.ps1 -Action once        # 立刻刷新一次
#   .\install.ps1 -Action logs        # 看自动续期日志
#   .\install.ps1 -Action uninstall   # 卸载
# ============================================================
param(
    [ValidateSet('install', 'check', 'once', 'logs', 'uninstall')]
    [string]$Action = 'install',
    [string]$Adb = 'C:\Users\ldy16\.dsh\plugins-data\rust-anything\platform-tools\adb.exe',
    [string]$Serial = 'a32705a7'
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$local = Join-Path $here 'keybox-autorenew.sh'
$remote = '/data/adb/service.d/zz_keybox_autorenew.sh'

if (-not (Test-Path $Adb)) { throw "adb not found: $Adb" }

function A { & $Adb -s $Serial @args }

switch ($Action) {
    'install' {
        if (-not (Test-Path $local)) { throw "missing $local" }

        # 统一 LF，避免 CRLF 让 /system/bin/sh 报错
        $text = (Get-Content $local -Raw) -replace "`r`n", "`n"
        $staged = Join-Path $env:TEMP 'zz_keybox_autorenew.sh'
        [IO.File]::WriteAllText($staged, $text, (New-Object Text.UTF8Encoding($false)))

        Write-Host '== push =='
        A shell 'mkdir -p /data/adb/service.d' | Out-Null
        & $Adb -s $Serial push $staged $remote | Select-Object -Last 1
        A shell "chown root:root $remote; chmod 755 $remote; ls -l $remote"

        Write-Host '== validate current keybox =='
        A shell 'cd /data/adb/modules/tricky_store; sh ./keybox_validate.sh /data/adb/tricky_store/keybox.xml; echo "rc=$?"'

        Write-Host '== run once =='
        A shell "sh $remote once; echo rc=\$?"

        Write-Host '== status =='
        A shell "sh $remote check"

        Write-Host ''
        Write-Host '已部署。开机 90s 后常驻，每 6 小时刷新一次。'
    }

    'check' {
        A shell "sh $remote check"
    }

    'once' {
        A shell "sh $remote once; echo rc=\$?"
        A shell "sh $remote check"
    }

    'logs' {
        A shell 'tail -40 /data/adb/tricky_store/alwaysstrong/logs/keybox-autorenew.log 2>/dev/null || echo "(no log yet)"'
    }

    'uninstall' {
        A shell "rm -f $remote; pkill -f keybox-autorenew 2>/dev/null; echo removed"
    }
}
