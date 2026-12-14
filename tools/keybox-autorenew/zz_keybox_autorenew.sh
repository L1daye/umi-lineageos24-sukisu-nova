#!/system/bin/sh
# service.d 启动器：只负责把守护进程甩到后台，然后立刻退出。
# KernelSU 按顺序执行 service.d 脚本并等待其结束，所以这里不能阻塞。
MAIN=/data/adb/keybox-autorenew/keybox-autorenew.sh
[ -f "$MAIN" ] || exit 0

# 避免重复拉起
for p in /proc/[0-9]*/cmdline; do
    case "$(tr '\0' ' ' <"$p" 2>/dev/null)" in
        *keybox-autorenew*" loop"*) exit 0 ;;
    esac
done 2>/dev/null

if command -v setsid >/dev/null 2>&1; then
    setsid sh "$MAIN" loop >/dev/null 2>&1 &
else
    nohup sh "$MAIN" loop >/dev/null 2>&1 &
fi
exit 0
