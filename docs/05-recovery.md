# 05 · 备份与恢复

## 必须自己备份的东西

镜像与设备强绑定，**不在本仓库**。刷机前先在 Mac 上留一份：

```sh
sh scripts/backup-stock.sh   # 输出到 ~/Downloads/note11tp_unlock_backup/
```

| 文件 | 内容 | 用途 |
|---|---|---|
| `lk_a_backup.img` / `lk_b_backup.img` | 原厂 lk | 出问题时对照 |
| `boot_a_backup.img` | 原厂 boot | 回官方系统 |
| `boot_OS2.0.12_stock.img` | 同版本原厂 boot | 重新做 KSU 补丁 |
| `lk_patched.img` | 改版 lk | 恢复解锁 / 伪回锁 |
| `boot_ksu_patched.img` | 带 KernelSU 的 boot | 恢复 root |

## 恢复命令

```sh
# 恢复 root（root 丢失但解锁还在）
fastboot flash boot boot_ksu_patched.img

# 恢复解锁 / 伪回锁（OTA 覆盖了 lk 之后）
fastboot flash lk_a lk_patched.img
fastboot flash lk_b lk_patched.img
fastboot reboot
```

## 注意

- 刷回 `lk_*_backup.img` **不会**重新上锁（解锁状态在 `seccfg`，`lock_state = 3`），
  但会失去伪回锁显示，Android 侧变回 `orange`。**不要**执行 `fastboot flashing lock`，那才是真回锁。
- 两个槽都要刷，否则切槽后失效。
- `fastboot getvar unlocked` 是判断解锁是否还在的最直接依据。
