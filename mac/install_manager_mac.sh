#!/usr/bin/env bash
# macOS native installer for wu138di-global-tools standalone manager on ZTE U30 Pro (MU5358 / B24)
# Equivalent to upstream install.ps1, with automatic /debug_ramdisk/su detection.
set -euo pipefail

RELEASE_DIR="${1:-}"
DEVICE="${2:-192.168.0.1:5555}"

if [ -z "$RELEASE_DIR" ]; then
  echo "用法: $0 <解压后的Release目录> [设备ADB地址，默认 192.168.0.1:5555]"
  echo "示例: $0 ~/Downloads/wu138di-global-tools-v1.1.0-alpha.2 192.168.0.1:5555"
  exit 64
fi

if ! command -v adb >/dev/null 2>&1; then
  echo "错误：未找到 adb，请先执行: brew install --cask android-platform-tools"
  exit 1
fi

echo "[1/4] 连接设备 $DEVICE ..."
if [[ "$DEVICE" =~ ^[0-9.]+:[0-9]+$ ]]; then
  adb connect "$DEVICE"
fi
adb -s "$DEVICE" get-state

echo "[2/4] 自动探测设备 Root (su) 路径..."
SU_BIN=$(adb -s "$DEVICE" shell -T "command -v su 2>/dev/null || ([ -x /debug_ramdisk/su ] && echo /debug_ramdisk/su) || ([ -x /sbin/su ] && echo /sbin/su)" | tr -d '\r\n ')
if [ -z "$SU_BIN" ]; then
  echo "错误：设备上未找到 su，请确认已完成 Root 并在 Magisk 中允许 Shell 权限。"
  exit 1
fi
echo "检测到 su 路径: $SU_BIN"

UID_OUT=$(adb -s "$DEVICE" shell -T "$SU_BIN -c 'id -u'" | tr -d '\r\n ')
if [ "$UID_OUT" != "0" ]; then
  echo "错误：未获取到 Root 权限（返回: $UID_OUT），请在 Magisk（scrcpy 投屏）中允许 Shell 的 Root 请求后重试。"
  exit 1
fi

STAGE="/data/local/tmp/wu-global-transfer-$(date +%Y%m%dT%H%M%S)-$$"
echo "[3/4] 推送安装文件到 $STAGE ..."
adb -s "$DEVICE" shell "mkdir -p $STAGE"

for f in global-manager-arm64 manager.sh install-device.sh root-env.sh DEVICE-SHA256SUMS.txt; do
  if [ ! -f "$RELEASE_DIR/$f" ]; then
    echo "错误：Release 目录缺少必要文件: $RELEASE_DIR/$f"
    exit 1
  fi
  adb -s "$DEVICE" push "$RELEASE_DIR/$f" "$STAGE/$f"
done

echo "[4/4] 在设备端执行离线安装（自动校验 SHA256 并启动管理端）..."
adb -s "$DEVICE" shell -T "$SU_BIN -c '/system/bin/sh $STAGE/install-device.sh $STAGE'"

echo ""
echo "✅ 独立管理端安装完成！"
echo "   控制台地址: https://192.168.0.1:9088/ （默认口令 2007，首次自签名证书请点继续访问）"
echo "   如遇到核心无法启动或 YAML 导入报错，请继续运行: ./mac/hotfix_u30pro_mac.sh $DEVICE"
