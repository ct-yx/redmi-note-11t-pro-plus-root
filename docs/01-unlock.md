# 01 · 永久解锁与伪回锁

## 原理

官方 `lk`（Little Kernel，联发科的引导阶段）会在 fastboot 下发解锁命令时校验签名，并读取安全芯片里的锁状态。
改版 `lk` 做了两件事：

1. 让 fastboot 的 `flashing unlock` 不再被拒，把锁状态位清掉；
2. 在启动时把传给内核的 `androidboot.*` 字符串改成「已锁 / green」，让 Android 侧看起来是回锁状态（社区叫**伪回锁**）。

它**不触碰** TEE 里的真实锁状态，所以 Key Attestation 仍会报告未锁（见 [04 检测](04-detection.md)）。

## 流程（概括）

```text
1. 解锁前：fastboot 读 lk_a / lk_b 备份（出问题唯一的恢复材料）
2. 刷入改版 lk 到 lk_a、lk_b（两个槽都刷，避免切槽后失效）
3. 工具算码下发解锁 → 解锁工具在收尾阶段会：重刷 lk → set_active other →
   erase frp / userdata / metadata → reboot
4. 首次开机进系统，此时 Android 侧仍显示 orange / unlocked
5. 再次刷入补丁 lk 并重启 → Android 侧变为 locked / green（伪回锁）
```

> 第 3 步的收尾动作来自工具反编译出的逻辑，属于该工具自身行为，不是通用步骤。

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
- **不要刷回官方 lk**：会真的回锁，root 立刻失效，且解锁流程要重走一遍。
- 解锁会清空数据、使保修失效。
