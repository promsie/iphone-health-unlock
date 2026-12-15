#!/usr/bin/env bash
# 用免费 Apple ID 给 iap2loc 签名并安装到 iPhone
# 用法：bash install.sh [ipa路径]
# 环境变量：
#   ALTSERVER_ANISETTE_SERVER  默认 https://new.ani.sidestore.io
#   ALTSERVER_ANISETTE_PROTOCOL 默认 v3
# 重要：失败一次就停。反复登录失败会让 Apple 锁定账号。
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
IPA="${1:-$HERE/iap2loc.ipa}"
LOG="${LOG:-$HERE/install.log}"
ALTSERVER="${ALTSERVER:-$HERE/AltServer-ng}"

export ALTSERVER_ANISETTE_SERVER="${ALTSERVER_ANISETTE_SERVER:-https://new.ani.sidestore.io}"
export ALTSERVER_ANISETTE_PROTOCOL="${ALTSERVER_ANISETTE_PROTOCOL:-v3}"

echo "=============================================="
echo " iap2loc 安装器（免费签名，7 天有效）"
echo " 密码只用于向 Apple 申请开发签名，不会保存"
echo "=============================================="
echo

# ---------- 前置检查 ----------
[ -x "$ALTSERVER" ] || { echo "!! 找不到 AltServer：$ALTSERVER"; exit 1; }
[ -f "$IPA" ] || { echo "!! 找不到 IPA：$IPA"; exit 1; }

if ! command -v idevice_id &>/dev/null; then
  echo "!! 缺少 libimobiledevice，请先安装：sudo apt install libimobiledevice-utils"
  exit 1
fi

UDID="$(idevice_id -l 2>/dev/null | head -1)"
[ -n "$UDID" ] || { echo "!! 没检测到 iPhone。请插好数据线、解锁屏幕后再运行。"; exit 1; }

echo "设备 UDID : $UDID"
echo "IPA       : $(basename "$IPA")"
echo "AltServer : $ALTSERVER"
echo "anisette  : $ALTSERVER_ANISETTE_SERVER"
echo

# ---------- 读取 Apple ID ----------
read -rp "Apple ID（邮箱）: " APPLEID
read -rsp "Apple ID 密码（输入时不显示）: " PASS
echo
echo

# ---------- 输入校验 ----------
LEN=${#PASS}
printf '已读取密码：%d 个字符（只显示长度，不显示内容）\n' "$LEN"

if [ "$LEN" -lt 8 ]; then
  echo "!! 只有 $LEN 个字符，明显偏短，多半是输入出错。"
  echo "   建议先粘贴到记事本核对，或确认输入法处于英文半角状态。"
  unset PASS
  exit 1
fi

if printf '%s' "$PASS" | LC_ALL=C grep -qP '[^\x20-\x7e]'; then
  echo "!! 密码里含有非 ASCII 字符（常见于中文输入法全角符号）。"
  echo "   请切到英文输入法重新输入，本脚本已退出，未向 Apple 发送任何请求。"
  unset PASS
  exit 1
fi

if printf '%s' "$PASS" | LC_ALL=C grep -q ' $'; then
  echo "!! 密码末尾有空格，通常是复制粘贴带进来的。"
  echo "   请重新输入。本脚本已退出，未向 Apple 发送任何请求。"
  unset PASS
  exit 1
fi
echo

echo "登录中……"
echo "如果出现 \"Enter two factor code\"，请输入 iPhone 上弹出的 6 位验证码。"
echo "如果提示 resend，可以输入 resend 重新要一条验证码。"
echo "验证码有效期约 2 分钟。"
echo

# ---------- 执行 ----------
# 用环境变量传密码，避免密码出现在 ps / /proc 进程列表中
export ALTSERVER_PASSWORD="$PASS"
unset PASS

"$ALTSERVER" -u "$UDID" -a "$APPLEID" -p "$ALTSERVER_PASSWORD" "$IPA" 2>&1 | tee "$LOG"
rc=${PIPESTATUS[0]}
unset ALTSERVER_PASSWORD

echo
if [ "$rc" -ne 0 ] || grep -qi "Could not install" "$LOG"; then
  echo "=============================================="
  echo " 安装失败，已停止。不要立刻重跑。"
  echo "=============================================="
  echo
  if grep -q -- "-22406" "$LOG"; then
    cat <<'EOF'
错误码 -22406：Apple 在「密码校验」这一步拒绝。

这一层之前的所有检查（anisette、协议、iOS 版本兼容性）都已经通过，
所以只可能是下面三种之一：

  1. 密码输入有误差（全角字符、大小写、末尾空格）
  2. 密码被改过，或者记错了
  3. 账号被 Apple 锁定 / 需要先同意新条款

处理顺序：

  ① 先在电脑浏览器打开 https://appleid.apple.com 登录一次
     - 能进去  → 密码是对的，问题不在你，换思路排查
     - 进不去  → 页面会写明是密码错误还是账号锁定，按提示处理
  ② 在修好之前不要重复运行本脚本
     Apple 会在连续失败后锁定账号，解封要等好几天

处理完再跑，一次就好。
EOF
  elif grep -q -- "-20970" "$LOG"; then
    echo "错误码 -20970：账号信息不正确。请求已通过全部检查，只是密码不对。"
  elif grep -qE -- "-80043|-80045|-80046" "$LOG"; then
    echo "错误码 -8004x：Apple 拒了这个 anisette 身份。"
    echo "处理：删除 ~/.config/AltServer/anisette-v3/ 下对应 json 后重试一次。"
  elif grep -q -- "-36607" "$LOG"; then
    echo "错误码 -36607：账号被锁定或处于安全延迟，需等 1-3 天，期间不要重试。"
  elif grep -q -- "-22411" "$LOG"; then
    echo "错误码 -22411：验证码流程未走通。确认使用的是 AltServer-Linux-NG。"
  elif grep -q -- "503" "$LOG"; then
    echo "HTTP 503：Apple 拦截了 client info。确认使用的是 AltServer-Linux-NG。"
  elif grep -qi "two factor" "$LOG"; then
    echo "卡在两步验证。把上面的完整提示发出来。"
  fi
  echo
  echo "完整日志：$LOG"
  exit 1
fi

echo "=============================================="
echo " 安装完成"
echo "=============================================="
echo
echo "下一步："
echo "  1. 设置 → 通用 → VPN与设备管理 → 开发者App → 信任"
echo "  2. 打开 iap2loc，定位权限给「始终允许」+ 精确位置"
echo "  3. 无线数据选「仅限无线局域网」"
echo "  4. 设定坐标后点「启动定位」"
echo "  5. 胶囊显示「已生效」后，再去健康核对清单"
