#!/usr/bin/env bash
# 模板：推荐的 macOS 交互式 FDL2 刷机脚本（解决单行脚本 EXEC FDL2 后 LIBUSB_ERROR_IO 问题）
# 请使用 sudo 运行：sudo ./2_root_interactive_fdl2.sh
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p ./backup
echo "============================================================"
echo "等待设备连接（请将 U30 Pro 彻底关机后再插数据线）..."
echo "出现 FDL2 > 提示符后，请依次手动输入以下命令（每行回车）："
echo "  1) 先备份原厂分区："
echo "     path ./backup"
echo "     r trustos"
echo "     r init_boot"
echo "  2) 写入 Root 镜像并重启："
echo "     path ./bin"
echo "     w trustos ./bin/tos.bin"
echo "     w_force init_boot ./bin/magisk.img"
echo "     reset"
echo "============================================================"
./bin/spd_dump --wait 300 --kickto 2 exec
