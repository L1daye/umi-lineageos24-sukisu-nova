# boot

本目录的两个镜像 **不提交到 git**（单个 128MB，超过 GitHub 普通文件限制），作为 GitHub Release 资产上传：

```text
boot_kp_sukisu2.img          # 当前可用 KernelPatch boot
boot_stable_20261212.img     # KernelPatch 前稳定 boot，回滚用
```

SHA256 见 release 的 `SHA256SUMS.txt`。

> `boot_kp_sukisu2.img` 是设备专用镜像；不要刷到非 `umi` 设备。
