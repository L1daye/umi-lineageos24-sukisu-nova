# ksu-modules — 8 个 KernelSU 模块一站式安装包

这里放了让 `umi + LineageOS 24 + SukiSU Nova` 环境完整的 **8 个已启用模块**，全部是上游原始模块 zip，可直接在 SukiSU Nova 管理器的「模块 → 安装」里刷入，也可以一次性批量安装。

> 8 个 zip 总体积约 140 MB（其中 LiteGapps 单独就 116 MB，超过 GitHub 单文件 100 MB 限制），所以它们**不打进 git**，只随 release 的 `umi-lineageos24-sukisu-nova-first-modules-v1.0.0.zip` 一起分发；本目录在 git 里只跟踪 README、manifest 和安装脚本。

| # | 文件 | 模块 ID | 版本 | 作用 |
|---|---|---|---|---|
| 01 | `01-zygisksu-1.5.3.zip` | `zygisksu` | 1.5.3 | Zygisk Next，提供 Zygisk 运行时 |
| 02 | `02-zygisk_vector-v2.2.zip` | `zygisk_vector` | v2.2 | Vector（Xposed 兼容框架），依赖 Zygisk |
| 03 | `03-tricky_store-v1.0.6.zip` | `tricky_store` | v1.0.6 | AlwaysStrongFork，TEE/keybox 证明链 |
| 04 | `04-hma_oss_zygisk-oss-179.zip` | `hma_oss_zygisk` | oss-179 | HMA-OSS Zygisk，隐藏应用列表 |
| 05 | `05-lineage_hide-2.5.zip` | `lineage_hide` | 2.5 | 对目标应用隐藏 LineageOS 特征（配合 SUSFS） |
| 06 | `06-lineage_sus_hide-1.0.zip` | `lineage_sus_hide` | 1.0 | 用 SUSFS sus_path 隐藏 LineageOS 平台资源 APK |
| 07 | `07-hide_lineage_props-1.0.0.zip` | `hide_lineage_props` | 1.0.0 | 清理 lineage/userdebug/dev-keys 等属性 |
| 08 | `08-litegapps-arm64-17.0-v5.1.zip` | `litegapps` | v5.1 | LiteGapps arm64 / Android 17（GMS + GSF + Play 商店） |

> 参考设备上还有一个 `zygisk_fusehide`（Zygisk - FuseHide，v1.196），处于**禁用**状态，因此没有打进来；需要的话单独装。
> 这些模块都是按 `umi` / Android 17 / arm64 验证的，别直接搬到别的机型或别的 Android 版本。

## 三种安装方式

### 1. SukiSU Nova 管理器逐个刷

把整个压缩包解压到手机存储，打开 SukiSU Nova → 模块 → 安装 → 从文件选择 `ksu-modules/*.zip`。8 个都装上后重启。

### 2. 手机端一条命令批量装（root shell / Termux `su`）

```sh
sh ksu-modules/install-all.sh
```

脚本按 01→08 顺序调用 `/data/adb/ksud module install`，全部完成后提示重启。可以传目录参数指定 zip 所在位置。

### 3. PC 端一条命令批量装

```powershell
pwsh -File scripts/install-ksu-modules.ps1
```

脚本会检查设备是 `umi` / Android 17 / LineageOS 24，把 8 个 zip 推到 `/data/local/tmp/ksu-modules/`，逐个 `ksud module install`，最后可选 `-Reboot` 重启。参数：`-Serial <设备序列号>`、`-Adb <adb.exe>`、`-Reboot`。

## 安装顺序与依赖

- 先装 `zygisksu`（Zygisk Next），再装依赖 Zygisk 的 `zygisk_vector`、`hma_oss_zygisk`、`lineage_hide`、`tricky_store`。
- `lineage_hide` 与 `lineage_sus_hide` 配合 SUSFS 使用（内核需带 SUSFS，本仓库的 boot 已带 v2.4.0）。
- `tricky_store`（AlwaysStrongFork）的 keybox 不在这里，装好后用 [`tools/keybox-autorenew`](../tools/keybox-autorenew/) 配置自动续期。
- `litegapps` 是给 Android 17 arm64 的，直接批量刷入时会走它的官方安装脚本，耗时比其它模块长。

## 校验

`manifest.txt` 里记录了每个文件的 sha256，装之前可以核对。全部 8 个文件的 sha256 也一并列在 release 的 `SHA256SUMS.txt` 里。

## 来源与许可

全部为上游原始模块 zip，未做任何修改：

- Zygisk Next 1.5.3 — LSPosed Developers
- Vector v2.2 — JingMatrix
- AlwaysStrongFork v1.0.6 — @SUKISU_ULTR4 / Evokerr / JingMatrix / Enginex0 / osm0sis / KOWX712
- HMA-OSS Zygisk oss-179 — frknkrc44
- Lineage Hide 2.5 — GitHub@3515615107（GPL-3.0）
- Lineage SUS Hide 1.0 / Hide Lineage Props 1.0.0 — 本地模块（SuspectWorkers）
- LiteGapps arm64 17.0 v5.1 — wahyu6070（LiteGapps Open Source Project）

GApps 内含 Google 专有组件，版权归 Google；仅用于在自有机型上补齐 GMS 环境。各模块的许可与作者信息以各自 `module.prop` / 上游仓库为准。
