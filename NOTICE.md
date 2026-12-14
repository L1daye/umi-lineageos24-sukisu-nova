# NOTICE

本仓库打包和修改了以下上游组件：

## selinux_MAF_fork

- Upstream: https://github.com/741afb7/selinux_maf_fork
- Version: 1.1.9.1
- License: GPL-2.0
- Local changes in `src/selinux_maf_fork/selinux_hook.c`:
  - `MAGISK_POLICY_PATH` changed to `/data/adb/clean_policy.bin`
  - `contains_magisk()` additionally matches `ksu`, `xposed`, `u:r:su`, `adbroot`
  - `after_sel_write_common()` returns `-EINVAL` for `u:r:su` / `adbroot` probe queries

## fgetpriority-kpm

- Upstream: https://github.com/diabellzee/fgetpriority-kpm
- Version: 0.0.4
- License: GPL-2.0-only
- Original upstream: https://github.com/aerath-stuff/fgetpriority
- Local changes in `src/fgetpriority/fgetpriority.c`:
  - `fgp_should_swap()` is restricted to the HMA-hidden UID list (includes FuseHide 10184 and Integrity Checker 10192); callers keep the upstream global behavior for that list
  - no diagnostic logging in the archived source

## KernelPatch / SukiSU

- KernelPatch: SukiSU branch `kpimg` (main)
- SukiSU Nova: v3.0.0 (35000-6)
- Kernel: LineageOS 24.0 / Android 17 / 4.19.325-cip136-st20-perf-g6b34d2476532

These components remain under their respective upstream licenses. The repository as a whole is distributed under GPL-3.0 (see `LICENSE`).

## KernelSU modules bundled in the release archive

`ksu-modules/` contains unmodified upstream zips for Zygisk Next 1.5.3, Vector v2.2, AlwaysStrongFork v1.0.6, HMA-OSS Zygisk oss-179, Lineage Hide 2.5, Lineage SUS Hide 1.0, Hide Lineage Props 1.0.0, and LiteGapps arm64 17.0 v5.1. Versions, authors, and licenses are listed in `ksu-modules/README.md`; LiteGapps bundles proprietary Google components.
