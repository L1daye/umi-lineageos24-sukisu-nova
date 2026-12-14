# Release v1.0.0 — umi-lineageos24-sukisu-nova-first

首个归档版本：Xiaomi Mi 10（umi）+ LineageOS 24 / Android 17 + SukiSU Nova，在春秋 Native Check 4.6.6 达到 `Normal`。

## 包含

- `boot_kp_sukisu2.img`：SukiSU 分支 KernelPatch `kpimg` patch 后的 boot
- `boot_stable_20261212.img`：KernelPatch 前稳定 boot（回滚用）
- `Image-umi-lineageos24-sukisu-nova-first`：对应的裸内核镜像（49MB）
- `umi-lineageos24-sukisu-nova-first-modules-v1.0.0.zip`：
  - `selinux_MAF_fork.kpm`
  - `fgetpriority.kpm`
  - `clean_policy.bin`
  - `zz_kpm_load.sh`
  - `ksu-modules/`：8 个 KernelSU 模块 zip（Zygisk Next、Vector、AlwaysStrongFork、HMA-OSS Zygisk、Lineage Hide、Lineage SUS Hide、Hide Lineage Props、LiteGapps）+ `install-all.sh` + `manifest.txt`
  - `README.md` / `AGENTS.md` / 源码
- `SHA256SUMS.txt`

## 重新打包（2026-12-15）

- release 的 modules zip 从只含两个 KPM 的归档，扩充为**一站式模块包**：新增 `ksu-modules/`，把参考设备上全部 8 个已启用 KernelSU 模块打进去，附 `install-all.sh`（手机 root shell）与 `scripts/install-ksu-modules.ps1`（PC）。
- `fgetpriority.kpm` 保持上游的全局 app 调用行为，并把 FuseHide（UID 10184）与 Integrity Checker（UID 10192）补进 UID 列表（使用 GNU GCC 12.2.1 重新构建）。
- `tools/keybox-autorenew` 更新为按厂商筛选 keybox（默认 `Xiaomi`）。
- 同步 `tools/keybox-autorenew` 的 `install.ps1` 与 `zz_keybox_autorenew.sh` 启动器到仓库；README 增加目录、补全前置条件与 8 模块回滚说明，并修正 SELinux / fgetpriority 描述。

## 验证

- 设备：Xiaomi Mi 10（umi）
- ROM：LineageOS 24.0 / Android 17
- 内核：`4.19.325-cip136-st20-perf-g6b34d2476532`
- Root：SukiSU Nova v3.0.0 (35000-6)
- 结果：`Normal` — `未发现高风险 Root / Hook / ROM / 密钥异常`

## 注意

- boot 镜像设备专用，不要用于其他机型。
- 必须先备份原 boot。
- 如果 HMA 隐藏列表或应用 UID 变化，`fgetpriority.kpm` 需要重新生成。
