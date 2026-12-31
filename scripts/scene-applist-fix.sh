#!/bin/sh
# 修复 Scene 读不到应用列表：小米私有权限 MIUIOP(10022) 默认是 ignore
cd "$(dirname "$0")" && . ./adb-env.sh
root_ "cmd appops set com.omarea.vtools 10022 allow"
sh_ 'cmd appops get com.omarea.vtools 10022'
echo "改完重启 Scene 即可看到完整应用列表"