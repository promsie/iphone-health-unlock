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
     pymobiledevice3, dvt, 高血压通知]
  version: "2.0.0"
  last_updated: "2026-12-15"
  allowed-tools: Read, Write, Edit, Bash
---

# iPhone 地区受限健康功能解锁 Skill

把国行 iPhone 伪装成「人在香港、设备地区香港」，从而让健康 App 放开「高血压通知」这类按地区灰度的功能。

核心结论：**iOS 26/27 的健康功能不认开发者模式下的虚拟定位，只认「真实定位源」，而 MFi 配件定位就是它认的那一种。**

---

## 0. 三条铁律（本次实战验证）

1. **USB / DVT 虚拟定位对健康功能无效。**
   即使设备地区改成香港、SIM 卡拔出、时区变成 `Asia/Hong_Kong`、健康核对清单里能看到该功能条目，状态依然是「在你所在地区不可用」。健康功能的地区校验读的不是 DVT 那条通道。

2. **唯一可行的软件路径是让手机以为连着 MFi 定位配件。**
   `iap2loc` 的 iOS 本机版在需要改定位的 iPhone 上直接运行，不需要电脑、不需要蓝牙、不需要第二台设备。它提供的定位会被系统当成配件定位源，健康功能接受这一来源。

3. **两个模拟源不能共存，DVT 会压掉 iap2loc。**
   电脑侧 DVT 模拟在线时，iap2loc 长按刷新只会得到「未生效」。必须先 `POST /api/clear` 撤掉 DVT，iap2loc 才会显示「已生效」。

---

## 1. 适用条件（先筛，别白折腾）

### 1.1 硬件与账号硬条件

| 条件 | 要求 |
| --- | --- |
| Apple Watch | Series 9 / 10 / 11 / 12，或 Ultra 2 / 3 / 4 |
| 不支持 | SE 全系、Series 8 及更早 |
| watchOS | 最新版本 |
| iPhone | iPhone 11 及以上 |
| 手腕检测 | 必须开启 |
| 年龄 | 满 22 岁 |
| 其他 | 未怀孕、未确诊高血压 |

### 1.2 地区名单

| 地区 | 高血压通知 |
| --- | --- |
| 中国大陆 | ❌ 不在支持名单 |
| 香港 | ✅ 支持，且无审批脚注 |
| 日本 / 台湾 | ✅ 支持，但 Series 12 / Ultra 4 有审批脚注 |
| 美国 | ✅ 支持 |

> 国行自 2026-10-14 起「睡眠呼吸暂停」已正式上线，但「高血压通知」仍是灰度。部分用户入口会自行出现，可以先等，再决定是否折腾。

### 1.3 判断卡在哪一层

在 `健康 → 右上角头像 → 健康核对清单` 观察：

| 现象 | 含义 | 处理 |
| --- | --- | --- |
| A：清单里没有这一项 | 灰度未覆盖 / 设备地区不支持 | 改设备地区为香港 |
| B：有这一项，但「在你所在地区不可用」 | 地区已改对，**定位源不被接受** | 走 iap2loc 配件定位 |
| C：有「设置」按钮 | 已放开 | 直接开通 |

**关键判据**：地区已改香港 + SIM 已取 + 时区显示 `Asia/Hong_Kong`，仍然是 B → 确定是定位源问题，继续在 USB 上试不会有任何变化。

---

## 2. 最简路径

```
改设备地区为香港 → 取 SIM → 侧载 iap2loc → 配置坐标 → 验证健康功能
```

不需要网络代理、不需要热点、不需要第二台设备。手机连任意 Wi-Fi 即可。

---

## 3. 整体拓扑

```
                    ┌──────────────────────────────┐
                    │  Linux 主机                   │
                    │                              │
  USB 数据线 ────────┤  pymobiledevice3 + DVT       │  ← 通用虚拟定位（对 Health 无效）
                    │  /api/location /api/clear    │
                    └──────────┬───────────────────┘
                               │
                    ┌──────────▼───────────────────┐
                    │  iPhone (国行, iOS 27)        │
                    │  地区=香港, 无 SIM, 飞行模式  │
                    │                              │
                    │  iap2loc.app  ← 关键          │  ← 配件定位源，Health 认这个
                    └──────────────────────────────┘
```

---

## 4. 阶段一：设备侧伪装

### 4.1 改设备地区

`设置 → 通用 → 语言与地区 → 地区` → **香港**

注意区分：

| 项目 | 是否影响判定 | 操作 |
| --- | --- | --- |
| 设备地区（语言与地区） | ✅ 是主要判据 | 改成香港 |
| Apple ID 账号国家 | ❌ 不是判据 | 不要动 |
| App Store 地区 | ❌ 不是判据 | 不要动 |

### 4.2 取出 SIM 卡

`ideviceinfo | grep MobileSubscriberCountryCode` 若为 `460`（中国大陆），健康功能的校验可能读到它。用卡针取卡，不必关机。

### 4.3 网络与无线电

- 飞行模式：开
- Wi-Fi：连任意可用网络
- 蜂窝数据：关
- 蓝牙：开（最后开通手表时要用）
- 定位服务：**必须开**

### 4.4 手表

全程关机。开通完成前不要开机 —— 开机后手表会把真实位置带回来。

---

## 5. 阶段二：侧载 iap2loc（关键步骤）

### 5.1 为什么必须侧载

`iap2loc` 不在 App Store，只能自签名安装。免费 Apple ID 签名有效期 7 天，够完成一次开通。

### 5.2 工具链要求

| 组件 | 版本要求 | 说明 |
| --- | --- | --- |
| AltServer | **AltServer-Linux-NG**（`ng-2026-11-05` 或更新） | 官方 v0.0.5 是 2022 年的，对 iOS 26.4+/27 的代码签名与登录协议都不兼容 |
| anisette | `https://new.ani.sidestore.io`，**v3 协议** | v1 每次请求换身份，Apple 每次都要求验证码；v3 只 provision 一次 |
| IPA | `iap2loc-ios-bundled.ipa`（v0.2.4+） | bundled 版自带身份，优先用 |

**必须用 NG 分支的两个原因**：

1. 旧版 `ldid` 把 CMS hash agility 属性里的 SHA-256 截断成 20 字节，iOS 26.4+ 的 CoreTrust 直接拒绝，表现为「装上但闪退」。
2. 2026-09 起 `gsa.apple.com` 对 `X-Mme-Client-Info` 含 `com.apple.dt.Xcode` 的请求一律 503；2026-10 起还要求 client info 与 anisette 的 provision 平台一致。

### 5.3 下载

```bash
mkdir -p ~/iphone/projects/sideload && cd ~/iphone/projects/sideload

curl -L -o AltServer-ng \
  https://github.com/jaakkopalvaila/AltServer-Linux/releases/download/ng-2026-11-05/AltServer-x86_64

curl -L -o iap2loc.ipa \
  https://github.com/D1ngtalk/iap2loc/releases/download/v0.2.4/iap2loc-ios-bundled.ipa

chmod +x AltServer-ng
```

### 5.4 安装

用本 skill 附带的脚本（自动探测 UDID、做输入校验、按错误码给结论）：

```bash
bash ~/iphone/projects/sideload/install.sh
```

或手动：

```bash
export ALTSERVER_ANISETTE_SERVER=https://new.ani.sidestore.io
export ALTSERVER_ANISETTE_PROTOCOL=v3

./AltServer-ng -u <UDID> -a <AppleID> -p '<password>' iap2loc.ipa
```

### 5.5 输入密码时的三个坑

1. **中文输入法全角字符**：全角数字、全角括号会让 Apple 认为密码错误。
2. **末尾空格**：从密码管理器粘贴时常见。
3. **密码长度异常**：脚本会回显字符数，先核对长度再看报错。

### 5.6 两步验证

密码通过后终端出现 `Enter two factor code`，iPhone 会弹出 6 位验证码。**约 2 分钟内输入**，过期可输入 `resend` 重新要。

### 5.7 安装后信任

`设置 → 通用 → VPN与设备管理 → 开发者App → 信任`

---

## 6. 阶段三：手机上配置 iap2loc

### 6.1 首次启动的三个弹窗

| 弹窗 | 选择 | 原因 |
| --- | --- | --- |
| 允许使用无线数据 | **仅限无线局域网** | 地图瓦片需要联网；不给蜂窝权限 |
| 定位权限 | **始终允许** + 精确位置 | 退到后台后要维持定位会话 |
| 免责声明 | 同意 | — |

> 权限给「使用 App 期间」会导致切到健康 App 后会话中断，必须「始终」。

### 6.2 设定坐标

香港中环 IFC：

```
22.28457, 114.15926
```

点「启动定位」，底部按钮变红「停止定位」。

### 6.3 检查状态

顶部胶囊标签：

- `未生效 · 长按刷新` → 见阶段四
- `已生效` → 成功

---

## 7. 阶段四：让配件通道真正接管（最容易漏的一步）

### 7.1 先撤掉 DVT 模拟（如果之前用过）

```bash
curl -s -X POST http://127.0.0.1:8765/api/clear
curl -s http://127.0.0.1:8765/api/status | jq '{ddi_mounted, simulated, location}'
# 期望：ddi_mounted=true, simulated=false, location=null
```

**不清掉 DVT，iap2loc 永远是「未生效」** —— DVT 直接对 locationd 下指令，优先级高于配件通道。

> 从未用过 DVT？跳过此步，直接看 7.2。

### 7.2 刷新系统定位缓存

若撤掉 DVT 后仍未生效，按 iap2loc README 的流程：

1. `设置 → 隐私与安全性 → 定位服务` → **总开关关闭**
2. 等 **10 秒**
3. **只**打开定位服务总开关
4. 回桌面打开系统「地图」，看蓝点
5. 蓝点落在目标位置后，先开 Wi-Fi，再恢复蜂窝

### 7.3 判断是否真的接管

| 现象 | 结论 |
| --- | --- |
| App 胶囊显示「已生效」，灵动岛也显示「已生效」 | ✅ 系统已采纳 |
| 系统地图蓝点在目标城市 | ✅ 已采纳 |
| 蓝点在真实位置 | ❌ 未采纳，重做 7.1 和 7.2 |

---

## 8. 阶段五：验证健康功能

```
健康 → 右上角头像 → 健康核对清单
```

| 看到 | 处理 |
| --- | --- |
| 「高血压通知」+「设置」按钮 | ✅ 点进去按引导开通 |
| 仍是「在你所在地区不可用」 | 确认：胶囊是否「已生效」、地区是否香港、SIM 是否取出、手表是否关机 |

开通时手表开机并与手机配对，按提示完成设置。

---

## 9. 排错表

### 9.1 AltServer 错误码

| 错误码 | 含义 | 处理 |
| --- | --- | --- |
| `-22406` | Apple 在**密码校验层**拒绝 | 先确认密码（浏览器登录 appleid.apple.com 验证），再试一次 |
| `-20970` | 请求已通过全部检查，账号信息不正确 | 同上是密码问题 |
| `-1` | IDMS 响应异常，多为 anisette 协议不匹配 | 确认用 v3 + `new.ani.sidestore.io` |
| `-80043` / `-80045` / `-80046` | Apple 拒绝该 anisette 身份 | 删 `~/.config/AltServer/anisette-v3/<host>.json` 重新 provision |
| `-22411` | 验证码流程未走通（无 `au` 的 409） | 用 NG 版本，它移植了 AltSign#59 |
| `-36607` | 账号被锁 / 安全延迟 | 停手等 1–3 天，不要重试 |
| HTTP 503 | Apple 边缘节点拦截 client info | 用 NG 版本（已含 sanitizer） |

### 9.2 其他症状

| 症状 | 原因 | 处理 |
| --- | --- | --- |
| 装上但点开闪退 | 旧 ldid 签名被 CoreTrust 拒 | 换 NG 版 AltServer 重签 |
| iap2loc 一直「未生效」 | DVT 模拟在线 / 定位缓存未刷新 | `/api/clear` + 关定位服务 10 秒 |
| 切到健康 App 后回到「未启动」 | 权限不是「始终」 | 改定位权限 |
| 健康清单看不到条目 | 灰度未覆盖 | 改设备地区 + 等灰度 |
| 位置跳回大陆 | 手表开机 / DVT 已撤 / iap2loc 停了 | 重新启动 iap2loc 会话 |

---

## 10. 账号安全红线

AltServer-Linux-NG 的 README 明确警告：**反复登录失败会让 Apple 锁定账号**，维护者自己的账号四天内被锁过两次。

规则：

1. **一次失败就停手**，先读日志、找原因，不要连续重试。
2. 浏览器验证密码不算失败尝试，优先用它排查。
3. **侧载用专用小号**（在 account.apple.com 免费注册），不要用主账号。小号不登录 iCloud，装完即可弃用，锁号也不会影响照片、通讯录、查找。
4. 账号被锁后可能出现 `-36607`，需要等 1–3 天；能在线解锁就去 iforgot.apple.com。
5. 公共 anisette 服务是**共享身份**，Apple 对共享身份的登录更警惕。这不是能用配置绕过的。

---

## 11. 成功之后

| 事项 | 说明 |
| --- | --- |
| 30 天基线期 | 开通后 30 天内不会收到高血压通知，属正常 |
| 不要手动关闭 | 已开通的开关被关闭后，重新开启可能又要走一遍地区校验 |
| 定位会话 | 设置完成后可以停 iap2loc，但建议观察 1–2 天再停 |
| 恢复常规配置 | 手表开机、Wi-Fi 改回、SIM 插回、地区可改回，功能不受影响 |
| 开发者模式 | 全部稳定后再关（关掉会重启，且会失去 DVT 截屏排障能力） |
| 签名有效期 | 免费签名 7 天。仅用于「开通」这一次的话，过期无需重签 |

---

## 12. 命令速查

```bash
# 设备与状态
idevice_id -l
ideviceinfo | grep -E "RegionInfo|TimeZone|MobileSubscriberCountryCode"
curl -s http://127.0.0.1:8765/api/status | jq

# 撤掉模拟定位（让 iap2loc 接管前必做，仅用过 DVT 才需要）
curl -s -X POST http://127.0.0.1:8765/api/clear

# 远程截屏（需开发者模式 + 已挂载 DDI）
cd ~/iphone/tools && \
  ./venv/bin/pymobiledevice3 developer dvt screenshot ~/iphone/screenshots/now.png

# 启动本地定位控制台（仅用过 DVT 才需要）
cd ~/iphone/projects/location-sim && \
  nohup ~/iphone/tools/venv/bin/python app.py > ~/tmp/location-app.log 2>&1 &

# 侧载 iap2loc
bash ~/iphone/projects/sideload/install.sh
```

---

## 13. 为什么不用其他方案

| 方案 | 为什么不行 |
| --- | --- |
| 只改设备地区 | 地区对了，定位源仍是大陆，健康判定依旧拒绝 |
| 换 Apple ID 账号 | 账号国家不是判据，且会牵连 iCloud、App Store、查找 |
| 只改网络出口 IP | 健康判定读位置与地区，不读 IP |
| USB / DVT 虚拟定位 | iOS 26/27 健康功能不认开发者模拟通道（本次实测确认） |
| 蓝牙 MFi 客户端（Windows/macOS/Android） | 有效，但 Linux 无客户端，需要第二台设备 |
| iap2loc iOS 本机版 | ✅ 本方案：单机、免费、无需蓝牙 |
| MFi 定位尾插（硬件） | 有效，插上即用，适合不想折腾；需花钱等快递 |
| 等国行灰度开放 | 免费但时间不可控 |

---

## 附：本机既有环境

| 路径 | 内容 |
| --- | --- |
| `~/iphone/projects/location-sim/` | FastAPI 定位控制台（`/api/status`、`/api/location`、`/api/clear`），含 DDI 自动挂载与心跳守护。**仅用过 DVT 才需要** |
| `~/iphone/projects/location-sim/static/index.html` | Leaflet 地图界面、快捷地点、路线模拟 |
| `~/iphone/projects/sideload/` | `AltServer-ng`、`iap2loc.ipa`、`install-iap2loc.sh` |
| `~/iphone/tools/venv/` | pymobiledevice3 虚拟环境 |
| `~/iphone/screenshots/` | 远程截屏输出 |
