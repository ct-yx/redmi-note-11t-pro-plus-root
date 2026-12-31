# Redmi Note 11T Pro+ 永久解锁 / KernelSU / 隐藏环境

在 macOS 上对 Redmi Note 11T Pro+（`xagapro` / MT6895）完成 **永久解锁 → LKM root → 环境隐藏** 的完整实操记录与可复现脚本。

不含任何二进制产物（引导程序、boot 镜像、固件、APK），只记录流程、实测值与踩坑结论。

## 设备实测信息

| 项 | 值 |
|---|---|
| 型号 / 代号 | `22041216UC` / `xagapro` |
| SoC | MT6895（天玑 8100） |
| 系统 | Android 14 · HyperOS `OS2.0.12.0.ULOCNXM` |
| 内核 | `5.10.226-android12-9-00047-g4968e29b7f92-ab12786767` |
| 存储 | 8 + 256 GB，UFS `SKhynix HN8T15BZGKX016` |
| 槽位 | `_b` |

## 最终状态

| 项 | 结果 | 验证方式 |
|---|---|---|
| Bootloader | 永久解锁 | `fastboot getvar unlocked` → `yes`，`secure` → `no` |
| Android 侧锁状态 | 伪回锁：`locked` / `green` | `getprop ro.boot.flash.locked` → `1` |
| root | KernelSU `3.3.2 (uapi:7)` LKM | `su -c id` → `uid=0 context=u:r:ksu:s0` |
| SELinux | `Enforcing` | `getenforce` |
| 内核模块 | `kernelsu` 已加载 | `grep kernelsu /proc/modules` |
| 卸载模块 | `kernel_umount` 开启 | `ksud feature list` |
| SELinux 隐藏 | `selinux_hide` 开启 | `ksud feature list` |
| 模块 | Zygisk Next 1.5.4 / Zygisk Assistant 2.1.4 / PlayIntegrityFork v19 | `ls /data/adb/modules` |

## 文档导航

| 文档 | 内容 |
|---|---|
| [01 解锁](docs/01-unlock.md) | 改版 lk 解锁原理、伪回锁的边界与风险 |
| [02 KernelSU](docs/02-kernelsu.md) | LKM 方式刷入 root、清理 Magisk 残留 |
| [03 隐藏](docs/03-hide.md) | 三层隐藏模型与模块配置 |
| [04 检测](docs/04-detection.md) | Momo 实测结果、TEE 边界、Play Integrity 现状 |
| [05 恢复](docs/05-recovery.md) | 备份清单与恢复步骤 |
| [06 踩坑](docs/06-gotchas.md) | 一条条实测踩出来的坑 |

## 脚本

```sh
export ADB_DEVICE=192.168.0.105:5555   # 或 USB 序列号，留空则自动取第一台
sh scripts/check-status.sh             # 一次性打印全部关键状态
sh scripts/backup-stock.sh             # 刷机前备份 lk / boot（务必先跑）
sh scripts/install-modules.sh          # 推送并安装三个模块
python3 scripts/pif-generate.py        # 在 Mac 上生成 Play Integrity 指纹
sh scripts/scene-applist-fix.sh        # 修复 Scene 读不到应用列表
```

## 声明

- 解锁环节使用第三方改版 `lk`，**不包含在本仓库**，其来源与合法性由使用者自行判断。
- 解锁会清空数据、使保修失效、削弱设备安全边界（TEE 侧永久暴露未锁状态）。
- 备份镜像与设备强绑定，不入库；`docs/05-recovery.md` 说明如何自行生成。
