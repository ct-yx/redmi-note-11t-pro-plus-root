#!/bin/sh
# fastboot 侧：把改版 lk 刷进两个槽并校验状态。
# 前提：手机已进入 fastboot（关机后按住 音量下 + 电源）。
# 用法: LK_PATCHED=/path/to/lk_patched.img sh scripts/flash-lk.sh
set -e
LK_PATCHED="${LK_PATCHED:?用 LK_PATCHED=/path/to/lk_patched.img 指定改版 lk}"
FB="${FASTBOOT:-fastboot}"
[ -f "$LK_PATCHED" ] || { echo "找不到 $LK_PATCHED" >&2; exit 1; }

echo "== 设备确认（product 应为 xagapro）"
$FB getvar product 2>&1 | grep -i product || true
$FB getvar current-slot 2>&1 | grep -i current-slot || true

echo "== 刷入两个槽（只刷一个，切槽后会失效）"
$FB flash lk_a "$LK_PATCHED"
$FB flash lk_b "$LK_PATCHED"

echo "== 状态校验"
$FB getvar unlocked 2>&1 | grep -i unlocked || true   # 期望 yes
$FB getvar secure 2>&1 | grep -i secure || true       # 期望 no