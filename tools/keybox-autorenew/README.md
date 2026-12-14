# keybox-autorenew

Mi 10（umi / LineageOS 24 / SukiSU Nova）上的 Play Integrity keybox 自动续期。

## 为什么需要它

`AlwaysStrongFork`（tricky_store）的 keybox 有两个坑：

1. 发行方在 `</Certificate>` 和 `<Certificate>` 之间插了一行裸文本水印（例如 `ZXZva2Vycg`），
   TrickyStore 的 `keybox_validate.awk` 只接受标签和 PEM，直接判 `incomplete`，
   于是模块状态显示 `Keybox invalid; device verdict unknown`，Play Integrity 只剩 BASIC 通过。
2. 模块自带的 `auto_repair` 走直连 `https://evoker.qzz.io/key`，本机 shell 直连超时
   （curl 28 / no route），所以 `repair_status=no-complete-local-copy`，坏了就再也修不回来。

本脚本解决这两点：通过本地代理（自动探测，常见为 Clash 的 `127.0.0.1:7890`）读取 `keys.json`，按
`KEYBOX_BRAND`（默认 `Xiaomi`）挑选同厂商、strong、未吊销、到期最晚的 keybox 并拉取 → base64 解码 →
剥掉 PEM 之外的裸文本 → 用模块自带校验器验完整性 → 原子安装 → 通知 TEESimulator 重载。

## 文件

| 文件 | 位置 | 作用 |
| --- | --- | --- |
| `keybox-autorenew.sh` | 设备 `/data/adb/keybox-autorenew/keybox-autorenew.sh` | 主脚本：一次刷新 / 状态 / 常驻循环 |
| `zz_keybox_autorenew.sh` | 设备 `/data/adb/service.d/zz_keybox_autorenew.sh` | 启动器：开机把主脚本以后台 `loop` 拉起后立即退出 |
| `install.ps1` | PC | 部署主脚本 + 启动器 / 查状态 / 手动刷新 / 看日志 / 确认守护 / 卸载 |

## 用法

```powershell
cd tools/keybox-autorenew

.\install.ps1 -Action install     # 部署并立即跑一次
.\install.ps1 -Action check       # 设备侧状态
.\install.ps1 -Action once        # 立刻刷新一次
.\install.ps1 -Action logs        # 看续期日志
.\install.ps1 -Action daemon      # 确认守护进程在跑
.\install.ps1 -Action uninstall   # 卸载
```

设备上直接调：

```sh
sh /data/adb/keybox-autorenew/keybox-autorenew.sh once
sh /data/adb/keybox-autorenew/keybox-autorenew.sh check
sh /data/adb/service.d/zz_keybox_autorenew.sh          # 开机由 service.d 调用的启动器
```

## 它到底改了什么

```text
/data/adb/keybox-autorenew/keybox-autorenew.sh   主脚本（由 install.ps1 推送）
/data/adb/service.d/zz_keybox_autorenew.sh       开机启动器
/data/adb/tricky_store/keybox.xml            当前生效的 keybox（chmod 600）
/data/adb/tricky_store/keybox.xml.good       模块维护的最后一份可用副本
/data/adb/tricky_store/keybox.xml.prev       上一次生效的副本（脚本维护，用于回滚）
/data/adb/tricky_store/keybox.xml.bak-stray  最初那份带水印的坏文件（留档）
/data/adb/tricky_store/alwaysstrong/config   custom_keybox=1, auto_keybox=0
/data/adb/tricky_store/alwaysstrong/logs/keybox-autorenew.log
```

`custom_keybox=1` + `auto_keybox=0` 是有意的：把模块那条注定失败的直连拉取关掉，
由本脚本接管。`keybox_manage.sh install ... custom` 每次替换都会重新校验并刷新 `.good`。

## 环境变量

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `KEYBOX_SOURCE` | `$KEYBOX_BASE/key` | 兜底 keybox 源，返回 XML 或 base64 均可 |
| `KEYBOX_BRAND` | `Xiaomi` | 按 `keys.json` 的 `manufacturer` 选同类厂商、strong、未吊销、到期最晚的 keybox；留空则直接用 `KEYBOX_SOURCE` |
| `KEYBOX_BASE` | `https://evoker.qzz.io` | 仓库根地址，`KEYBOX_INDEX` 和 `KEYBOX_SOURCE` 都从它派生 |
| `KEYBOX_INDEX` | `$KEYBOX_BASE/keys.json` | keybox 列表索引 |
| `KEYBOX_PROXY` | 自动探测 | 本地代理，探测顺序 7890/7891/…/1080/20172/6152 |
| `KEYBOX_INTERVAL` | `21600` | 刷新间隔（秒），默认 6 小时 |
| `KEYBOX_RETRY` | `600` | 拉取失败后的重试间隔（秒），默认 10 分钟 |

换源示例：

```sh
KEYBOX_SOURCE=https://example.org/key sh /data/adb/keybox-autorenew/keybox-autorenew.sh once
```

## 换源要满足什么

源返回的可以是原始 XML，也可以是 base64 编码后的 XML。脚本只要求：

- 解析后能过 `keybox_validate.sh`（结构完整：1 组 ECDSA 私钥 + 至少 1 张证书，私钥与叶子证书匹配）
- 证书链里的序列号不在 Google 吊销列表里

吊销列表自查（PC 侧）：

```powershell
$j = Invoke-RestMethod 'https://android.googleapis.com/attestation/status'
# 用 openssl 取 keybox 里每张证书的 serial，再查 $j.entries['<serial>']
```

## 排障

**日志里 `no usable local proxy`**
Clash 没开、没节点，或端口不是常见值。先确认 `curl -x http://127.0.0.1:7890 https://evoker.qzz.io/key`
在设备上能出网，再用 `KEYBOX_PROXY` 指定实际端口。

**`candidate rejected by keybox_validate`**
源给的文件结构本身不全（私钥与叶子证书不匹配、证书数不对）。当前 keybox 不会被替换，
日志会记录，下一轮重试。

**Play Integrity Checker 报 `Server API Request Error`**
这跟 keybox 无关，是 checker 自己的后端 `https://integrity.1nikolas.dev` 不通。
设备直连该域名超时，但走 Clash 代理 302 正常 —— 把这个 app 加进 Clash 的分流/代理应用列表即可。
（`PLAY_STORE_NOT_FOUND (-2)` 才是 keybox / Play Store 侧的问题。）

**回滚**

```sh
cp /data/adb/tricky_store/keybox.xml.prev /data/adb/tricky_store/keybox.xml
chmod 600 /data/adb/tricky_store/keybox.xml
# 重启生效
```
