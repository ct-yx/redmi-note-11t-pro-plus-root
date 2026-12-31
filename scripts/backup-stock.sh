#!/bin/sh
# 刷机前备份：原厂 lk / boot。产物在 Mac 本地，不入库。
cd "$(dirname "$0")" && . ./adb-env.sh
OUT="${OUT:-$HOME/Downloads/note11tp_unlock_backup}"
mkdir -p "$OUT"

for part in lk_a lk_b boot_a; do
  echo "备份 $part ..."
  root_ "dd if=/dev/block/by-name/$part of=/data/local/tmp/$part.img bs=1M 2>/dev/null"
  $ADB -s "$ADB_DEVICE" pull "/data/local/tmp/$part.img" "$OUT/${part}_backup.img" >/dev/null
  root_ "rm -f /data/local/tmp/$part.img"
done

ls -lh "$OUT"