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
  - `README.md` / `AGENTS.md` / 源码
- `SHA256SUMS.txt`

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
