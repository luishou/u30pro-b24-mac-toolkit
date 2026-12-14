#!/usr/bin/env bash
# Enable autostart on reboot for both the 9088 web manager and the U30 Pro Mihomo transparent proxy.
set -euo pipefail

DEVICE="${1:-192.168.0.1:5555}"

echo "[1/3] 连接设备 $DEVICE ..."
if [[ "$DEVICE" =~ ^[0-9.]+:[0-9]+$ ]]; then
  adb connect "$DEVICE"
fi
adb -s "$DEVICE" get-state

SU_BIN=$(adb -s "$DEVICE" shell -T "command -v su 2>/dev/null || ([ -x /debug_ramdisk/su ] && echo /debug_ramdisk/su) || ([ -x /sbin/su ] && echo /sbin/su)" | tr -d '\r\n ')
if [ -z "$SU_BIN" ]; then
  echo "错误：设备上未找到 su。"
  exit 1
fi

echo "[2/3] 检查并补齐 /data/adb/service.d/u30proxy.sh 启动钩子..."
adb -s "$DEVICE" shell -T "$SU_BIN -c '
mkdir -p /data/adb/service.d
cat > /data/adb/service.d/u30proxy.sh <<EOF
#!/system/bin/sh
/system/bin/sh /data/adb/u30proxy/control.sh boot >/dev/null 2>&1 &
EOF
chmod 755 /data/adb/service.d/u30proxy.sh
touch /data/adb/u30proxy/run/autostart
'"

echo "[3/3] 开启 9088 独立管理端开机自启..."
adb -s "$DEVICE" shell -T "$SU_BIN -c '/system/bin/sh /data/adb/wu-global/manager.sh boot-on && /system/bin/sh /data/adb/u30proxy/control.sh status'"

echo ""
echo "✅ 开机自启配置完成！"
