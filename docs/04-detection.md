# 04 · 检测实测

## Momo 4.4.1（`io.github.vvb2060.mahoshojo`）

判定：**「没有发现修改，但存在可疑迹象」**，只列出两条：

| 项 | 结果 | 说明 |
|---|---|---|
| 已开启调试模式 | ⚠️ | 我们正连着 ADB，日常关掉即消失 |
| Bootloader 未锁定 | ⚠️ | 硬件证明看穿，见下 |
| Root / Zygisk / 挂载表 / SELinux | ✅ 未发现 | 隐藏生效 |

## 为什么 BL 未锁藏不住

Momo 的 Bootloader 检测走 **KeyStore Key Attestation**：
反编译 `classes.dex` 里能看到 `AndroidKeyStore`、`setAttestationChallenge`、`vvb2060/KeyAttestation` 等字符串。

它的判定依据不在系统里：App 给 TEE 一段挑战，TEE 用**芯片内烧录的私钥**签名，
并在证书里写入真实的 `verified boot state`。TEE 知道设备实际是解锁态，
用户态改属性、hook 系统调用都影响不到这个输出。

所以：

- 改版 lk 能让 `ro.boot.*` 全绿，骗过只读属性的 App；
- 骗不过 TEE；
- 唯一能让它变绿的办法是真回锁，代价是 root 消失。

## `/proc/bootconfig` 是红鲱鱼

该文件里仍是 `device_state = "unlocked"`、`verifiedbootstate = "orange"`，
但权限为 `-r--r----- root:system`，实测 shell 和 App 都读不到，**不是泄露源**。

## Play Integrity 没能验证

本机到 Google 的判定服务不通，检测 App 只会报网络错误：

```text
https://www.google.com/generate_204        -> 超时
https://play.googleapis.com/generate_204   -> 超时（判定请求走这里）
https://www.gstatic.com/generate_204       -> 通
```

结论：PIF 的配置正确且已注入（见 03 的 logcat 证据），
但要看到 BASIC / DEVICE 的实际判定，得先让手机能访问 Google。

## 边界

- 这套组合覆盖的是「读属性 / 读挂载表 / 看注入 / 看指纹」类检测，占绝大多数。
- 遇到明确要求 STRONG 完整性的场景（少数境外银行、身份认证）无解，除非真回锁。
