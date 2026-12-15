#!/usr/bin/env bash
# 一键构建 + 安装 iap2loc 到 iPhone
# 用法：bash setup.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
IPHONE_DIR="${HOME}/iphone"
SIDELOAD_DIR="$IPHONE_DIR/projects/sideload"
VENV="$IPHONE_DIR/tools/venv"

echo "=============================================="
echo " iPhone 健康功能解锁 — 一键构建"
echo "=============================================="
echo

# ---------- 代理检测（下载 GitHub 时可能需要） ----------
PROXY=""
for p in 7891 7890 7897 10809; do
  if (exec 3<>/dev/tcp/127.0.0.1/$p) 2>/dev/null; then
    PROXY="http://127.0.0.1:$p"
    break
  fi
done
if [ -n "$PROXY" ]; then
  export HTTPS_PROXY="$PROXY" HTTP_PROXY="$PROXY"
  export NO_PROXY="127.0.0.1,localhost" no_proxy="127.0.0.1,localhost"
  echo "检测到代理：$PROXY"
fi
echo

# ---------- 1. 创建目录 ----------
mkdir -p "$SIDELOAD_DIR" "$VENV"
cd "$SIDELOAD_DIR"

# ---------- 2. Python 虚拟环境 ----------
if [ ! -x "$VENV/bin/python" ]; then
  echo "[1/4] 创建 Python 虚拟环境..."
  python3 -m venv "$VENV"
fi
echo "[1/4] 安装 Python 依赖..."
"$VENV/bin/pip" install -q pymobiledevice3 fastapi uvicorn requests pydantic

# ---------- 3. libimobiledevice ----------
if ! command -v idevice_id &>/dev/null; then
  echo "[2/4] 安装 libimobiledevice..."
  sudo apt install -y libimobiledevice-utils
else
  echo "[2/4] libimobiledevice 已安装"
fi

# ---------- 4. 下载工具 ----------
echo "[3/4] 下载工具..."
if [ ! -x "$SIDELOAD_DIR/AltServer-ng" ]; then
  curl -L --retry 3 -o AltServer-ng \
    https://github.com/jaakkopalvaila/AltServer-Linux/releases/download/ng-2026-11-05/AltServer-x86_64
  chmod +x AltServer-ng
  echo "  AltServer-ng 已下载"
else
  echo "  AltServer-ng 已存在"
fi

if [ ! -f "$SIDELOAD_DIR/iap2loc.ipa" ]; then
  curl -L --retry 3 -o iap2loc.ipa \
    https://github.com/D1ngtalk/iap2loc/releases/download/v0.2.4/iap2loc-ios-bundled.ipa
  echo "  iap2loc.ipa 已下载"
else
  echo "  iap2loc.ipa 已存在"
fi

# 复制安装脚本到 sideload 目录
cp "$HERE/install.sh" "$SIDELOAD_DIR/install.sh"
chmod +x "$SIDELOAD_DIR/install.sh"

# ---------- 5. 安装 iap2loc ----------
echo "[4/4] 安装 iap2loc 到 iPhone..."
bash "$SIDELOAD_DIR/install.sh" "$SIDELOAD_DIR/iap2loc.ipa"

echo
echo "=============================================="
echo " 完成！按以下步骤在手机上配置："
echo "  1. 设置 → 通用 → VPN与设备管理 → 开发者App → 信任"
echo "  2. 打开 iap2loc，定位权限给「始终允许」+ 精确位置"
echo "  3. 无线数据选「仅限无线局域网」"
echo "  4. 设定坐标（香港中环 IFC: 22.28457, 114.15926）后点「启动定位」"
echo "  5. 胶囊显示「已生效」后，去健康核对清单开通"
echo "=============================================="
