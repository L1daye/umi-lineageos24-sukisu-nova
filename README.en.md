# umi-lineageos24-sukisu-nova-first

<img src="docs/unmaintained-notice-en.svg" width="820" alt="This repository is no longer maintained. Reason: this umi is no longer my daily driver, so I am not following up on it. If you want to pass every detection tool, fork this repository and continue the work yourself.">

**Make a Xiaomi Mi 10 (umi) on LineageOS 24 / Android 17 with SukiSU Nova show `Normal` in 春秋 Native Check 4.6.6.**

This is a device/ROM/SukiSU-specific archive: it contains an archived KernelPatch boot image, two custom KPMs, a clean SELinux policy, a boot-time loader, and an all-in-one bundle of the eight KernelSU modules inside the release archive. It is not a universal Magisk module; do not flash it to another device.

| 春秋 Native Check 4.6.6 | SukiSU Nova Manager |
|---|---|
| <img src="docs/normal-result.png" width="300" alt="春秋 Native Check 4.6.6 Normal"> | <img src="docs/sukisu-manager.png" width="300" alt="SukiSU Nova Manager"> |

```text
Device        Xiaomi Mi 10 (umi)
ROM           LineageOS 24.0 / Android 17
Kernel        4.19.325-cip136-st20-perf-g6b34d2476532
Root          SukiSU Nova v3.0.0 (35000-6)
KPM           KernelPatch main-branch kpimg, supported
Result        春秋 Native Check 4.6.6 -> Normal
              No high-risk Root / Hook / ROM / key anomaly
```

## What it solves

- `设备取得ROOT权限/异常模块` (root / abnormal module): clean-policy redirect through the custom `selinux_MAF_fork` KPM.
- `检测SELinux Policy时发现可疑问题` (suspicious SELinux policy): uses a policy captured from the stock LineageOS boot and filters `magisk / ksu / xposed / u:r:su / adbroot` contexts.
- `隐藏应用列表生效 (2)` (hidden app list): a custom `fgetpriority` KPM returns `ESRCH` only for the UIDs hidden by HMA, avoiding the `找到了Fgetpriority` probe.
- `seccomp过滤已开启` (seccomp filtering): this solution does not use a UID/seccomp module, so that detection stays clean.

## Play Integrity

The same setup also passes Play Integrity, and the Play Store's *Play Protect certification* page reports **Device is certified**:

| Play Protect certification | Play Integrity API Checker |
|---|---|
| <img src="docs/play-store-certified.png" width="300" alt="Play Store shows device is certified"> | <img src="docs/play-integrity-strong.jpg" width="300" alt="BASIC / DEVICE / STRONG all pass"> |

```text
MEETS_BASIC_INTEGRITY    PASS
MEETS_DEVICE_INTEGRITY   PASS
MEETS_STRONG_INTEGRITY   PASS
Play Protect             Device is certified
```

This is not part of the 春秋 scan. It is a Google-side cross-check that the same hiding stack (SukiSU Nova + KernelPatch KPM + SUSFS + keybox spoofing) does not read as an uncertified or tampered device.

> The screenshot environment additionally runs LiteGapps (GMS / GSF / Play Store) and Play Integrity API Checker. The keybox comes from AlwaysStrongFork, with an auto-renewal script that fetches through a local proxy so a revoked keybox cannot silently turn DEVICE / STRONG red.

### When the keybox dies

Play Integrity's DEVICE / STRONG verdicts are signed by a keybox. Once Google revokes it, BASIC stays green while DEVICE and STRONG turn red, and AlwaysStrongFork reports `Keybox invalid; device verdict unknown`. Two traps exist on this setup, and [`tools/keybox-autorenew`](tools/keybox-autorenew/) exists for them:

1. **A watermark breaks parsing.** The keybox distributor inserts a bare text line (for example `ZXZva2Vycg`) between `</Certificate>` and `<Certificate>`. TrickyStore's `keybox_validate.awk` accepts only tags and PEM blocks, so the bare text makes the whole keybox `incomplete` and it gets rejected.
2. **Direct fetch never works.** The module's `auto_repair` connects straight to `https://evoker.qzz.io/key`, which times out in any environment where only the proxy has egress. `repair_status` sticks at `no-complete-local-copy`, so a broken keybox never recovers.

The script reads `keys.json`, picks the newest same-manufacturer strong non-revoked keybox for `KEYBOX_BRAND` (default `Xiaomi`) and falls back to `/key` if none is found; then it fetches through the local proxy, base64-decodes, strips bare text outside PEM blocks, validates with the module's own checker, installs atomically via `keybox_manage.sh install ... custom` (which also refreshes `keybox.xml.good`), then notifies TEESimulator to reload.

```powershell
cd tools/keybox-autorenew
.\install.ps1 -Action install     # push main script + service.d launcher, run once
.\install.ps1 -Action check       # keybox and proxy status
.\install.ps1 -Action once        # refresh now
.\install.ps1 -Action logs        # renewal log
```

The main script is installed at `/data/adb/keybox-autorenew/keybox-autorenew.sh` and the launcher at `/data/adb/service.d/zz_keybox_autorenew.sh`. After deployment it runs 90 seconds after boot, refreshes every 6 hours, and retries every 10 minutes on failure (for example when Clash is off). It also sets `custom_keybox=1` and `auto_keybox=0`, disabling the doomed direct fetch and letting the script own the keybox. To roll back, copy `keybox.xml.prev` over `keybox.xml`.

Check a keybox for revocation on the PC, without the checker app:

```powershell
$j = Invoke-RestMethod 'https://android.googleapis.com/attestation/status'
# extract each certificate serial with openssl, then look up $j.entries['<serial>']
```

Details and troubleshooting: [tools/keybox-autorenew/README.md](tools/keybox-autorenew/README.md).

## Duck Detector

Tested with [Duck Detector](https://github.com/eltavine/Duck-Detector-Refactoring) nightly `2026.12.13-81a0646cee78 (Build 1179)`: **not all green** — **3 DANGER / 3 WARNING / 21 READY**. The screenshot carries the app's built-in anti-leak watermark:

<img src="docs/duck-detector.png" width="300" alt="Duck Detector dashboard: 3 danger / 3 warning / 21 ready">

The three DANGER cards:

| Card | Verdict | Why |
|---|---|---|
| Native Root | `KernelSU timing anomaly detected` | The `kernelSuSyscallTiming` probe ranks CNTVCT timings of `faccessat(48)` versus `fchownat(54)`. This is statistical timing: scans fluctuated from `2114/10000` (Below threshold) to `7377–9615/10000` (threshold >7000). The report itself notes timing alone cannot establish KernelSU identity. |
| SELinux | `Enforcing with privileged contexts recognized through a socket` | Only `u:r:adbroot:s0` is recognized via Netlink socket relabel and app_zygote `attr/current` writes; `u:r:ksu:s0`, `u:object_r:ksu_file:s0`, and `u:r:magisk:s0` all return `EINVAL`. `adbroot` is a domain shipped in LineageOS policy. |
| System Properties | `1 high-risk property or coherence signal(s)` | `Build.VBMETA_PUBLIC_KEY_DIGEST="unknown"` disagrees with the native/mapped property `ro.boot.vbmeta.public_key_digest=a294bd5e97ef…0754e`: the Java `Build` constant is cached when zygote starts, before the property is populated. |

Other notable results:

- `Dangerous Apps`: `getpriority UID visibility` is **Consistent in evaluated scope** (the fgetpriority UID list now includes `10184` / `10192`, and HMA-OSS hiding for Duck Detector was adjusted).
- `TEE`, `Root Managers`, `Bootloader`, `Zygisk`, `LSPosed`, `Mount`, `Play Integrity Fix`, `Kernel Check`, `ART Runtime`, and `Custom ROM` are **CLEAR**; the TEE RKP manufacturer matches `Xiaomi`.
- `ADB Runtime`, `Memory`, and `Network Risk` are WARNING; `Virtualization` is INFO (Danger / Review / Host are all 0; `reduced coverage` is only because the 4.19 kernel lacks the sacrificial syscall pack probe).

### How to approach the three DANGER findings (fork and verify yourself)

None of these fixes are part of the current release, and none were verified on the reference device; this repository is no longer maintained, so these are only the routes worth trying. Back up boot and `/data/adb` first, change one layer at a time, and rerun Duck Detector after each reboot.

1. **System Properties (try first, lowest risk)**
   - Goal: make `ro.boot.vbmeta.public_key_digest` available before zygote starts, so `Build.VBMETA_PUBLIC_KEY_DIGEST` is no longer `unknown`.
   - Approach: read the real value on the target first: `adb shell getprop ro.boot.vbmeta.public_key_digest` (on the reference device it is `a294bd5e97ef232f82e39191ad612d9a7559a6253ed60b43449a3e012c30754e`). Add the line below to the existing `hide_lineage_props` `post-fs-data.sh` (it already runs before zygote), or create an executable `/data/adb/post-fs-data.d/zz-vbmeta-digest.sh`:

     ```sh
     #!/system/bin/sh
     /data/adb/ksud resetprop -n ro.boot.vbmeta.public_key_digest a294bd5e97ef232f82e39191ad612d9a7559a6253ed60b43449a3e012c30754e
     ```

     Replace the value with the target device's own value. Another route is to find which init stage or module writes the property after zygote and move that write earlier.
   - Verify: after reboot the System Properties card should become CLEAR. If `resetprop` cannot write it or init overwrites `ro.boot.*`, the write has to move into the boot/init stage. Do not use a wrong value: it would make `Build` disagree with the real keybox/attestation chain.

2. **SELinux (fixable, but requires policy work or a wider KPM hook; high risk)**
   - Goal: make both probes reject `u:r:adbroot:s0` with EINVAL, just as they reject `u:r:ksu:s0`.
   - Option A: modify `clean_policy.bin`. Rebuild the policy from LineageOS sepolicy sources with the `adbroot` domain removed or renamed, or made invisible to app_zygote / NETLINK_SELINUX relabel, then replace `clean_policy.bin` (and adjust the relevant filters in `selinux_MAF_fork` if needed). Note: removing `adbroot` from the live policy will break `adb root`; whether editing only the query-facing clean policy keeps `adb root` working needs testing.
   - Option B: extend `selinux_MAF_fork`. Add hooks for the NETLINK_SELINUX socket relabel path (`attr/sockcreate` writes) and the app_zygote `attr/current` write path so they return `-EINVAL` for `u:r:adbroot:s0`. The existing `after_sel_write_common()` only covers some query paths and misses these two Duck probes.
   - Risk: a broken SELinux policy can affect boot, `adb root`, or the KPM itself. Keep a boot and `clean_policy.bin` backup.

3. **Native Root (hardest to clear reliably)**
   - Goal: remove the `CNTVCT_EL0` ranking bias between `faccessat(48)` and `fchownat(54)` (`>7000/10000` is reported as an anomaly).
   - This is a statistical timing property of SukiSU/KernelPatch syscall hooks and has nothing to do with `fgetpriority.kpm`. A real fix means changing those two syscall hook paths in the SukiSU kernel source so their fixed overhead is closer, then rebuilding the kernel, re-patching boot, and rechecking KPM / SUSFS / keybox / 春秋 / Play Integrity. A dedicated KPM that adds compensating latency to those syscalls is another option, but it is complex and may introduce new signals.
   - Without touching the kernel, only repeat scans help: on the same kernel and KPM the result has ranged from `2114/10000` (Below threshold) to `7377` and `9615/10000` (anomaly). Do not run `ksud susfs set-priority-uid-filter` for this; it kernel-panicked this device earlier.

The routes are ordered from lowest to highest risk (System Properties → SELinux → Native Root); all are research directions for a fork, and this unmaintained repository offers no verification or support.

## Two ways to install

### Way A: Manual flash

Use this if you can operate adb/fastboot yourself. Run all commands from the extracted release root; the images under `boot/` and the zips under `ksu-modules/` ship only in the release archive, not in the git tree.

#### 0. Requirements

- Unlocked bootloader on Mi 10 (`umi`)
- LineageOS 24 / Android 17
- SukiSU Nova installed and `adb root` working
- Host with `adb` and `fastboot`; on Windows the `.ps1` scripts need PowerShell 7 (`pwsh`)
- A root shell on the phone for the on-device installer (Termux `su` or adb root shell)
- The release files `boot_kp_sukisu2.img`, `boot_stable_20261212.img`, and `umi-lineageos24-sukisu-nova-first-modules-v1.0.0.zip`

#### 1. Back up the current boot (required)

```bash
adb root
adb shell "dd if=/dev/block/by-name/boot of=/data/local/tmp/boot-backup.img bs=4096"
adb pull /data/local/tmp/boot-backup.img ./boot-backup.img
```

Check `ksud`:

```bash
adb shell "/data/adb/ksud --version || /data/adb/ksud -V"
```

#### 2. Flash the KernelPatch boot

With fastboot:

```bash
adb reboot bootloader
fastboot flash boot boot_kp_sukisu2.img
fastboot reboot
```

Without fastboot:

```bash
adb root
adb push boot_kp_sukisu2.img /data/local/tmp/boot_kp_sukisu2.img
adb shell "dd if=/data/local/tmp/boot_kp_sukisu2.img of=/dev/block/by-name/boot bs=4096 && sync && reboot"
```

After reboot:

```bash
adb wait-for-device
adb root
adb shell "/data/adb/ksud extension list | grep kpm"
# expected: [AVAILABLE] kpm
```

#### 3. Install the two KPMs and clean policy

Unzip the modules archive, then:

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
# expected: selinux_MAF_fork and fgetpriority
```

#### 3.1 All eight KernelSU modules (one-shot)

The release zip now bundles all eight enabled KernelSU modules from the reference device under `ksu-modules/`: Zygisk Next, Vector, AlwaysStrongFork, HMA-OSS Zygisk, Lineage Hide 2.5, Lineage SUS Hide, Hide Lineage Props, and LiteGapps (arm64 / Android 17). The eight zips total about 140 MB and are shipped only inside the release zip, not in git. After unzipping, install them all in one shot:

```bash
# on-device root shell / Termux su
sh ksu-modules/install-all.sh
# or from a PC
pwsh -File scripts/install-ksu-modules.ps1 -Reboot
```

You can also flash each `ksu-modules/*.zip` from the SukiSU Nova manager. Versions, sha256 digests and install order are listed in `ksu-modules/README.md` and `ksu-modules/manifest.txt`. The disabled `zygisk_fusehide` module is not included.

After rebooting, compare the eight ids in `ksu-modules/manifest.txt` against the module page in SukiSU Nova.

#### 4. Verify

Reboot once so `zz_kpm_load.sh` runs:

```bash
adb reboot
```

Open 春秋 4.6.6 and scan. Expected:

```text
Normal
No high-risk Root / Hook / ROM / key anomaly
```

Verification record (2026-12-15): using this release's boot image and `modules/fgetpriority.kpm` (sha256 `874e181f17b9499d543bf14182b6a4fa3651bf91b70ff09111e90da42238d1ff`) on the reference device, 春秋 4.6.6 reported `Normal` with 0 anomalies.

#### 5. Roll back

Flash `boot_stable_20261212.img` (the pre-KernelPatch stable boot):

```bash
adb reboot bootloader
fastboot flash boot boot_stable_20261212.img
fastboot reboot
```

Or use the same `dd` method as step 2. Optionally remove:

```bash
adb root
adb shell "rm -f /data/adb/service.d/zz_kpm_load.sh /data/adb/kpm/selinux_MAF_fork.kpm /data/adb/kpm/fgetpriority.kpm /data/adb/clean_policy.bin"
```

Roll back the eight KernelSU modules too: uninstall the modules from `ksu-modules/` in the SukiSU Nova manager (or run `/data/adb/ksud module uninstall <id>` with ids from `manifest.txt`), especially `litegapps` which touches system/product, then reboot and check again.

### Way B: Let an Agent do it

Give the repository and release assets to an agent that can run adb/fastboot. Tell it to read:

- [AGENTS.md](AGENTS.md) — agent entry point and safety boundary
- [docs/AGENT-OPERATIONS.md](docs/AGENT-OPERATIONS.md) — full commands, checkpoints, and failure handling

Short prompt:

```text
Read AGENTS.md and docs/AGENT-OPERATIONS.md in this repository.
Confirm the device is Xiaomi Mi 10 / umi / LineageOS 24 / Android 17, then back up boot.
Flash boot_kp_sukisu2.img, install the two KPMs and clean_policy.bin,
unzip ksu-modules and run install-all.sh (or scripts/install-ksu-modules.ps1) to install all eight KernelSU modules,
verify that /data/adb/ksud kpm list contains both selinux_MAF_fork and fgetpriority,
then open 春秋 4.6.6 and only report success after seeing Normal.
```

Agent script:

```powershell
pwsh -File scripts/agent-install.ps1 -Serial <serial> -BootImage <path-to-boot_kp_sukisu2.img>
```

The script checks the model, backs up boot, pushes the modules, loads the KPMs, and prints a basic verification. You still need to confirm the serial is your device.

## Files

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
├─ ksu-modules/                 # zips live only in the release zip (not git); scripts/manifest in git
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
│  ├─ boot_kp_sukisu2.img
│  └─ boot_stable_20261212.img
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

The repository root also contains `VERSION`, `RELEASE_NOTES.md`, `NOTICE.md`, `LICENSE`, `LICENSE.selinux_MAF_fork`, `LICENSE.fgetpriority`, `.gitignore`, and `.gitattributes`.

## How it works / limitations

**Boot layer:** `boot_kp_sukisu2.img` is the stable boot patched with the SukiSU main-branch `kpimg`. The KPM extension only changes from `NOT_SUPPORTED` to `[AVAILABLE]` with that build. Do not substitute the generic bmax121 `kpimg`; it lacks the SukiSU KPM supercall.

**SELinux layer:** `clean_policy.bin` is captured from the stock LineageOS boot before SukiSU policy is loaded. `selinux_MAF_fork.kpm` uses it for policydb redirect; `contains_magisk()` brings contexts containing `magisk` / `ksu` / `xposed` / `u:r:su` / `adbroot` into the redirect, and `after_sel_write_common()` returns `-EINVAL` for `u:r:su` and `adbroot` probe queries.

**Hidden-app layer:** `fgetpriority.kpm` returns `ESRCH` for the UIDs in HMA's current hidden list and leaves every other UID untouched. The hard-coded set matches this device's HMA configuration (SukiSU Nova, InxLocker, HMA-OSS, InstallerX, Vector, FuseHide, Integrity Checker, and several LineageOS system apps) and includes the later additions `10184` (FuseHide) and `10192` (Integrity Checker). If apps are reinstalled, the HMA hidden list changes, or a system update changes UIDs, regenerate the KPM; `fgp_should_swap()` in `src/fgetpriority/fgetpriority.c` is the UID list.

Limitations:

- Tested only on `umi` / LineageOS 24.0 / Android 17 / 4.19.325 kernel.
- The boot image is device-specific; never flash it to another model.
- Requires SukiSU Nova KPM support.
- If HMA configuration changes, `隐藏应用列表生效 (2)` may return; rebuild `fgetpriority.kpm`.
- The eight KernelSU modules and the `fgetpriority` UID list are validated on the reference device (`umi` / Android 17 / arm64); do not flash the whole bundle blindly onto another Android version or model.
- Keep `boot-backup.img` until `Normal` is confirmed.

## Credits and license

- This repository as a whole is distributed under GPL-3.0; see [LICENSE](LICENSE).
- `selinux_MAF_fork`: based on `741afb7/selinux_maf_fork` v1.1.9.1, GPL-2.0, see [LICENSE.selinux_MAF_fork](LICENSE.selinux_MAF_fork); local changes for clean policy and ksu/xposed/su/adbroot filtering.
- `fgetpriority-kpm`: based on `diabellzee/fgetpriority-kpm` 0.0.4 (upstream `aerath-stuff/fgetpriority`), GPL-2.0-only, see [LICENSE.fgetpriority](LICENSE.fgetpriority).
- The release `ksu-modules/` directory bundles unmodified upstream modules: Zygisk Next, Vector, AlwaysStrongFork, HMA-OSS Zygisk, Lineage Hide 2.5, Lineage SUS Hide, Hide Lineage Props, and LiteGapps. Versions, authors, and licenses are listed in [ksu-modules/README.md](ksu-modules/README.md). LiteGapps contains proprietary Google components, copyrighted by Google.
- KernelPatch: SukiSU branch `kpimg`; SukiSU Nova belongs to its authors.
- LineageOS / Android are trademarks of their respective owners. This project is not affiliated with Xiaomi, LineageOS, or SukiSU.

Feedback: please open an issue at [GitHub Issues](https://github.com/L1daye/umi-lineageos24-sukisu-nova/issues).
