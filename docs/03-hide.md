# 03 · 隐藏环境

检测方看到的东西分三层，各层需要不同的手段，互相不能替代：

| 层 | 检测方读什么 | 本机手段 |
|---|---|---|
| 内核挂载表 | `/proc/self/mounts`、`mountinfo` | `kernel_umount` + 按应用点 `UMOUNT` |
| 进程内注入 | `/proc/self/maps` 里的 Zygisk 加载器 | Zygisk Assistant |
| 设备指纹 / 完整性 | Play Integrity API | PlayIntegrityFork |

## 模块清单

| 模块 | 版本 | 作用 |
|---|---|---|
| `zygisksu` | Zygisk Next 1.5.4 | 提供 Zygisk 运行时（其余模块的基础） |
| `zygisk-assistant` | 2.1.4 | 隐藏 Zygisk 注入痕迹 |
| `playintegrityfix` | v19（Fork） | 修正 Play Integrity 判定 |

```sh
adb shell 'su -c ls /data/adb/modules'
adb shell 'su -c ksud module list | grep -E "id|enabled"'
```

## UMOUNT 是按应用生效的

KernelSU 没有「对所有应用卸载模块」的开关，只有两层：

- **设置 → 卸载模块（内核级）** = `kernel_umount` 特性，功能总开关，不对任何应用生效；
- **超级用户 → 应用行右侧 `UMOUNT`** = 对该 UID 真正生效，该应用的挂载视图里看不到模块。

逐个点亮即可，改完不用重启。Zygisk Assistant 的官方说明把这一项列为必做。
同时确认 Zygisk Next 里**没有**开启「强制 DenyList」。

## PlayIntegrityFork 指纹

模块自带 `autopif4.sh` 会从 `developer.android.com` 抓 Pixel Beta 列表再调 Flash Tool 的构建 API，
但本机网络到 Google 域名超时（`wget: download timed out`），脚本必然失败。

解决办法是在 Mac 上按同样的逻辑跑一遍，再推 `pif.prop` 进手机（见 `scripts/pif-generate.sh`）：

```sh
# 手机侧
cp pif.prop /data/adb/modules/playintegrityfix/pif.prop
cd /data/adb/modules/playintegrityfix && sh ./migrate.sh -i -a pif.prop   # 扩展成完整配置
sh ./killpi.sh   # 杀掉 gms.unstable / vending，让新配置被读到
```

最终 `custom.pif.prop` 关键字段：

```ini
MANUFACTURER=Google
MODEL=Pixel 9 Pro XL
FINGERPRINT=google/komodo_beta/komodo:CANARY/ZP11.261120.006/17159518:user/release-keys
PRODUCT=komodo_beta
DEVICE=komodo
SECURITY_PATCH=2026-12-05
DEVICE_INITIAL_SDK_INT=34
spoofBuild=1
spoofProps=1
spoofProvider=0
spoofSignature=0
```

选 **Pixel 9 Pro XL（komodo）** 是为了让首版 API 落在 34 —— 脚本对 API ≥ 36 的机型会警告「可能需要 RKP keybox」。
`spoofProvider=0` 来自脚本的 `<A13` 分支（FORCE_STRONG）。

## 生效验证

```sh
adb logcat -d | grep -E 'PIF/Java:DG'
```

```text
PIF/Java:DG: [BRAND]: Redmi -> google
PIF/Java:DG: [FINGERPRINT]: Redmi/xagapro/... -> google/komodo_beta/komodo:CANARY/...
PIF/Java:DG: [PRODUCT]: xagapro -> komodo_beta
PIF/Java:DG: [ID]: UP1A.231005.007 -> ZP11.261120.006
```

DroidGuard 进程已经拿到替换后的值，说明注入成功。

## 没做的：TrickyStore / SusFS / Shamiko

- **Shamiko**：在 KernelSU 下直接拒装（版本检查不通过），实测确认。
- **TrickyStore**：解决的是 Key Attestation，需要**未被吊销的 keybox**；社区流传的基本都进了吊销列表，装了也无效。
- **SusFS**：需要重新编译带补丁的内核，LKM 模式下用不了。
