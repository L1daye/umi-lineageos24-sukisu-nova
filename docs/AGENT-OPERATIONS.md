# Agent 操作协议（详细版）

本文件是 [AGENTS.md](../AGENTS.md) 的展开版，给需要执行完整安装、验证和回滚的 Agent 使用。目标设备固定为 **Xiaomi Mi 10（umi）/ LineageOS 24 / Android 17 / SukiSU Nova**。

## 0. 任务定义

完成后必须同时满足：

1. `adb shell getprop ro.product.device` 输出 `umi`。
2. `/data/adb/ksud kpm list` 同时包含 `selinux_MAF_fork` 和 `fgetpriority`。
3. 重启后上述两个 KPM 仍然自动加载。
4. 春秋 Native Check 4.6.6 扫描结果为 `Normal`，且没有 `异常检测项`。

不满足任何一条，按“失败处理”报告，不要用推测代替 UI 结果。

## 1. 预检

```bash
adb start-server
adb devices
adb -s <SERIAL> shell getprop ro.product.device
adb -s <SERIAL> shell getprop ro.build.version.release
adb -s <SERIAL> shell getprop ro.lineage.version
adb -s <SERIAL> shell "id"
adb -s <SERIAL> shell "/data/adb/ksud --version"
```

判定：

| 检查 | 通过条件 |
|---|---|
| 设备 | `umi` |
| Android | `17` |
| ROM | `ro.lineage.version` 以 `24` 开头 |
| adb | `id` 返回 `uid=0`，若否则先 `adb root` |
| SukiSU | `/data/adb/ksud` 可执行 |
| KPM | `ksud extension list` 出现 `[AVAILABLE] kpm` |

任一失败即停止，不刷 boot。

## 2. boot 备份与刷入

### 2.1 备份

```bash
adb -s <SERIAL> root
adb -s <SERIAL> wait-for-device
adb -s <SERIAL> shell "mkdir -p /data/local/tmp"
adb -s <SERIAL> shell "dd if=/dev/block/by-name/boot of=/data/local/tmp/boot-backup-$(date +%Y%m%d-%H%M%S).img bs=4096"
adb -s <SERIAL> shell "ls -l /data/local/tmp/boot-backup-*.img"
adb -s <SERIAL> pull /data/local/tmp/boot-backup-<timestamp>.img ./backup/
```

在主机记录：

```bash
sha256sum ./backup/boot-backup-<timestamp>.img
```

### 2.2 刷入

优先：

```bash
adb -s <SERIAL> reboot bootloader
fastboot devices
fastboot flash boot boot_kp_sukisu2.img
fastboot reboot
```

如果 fastboot 不可用：

```bash
adb -s <SERIAL> root
adb -s <SERIAL> push boot_kp_sukisu2.img /data/local/tmp/boot_kp_sukisu2.img
adb -s <SERIAL> shell "dd if=/data/local/tmp/boot_kp_sukisu2.img of=/dev/block/by-name/boot bs=4096 && sync && reboot"
```

### 2.3 验证 KPM 能力

```bash
adb -s <SERIAL> wait-for-device
adb -s <SERIAL> root
adb -s <SERIAL> shell "/data/adb/ksud extension list | grep kpm"
```

必须出现 `[AVAILABLE] kpm`。

## 3. 模块安装

```bash
adb -s <SERIAL> root
adb -s <SERIAL> shell "mkdir -p /data/adb/kpm"
adb -s <SERIAL> push modules/selinux_MAF_fork.kpm /data/adb/kpm/
adb -s <SERIAL> push modules/fgetpriority.kpm /data/adb/kpm/
adb -s <SERIAL> push modules/clean_policy.bin /data/adb/clean_policy.bin
adb -s <SERIAL> push modules/zz_kpm_load.sh /data/adb/service.d/zz_kpm_load.sh
adb -s <SERIAL> shell "chmod 644 /data/adb/clean_policy.bin /data/adb/kpm/*.kpm; chmod 755 /data/adb/service.d/zz_kpm_load.sh"
adb -s <SERIAL> shell "/data/adb/ksud kpm load /data/adb/kpm/selinux_MAF_fork.kpm"
adb -s <SERIAL> shell "/data/adb/ksud kpm load /data/adb/kpm/fgetpriority.kpm"
adb -s <SERIAL> shell "/data/adb/ksud kpm list"
```

加载失败的诊断顺序：

1. `ls -l /data/adb/clean_policy.bin /data/adb/kpm/*.kpm`
2. `dmesg | grep -i selinux_hook | tail -40`
3. `dmesg | grep -i fgetpriority | tail -20`
4. 确认 `selinux_MAF_fork.kpm` 中 clean policy 路径为 `/data/adb/clean_policy.bin`（二进制是本地编译版本，不要用上游原版覆盖）。

### 3.1 8 个 KernelSU 模块（一站式）

release zip 的 `ksu-modules/` 内含 8 个模块 zip：`zygisksu`、`zygisk_vector`、`tricky_store`、`hma_oss_zygisk`、`lineage_hide`、`lineage_sus_hide`、`hide_lineage_props`、`litegapps`；版本与 sha256 见 `ksu-modules/manifest.txt`。PC 端可执行：

```powershell
pwsh -File scripts/install-ksu-modules.ps1 -Serial <SERIAL> -Reboot
```

或把 `ksu-modules/` 推到设备 `/data/local/tmp/ksu-modules/`，root shell 运行 `sh /data/local/tmp/ksu-modules/install-all.sh`，完成后重启。重启后检查 `/data/adb/modules` 存在上述 8 个目录，且没有 `zygisk_fusehide`（参考设备上它是禁用的，不在包里）。

## 4. 重启与扫描

```bash
adb -s <SERIAL> reboot
adb -s <SERIAL> wait-for-device
adb -s <SERIAL> root
adb -s <SERIAL> shell "/data/adb/ksud kpm list"
```

打开春秋：

```bash
adb -s <SERIAL> shell "am force-stop com.chunqiunativecheck"
adb -s <SERIAL> shell "am start -n com.chunqiunativecheck/.SplashActivity"
```

等待约 2–3 分钟，随后：

```bash
adb -s <SERIAL> shell "uiautomator dump /sdcard/scan.xml"
adb -s <SERIAL> pull /sdcard/scan.xml ./scan.xml
```

在 XML 中必须看到 `Normal` 和 `未发现高风险`。如果只看到检测进度，继续等待，不要提前截断。

## 5. 失败处理

### 5.1 刷 boot 后黑屏或无限重启

1. 尝试 `adb reboot bootloader` / 按键进入 fastboot。
2. `fastboot flash boot backup/boot-backup-<timestamp>.img`。
3. 若 fastboot 不可用，使用 `boot/boot_stable_20261212.img` 的同一 `dd` 流程。
4. 报告：设备型号、boot 备份路径、刷入的 boot 文件 SHA256、失败现象。

### 5.2 KPM 加载失败

先卸载再重载：

```bash
adb -s <SERIAL> shell "/data/adb/ksud kpm unload selinux_MAF_fork"
adb -s <SERIAL> shell "/data/adb/ksud kpm unload fgetpriority"
adb -s <SERIAL> shell "/data/adb/ksud kpm load /data/adb/kpm/selinux_MAF_fork.kpm"
adb -s <SERIAL> shell "/data/adb/ksud kpm load /data/adb/kpm/fgetpriority.kpm"
```

如果 `selinux_MAF_fork` 日志显示 `CLEAN Magisk policy open failed ... rc=-2`，说明 clean policy 路径不对或文件缺失；本仓库版本应直接读取 `/data/adb/clean_policy.bin`。

### 5.3 扫描仍有异常项

记录：

- `uiautomator dump` 的完整 XML（含异常项标题和展开说明）
- `ksud kpm list`
- `dmesg | grep -iE 'selinux_hook|fgetpriority' | tail -100`
- `pm list packages -U | grep -E 'sukisu|inxlocker|hma|installer|fusehide|vector'`

然后按 [README 的维护段](../README.md#维护hma-隐藏列表变化时) 重建 `fgetpriority.kpm`，不要直接改设备上的 KPM 二进制。

## 6. 维护规则

- HMA 隐藏列表变化 → 重新生成 `fgetpriority.kpm`。
- 升级 LineageOS → clean policy 可能变化，需要重新从 stock boot 提取并替换 `clean_policy.bin`，再测试 `Normal`。
- 升级 SukiSU Nova → 确认 KPM ABI 仍然兼容；不兼容时重新编译两个 KPM。
- 每次变更后都执行完整的“重启 → KPM 自动加载 → 春秋扫描”验证。
