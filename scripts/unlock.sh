#!/bin/sh
# 永久解锁引导脚本。分两个阶段，因为备份要 root、刷写要 fastboot。
#
#   export LK_PATCHED=/path/to/lk_patched.img    # 改版 lk，第三方提供，本仓库不带（见 docs/01）
#   sh scripts/unlock.sh backup                  # 阶段一：Android 在线时跑，备份原厂 lk/boot
#   #  然后手动进 fastboot：关机 → 按住 音量下 + 电源
#   sh scripts/unlock.sh flash                   # 阶段二：fastboot 下跑，刷 lk + 解锁 + 清分区
#
# 警告：解锁会清空全部数据，并使保修失效。
set -e
cd "$(dirname "$0")"
STAGE="${1:-help}"

case "$STAGE" in
backup)
  . ./adb-env.sh
  OUT="${OUT:-$HOME/Downloads/note11tp_unlock_backup}"
  mkdir -p "$OUT"
  echo "== 备份原厂 lk_a / lk_b / boot_a 到 $OUT"
  for part in lk_a lk_b boot_a; do
    root_ "dd if=/dev/block/by-name/$part of=/data/local/tmp/$part.img bs=1M 2>/dev/null"
    $ADB -s "$ADB_DEVICE" pull "/data/local/tmp/$part.img" "$OUT/${part}_backup.img" >/dev/null
    root_ "rm -f /data/local/tmp/$part.img"
  done
  shasum -a 256 "$OUT"/*.img
  echo "== 备份完成。这是唯一能救回设备的材料，别删。"
  ;;

flash)
  LK_PATCHED="${LK_PATCHED:?用 LK_PATCHED=/path/to/lk_patched.img 指定改版 lk}"
  sh ./flash-lk.sh
  echo
  echo "== 解锁：改版 lk 会让这条命令被接受"
  echo "   （本机当时是用第三方工具下发解锁的，这条标准命令未实测；若被拒，说明 lk 没刷对）"
  fastboot flashing unlock
  fastboot getvar unlocked 2>&1 | grep -i unlocked || true   # 期望 yes
  echo
  echo "== 清分区（解锁后首启必需，会抹掉全部数据）"
  printf '确认清空 frp / userdata / metadata ？输入 YES 继续: '
  read -r ans
  [ "$ans" = YES ] || { echo "已取消"; exit 1; }
  fastboot erase frp
  fastboot erase userdata
  fastboot erase metadata
  fastboot reboot
  echo "== 首次开机进系统后，Android 侧仍是 orange/unlocked"
  echo "   要变成伪回锁（locked/green），再刷一次补丁 lk：sh scripts/flash-lk.sh"
  ;;

*)
  sed -n '2,12p' "$0"
  ;;
esac