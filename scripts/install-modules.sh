#!/bin/sh
# 推送并安装模块。用法: sh scripts/install-modules.sh zygisk-next.zip zygisk-assistant.zip pif.zip
cd "$(dirname "$0")" && . ./adb-env.sh
[ $# -gt 0 ] || { echo "需要给出模块 zip 路径" >&2; exit 1; }

for z in "$@"; do
  echo "安装 $(basename "$z") ..."
  $ADB -s "$ADB_DEVICE" push "$z" /data/local/tmp/mod.zip >/dev/null
  root_ "ksud module install /data/local/tmp/mod.zip"
done

root_ "rm -f /data/local/tmp/mod.zip"
root_ "ls /data/adb/modules"
echo "装完重启生效：adb reboot"