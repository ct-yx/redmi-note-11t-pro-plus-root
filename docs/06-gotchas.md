# 06 · 踩坑记录

按遇到顺序列出，每条都是实测，不是推测。

## 小米拦截 ADB 安装

```text
adb: failed to install app.apk: Failure [INSTALL_FAILED_USER_RESTRICTED: Install canceled by user]
```

MIUI/HyperOS 对此有独立开关，用 root 直接装可以绕过：

```sh
adb push app.apk /data/local/tmp/app.apk
adb shell 'su -c "pm install -r -g /data/local/tmp/app.apk"'
```

## Scene「应用管理」只显示 1 个应用

现象：给了 root，但应用管理里 `共 1 个应用`，只有它自己。

根因不是 root，是小米的私有权限 `MIUIOP(10022)`（获取应用列表）被设为 `ignore`：

```sh
adb shell 'cmd appops get com.omarea.vtools 10022'
# MIUIOP(10022): ignore; rejectTime=+51s672ms ago

adb shell 'su -c "cmd appops set com.omarea.vtools 10022 allow"'
# 之后显示 267 个应用
```

界面路径：设置 → 应用设置 → 应用管理 → Scene → 权限管理 → 其他权限 → 获取应用列表 → 始终允许。

## 无线调试重启后不自动恢复

无线 ADB（`IP:端口`）在重启后端口关闭，需要重新在开发者选项里打开无线调试。
排查和恢复 root 时优先用 USB，省得重启一次断一次线。

## `input` / `uiautomator` 普通 shell 无权限

```sh
adb shell 'input tap 100 200'          # 静默失败
adb shell 'su -c "input tap 100 200"' # 正常
adb shell 'su -c "uiautomator dump /sdcard/ui.xml"'
```

## 模块自带脚本在手机上必然超时

`autopif4.sh` 要访问 `developer.android.com`：

```text
- Crawling Android Developers for latest Pixel Beta device list ...
wget: download timed out
```

在 Mac 上生成 `pif.prop` 再推入，见 `scripts/pif-generate.py`。

## `ksud feature set` 的 EAGAIN 假失败

```text
Error: Failed to set feature selinux_hide to 1
Caused by: ksuctl failed: Try again (os error 11)
```

紧接着 `ksud feature get selinux_hide` 会显示 `Status: enabled` —— 已经是开着的。别反复重试。

## Shamiko 装不上 KernelSU

Shamiko 会做 Magisk 版本检查，在 KernelSU 下直接拒装。隐藏走 Zygisk Assistant + UMOUNT 这条路。

## `/system/bin/su` 存在不等于有 Magisk

开启 `su_compat` 后 KernelSU 会提供 `/system/bin/su`，这是正常现象，不是 Magisk 残留。
真正的残留看 `/data/adb/magisk`、`magisk.db`、`post-fs-data.d`、`service.d`、`modules_update`。
