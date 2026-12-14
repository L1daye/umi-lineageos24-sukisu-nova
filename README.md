# umi-lineageos24-sukisu-nova-first

**简体中文** | [English](README.en.md)

<img src="docs/unmaintained-notice.svg" width="820" alt="本仓库已停止维护。原因：这台 umi 已不是本人主力机，不再持续跟进。想通过所有检测软件的话，请自行 fork 本仓库继续修改。">

**目录：** [这是什么](#这是什么) · [完整性验证](#完整性验证) · [Duck Detector](#duck-detector) · [两种操作方式](#两种操作方式) · [文件结构](#文件结构) · [原理与限制](#原理与限制) · [来源与许可](#来源与许可)

**让 Xiaomi Mi 10（umi）+ LineageOS 24（Android 17）+ SukiSU Nova 在春秋 Native Check 4.6.6 里显示 `Normal`。**

这是一个**设备/ROM/SukiSU 组合专用**的归档仓库：包含归档的 KernelPatch boot、两个定制 KPM、干净 SELinux policy、开机加载脚本，以及 release 模块包里一站式打包的 8 个 KernelSU 模块。不是通用 Magisk 模块，不要直接装到别的机型。

| 春秋 Native Check 4.6.6 | SukiSU Nova 管理器 |
|---|---|
| <img src="docs/normal-result.png" width="300" alt="春秋 Native Check 4.6.6 Normal"> | <img src="docs/sukisu-manager.png" width="300" alt="SukiSU Nova 管理器"> |

```text
Device        Xiaomi Mi 10 (umi)
ROM           LineageOS 24.0 / Android 17
Kernel        4.19.325-cip136-st20-perf-g6b34d2476532
Root          SukiSU Nova v3.0.0 (35000-6)
KPM           KernelPatch main-branch kpimg, supported
Result        春秋 Native Check 4.6.6 -> Normal
              未发现高风险 Root / Hook / ROM / 密钥异常
```

## 这是什么

这套方案解决四类会被 4.6.6 命中的痕迹：

- `设备取得ROOT权限/异常模块`：通过 SukiSU Nova + KernelPatch KPM 环境，配合定制 `selinux_MAF_fork` 的 clean policy 重定向隐藏。
- `检测SELinux Policy时发现可疑问题`：使用从原厂 LineageOS stock boot 提取的干净 `policy`，过滤 `magisk / ksu / xposed / u:r:su / adbroot` 相关上下文。
- `隐藏应用列表生效 (2)`：定制 `fgetpriority` KPM，只对 HMA 隐藏列表里的一组 UID 返回 `ESRCH`，避免触发 `找到了Fgetpriority`。
- `seccomp过滤已开启`：不使用 UID 模块，改走上面的定向 fgetpriority 方案，所以不会引入这一项。

测试结果：`Normal`，异常检测项 0。

## 完整性验证

同一套环境下 Play Integrity 也全部通过，Play 商店的「Play 保护机制认证」显示**设备已通过认证**：

| Play 保护机制认证 | Play Integrity API Checker |
|---|---|
| <img src="docs/play-store-certified.png" width="300" alt="Play 商店显示设备已通过认证"> | <img src="docs/play-integrity-strong.jpg" width="300" alt="BASIC / DEVICE / STRONG 三项全部通过"> |

```text
MEETS_BASIC_INTEGRITY    ✅
MEETS_DEVICE_INTEGRITY   ✅
MEETS_STRONG_INTEGRITY   ✅
Play 保护机制认证        设备已通过认证
```

这一项不是春秋检测的一部分，但它是同一套隐藏方案（SukiSU Nova + KernelPatch KPM + SUSFS + keybox 伪装）在 Google 侧的旁证：设备没有被判定为未认证或环境异常。

> 截图环境另装了 LiteGapps（GMS / GSF / Play 商店）和 Play Integrity API Checker；keybox 由 AlwaysStrongFork 提供，并配了走本地代理的自动续期脚本，避免 keybox 被吊销后 DEVICE / STRONG 掉红。

### keybox 失效时怎么办

Play Integrity 的 DEVICE / STRONG 靠 keybox 签发证明链。keybox 一旦被 Google 吊销，表现是 BASIC 仍绿、DEVICE 和 STRONG 变红，AlwaysStrongFork 里显示 `Keybox invalid; device verdict unknown`。这套环境上有两个坑，仓库里的 [`tools/keybox-autorenew`](tools/keybox-autorenew/) 就是为它们准备的：

1. **水印破坏解析**：keybox 发行方会在 `</Certificate>` 和 `<Certificate>` 之间插一行裸文本（例如 `ZXZva2Vycg`）。TrickyStore 的 `keybox_validate.awk` 只接受标签和 PEM，遇到裸文本直接判 `incomplete`，整个 keybox 被拒。
2. **直连拉不到新 keybox**：模块自带的 `auto_repair` 直连 `https://evoker.qzz.io/key`，在只有代理能出网的环境里必然超时，`repair_status` 停在 `no-complete-local-copy`，坏了就再也修不回来。

脚本先读 `keys.json`，按 `KEYBOX_BRAND`（默认 `Xiaomi`）挑同厂商、strong、未吊销、到期最晚的 keybox，拉不到再退回 `/key`；然后走本地代理拉取 → base64 解码 → 逐行剥离 PEM 之外的裸文本 → 用模块自带校验器验完整性 → `keybox_manage.sh install ... custom` 原子替换并刷新 `keybox.xml.good` → 通知 TEESimulator 重载。

```powershell
cd tools/keybox-autorenew
.\install.ps1 -Action install     # 推送主脚本与 service.d 启动器，并立即跑一次
.\install.ps1 -Action check       # 看当前 keybox 与代理状态
.\install.ps1 -Action once        # 立刻刷新
.\install.ps1 -Action logs        # 续期日志
```

主脚本装到 `/data/adb/keybox-autorenew/keybox-autorenew.sh`，启动器装到 `/data/adb/service.d/zz_keybox_autorenew.sh`；部署后开机 90 秒起常驻，每 6 小时刷新一次，失败（如 Clash 未开）每 10 分钟重试。同时把模块配置改成 `custom_keybox=1`、`auto_keybox=0`，关掉那条注定失败的直连拉取，改由脚本接管。回滚只要把 `keybox.xml.prev` 覆盖回 `keybox.xml`。

判断新 keybox 是否被吊销（PC 侧，不依赖 checker 应用）：

```powershell
$j = Invoke-RestMethod 'https://android.googleapis.com/attestation/status'
# 用 openssl 取 keybox 里每张证书的 serial，再查 $j.entries['<serial>']
```

细节与排障见 [tools/keybox-autorenew/README.md](tools/keybox-autorenew/README.md)。

## Duck Detector

用 [Duck Detector](https://github.com/eltavine/Duck-Detector-Refactoring) nightly `2026.12.13-81a0646cee78 (Build 1179)` 实测：**不是全绿**，结果是 **3 项 DANGER / 3 项 WARNING / 21 项 READY**。下面的截图带 App 自带的防扩散水印：

<img src="docs/duck-detector.png" width="300" alt="Duck Detector 仪表盘：3 danger / 3 warning / 21 ready">

三项 DANGER：

| 卡片 | 实测结论 | 原因 |
|---|---|---|
| Native Root | `KernelSU timing anomaly detected` | `kernelSuSyscallTiming` 对 `faccessat(48)` / `fchownat(54)` 做 CNTVCT 排序探针。这是统计计时，不同扫描在 `2114/10000`（Below threshold）到 `7377–9615/10000`（阈值 >7000）之间波动；报告本身也注明计时不能单独证明 KernelSU 身份。 |
| SELinux | `Enforcing with privileged contexts recognized through a socket` | 只有 `u:r:adbroot:s0` 被 Netlink socket relabel 与 app_zygote 写 `attr/current` 认出；`u:r:ksu:s0`、`u:object_r:ksu_file:s0`、`u:r:magisk:s0` 均返回 `EINVAL`。`adbroot` 是 LineageOS 策略自带的 domain。 |
| System Properties | `1 high-risk property or coherence signal(s)` | `Build.VBMETA_PUBLIC_KEY_DIGEST="unknown"` 与 native/mapped 属性 `ro.boot.vbmeta.public_key_digest=a294bd5e97ef…0754e` 不一致：Java 层 `Build` 常量在 zygote 启动时就已缓存，早于该属性写入。 |

其余重点结果：

- `Dangerous Apps` 的 `getpriority UID visibility` 为 **Consistent in evaluated scope**（fgetpriority 已补入 `10184` / `10192`，并调整 HMA-OSS 对 Duck Detector 的隐藏范围）。
- `TEE`、`Root Managers`、`Bootloader`、`Zygisk`、`LSPosed`、`Mount`、`Play Integrity Fix`、`Kernel Check`、`ART Runtime`、`Custom ROM` 为 **CLEAR**；TEE 中 RKP manufacturer 已是 `Xiaomi` 匹配。
- `ADB Runtime`、`Memory`、`Network Risk` 为 WARNING；`Virtualization` 为 INFO（Danger / Review / Host 均为 0，`reduced coverage` 仅因 4.19 内核不支持 sacrificial syscall pack 探针）。

### 三项 DANGER 的解决方向（fork 后自行验证）

下面三条都没有纳入当前 release，也没有在参考设备上验证；仓库已停止维护，这里只记录可尝试的路线。动手前先备份 boot 与 `/data/adb`，每次只改一层，重启后重跑 Duck Detector。

1. **System Properties（优先尝试，风险最低）**
   - 目标：让 `ro.boot.vbmeta.public_key_digest` 在 zygote 启动前就有值，使 `Build.VBMETA_PUBLIC_KEY_DIGEST` 不再是 `unknown`。
   - 做法：先在目标机上读出当前真实值：`adb shell getprop ro.boot.vbmeta.public_key_digest`（参考机是 `a294bd5e97ef232f82e39191ad612d9a7559a6253ed60b43449a3e012c30754e`）。把下面一行加到已有的 `hide_lineage_props` 的 `post-fs-data.sh`（它本来就在 zygote 之前运行），或新建可执行的 `/data/adb/post-fs-data.d/zz-vbmeta-digest.sh`：

     ```sh
     #!/system/bin/sh
     /data/adb/ksud resetprop -n ro.boot.vbmeta.public_key_digest a294bd5e97ef232f82e39191ad612d9a7559a6253ed60b43449a3e012c30754e
     ```

     把值换成目标机自己的值。另一条路是查出是哪个 init/模块在 zygote 之后写入该属性，再把写入提前。
   - 验证：重启后 Duck 的 System Properties 应变为 CLEAR；如果 `resetprop` 写不进去或 `ro.boot.*` 又被 init 覆盖，就需要改 boot/init 阶段。不要写错值，否则会破坏 Build 与实际 keybox/attestation 的一致性。

2. **SELinux（能修，但要改 policy 或扩展 KPM，风险高）**
   - 目标：让 `u:r:adbroot:s0` 也像 `u:r:ksu:s0` 一样被两个探针判为无效（EINVAL）。
   - 方案 A：改 `clean_policy.bin`。从 LineageOS sepolicy 源码重新生成 policy，移除或改名 `adbroot` domain，或让它对 app_zygote / NETLINK_SELINUX relabel 不可见，重新编译并替换 `clean_policy.bin`（必要时同步改 `selinux_MAF_fork` 里的相关过滤）。注意：如果实际策略也删掉 `adbroot`，`adb root` 会失效；只改查询用的 clean policy 是否能保留 `adb root` 需要自行验证。
   - 方案 B：扩展 `selinux_MAF_fork`。在 KPM 里补 hook：NETLINK_SELINUX socket relabel 路径（`attr/sockcreate` 写入）与 app_zygote 的 `attr/current` 写路径，对 `u:r:adbroot:s0` 返回 `-EINVAL`。现有的 `after_sel_write_common()` 只覆盖部分 query，管不到 Duck 的这两条路径。
   - 风险：改坏 SELinux 可能影响开机、`adb root` 或 KPM 本身；务必备份原 boot 与 `clean_policy.bin`。

3. **Native Root（最难稳定清零）**
   - 目标：消除 `faccessat(48)` / `fchownat(54)` 的 `CNTVCT_EL0` 排序偏差（`>7000/10000` 报异常）。
   - 这是 SukiSU/KernelPatch 内核 hook 的统计时序特征，与 `fgetpriority.kpm` 无关。要根治需要改 SukiSU 内核源码里这两个 syscall 的 hook/路径，让两边的固定开销接近，然后重新编译内核、重新 patch boot，再验证 KPM / SUSFS / keybox / 春秋 / Play Integrity。也可以另写 KPM 对这两个 syscall 做延迟补偿，但实现复杂且可能引入新特征。
   - 不想动内核时只能多跑几次碰运气：同一内核、同一 KPM 实测出现过 `2114/10000`（Below threshold）与 `7377`、`9615/10000`（异常）。不要为了这个去执行 `ksud susfs set-priority-uid-filter` 之类命令，之前在本机会内核 panic。

以上方案按风险从低到高排列（System Properties → SELinux → Native Root），均属于 fork 后的研究方向；本仓库停止维护，不再提供验证或支持。

## 两种操作方式

### 方式 A：用户手动刷入

适合能自己操作 adb/fastboot 的用户。以下命令都在解压后的 release 根目录执行；`boot/` 与 `ksu-modules/` 下的镜像和 zip 只随 release 分发，不在 git 仓库里。

#### 0. 准备

- 已解锁 bootloader 的 Mi 10（`umi`）
- LineageOS 24 / Android 17
- SukiSU Nova 已安装并能 `adb root`
- 主机已安装 `adb`、`fastboot`；Windows 下运行 `.ps1` 脚本需要 PowerShell 7（`pwsh`）
- 手机端运行一键脚本需要 root shell（Termux `su` 或 adb root shell）
- 能从 release 下载 `boot_kp_sukisu2.img`、`boot_stable_20261212.img` 和 `umi-lineageos24-sukisu-nova-first-modules-v1.0.0.zip`

#### 1. 备份当前 boot（必须先做）

```bash
adb root
adb shell "dd if=/dev/block/by-name/boot of=/data/local/tmp/boot-backup.img bs=4096"
adb pull /data/local/tmp/boot-backup.img ./boot-backup.img
```

确认设备里有 `ksud`：

```bash
adb shell "/data/adb/ksud --version || /data/adb/ksud -V"
```

#### 2. 刷入 KernelPatch boot

有 fastboot 时：

```bash
adb reboot bootloader
fastboot flash boot boot_kp_sukisu2.img
fastboot reboot
```

没有 fastboot 时，用 SukiSU/root shell：

```bash
adb root
adb push boot_kp_sukisu2.img /data/local/tmp/boot_kp_sukisu2.img
adb shell "dd if=/data/local/tmp/boot_kp_sukisu2.img of=/dev/block/by-name/boot bs=4096 && sync && reboot"
```

重启后确认：

```bash
adb wait-for-device
adb root
adb shell "/data/adb/ksud extension list | grep kpm"
# 期望包含：[AVAILABLE] kpm
```

#### 3. 安装两个 KPM 与 clean policy

解压 release 里的 modules zip，然后：

```bash
adb root
adb shell "mkdir -p /data/adb/kpm"
adb push modules/selinux_MAF_fork.kpm /data/adb/kpm/
adb push modules/fgetpriority.kpm /data/adb/kpm/
adb push modules/clean_policy.bin /data/adb/clean_policy.bin
adb push modules/zz_kpm_load.sh /data/adb/service.d/zz_kpm_load.sh
adb shell "chmod 644 /data/adb/clean_policy.bin /data/adb/kpm/*.kpm; chmod 755 /data/adb/service.d/zz_kpm_load.sh"
```

加载：

```bash
adb shell "/data/adb/ksud kpm load /data/adb/kpm/selinux_MAF_fork.kpm"
adb shell "/data/adb/ksud kpm load /data/adb/kpm/fgetpriority.kpm"
adb shell "/data/adb/ksud kpm list"
# 期望两行：selinux_MAF_fork / fgetpriority
```

#### 3.1 八个 KernelSU 模块（一站式）

release zip 里的 `ksu-modules/` 已经打进了参考设备上全部 8 个已启用模块：Zygisk Next、Vector、AlwaysStrongFork、HMA-OSS Zygisk、Lineage Hide 2.5、Lineage SUS Hide、Hide Lineage Props、LiteGapps（arm64 / Android 17）。这 8 个 zip 总体积约 140 MB，不打进 git，只随 release zip 分发；解压后任选一种方式一次装完：

```bash
# 手机 root shell / Termux su
sh ksu-modules/install-all.sh
# 或 PC
pwsh -File scripts/install-ksu-modules.ps1 -Reboot
```

也可以在 SukiSU Nova 管理器里逐个刷 `ksu-modules/*.zip`。每个模块的版本、sha256、安装顺序见 `ksu-modules/README.md` 与 `ksu-modules/manifest.txt`。参考设备上处于禁用状态的 `zygisk_fusehide` 没有打进来。

重启后可在 SukiSU Nova 的模块页对照 `ksu-modules/manifest.txt` 里的 8 个 id 核对是否都装上。

#### 4. 验证

重启一次，让 `zz_kpm_load.sh` 自动加载：

```bash
adb reboot
```

打开春秋 4.6.6，点扫描，期望：

```text
Normal
未发现高风险 Root / Hook / ROM / 密钥异常
```

验证记录（2026-12-15）：使用本仓库 release 的 boot 与 `modules/fgetpriority.kpm`（sha256 `874e181f17b9499d543bf14182b6a4fa3651bf91b70ff09111e90da42238d1ff`）在参考设备复测，春秋 4.6.6 返回 `Normal`（异常检测项 0）。

#### 5. 回滚

刷回 `boot_stable_20261212.img`（这是 KernelPatch 前的稳定 boot）：

```bash
adb reboot bootloader
fastboot flash boot boot_stable_20261212.img
fastboot reboot
```

如果不用 fastboot，按第 2 步的 `dd` 方式刷回。必要时删除：

```bash
adb root
adb shell "rm -f /data/adb/service.d/zz_kpm_load.sh /data/adb/kpm/selinux_MAF_fork.kpm /data/adb/kpm/fgetpriority.kpm /data/adb/clean_policy.bin"
```

8 个 KernelSU 模块也要回滚：在 SukiSU Nova 管理器里逐个卸载 `ksu-modules/` 对应的模块（或执行 `/data/adb/ksud module uninstall <id>`，id 见 `manifest.txt`），尤其是会改动 system/product 的 `litegapps`，全部卸载或禁用后再重启核对。

### 方式 B：交给 Agent 操作

把仓库和 release 资产交给一个能执行 adb/fastboot 的 Agent，并要求它先读：

- [AGENTS.md](AGENTS.md) — Agent 的入口与安全边界
- [docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md) — 完整命令、检查点和失败处理

最短提示词：

```text
读取这个仓库的 AGENTS.md 和 docs/AGENT-OPERATIONS.md。
先确认设备是 Xiaomi Mi 10 / umi / LineageOS 24 / Android 17，并备份 boot。
按文档刷入 boot_kp_sukisu2.img，安装两个 KPM 和 clean_policy.bin，
解压 release 的 ksu-modules 并执行 install-all.sh（或 scripts/install-ksu-modules.ps1）装齐 8 个 KernelSU 模块，
验证 /data/adb/ksud kpm list 同时包含 selinux_MAF_fork 和 fgetpriority，
最后打开春秋 4.6.6 扫描，只有看到 Normal 才算完成。
```

Agent 也可以用仓库脚本：

```powershell
pwsh -File scripts/agent-install.ps1 -Serial <设备序列号> -BootImage <boot_kp_sukisu2.img 路径>
```

脚本会做设备型号检查、boot 备份、模块推送、KPM 加载和基本验证；它不会替你确认“这是不是你的设备”，执行前请确认序列号。

## 文件结构

```text
.
├─ README.md
├─ README.en.md
├─ KERNEL.md
├─ AGENTS.md
├─ GITHUB_PUBLISH.md
├─ RELEASE_CHECKLIST.md
├─ release/
│  ├─ RELEASE_NOTES.md
│  └─ SHA256SUMS.txt
├─ docs/
│  ├─ AGENT-OPERATIONS.md
│  ├─ normal-result.png
│  ├─ sukisu-manager.png
│  ├─ play-store-certified.png
│  ├─ play-integrity-strong.jpg
│  ├─ duck-detector.png
│  ├─ unmaintained-notice.svg
│  └─ unmaintained-notice-en.svg
├─ modules/
│  ├─ selinux_MAF_fork.kpm
│  ├─ fgetpriority.kpm
│  ├─ clean_policy.bin
│  └─ zz_kpm_load.sh
├─ ksu-modules/                 # zip 只在 release zip 中（不进 git）；脚本/manifest 在 git 中
│  ├─ 01-zygisksu-1.5.3.zip
│  ├─ 02-zygisk_vector-v2.2.zip
│  ├─ 03-tricky_store-v1.0.6.zip
│  ├─ 04-hma_oss_zygisk-oss-179.zip
│  ├─ 05-lineage_hide-2.5.zip
│  ├─ 06-lineage_sus_hide-1.0.zip
│  ├─ 07-hide_lineage_props-1.0.0.zip
│  ├─ 08-litegapps-arm64-17.0-v5.1.zip
│  ├─ install-all.sh
│  ├─ manifest.txt
│  └─ README.md
├─ boot/
│  ├─ README.md
│  ├─ boot_kp_sukisu2.img       # release asset，不放进 git（>100MB）
│  └─ boot_stable_20261212.img  # 回滚 boot，release asset
├─ src/
│  ├─ selinux_maf_fork/
│  └─ fgetpriority/
├─ tools/
│  └─ keybox-autorenew/
│     ├─ keybox-autorenew.sh
│     ├─ zz_keybox_autorenew.sh
│     ├─ install.ps1
│     └─ README.md
└─ scripts/
   ├─ agent-install.ps1
   ├─ install-ksu-modules.ps1
   └─ verify.ps1
```

根目录另有 `VERSION`、`RELEASE_NOTES.md`、`NOTICE.md`、`LICENSE`、`LICENSE.selinux_MAF_fork`、`LICENSE.fgetpriority`、`.gitignore`、`.gitattributes`。

## 原理与限制

**boot 层**：`boot_kp_sukisu2.img` 是稳定 boot 用 SukiSU main 分支的 `kpimg` patch 后的镜像，KernelPatch 的 KPM 扩展才会从 `NOT_SUPPORTED` 变为 `[AVAILABLE]`。不要用 bmax121 的通用 `kpimg` 替代，那个版本没有 SukiSU 的 KPM supercall。

**SELinux 层**：`clean_policy.bin` 来自原厂 LineageOS stock boot（未加载 SukiSU policy 时）的 `/sys/fs/selinux/policy`。`selinux_MAF_fork.kpm` 用它做 policydb redirect；`contains_magisk()` 把含 `magisk` / `ksu` / `xposed` / `u:r:su` / `adbroot` 的上下文纳入过滤，`after_sel_write_common()` 对 `u:r:su`、`adbroot` 的探针查询返回 `-EINVAL`。

**隐藏应用层**：`fgetpriority.kpm` 对 HMA 当前隐藏列表里的 UID 返回 `ESRCH`，其它 UID 不受影响。当前硬编码 UID 集合对应本机 HMA 配置（SukiSU Nova、InxLocker、HMA-OSS、InstallerX、Vector、FuseHide、Integrity Checker 及部分 LineageOS 系统应用等），包含后来补充的 `10184`（FuseHide）与 `10192`（Integrity Checker）。如果重装应用、改 HMA 隐藏列表或系统升级导致 UID 变化，需要重新生成 KPM；`src/fgetpriority/fgetpriority.c` 的 `fgp_should_swap()` 就是 UID 列表。

**限制**：

- 仅测试于 `umi` / LineageOS 24.0 / Android 17 / 4.19.325 内核。
- boot 镜像是设备专用，不要跨机型。
- 依赖 SukiSU Nova 的 KPM 支持；普通 Magisk/KernelSU 版本可能不工作。
- 如果 HMA 配置变化，`隐藏应用列表生效 (2)` 可能回来，按上文重新生成 `fgetpriority.kpm`。
- 8 个 KernelSU 模块和 `fgetpriority` 的 UID 列表按参考设备（`umi` / Android 17 / arm64）验证；不要直接全量刷到别的 Android 版本或机型。
- 不要在执行前删除 `boot-backup.img`；这是你的回滚点。

## 来源与许可

- 本仓库整体按 GPL-3.0 分发，见 [LICENSE](LICENSE)。
- `selinux_MAF_fork`：基于 `741afb7/selinux_maf_fork` v1.1.9.1，按其 GPL-2.0 许可分发，见 [LICENSE.selinux_MAF_fork](LICENSE.selinux_MAF_fork)；本仓库包含为 clean policy / ksu / xposed / su / adbroot 过滤做的本地修改。
- `fgetpriority-kpm`：基于 `diabellzee/fgetpriority-kpm` 0.0.4（上游 `aerath-stuff/fgetpriority`），GPL-2.0-only，见 [LICENSE.fgetpriority](LICENSE.fgetpriority)。
- release 的 `ksu-modules/` 打包的是上游原始模块：Zygisk Next、Vector、AlwaysStrongFork、HMA-OSS Zygisk、Lineage Hide 2.5、Lineage SUS Hide、Hide Lineage Props、LiteGapps；版本、作者与许可见 [ksu-modules/README.md](ksu-modules/README.md)。LiteGapps 内含 Google 专有组件，版权归 Google。
- KernelPatch：SukiSU 分支 `kpimg`；SukiSU Nova 版权归其作者。
- LineageOS / Android 是各自权利人商标；本项目与小米、LineageOS、SukiSU 官方无隶属关系。

问题反馈：欢迎在 [GitHub Issues](https://github.com/L1daye/umi-lineageos24-sukisu-nova/issues) 提交。
