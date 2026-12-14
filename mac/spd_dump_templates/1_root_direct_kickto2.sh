#!/usr/bin/env bash
# 模板：直接插电一键 Root（主模式 --kickto 2）
# 若在 macOS 上 EXEC FDL2 后报 LIBUSB_ERROR_IO，请改用 2_root_interactive_fdl2.sh 并加 sudo 运行。
set -euo pipefail
cd "$(dirname "$0")"
echo "等待设备连接（请将 U30 Pro 彻底关机后再插数据线）..."
./bin/spd_dump --wait 300 --kickto 2 exec path ./bin w trustos ./bin/tos.bin w_force init_boot ./bin/magisk.img reset
