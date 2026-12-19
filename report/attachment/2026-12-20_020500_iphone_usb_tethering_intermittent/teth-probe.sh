#!/bin/sh
# teth-probe.sh — iPhone USB テザリングの 1 サイクル (差す→抜く) ごとの挙動を 1 行で記録する。
# 2026-12-20 作成 (report <ts>_iphone_usb_tethering_intermittent)。
# sysfs をポーリングするだけの読み取り専用。journal の解析に依存しない。
# 使い方: sudo /var/tmp/teth-probe.sh [ラベル]   (Ctrl-C で終了)
LOG=/var/tmp/teth-probe.log
LABEL=${1:-run}
say() { echo "$1" | tee -a "$LOG"; }

say "=== $(TZ=Asia/Tokyo date +%F' '%T) label=$LABEL 開始 (差すのを待っています) ==="
cyc=0
while :; do
    # --- 接続を待つ
    I=""
    while [ -z "$I" ]; do
        I=$(ls /sys/class/net 2>/dev/null | grep '^enx' | head -1)
        [ -z "$I" ] && sleep 0.1
    done
    cyc=$((cyc + 1))
    t0=$(date +%s.%N)
    intf=$(basename "$(readlink -f /sys/class/net/$I/device 2>/dev/null)" 2>/dev/null)
    port=${intf%%:*}
    speed=$(cat "/sys/bus/usb/devices/$port/speed" 2>/dev/null)
    devnum=$(cat "/sys/bus/usb/devices/$port/devnum" 2>/dev/null)
    tcar=""

    # --- carrier が上がるか、デバイスが消えるまで追う
    while [ -e "/sys/class/net/$I" ]; do
        if [ -z "$tcar" ] && [ "$(cat /sys/class/net/$I/carrier 2>/dev/null)" = "1" ]; then
            tcar=$(echo "$(date +%s.%N) $t0" | awk '{printf "%.1f", $1-$2}')
        fi
        sleep 0.1
    done

    rx=$(cat "/var/tmp/.teth_rx" 2>/dev/null); rm -f /var/tmp/.teth_rx
    dur=$(echo "$(date +%s.%N) $t0" | awk '{printf "%.1f", $1-$2}')
    ts=$(TZ=Asia/Tokyo date +%H:%M:%S)
    if [ -n "$tcar" ]; then
        say "cycle $cyc [$LABEL] $ts port=$port dev=$devnum $speed => OK carrier ${tcar}s 後に上がった / 接続は ${dur}s 継続 (rx=${rx:-?})"
    else
        say "cycle $cyc [$LABEL] $ts port=$port dev=$devnum $speed => NG carrier 上がらず ${dur}s で切断 (rx=${rx:-?})"
    fi
done
