#!/system/bin/sh
# Load SukiSU KPM helpers after boot.
while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done
sleep 5
/data/adb/ksud kpm load /data/adb/kpm/selinux_MAF_fork.kpm >/dev/null 2>&1
/data/adb/ksud kpm load /data/adb/kpm/fgetpriority.kpm >/dev/null 2>&1
exit 0
