#!/bin/sh
# 共用环境。ADB_DEVICE 可外部指定；留空则取第一台已连接设备。
# 用法: . scripts/adb-env.sh
: "${ADB:=adb}"
if [ -z "$ADB_DEVICE" ]; then
  ADB_DEVICE=$($ADB devices | awk 'NR==2{print $1}')
fi
if [ -z "$ADB_DEVICE" ]; then
  echo "没有可用设备：先 adb connect <IP:端口> 或插 USB" >&2
  exit 1
fi

# 普通 shell
sh_() { $ADB -s "$ADB_DEVICE" shell "$@"; }
# root shell（KernelSU 会弹授权，需先在管理器里允许）
root_() { $ADB -s "$ADB_DEVICE" shell "su -c '$*'"; }