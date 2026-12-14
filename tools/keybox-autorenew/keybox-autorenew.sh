#!/system/bin/sh
# ============================================================
# keybox-autorenew — Play Integrity keybox 自动续期
#
# 背景：设备直连 keybox 源（evoker.qzz.io）不可达，所以模块自带的
#       auto_repair 永远失败（repair_status=no-complete-local-copy）。
#       本脚本改走 Clash 的本地 mixed 代理（默认 127.0.0.1:7890）拉取。
#
# 流程：拉取 -> base64 解码 -> 清除 PEM 外的裸文本水印 -> 完整性校验
#       -> keybox_manage.sh install（原子替换 + 备份 keybox.xml.good）
#       -> 通知 TEESimulator 重载
#
# 用法：
#   sh keybox-autorenew.sh once     # 立即跑一次
#   sh keybox-autorenew.sh check    # 只看当前状态，不改动
#   sh keybox-autorenew.sh loop     # 常驻（service.d 用）
# ============================================================
set -u
umask 077

MOD=${KEYBOX_MODPATH:-/data/adb/modules/tricky_store}
CFG=${KEYBOX_CFG:-/data/adb/tricky_store}
LOG=$CFG/alwaysstrong/logs/keybox-autorenew.log
BASE=${KEYBOX_BASE:-https://evoker.qzz.io}
SRC=${KEYBOX_SOURCE:-$BASE/key}
INDEX=${KEYBOX_INDEX:-$BASE/keys.json}
BRAND=${KEYBOX_BRAND-Xiaomi}
INTERVAL=${KEYBOX_INTERVAL:-21600}      # 6 小时
RETRY=${KEYBOX_RETRY:-600}              # 失败（多为 Clash 没开）后 10 分钟重试
PROXY_HINT=${KEYBOX_PROXY:-}            # 留空则自动探测
TMPBASE=${KEYBOX_TMP:-/data/local/tmp}
LOG_MAX=262144

mkdir -p "${LOG%/*}" 2>/dev/null

log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOG" 2>/dev/null; }

rotate_log() {
    [ -f "$LOG" ] || return 0
    [ "$(wc -c <"$LOG" 2>/dev/null || echo 0)" -gt "$LOG_MAX" ] || return 0
    mv -f "$LOG" "$LOG.1" 2>/dev/null
}

# --- 找一个能出网的本地代理端口 -------------------------------------------
try_proxy() {
    curl -fsS -x "http://$1" --connect-timeout 8 --max-time 20 \
         -o /dev/null "$SRC" >/dev/null 2>&1
}

pick_proxy() {
    if [ -n "$PROXY_HINT" ]; then
        try_proxy "$PROXY_HINT" && { echo "$PROXY_HINT"; return 0; }
        return 1
    fi
    for p in 7890 7891 7892 7893 7894 7895 1080 10808 10809 20172 6152; do
        if try_proxy "127.0.0.1:$p"; then
            echo "127.0.0.1:$p"
            return 0
        fi
    done
    return 1
}

# --- 清除 PEM 之外的裸文本节点（发行方水印会破坏严格解析） -----------------
strip_stray_text() {
    awk '
        /-----BEGIN/ { inpem=1; print; next }
        /-----END/   { print; inpem=0; next }
        inpem==1     { print; next }
        {
            t=$0
            sub(/^[ \t]+/, "", t)
            sub(/[ \t]+$/, "", t)
            if (t == "") { print; next }
            if (substr(t, 1, 1) == "<") { print; next }
            # 其它一切裸文本丢弃
        }
    ' "$1" >"$2"
}

kb_ok() {
    [ -s "$1" ] || return 1
    TMPDIR="$TMPBASE" sh "$MOD/keybox_validate.sh" "$1" >/dev/null 2>&1
}

current_sha() { sha256sum "$CFG/keybox.xml" 2>/dev/null | cut -d' ' -f1; }

notify_engine() {
    (
        MODPATH="$MOD"
        # shellcheck disable=SC1090
        . "$MOD/attest.sh" 2>/dev/null
        command -v attest_notify >/dev/null 2>&1 && attest_notify
    ) >/dev/null 2>&1
    # 部分引擎只看 /data/adb/tees，软链目标变化 inotify 收不到，补一次 touch
    [ -e /data/adb/tees ] && touch /data/adb/tees 2>/dev/null
}

do_check() {
    echo "keybox      : $CFG/keybox.xml"
    if [ -s "$CFG/keybox.xml" ]; then
        echo "size        : $(wc -c <"$CFG/keybox.xml")"
        echo "sha256      : $(current_sha)"
        if kb_ok "$CFG/keybox.xml"; then echo "validate    : complete"
        else echo "validate    : INVALID"; fi
    else
        echo "validate    : MISSING"
    fi
    px=$(pick_proxy) && echo "proxy       : $px" || echo "proxy       : none (直连不可用)"
    echo "source      : $SRC"
    if [ -f "$LOG" ]; then
        echo "--- last log ---"
        tail -6 "$LOG"
    fi
}

pick_brand_url() {
    # 从 keys.json 里挑一个指定厂商、strong、未吊销、到期最晚的 keybox
    _brand="$1"
    _json="$2"
    awk -v brand="$_brand" '
        BEGIN { RS = "\n  \\}," }
        $0 ~ ("\"manufacturer\": \"" brand "\"") &&
        $0 ~ "\"status\": \"strong\"" &&
        $0 ~ "\"crl_revoked\": false" {
            fs = 0; fl = 0; es = 0; el = 0
            if (match($0, /"file": "[^"]+"/)) { fs = RSTART; fl = RLENGTH }
            if (match($0, /"expires_at": "[^"]+"/)) { es = RSTART; el = RLENGTH }
            if (fs && es) {
                f = substr($0, fs + 9, fl - 10)
                e = substr($0, es + 15, el - 16)
                print e " " f
            }
        }' "$_json" | sort -r | head -1 | cut -d' ' -f2
}

do_refresh() {
    rotate_log

    px=$(pick_proxy) || {
        log "no usable local proxy -> skip (直连被墙，先开 Clash)"
        return 1
    }

    tmpd=$(mktemp -d "$TMPBASE/kbauto.XXXXXX" 2>/dev/null) || {
        log "mktemp failed"
        return 1
    }

    # 先按厂商筛选；拿不到就退回默认 /key
    url="$SRC"
    if [ -n "$BRAND" ]; then
        if curl -fsSL -x "http://$px" --connect-timeout 15 --max-time 90 \
                 -o "$tmpd/keys.json" "$INDEX" 2>/dev/null; then
            _f=$(pick_brand_url "$BRAND" "$tmpd/keys.json")
            if [ -n "$_f" ]; then
                url="$BASE/$_f"
                log "brand=$BRAND -> $_f"
            else
                log "no $BRAND keybox in index; falling back to $SRC"
            fi
        else
            log "index fetch failed; falling back to $SRC"
        fi
    fi

    if ! curl -fsSL -x "http://$px" --connect-timeout 15 --max-time 180 \
              -o "$tmpd/raw" "$url" 2>/dev/null; then
        log "download failed via $px ($url)"
        rm -rf "$tmpd"
        return 1
    fi
    [ -s "$tmpd/raw" ] || { log "empty download"; rm -rf "$tmpd"; return 1; }

    # 源可能直接给 XML，也可能给 base64
    if head -c 1 "$tmpd/raw" 2>/dev/null | grep -q '<'; then
        cp -f "$tmpd/raw" "$tmpd/a.xml"
    else
        base64 -d <"$tmpd/raw" >"$tmpd/a.xml" 2>/dev/null
    fi
    [ -s "$tmpd/a.xml" ] || { log "decode failed"; rm -rf "$tmpd"; return 1; }

    strip_stray_text "$tmpd/a.xml" "$tmpd/clean.xml"

    if ! kb_ok "$tmpd/clean.xml"; then
        log "candidate rejected by keybox_validate (incomplete/unsupported)"
        rm -rf "$tmpd"
        return 1
    fi

    if [ -s "$CFG/keybox.xml" ] && cmp -s "$tmpd/clean.xml" "$CFG/keybox.xml"; then
        log "unchanged (sha256=$(current_sha))"
        rm -rf "$tmpd"
        return 0
    fi

    old=$(current_sha)
    if [ -s "$CFG/keybox.xml" ]; then
        cp -f "$CFG/keybox.xml" "$CFG/keybox.xml.prev" 2>/dev/null
        chmod 600 "$CFG/keybox.xml.prev" 2>/dev/null
    fi

    rc=0
    sh "$MOD/keybox_manage.sh" install "$tmpd/clean.xml" custom autorenew-keybox >/dev/null 2>&1 || rc=$?
    if [ "$rc" != 0 ] && [ "$rc" != 2 ]; then
        # 兜底：自己原子替换
        if cp -f "$tmpd/clean.xml" "$CFG/.keybox.new" 2>/dev/null &&
           chmod 600 "$CFG/.keybox.new" 2>/dev/null &&
           mv -f "$CFG/.keybox.new" "$CFG/keybox.xml" 2>/dev/null; then
            log "installed via atomic replace (manage rc=$rc)"
        else
            log "install failed (manage rc=$rc)"
            rm -rf "$tmpd"
            return 1
        fi
    else
        log "installed via keybox_manage (rc=$rc)"
    fi

    # 清掉可能残留的限流/固定密钥，让下一次请求走新 keybox
    rm -f "$CFG/alwaysstrong/attest-attempts" 2>/dev/null
    rm -rf "$CFG/persistent_keys"/* 2>/dev/null

    notify_engine

    log "done: $old -> $(current_sha)"
    rm -rf "$tmpd"
    return 0
}

wait_boot() {
    i=0
    while [ "$i" -lt 180 ]; do
        [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ] && return 0
        sleep 5
        i=$((i + 1))
    done
    return 1
}

case "${1:-loop}" in
    once)
        do_refresh
        exit $?
        ;;
    check)
        do_check
        exit 0
        ;;
    loop)
        wait_boot || log "boot timeout, continue anyway"
        sleep 90
        log "=== keybox-autorenew start (interval=${INTERVAL}s retry=${RETRY}s) ==="
        while :; do
            if do_refresh; then
                sleep "$INTERVAL"
            else
                sleep "$RETRY"
            fi
        done
        ;;
    *)
        echo "usage: $0 once|check|loop" >&2
        exit 2
        ;;
esac
