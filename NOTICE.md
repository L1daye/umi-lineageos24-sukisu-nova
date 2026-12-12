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
  - `fgp_should_swap()` is restricted to HMA-hidden UID list; not a global app-to-app filter
  - no diagnostic logging in the archived source

## KernelPatch / SukiSU

- KernelPatch: SukiSU branch `kpimg` (main)
- SukiSU Nova: v3.0.0 (35000-6)
- Kernel: LineageOS 24.0 / Android 17 / 4.19.325-cip136-st20-perf-g6b34d2476532

These components remain under their respective upstream licenses. The repository's integration scripts and documentation are provided under GPL-2.0 to match the kernel module components.
