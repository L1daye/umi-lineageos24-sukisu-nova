# Release readiness — v1.0.0

**Scope:** Xiaomi Mi 10 (umi) + LineageOS 24 / Android 17 + SukiSU Nova，春秋 Native Check 4.6.6 → `Normal`
**Target:** public GitHub archive + release assets
**Owner:** YG / 小码酱

## ✅ Done

- KPM bridge 在设备上验证：`[AVAILABLE] kpm`
- `selinux_MAF_fork` + `fgetpriority` 均加载成功
- 重启后两个 KPM 自动加载成功
- 春秋 4.6.6 实测结果：`Normal`，异常检测项 0
- 回滚 boot：`boot_stable_20261212.img`
- release zip 内容校验通过
- `SHA256SUMS.txt` 已生成
- README 同时包含手动刷入和 Agent 操作两种流程
- `AGENTS.md` + `docs/AGENT-OPERATIONS.md` 完成

## 🟡 In progress

- GitHub 仓库创建/推送：本机 `gh` 未登录，需要先 `gh auth login`
- GitHub Release 上传：需要在推送后执行 `GITHUB_PUBLISH.md` 中的 release 命令

## 🔴 Blocking

- 无本地阻塞；仅缺 GitHub 账户授权

## 🚫 Not applicable

- CI：本仓库是设备专用归档，无通用 CI 测试环境
- 数据库迁移/CDN/服务端部署：不适用
- 多机型兼容：明确不支持，仅 umi

## Rollback plan

**Trigger:** 刷入后黑屏、无法进入系统，或 KPM 加载导致不稳定。

1. `fastboot flash boot release/boot_stable_20261212.img`
2. `fastboot reboot`
3. 如仍无法启动，使用用户自己的 `boot-backup-*.img`
4. 删除 `/data/adb/service.d/zz_kpm_load.sh` 和 `/data/adb/kpm/*.kpm`

**Owner during release window:** YG
