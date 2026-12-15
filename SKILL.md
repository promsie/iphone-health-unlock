---
name: iphone-health-region-unlock
description: >-
  Unlock region-gated Apple Health features (高血压通知 / hypertension notifications, 睡眠呼吸暂停 /
  sleep apnea) on a China-region iPhone by making the device appear to be in Hong Kong. Covers the
  full chain: device region change + SIM removal, sideloading iap2loc
  (AltServer-Linux-NG + anisette v3) so the iPhone accepts an MFi accessory location source that
  Health actually honours. Use when 健康核对清单 shows the feature but says 「在你所在地区不可用」,
  when DVT/USB location spoofing is ignored by Health on iOS 26/27, or when AltServer fails with
  -22406 / -20970 / -80043 / -80045 / -80046 / -36607 during free-Apple-ID signing.
  Triggers zh: 高血压通知 / 睡眠呼吸暂停 开通 / 地区不可用 / 健康核对清单 / 虚拟定位 / iap2loc /
  改地区没用 / AltServer 报错. Do NOT use for genuine hardware gating (Apple Watch SE, Series 8 or
  older), age < 22, or an account/region that is legitimately unsupported.
metadata:
  category: ios-device
  tags:
    [ios, iphone, apple-watch, health, hypertension, sleep-apnea, region-unlock,
     virtual-location, iap2loc, mfi, altstore, altserver, anisette, sideload,
     高血压通知]
  version: "2.1.0"
  last_updated: "2026-12-15"
  allowed-tools: Read, Write, Edit, Bash
---

# iPhone 地区受限健康功能解锁 Skill

把国行 iPhone 伪装成「人在香港、设备地区香港」，从而让健康 App 放开「高血压通知」这类按地区灰度的功能。

核心结论：**iOS 26/27 的健康功能不认开发者模式下的虚拟定位，只认「真实定位源」，而 MFi 配件定位就是它认的那一种。**

---

## 0. 三条铁律（实战验证）

1. **USB / DVT 虚拟定位对健康功能无效。** 即使设备地区改成香港、SIM 卡拔出、时区变成 `Asia/Hong_Kong`，健康功能的状态依然是「在你所在地区不可用」。

2. **唯一可行的软件路径是让手机以为连着 MFi 定位配件。** `iap2loc` 的 iOS 本机版在需要改定位的 iPhone 上直接运行，不需要电脑、不需要蓝牙、不需要第二台设备。

3. **两个模拟源不能共存。** 如果之前用过 DVT 模拟定位，必须先撤掉，iap2loc 才会接管。

---

## 1. 适用条件（先筛，别白折腾）

| 条件 | 要求 |
| --- | --- |
| Apple Watch | Series 9 / 10 / 11 / 12，或 Ultra 2 / 3 / 4 |
| 不支持 | SE 全系、Series 8 及更早 |
| iPhone | iPhone 11 及以上 |
| 手腕检测 | 必须开启 |
| 年龄 | 满 22 岁 |
| 其他 | 未怀孕、未确诊高血压 |

地区支持：中国大陆 ❌ / 香港 ✅ / 日本 ✅ / 台湾 ✅ / 美国 ✅

> 国行自 2026-10-14 起「睡眠呼吸暂停」已正式上线，但「高血压通知」仍是灰度。部分用户入口会自行出现，可以先等。

## 2. 判断卡在哪一层

在 `健康 → 右上角头像 → 健康核对清单` 观察：

| 现象 | 含义 | 处理 |
| --- | --- | --- |
| 清单里没有这一项 | 灰度未覆盖 | 改设备地区为香港 |
| 有这一项但「在你所在地区不可用」 | 地区对了，**定位源不被接受** | 走 iap2loc 配件定位 |
| 有「设置」按钮 | 已放开 | 直接开通 |

**关键判据**：地区已改香港 + SIM 已取 + 时区显示 `Asia/Hong_Kong`，仍然是「在你所在地区不可用」→ 确定是定位源问题。

---

## 3. 操作流程

### 阶段一：设备侧伪装

1. **改设备地区**：`设置 → 通用 → 语言与地区 → 地区` → **香港**

   | 项目 | 是否影响判定 | 操作 |
   | --- | --- | --- |
   | 设备地区（语言与地区） | ✅ 是主要判据 | 改成香港 |
   | Apple ID 账号国家 | ❌ 不是判据 | 不要动 |
   | App Store 地区 | ❌ 不是判据 | 不要动 |

2. **取出 SIM 卡**：用卡针取卡，不必关机

   ```bash
   ideviceinfo | grep MobileSubscriberCountryCode
   # 若为 460（中国大陆），健康校验可能读到它
   ```

3. **网络与无线电**：
   - 飞行模式：开
   - Wi-Fi：连任意可用网络
   - 蜂窝数据：关
   - 蓝牙：开（最后开通手表时要用）
   - 定位服务：**必须开**

4. **手表**：全程关机。开通完成前不要开机。

### 阶段二：侧载 iap2loc

```bash
bash install.sh
```

脚本会自动探测 UDID、校验密码输入、按错误码给诊断。

安装后信任：`设置 → 通用 → VPN与设备管理 → 开发者App → 信任`

### 阶段三：手机上配置 iap2loc

首次启动三个弹窗：

| 弹窗 | 选择 | 原因 |
| --- | --- | --- |
| 允许使用无线数据 | **仅限无线局域网** | 地图瓦片需要联网；不给蜂窝权限 |
| 定位权限 | **始终允许** + 精确位置 | 退到后台后要维持定位会话 |
| 免责声明 | 同意 | — |

> 权限给「使用 App 期间」会导致切到健康 App 后会话中断，必须「始终」。

设定坐标（香港中环 IFC）：`22.28457, 114.15926`

点「启动定位」，底部按钮变红「停止定位」。

### 阶段四：验证健康功能

```
健康 → 右上角头像 → 健康核对清单
```

| 看到 | 处理 |
| --- | --- |
| 「高血压通知」+「设置」按钮 | ✅ 点进去按引导开通 |
| 仍是「在你所在地区不可用」 | 确认：胶囊是否「已生效」、地区是否香港、SIM 是否取出、手表是否关机 |

> 若 iap2loc 显示「未生效」：关闭定位服务总开关 10 秒后重新打开，再看系统地图蓝点是否在目标位置。

---

## 4. 排错表

| 错误码 / 症状 | 原因 | 处理 |
| --- | --- | --- |
| `-22406` | Apple 在密码校验层拒绝 | 浏览器登录 appleid.apple.com 验证密码，再试一次 |
| `-20970` | 账号信息不正确 | 同上是密码问题 |
| `-1` | anisette 协议不匹配 | 确认用 v3 + `new.ani.sidestore.io` |
| `-80043` / `-80045` / `-80046` | Apple 拒绝 anisette 身份 | 删 `~/.config/AltServer/anisette-v3/<host>.json` 重新 provision |
| `-22411` | 验证码流程未走通 | 用 NG 版本（移植了 AltSign#59） |
| `-36607` | 账号被锁 / 安全延迟 | 停手等 1–3 天，不要重试 |
| HTTP 503 | Apple 拦截 client info | 用 NG 版本（已含 sanitizer） |
| 装上但闪退 | 旧 ldid 签名被 CoreTrust 拒 | 换 NG 版 AltServer 重签 |
| iap2loc 一直「未生效」 | 定位缓存未刷新 | 关定位服务 10 秒后重新打开 |
| 切到健康 App 后「未启动」 | 权限不是「始终」 | 改定位权限 |

---

## 5. 账号安全红线

**反复登录失败会让 Apple 锁定账号。**

1. 一次失败就停手，先读日志找原因
2. **侧载用专用小号**（account.apple.com 免费注册），不要用主账号
3. 账号被锁后可能出现 `-36607`，需等 1–3 天
4. 公共 anisette 服务是共享身份，Apple 对共享身份的登录更警惕

---

## 6. 成功之后

- 开通后 30 天内不会收到高血压通知，属正常（基线期）
- 已开通的开关不要手动关闭，重新开启可能又要走地区校验
- 免费签名 7 天，仅用于开通这一次的话过期无需重签
- 设置完成后可以停 iap2loc，但建议观察 1–2 天再停
- 恢复常规配置：手表开机、Wi-Fi 改回、SIM 插回、地区可改回，功能不受影响

---

## 7. 为什么不用其他方案

| 方案 | 为什么行/不行 |
| --- | --- |
| 只改设备地区 | 地区对了，定位源仍是大陆，健康判定依旧拒绝 |
| 换 Apple ID 账号 | 账号国家不是判据，且会牵连 iCloud、App Store、查找 |
| 只改网络出口 IP | 健康判定读位置与地区，不读 IP |
| USB / DVT 虚拟定位 | iOS 26/27 健康功能不认开发者模拟通道（实测确认） |
| 蓝牙 MFi 客户端（Windows/macOS/Android） | 有效，但需要第二台设备 |
| **iap2loc iOS 本机版** | ✅ 本方案：单机、免费、无需蓝牙 |
| MFi 定位尾插（硬件） | 有效，插上即用，适合不想折腾；需花钱等快递 |
| 等国行灰度开放 | 免费但时间不可控 |
