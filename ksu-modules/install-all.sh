#!/system/bin/sh
# 一次性安装 ksu-modules 目录里的全部 8 个 KernelSU 模块。
# 用法（root shell 或 Termux su）：
#   sh install-all.sh [zip 目录]
# 默认目录是本脚本所在目录。
set -u

DIR="${1:-${0%/*}}"
[ "$DIR" = "$0" ] && DIR="."
KS=/data/adb/ksud
[ -x "$KS" ] || { echo "error: $KS not found — 本脚本需要在 SukiSU/KernelSU 环境运行" >&2; exit 1; }

n=0
for z in "$DIR"/[0-9][0-9]-*.zip; do
    [ -f "$z" ] || continue
    echo "==> installing $(basename "$z")"
    if ! "$KS" module install "$z"; then
        echo "error: failed to install $z" >&2
        exit 1
    fi
    n=$((n + 1))
done

if [ "$n" -eq 0 ]; then
    echo "error: no module zips found in $DIR" >&2
    exit 1
fi

echo ""
echo "已安装 $n 个模块。重启后生效：reboot"
