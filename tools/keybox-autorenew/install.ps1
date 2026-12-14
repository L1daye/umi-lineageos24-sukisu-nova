# ============================================================
# keybox-autorenew 部署 / 运维脚本（PC 侧）
#
#   .\install.ps1 -Action install     # 部署到设备并立即跑一次
#   .\install.ps1 -Action check       # 查看设备侧状态
#   .\install.ps1 -Action once        # 立刻刷新一次
#   .\install.ps1 -Action logs        # 看自动续期日志
#   .\install.ps1 -Action daemon      # 确认守护进程在跑
#   .\install.ps1 -Action uninstall   # 卸载
# ============================================================
param(
    [ValidateSet('install', 'check', 'once', 'logs', 'daemon', 'uninstall')]
    [string]$Action = 'install',
    [string]$Adb = 'C:\Users\ldy16\.dsh\plugins-data\rust-anything\platform-tools\adb.exe',
    [string]$Serial = 'a32705a7'
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$mainLocal = Join-Path $here 'keybox-autorenew.sh'
$launchLocal = Join-Path $here 'zz_keybox_autorenew.sh'
$mainRemote = '/data/adb/keybox-autorenew/keybox-autorenew.sh'
$launchRemote = '/data/adb/service.d/zz_keybox_autorenew.sh'

if (-not (Test-Path $Adb)) { throw "adb not found: $Adb" }

function A { & $Adb -s $Serial @args }

function Push-Lf([string]$local, [string]$remote) {
    $text = (Get-Content $local -Raw) -replace "`r`n", "`n"
    $staged = Join-Path $env:TEMP (Split-Path $local -Leaf)
    [IO.File]::WriteAllText($staged, $text, (New-Object Text.UTF8Encoding($false)))
    & $Adb -s $Serial push $staged $remote | Select-Object -Last 1
}

switch ($Action) {
    'install' {
        foreach ($f in @($mainLocal, $launchLocal)) {
            if (-not (Test-Path $f)) { throw "missing $f" }
        }

        Write-Host '== push =='
        A shell 'mkdir -p /data/adb/keybox-autorenew /data/adb/service.d' | Out-Null
        Push-Lf $mainLocal $mainRemote
        Push-Lf $launchLocal $launchRemote
        A shell "chown root:root $mainRemote $launchRemote; chmod 755 $mainRemote $launchRemote; ls -l $mainRemote $launchRemote"

        Write-Host '== validate current keybox =='
        A shell 'cd /data/adb/modules/tricky_store; sh ./keybox_validate.sh /data/adb/tricky_store/keybox.xml; echo "rc=$?"'

        Write-Host '== run once =='
        A shell "sh $mainRemote once; echo rc=\$?"

        Write-Host '== start daemon =='
        A shell "sh $launchRemote; sleep 3; sh $mainRemote check"

        Write-Host ''
        Write-Host '已部署。开机由 service.d 拉起守护，每 6 小时刷新一次。'
    }

    'check' {
        A shell "sh $mainRemote check"
    }

    'once' {
        A shell "sh $mainRemote once; echo rc=\$?"
        A shell "sh $mainRemote check"
    }

    'logs' {
        A shell 'tail -40 /data/adb/tricky_store/alwaysstrong/logs/keybox-autorenew.log 2>/dev/null || echo "(no log yet)"'
    }

    'daemon' {
        A shell 'for p in /proc/[0-9]*/cmdline; do c=$(tr "\0" " " < $p 2>/dev/null); case "$c" in *keybox-autorenew*loop*) echo "RUNNING: $p => $c";; esac; done; echo "---"; tail -3 /data/adb/tricky_store/alwaysstrong/logs/keybox-autorenew.log 2>/dev/null'
    }

    'uninstall' {
        A shell "rm -f $launchRemote; rm -rf /data/adb/keybox-autorenew; for p in /proc/[0-9]*/cmdline; do case `"`$(tr '\0' ' ' < `$p 2>/dev/null)`" in *keybox-autorenew*loop*) kill `$p;; esac; done; echo removed"
    }
}
