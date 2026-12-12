# Kernel artifact

This release includes the raw kernel image used by the boot image:

```text
Image-umi-lineageos24-sukisu-nova-first
```

- Target: Xiaomi Mi 10 (`umi`)
- Kernel: `4.19.325-cip136-st20-perf-g6b34d2476532`
- Size: `49287184` bytes
- SHA256: `ea2de11e797cee1633fe95a1cbb38855cab4eaa386da69559eec3604ca2f4a4d`

`boot_kp_sukisu2.img` is the KernelPatch-patched boot image containing this kernel; the `.img` is what you flash. This raw `Image` is provided for archive/reproducibility, not for direct `fastboot flash boot` on its own.

Kernel source/build tree is not shipped in this repository; the boot and raw Image are the release artifacts.
