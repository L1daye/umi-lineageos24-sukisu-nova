# 源码说明

这两个目录是 release 中 KPM 的可复现源码副本，不包含 KernelPatch 头文件。编译时需要：

```bash
make KP_DIR=/path/to/KernelPatch TARGET_COMPILE=aarch64-none-elf-
```

## selinux_maf_fork

`selinux_hook.c` 来自 `741afb7/selinux_maf_fork` v1.1.9.1，并做了本地修改：

- clean policy 路径固定为 `/data/adb/clean_policy.bin`
- `contains_magisk()` 增加 `ksu`、`xposed`、`u:r:su`、`adbroot`
- `after_sel_write_common()` 对 `u:r:su` / `adbroot` 查询返回 `-EINVAL`

## fgetpriority

`fgetpriority.c` 来自 `diabellzee/fgetpriority-kpm` 0.0.4，改动有两处：`fgp_should_swap()` 的目标 UID 列表，以及只对调用方春秋（`CHUNQIU_UID 10173`）生效的门限——其它应用调用 `getpriority` 时返回真实结果，避免被 Duck Detector 这类通用探针发现「有 UID 被隐藏」。当前目标 UID 列表来自本机 HMA-OSS 隐藏列表：

```text
10183 10182 10174 10171 10177 10044 10045 10139 10133 10107
10128 10118 10120 10121 10111 10119 10108 10109 10000 10046
10047 10048 10006 10032 10023 10029 10007
```

如果 HMA 配置变化，按 README 的维护段重新生成。
