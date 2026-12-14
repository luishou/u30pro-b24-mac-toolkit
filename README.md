# ZTE U30 Pro (MU5358 / B24) macOS 刷机、Root 与 Mihomo (Clash) 透明代理实战工具集

> 基于开源项目 [`wu138di/wu138di-global-tools`](https://github.com/wu138di/wu138di-global-tools) 整理与二次修复，专注 **Apple Silicon macOS（纯 Mac 零 Windows）** 环境下的中兴 U30 Pro 刷机、Root、UFI-TOOLS 高级后台、Mihomo（Clash Meta）透明代理与自建 VPS VLESS 节点部署。  
> 所有第三方组件与上游代码均保留原署名与许可证，详见 [NOTICE.md](NOTICE.md)。

---

## 实测通过环境

| 项目 | 实测版本 / 参数 |
| :--- | :--- |
| **设备名称** | 中兴 U30 Pro 5G 随身 Wi-Fi |
| **设备型号** | `MU5358` |
| **硬件版本** | `U30ProHW1.0` |
| **固件版本** | `U30ProV1.0.0B24`（Slot A 实测） |
| **操作电脑** | Apple Silicon Mac (`arm64` / macOS，纯原生终端，**无需 Windows / 虚拟机**) |
| **Root 方案** | `spd_dump` (`libusb`) + B24 专用 `tos.bin` & `magisk.img`（Magisk `28103` + 永久无线 ADB + 永久禁用 OTA） |
| **高级后台** | `UFI-TOOLS_WEB_V4.1.6`（`http://192.168.0.1:2333`） |
| **代理引擎** | `wu138di-global-tools v1.1.0-alpha.2` 独立端（Mihomo 内核，`https://192.168.0.1:9088/`） |
| **实测协议** | 自建 VPS **VLESS + Reality (`xtls-rprx-vision`) + TCP** 透明代理，大陆/局域网直连，其余全部代理 |

---

## 相对上游的主要修复与新增

1. **修复上游核心启动必现 Bug（`HTTP_TOOL_OPTION_REJECTED`）**：
   - 上游 `device/u30/install.sh`（及 `device/f50/install.sh`）内嵌的 `control.sh` 在 `api_ready()` 中向自研 `http-tool` 传入了合并参数 `-fsS`，而 `http-tool` 不支持 `-fsS`（仅认 `--fail -sS`），导致 Mihomo 核心 4ms 启动成功后却在 20 秒就绪检测时误判超时并自动回滚。
   - 本仓库已在源码层同时修复了 `device/u30/install.sh`、`device/f50/install.sh` 和 `standalone/cmd/http-tool/main.go`，并提供面向已部署设备的一键热修复脚本 `mac/hotfix_u30pro_mac.sh`。
2. **修复旧版 `update.sh` 导入 YAML 报 `invalid_mode`**：
   - `mac/hotfix_u30pro_mac.sh` 自动将支持 `yaml` 模式的新版 `device/u30/update.sh` 推送覆盖设备旧版（并保留 `.bak` 备份）。
3. **补全纯 macOS 原生工具链（`mac/` 目录）**：
   - `mac/install_manager_mac.sh`：Mac 原生安装独立管理端（自动兼容 `/debug_ramdisk/su`，无需 Windows `setup.cmd` / PowerShell）。
   - `mac/hotfix_u30pro_mac.sh`：一键热修复 `-fsS` 与 `update.sh` 并启动核心。
   - `mac/enable_autostart_mac.sh`：一键补齐 `/data/adb/service.d/u30proxy.sh` 并开启透明代理与 `9088` 面板开机自启。
   - `mac/import_yaml_mac.sh`：直接从 Mac 终端通过 ADB 导入本地 Mihomo YAML 文件。
   - `mac/vless_to_mihomo.py`：零依赖纯本地离线 Python 脚本，将自建 VPS 的 `vless://`（Reality / WS / gRPC）链接转换为标准 Mihomo YAML（自动为纯数字 `short-id` 加引号，避免 YAML 解析报错）。
   - `mac/spd_dump_templates/`：Mac 原生 `spd_dump` 交互式备份/刷机脚本模板。
4. **完整记录全流程实战踩坑**：
   - 详见 [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) 与 [docs/QUICK_REFERENCE.md](docs/QUICK_REFERENCE.md)。

---

## 纯 Mac 端到端完整流程概览

### 0. 准备 Mac 依赖
```bash
brew install libusb scrcpy
brew install --cask android-platform-tools
```

### 1. 备份原厂分区并刷入 B24 Root
> 本仓库不包含闭源厂商固件与镜像，请自行准备对应版本的 B24 一键 Root 包（需与本机固件 `U30ProV1.0.0B24` 完全一致）及 macOS `arm64` 版 `spd_dump`。

1. 将 macOS `arm64` 版 `spd_dump` 放入 B24 刷机包的 `bin/` 目录并赋予执行权限（`chmod +x bin/spd_dump`）。
2. 复制本仓库 `mac/spd_dump_templates/2_root_interactive_fdl2.sh` 到刷机包根目录，使用 `sudo` 运行进入安全的 `FDL2 >` 交互模式：
   ```bash
   sudo ./2_root_interactive_fdl2.sh
   ```
3. 将 U30 Pro **彻底关机** 后插入数据线，出现 `FDL2 >` 后依次执行备份与刷写：
   ```text
   path ./backup
   r trustos
   r init_boot
   path ./bin
   w trustos ./bin/tos.bin
   w_force init_boot ./bin/magisk.img
   reset
   ```
   > 务必妥善保管 `backup/` 下的原厂 `trustos_a` 与 `init_boot_a` 备份。

### 2. 连接无线 ADB 并安装 Magisk + UFI-TOOLS
1. **拔掉 USB 线**，Mac 仅连接 U30 Pro 的 Wi-Fi（并暂时关闭 Mac 本机代理软件的 TUN 模式），等设备开机满 **30 秒** 后连接：
   ```bash
   adb connect 192.168.0.1:5555
   ```
2. 安装刷机包自带的 **Magisk 28103**（切勿升级或更换其他版本，否则会破坏内置永久禁用 OTA 补丁）以及 UFI-TOOLS：
   ```bash
   adb -s 192.168.0.1:5555 install Magisk_28103_面具.apk
   adb -s 192.168.0.1:5555 install u30pro_launcher.apk
   adb -s 192.168.0.1:5555 install UFI-TOOLS_WEB_V4.1.6.apk
   ```
3. 临时调大 1.38 寸小屏分辨率并用 `scrcpy` 投屏完成 Magisk 环境修复和 UFI-TOOLS 授权：
   ```bash
   adb -s 192.168.0.1:5555 shell wm size 840x840
   scrcpy -s 192.168.0.1:5555
   # 另一终端拉起 Magisk：
   adb -s 192.168.0.1:5555 shell monkey -p com.topjohnwu.magisk -c android.intent.category.LAUNCHER 1
   # 另一终端拉起 UFI-TOOLS：
   adb -s 192.168.0.1:5555 shell am start -n com.minikano.f50_sms/.MainActivity
   # 全部完成后还原机身小屏分辨率：
   adb -s 192.168.0.1:5555 shell wm size reset
   ```

### 3. 部署独立版 Clash (Mihomo) 控制台并热修复
1. 从上游 Release 下载 `wu138di-global-tools-v1.1.0-alpha.2-windows.zip` 并解压到本地目录（例如 `~/Downloads/wu138di-global-tools`）。
2. 在本仓库根目录执行 Mac 安装与热修复脚本：
   ```bash
   ./mac/install_manager_mac.sh ~/Downloads/wu138di-global-tools 192.168.0.1:5555
   ./mac/hotfix_u30pro_mac.sh 192.168.0.1:5555
   ```

### 4. 导入自建 VPS VLESS 节点并开启透明代理
1. 使用离线脚本把你的 `vless://` 链接转换为 YAML（纯本地转换，不上传任何服务器）：
   ```bash
   python3 mac/vless_to_mihomo.py "vless://<your-vless-uri>" -o my_nodes.yaml
   ```
2. 导入设备（也可在 `https://192.168.0.1:9088/` 网页端手动导入）：
   ```bash
   ./mac/import_yaml_mac.sh my_nodes.yaml 192.168.0.1:5555
   ```
3. 打开 **`https://192.168.0.1:9088/`**（初始口令 `2007`），在「设置」中开启 **透明代理**，或终端直接开启：
   ```bash
   adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/u30proxy/control.sh enable'"
   ```
4. （可选）一键开启开机自启：
   ```bash
   ./mac/enable_autostart_mac.sh 192.168.0.1:5555
   ```

---

## 文档导航

- [完整踩坑记录与排查指南 (docs/TROUBLESHOOTING.md)](docs/TROUBLESHOOTING.md)
- [日常速查卡片 (docs/QUICK_REFERENCE.md)](docs/QUICK_REFERENCE.md)
- [上游组件与开源许可说明 (NOTICE.md)](NOTICE.md)

---

## 致谢与免责声明

- 上游独立管理端与设备脚本来自 [`wu138di/wu138di-global-tools`](https://github.com/wu138di/wu138di-global-tools)。
- UFI-TOOLS 平台来自 [`kanoqwq/UFI-TOOLS`](https://github.com/kanoqwq/UFI-TOOLS)。
- 刷机存在一定风险，请务必核对设备型号与固件版本号完全一致，并做好原厂分区备份。本仓库不包含任何个人节点、订阅链接、密钥或闭源固件。
