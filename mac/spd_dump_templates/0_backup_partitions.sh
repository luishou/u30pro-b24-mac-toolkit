#!/usr/bin/env bash
# 模板：备份原厂 trustos 与 init_boot 分区到 ./backup
# 使用前请将本脚本复制到你解压好的 B24 一键 Root 目录（含 ./bin/spd_dump macOS 版）
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p ./backup
echo "等待设备连接（请将 U30 Pro 彻底关机后再插数据线，建议加 sudo 运行）..."
./bin/spd_dump --wait 300 --kickto 2 exec path ./backup r trustos r init_boot reset
