# AGENTS.md — 设备操作入口

本文件写给执行设备操作的 Agent。目标：在 **Xiaomi Mi 10（umi）/ LineageOS 24 / Android 17 / SukiSU Nova** 上，把春秋 Native Check 4.6.6 的结果做到 `Normal`。

## 硬条件

开始前逐项确认：

```bash
adb get-state
adb shell getprop ro.product.device        # 必须是 umi
adb shell getprop ro.build.version.release # 必须是 17
adb shell getprop ro.lineage.version       # 应以 24 开头
adb shell "/data/adb/ksud --version"       # 必须是 SukiSU Nova 的 ksud
adb shell "/data/adb/ksud extension list | grep kpm"
```

如果设备不是 `umi`、不是 Android 17 / LineageOS 24，或 `ksud` 不存在，**停止操作并报告**，不要尝试刷 boot。

## 安装流程

### 1. 备份 boot（必须）

```bash
adb root
adb shell "dd if=/dev/block/by-name/boot of=/data/local/tmp/boot-backup-$(date +%Y%m%d-%H%M%S).img bs=4096"
```

把备份拉回主机并记录 SHA256：

```bash
adb pull /data/local/tmp/boot-backup-*.img ./backup/
sha256sum ./backup/boot-backup-*.img
```

不要删除备份，直到 `Normal` 验证通过。

### 2. 刷 KernelPatch boot

优先 fastboot：

```bash
adb reboot bootloader
fastboot flash boot boot_kp_sukisu2.img
fastboot reboot
```

没有 fastboot 时：

```bash
adb root
adb push boot_kp_sukisu2.img /data/local/tmp/boot_kp_sukisu2.img
adb shell "dd if=/data/local/tmp/boot_kp_sukisu2.img of=/dev/block/by-name/boot bs=4096 && sync && reboot"
```

重启后：

```bash
adb wait-for-device
adb root
adb shell "/data/adb/ksud extension list | grep kpm"
```

必须看到 `[AVAILABLE] kpm`。若没有，停止并回滚，不要继续装模块。

### 3. 安装模块与 clean policy

```bash
adb root
adb shell "mkdir -p /data/adb/kpm"
adb push modules/selinux_MAF_fork.kpm /data/adb/kpm/
adb push modules/fgetpriority.kpm /data/adb/kpm/
adb push modules/clean_policy.bin /data/adb/clean_policy.bin
adb push modules/zz_kpm_load.sh /data/adb/service.d/zz_kpm_load.sh
adb shell "chmod 644 /data/adb/clean_policy.bin /data/adb/kpm/*.kpm; chmod 755 /data/adb/service.d/zz_kpm_load.sh"
adb shell "/data/adb/ksud kpm load /data/adb/kpm/selinux_MAF_fork.kpm"
adb shell "/data/adb/ksud kpm load /data/adb/kpm/fgetpriority.kpm"
adb shell "/data/adb/ksud kpm list"
```

期望两行：

```text
selinux_MAF_fork
fgetpriority
```

### 3.1 安装 8 个 KernelSU 模块（一站式）

release zip 的 `ksu-modules/` 包含参考设备上全部 8 个已启用模块（Zygisk Next、Vector、AlwaysStrongFork、HMA-OSS Zygisk、Lineage Hide 2.5、Lineage SUS Hide、Hide Lineage Props、LiteGapps arm64/Android 17）。

PC 侧在解压后的 release 根目录执行：

```powershell
pwsh -File scripts/install-ksu-modules.ps1 -Serial <设备序列号> -Reboot
```

或把 `ksu-modules/` 整个目录推到设备 `/data/local/tmp/ksu-modules/`，在 root shell 执行：

```bash
sh /data/local/tmp/ksu-modules/install-all.sh
```

重启后核对 `/data/adb/modules` 下存在 `manifest.txt` 列出的 8 个 id；`zygisk_fusehide` 保持禁用、不在包内。

### 4. 验证

先重启以验证 `zz_kpm_load.sh` 自动加载：

```bash
adb reboot
adb wait-for-device
adb root
adb shell "/data/adb/ksud kpm list"
```

打开春秋 4.6.6，等待扫描结束。用 UI dump 验证文本：

```bash
adb shell "uiautomator dump /sdcard/scan.xml"
adb pull /sdcard/scan.xml ./scan.xml
```

必须看到 `Normal` 和 `未发现高风险`；如果仍出现 `异常检测项`，记录完整的 UI 文本、`/data/adb/ksud kpm list` 和 `dmesg | grep -iE 'selinux_hook|fgetpriority'`，然后报告，不要谎报成功。

## 失败与回滚

### 刷完 boot 黑屏/无法开机

1. 尝试进入 fastboot：
   ```bash
   adb reboot bootloader
   fastboot devices
   ```
2. 刷回备份：
   ```bash
   fastboot flash boot backup/boot-backup-YYYYMMDD-HHMMSS.img
   fastboot reboot
   ```
   仓库同时提供 `boot_stable_20261212.img` 作为已知稳定的 KernelPatch 前 boot。

### KPM 加载失败

```bash
/data/adb/ksud kpm unload selinux_MAF_fork
/data/adb/ksud kpm unload fgetpriority
/data/adb/ksud kpm load /data/adb/kpm/selinux_MAF_fork.kpm
/data/adb/ksud kpm load /data/adb/kpm/fgetpriority.kpm
dmesg | tail -100
```

若 `selinux_MAF_fork` 报 clean policy 文件找不到，确认 `/data/adb/clean_policy.bin` 存在且权限为 `644`。

### 回滚模块

```bash
adb root
adb shell "rm -f /data/adb/service.d/zz_kpm_load.sh /data/adb/kpm/selinux_MAF_fork.kpm /data/adb/kpm/fgetpriority.kpm /data/adb/clean_policy.bin"
```

8 个 KernelSU 模块的卸载：在 SukiSU Nova 管理器里逐个卸载，或执行 `/data/adb/ksud module uninstall <id>`（id 见 `ksu-modules/manifest.txt`），优先处理会改动 system/product 的 `litegapps`，然后重启。

然后刷回备份 boot 并重启。

## 维护：HMA 隐藏列表变化时

`fgetpriority.kpm` 的目标 UID 是硬编码的。如果用户修改 HMA-OSS 的隐藏列表、重装应用或应用 UID 改变，需要：

1. 在设备上查 UID：
   ```bash
   adb shell "pm list packages -U"
   ```
2. 编辑 `src/fgetpriority/fgetpriority.c` 的 `fgp_should_swap()` 中 `who == ...` 列表。
3. 用 KernelPatch 头文件和 aarch64 工具链重新编译：
   ```bash
   make KP_DIR=/path/to/KernelPatch TARGET_COMPILE=aarch64-none-elf-
   ```
4. 推送到 `/data/adb/kpm/fgetpriority.kpm` 并重新加载，再扫描确认 `Normal`。

## 约束

- 只操作 `umi`，不要跨机型。
- 不碰 `/data` 以外的分区，不执行 `fastboot erase`、`fastboot format`、`fastboot -w`。
- 不删除 `boot-backup-*.img`。
- 不修改 `boot_kp_sukisu2.img` 的签名/AVB；本流程假设 bootloader 已解锁。
- 任何步骤出现 `Normal` 之外的扫描结果，按“失败与回滚”处理并报告。
