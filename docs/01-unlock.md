# 01 · 永久解锁与伪回锁

## 原理

官方 `lk`（Little Kernel，联发科的引导阶段）会在 fastboot 收到解锁命令时校验签名，并读取安全芯片里的锁状态。
改版 `lk` 做了两件事：

1. 让 fastboot 的解锁命令不再被拒，锁状态位被清掉；
2. 启动时把传给内核的 `androidboot.*` 字符串改成「已锁 / green」，让 Android 侧看起来是回锁状态（社区叫**伪回锁**）。

它**不触碰** TEE 里的真实锁状态，所以 Key Attestation 仍会报告未锁（见 [04 检测](04-detection.md)）。

## 改版 lk 到底改了什么（实测）

把原厂 `lk_a` 与刷入的改版 `lk` 逐字节对比：

| 项 | 值 |
|---|---|
| 原厂 `lk_a` 大小 | 8,388,608 B（8 MB 分区，2,845,216 B 之后全零填充） |
| 改版 `lk` 大小 | 2,845,216 B |
| 差异区间数 | **175,943** |
| 差异总字节 | **1,428,973**（占有效区 ~50%） |

也就是说这**不是一个小补丁**，而是一整套重新编译过的 lk 镜像；无法用 diff 形式表达，只能分发二进制本身。

差异里能辨认出的内容：

- `0x0C3EF4` 附近是一张 X.509 证书（`0x0C40F3` 起有 `30 82 02 81` DER 头），改版在证书链里做了替换；
- `0x0B0486` 附近是版本字符串，原厂 `...06` / `3` / `55` → 改版 `...10` / `4` / `00`；
- 其余为大量代码段改动。

改版 lk 的 build 串：`77b7e94ca_202510141203`。

## 为什么仓库里没有这个文件

改版 lk 是**第三方**产物（随某个「一键解锁」包分发），我们没有它的源码，也无法从原厂镜像复现。
把它上传到公开仓库等于再分发一份被修改过的联发科/小米引导程序，风险由仓库所有者承担（DMCA、仓库被封）。
所以本仓库只给出**校验值**，让使用者自己确认拿到的文件对不对：

| 文件 | SHA-256 |
|---|---|
| 原厂 `lk_a` | `a7cde2f259d6235e2014ceb0b585f31954cd99c36890a18bb49c904406ba2396` |
| 原厂 `lk_b` | `751b12486f43ab08fb5da88f12ace61e5c00e3ce5db5e06fbbcb721b2701f307` |
| 改版 `lk`（本机刷入的） | `cf8f2d28430a9a707089b0a02946aebea6be4fef5cafea5ab91122a12087a900` |
| 原厂 `boot`（OS2.0.12） | `77c6ac236965f72e7ee4a3f265331edb7adee987e35d4cc7811fe6f8f3aa8dbf` |
| KernelSU 补丁 `boot` | `9bf2d3e296cbeb685d3e68f1d4faa73ff4805511e08aa310880e7747f0ef721a` |

## 完整流程

```sh
# 0) 进 Android，先备份（唯一恢复材料）
sh scripts/unlock.sh backup

# 1) 进 fastboot：关机 → 按住 音量下 + 电源

# 2) 刷改版 lk 到两个槽
LK_PATCHED=/path/to/lk_patched.img sh scripts/flash-lk.sh

# 3) 解锁
fastboot flashing unlock
fastboot getvar unlocked     # -> yes
fastboot getvar secure       # -> no

# 4) 清分区（解锁后首启必需，抹掉全部数据）
fastboot erase frp
fastboot erase userdata
fastboot erase metadata
fastboot reboot

# 5) 首次开机进系统。此时 Android 侧仍是 orange / unlocked

# 6) 再刷一次改版 lk（伪回锁），重启
LK_PATCHED=/path/to/lk_patched.img sh scripts/flash-lk.sh
fastboot reboot
```

第 4 步的 `erase frp/userdata/metadata` 与第 6 步的「再刷一次」来自第三方工具收尾阶段的行为（反编译确认：`erase frp`、`erase userdata`、`erase metadata`、`set_active other`、`reboot`），属于该工具自身流程。

> 本机当时第 3 步是由那个工具下发解锁的，`fastboot flashing unlock` 这条标准命令**未在实机验证**；
> 若被拒绝，说明 lk 没刷对或没刷到当前槽。

## 验证

```sh
# fastboot 侧：真实解锁状态
fastboot getvar unlocked     # -> yes
fastboot getvar secure       # -> no
fastboot getvar current-slot # -> b

# Android 侧：伪回锁后的属性
adb shell getprop ro.boot.flash.locked           # -> 1
adb shell getprop ro.boot.verifiedbootstate      # -> green
adb shell getprop ro.boot.vbmeta.device_state    # -> locked
adb shell getprop ro.secureboot.lockstate        # -> locked
```

实测：fastboot 为 `unlocked: yes` / `secure: no`，Android 侧全部显示已锁，两者并存就是伪回锁生效的特征。

## 伪回锁的边界

改版 lk 只改了自己传给内核的参数，**没有改 `/proc/bootconfig` 里的原文**：

```text
androidboot.vbmeta.device_state = "unlocked"
androidboot.verifiedbootstate  = "orange"
```

但该文件权限是 `-r--r----- root:system`，shell 和应用都读不到（实测 `cat` 报 Permission denied），
所以它**不是**普通 App 的泄露源。真正会泄露的是 TEE（见 04）。

## 风险

- **OTA 会覆盖 lk**：升级后伪回锁失效，甚至可能真回锁。升级前先备份，升级后用备份里的补丁 lk 重刷。
- **刷回原厂 lk 不会重新上锁**（实测依据见下）。它只会让 Android 侧回到真实的 `orange` 状态，root 仍在。
- **不要执行 `fastboot flashing lock`**：那会真回锁，而 boot 是改过的（KernelSU），AVB 校验失败将无法开机。

### 为什么刷回原厂 lk 不会回锁（实测）

解锁状态存在 `seccfg` 分区，结构为 `SecCfgV4`：

```
offset 0x00  start_magic = 0x4D4D4D4D "MMMM"
offset 0x04  seccfg_ver  = 4
offset 0x08  seccfg_size = 60
offset 0x0C  lock_state  = 3   -> LockState::Unlock
offset 0x10  dm_verity_state = 0
offset 0x18  end_magic = 0x45454545 "EEEE"
```

本机导出实测 `lock_state = 3`（Unlock），说明解锁是**真写进分区**的，不是靠补丁 lk 假装。
原厂 lk 读到同一个值，同样会按已解锁处理（`verifiedbootstate = orange`）。

所以「伪回锁」只是补丁 lk 额外加的一层显示，原厂 lk 没这层而已。
- 解锁会清空数据、使保修失效。
