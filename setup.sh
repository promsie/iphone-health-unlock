#!/usr/bin/env bash
# 一键构建 + 安装 iap2loc 到 iPhone
# 用法：bash setup.sh
# 要求：Linux x86_64 + libimobiledevice + iPhone 已通过 USB 连接
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
IPHONE_DIR="${HOME}/iphone"
SIDELOAD_DIR="$IPHONE_DIR/projects/sideload"

echo "=============================================="
echo " iPhone 健康功能解锁 — 一键构建"
echo "=============================================="
echo

# ---------- 1. 平台检查 ----------
ARCH="$(uname -m)"
if [ "$ARCH" != "x86_64" ]; then
  echo "!! 仅支持 x86_64 架构，当前为 $ARCH"
  echo "   AltServer-Linux-NG 暂无 ARM64 构建。"
  echo "   请手动从 https://github.com/jaakkopalvaila/AltServer-Linux/releases 查看"
  exit 1
fi
if [ "$(uname -s)" != "Linux" ]; then
  echo "!! 仅支持 Linux，macOS 请使用 AltServer 官方版"
  exit 1
fi

# ---------- 2. libimobiledevice ----------
if ! command -v idevice_id &>/dev/null; then
  echo "[1/3] 安装 libimobiledevice..."
  sudo apt install -y libimobiledevice-utils
else
  echo "[1/3] libimobiledevice 已安装"
fi

# ---------- 3. 创建目录 ----------
mkdir -p "$SIDELOAD_DIR"
cd "$SIDELOAD_DIR"

# ---------- 4. 下载工具 ----------
echo "[2/3] 下载工具..."

if [ ! -x "$SIDELOAD_DIR/AltServer-ng" ]; then
  echo "  下载 AltServer-ng..."
  curl -L --retry 3 -o AltServer-ng \
    https://github.com/jaakkopalvaila/AltServer-Linux/releases/download/ng-2026-11-05/AltServer-x86_64
  chmod +x AltServer-ng
  echo "  AltServer-ng 已下载"
else
  echo "  AltServer-ng 已存在"
fi

if [ ! -f "$SIDELOAD_DIR/iap2loc.ipa" ]; then
  echo "  下载 iap2loc.ipa..."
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
echo "[3/3] 安装 iap2loc 到 iPhone..."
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
