#!/usr/bin/env bash
# Hotfix for ZTE U30 Pro (MU5358 / B24) running wu138di-global-tools v1.1.0-alpha.2:
#   1. Fixes `control.sh` `-fsS` -> `--fail -sS` (resolves HTTP_TOOL_OPTION_REJECTED on startup)
#   2. Updates `/data/adb/u30proxy/update.sh` with the latest version supporting `yaml` mode
#   3. Starts the Mihomo core and prints live status
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DEVICE="${1:-192.168.0.1:5555}"
LATEST_UPDATE_SH="$REPO_ROOT/device/u30/update.sh"

if [ ! -f "$LATEST_UPDATE_SH" ]; then
  echo "错误：未找到 $LATEST_UPDATE_SH"
  exit 1
fi

echo "[1/4] 连接设备 $DEVICE ..."
if [[ "$DEVICE" =~ ^[0-9.]+:[0-9]+$ ]]; then
  adb connect "$DEVICE"
fi
adb -s "$DEVICE" get-state

SU_BIN=$(adb -s "$DEVICE" shell -T "command -v su 2>/dev/null || ([ -x /debug_ramdisk/su ] && echo /debug_ramdisk/su) || ([ -x /sbin/su ] && echo /sbin/su)" | tr -d '\r\n ')
if [ -z "$SU_BIN" ]; then
  echo "错误：设备上未找到 su。"
  exit 1
fi

echo "[2/4] 修复 control.sh 中 http-tool 不识别 -fsS 的问题..."
adb -s "$DEVICE" shell -T "$SU_BIN -c '/data/adb/u30proxy-tools/busybox sed -i \"s/ -fsS / --fail -sS /g\" /data/adb/u30proxy/control.sh'"

echo "[3/4] 更新支持 yaml 模式的最新版 update.sh（自动备份旧版为 update.sh.bak）..."
adb -s "$DEVICE" push "$LATEST_UPDATE_SH" /data/local/tmp/u30_update_latest.sh
adb -s "$DEVICE" shell -T "$SU_BIN -c 'cp /data/adb/u30proxy/update.sh /data/adb/u30proxy/update.sh.bak 2>/dev/null || true; cp /data/local/tmp/u30_update_latest.sh /data/adb/u30proxy/update.sh && chmod 700 /data/adb/u30proxy/update.sh && rm -f /data/local/tmp/u30_update_latest.sh'"

echo "[4/4] 启动 Mihomo 核心并检查状态..."
adb -s "$DEVICE" shell -T "$SU_BIN -c '/system/bin/sh /data/adb/u30proxy/control.sh start && /system/bin/sh /data/adb/u30proxy/control.sh status'"

echo ""
echo "✅ 热修复完成！现在可以在 https://192.168.0.1:9088/ 导入 YAML 并开启透明代理。"
