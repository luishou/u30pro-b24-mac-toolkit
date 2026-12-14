#!/usr/bin/env bash
# Directly import a local Mihomo proxies YAML file to ZTE U30 Pro via ADB and optionally enable transparent proxy.
set -euo pipefail

YAML_FILE="${1:-}"
DEVICE="${2:-192.168.0.1:5555}"

if [ -z "$YAML_FILE" ] || [ ! -f "$YAML_FILE" ]; then
  echo "用法: $0 <本地YAML文件路径> [设备ADB地址，默认 192.168.0.1:5555]"
  exit 64
fi

if [[ "$DEVICE" =~ ^[0-9.]+:[0-9]+$ ]]; then
  adb connect "$DEVICE"
fi
adb -s "$DEVICE" get-state

SU_BIN=$(adb -s "$DEVICE" shell -T "command -v su 2>/dev/null || ([ -x /debug_ramdisk/su ] && echo /debug_ramdisk/su) || ([ -x /sbin/su ] && echo /sbin/su)" | tr -d '\r\n ')
if [ -z "$SU_BIN" ]; then
  echo "错误：设备上未找到 su。"
  exit 1
fi

echo "正在导入 $YAML_FILE 到设备 $DEVICE ..."
adb -s "$DEVICE" shell "$SU_BIN -c '/system/bin/sh /data/adb/u30proxy/update.sh yaml'" < "$YAML_FILE"
echo "✅ 导入完成！如需同时开启透明代理，请运行:"
echo "   adb -s $DEVICE shell \"$SU_BIN -c '/system/bin/sh /data/adb/u30proxy/control.sh enable'\""
