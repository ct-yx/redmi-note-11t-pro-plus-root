#!/bin/sh
# 一次性打印全部关键状态
cd "$(dirname "$0")" && . ./adb-env.sh

echo "== 设备"
sh_ 'getprop ro.product.model; getprop ro.build.version.incremental; getprop ro.boot.slot_suffix; uname -r'

echo "== 锁状态（伪回锁后应为 1 / green / locked）"
sh_ 'getprop ro.boot.flash.locked; getprop ro.boot.verifiedbootstate; getprop ro.boot.vbmeta.device_state'

echo "== root"
sh_ 'su -c id; su -c ksud -V'

echo "== SELinux"
sh_ getenforce

echo "== KernelSU 特性"
sh_ 'su -c ksud feature list' | grep -E 'ENABLED|DISABLED'

echo "== 模块"
sh_ 'su -c ls /data/adb/modules'

echo "== PIF 配置"
sh_ 'su -c cat /data/adb/modules/playintegrityfix/custom.pif.prop' | grep -E 'FINGERPRINT|SECURITY_PATCH|spoof'