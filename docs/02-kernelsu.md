# 02 · KernelSU（LKM 方式）

## 为什么用 LKM

KernelSU 有两种形态：GKI 内核内置（需要自己编译内核）和 LKM（可加载内核模块）。
MT6895 不在 GKI 支持列表里，编译内核成本太高，所以走 **LKM**：把 `kernelsu.ko` 打进 `boot.img`，由内核在启动时加载。

## 流程

```sh
# 1. 取出原厂 boot（从与当前系统同版本的固件包里）
#    images/boot.img -> boot_stock.img

# 2. 用 KernelSU 管理器修补，或命令行：
ksud boot-patch --boot boot_stock.img --kmi android12-5.10 --module lkm-aarch64-android12-5.10_kernelsu.ko --out boot_ksu.img

# 3. 刷入当前槽
fastboot flash boot boot_ksu.img
fastboot reboot

# 4. 安装 KernelSU 管理器 APK，确认 su 可用
adb shell 'su -c id'
```

## 实测结果

```text
$ adb shell 'su -c id'
uid=0(root) gid=0(root) groups=0(root) context=u:r:ksu:s0

$ adb shell 'su -c ksud -V'
ksud 3.3.2 (uapi: 7)

$ adb shell 'grep kernelsu /proc/modules'
kernelsu 249856 3 - Live 0x0000000000000000 (O)

$ adb shell getenforce
Enforcing
```

重启后 `su` 依然可用，说明 root 已持久化。

## 清理 Magisk 残留

先用 Magisk 补丁过 boot，后改用 KernelSU，必须把 Magisk 的痕迹删干净，否则检测会命中：

```sh
adb shell 'su -c rm -rf /data/adb/magisk /data/adb/magisk.db \
  /data/adb/post-fs-data.d /data/adb/service.d /data/adb/modules_update'
adb shell 'su -c ls -la /data/adb'   # 只应剩 ksu / ksud / modules / zygisksu
```

## 特性开关

```sh
adb shell 'su -c ksud feature list'
```

| 特性 | 作用 | 本机 |
|---|---|---|
| `su_compat` | 允许传统 `/system/bin/su` 调用 | 开启 |
| `kernel_umount` | 内核按 UID 卸载模块挂载（隐藏的地基） | 开启 |
| `selinux_hide` | 对 App UID 净化 `/sys/fs/selinux` 的读取结果 | 开启 |

```sh
# 打开某项特性
adb shell 'su -c ksud feature set selinux_hide 1'
```

> 对已开启的特性再次 `set 1` 会报 `ksuctl failed: Try again (os error 11)`，
> 但随后的 `feature get` 会显示 `Status: enabled` —— 是 EAGAIN 而非失败，不用反复重试。
