# 中兴 U30 Pro (MU5358 / B24) 纯 Mac 刷机与代理部署踩坑全记录

本文档完整记录在 **Apple Silicon Mac + 中兴 U30 Pro (`MU5358` / `U30ProHW1.0` / `U30ProV1.0.0B24`)** 实机操作过程中实际遇到的所有问题、根因定位与已验证的解决方案。

---

## 坑 1：macOS 下 `spd_dump` 单行刷机在 `EXEC FDL2` 后报 `LIBUSB_ERROR_IO`

- **现象**：
  执行单行一键脚本后，前面握手全部正常（`dl_diag` → `bootrom` → `EXEC FDL1` → `FDL2: incompatible partition` → `EXEC FDL2`），随后立刻报错退出：
  ```text
  EXEC FDL2
  usb_recv failed : LIBUSB_ERROR_IO
  usb_send failed : LIBUSB_ERROR_OTHER
  ```
- **说明**：
  - `FDL2: incompatible partition` 只是常规提示，不是报错；此时尚未写入任何分区，设备不会变砖。
  - macOS 下未加 `sudo` 或单行连发指令时，`libusb` 在 `EXEC FDL2` 切换阶段容易 I/O 报错。
- **解决方案**：
  1. 拔掉数据线，长按电源键 7~10 秒让设备退出下载模式并彻底关机。
  2. 使用 **`sudo`** 进入安全的 **`FDL2 >` 交互模式**：
     ```bash
     sudo ./bin/spd_dump --wait 300 --kickto 2 exec
     ```
  3. 看到 `FDL2 >` 提示符后，逐行手动执行 `r trustos` / `r init_boot` 备份，再逐行执行 `w trustos ./bin/tos.bin`、`w_force init_boot ./bin/magisk.img`、`reset`。

---

## 坑 2：刷完 Root 重启后 `adb connect 192.168.0.1:5555` 报 `Connection refused`

- **现象**：
  原厂后台 `http://192.168.0.1` 能正常打开，但 `adb connect 192.168.0.1:5555` 返回 `Connection refused`。
- **根因（多个叠加）**：
  1. **开机等待时间不足**：拆解 `magisk.img` 内的 `overlay.d/sbin/start_adbip.sh` 可见，脚本包含 `sleep 11` + 5 次 `sleep 3` 重试，设备重启进主界面后需等待 **20~30 秒** `5555` 端口才会完全就绪。
  2. **Wi-Fi 与 USB 同网段双网卡冲突**：同时用 Mac Wi-Fi（`en0`）和 USB 网卡（`en11`）连接同一台 U30 Pro 时，两张网卡同属 `192.168.0.0/24`，会导致 macOS 路由表冲突。
  3. **Mac 本机代理软件 TUN 模式干扰**：Clash/Surge 等虚拟网卡（如 `utun` `198.18.0.1`）会拦截终端 `adb` 的局域网连接。
  4. **中兴新版固件无 `#usb_port` 页面**：访问 `http://192.168.0.1/index.html#usb_port` 会直接跳回首页（该入口仅适用于旧款 F50 等机型）。
- **解决方案**：
  1. 拔掉 USB 线，Mac **仅连接 U30 Pro Wi-Fi**。
  2. 暂时关闭 Mac 本机代理软件（尤其是 TUN / 增强模式）。
  3. 重启 U30 Pro，进主界面后**等满 30 秒**再执行 `adb connect 192.168.0.1:5555`。

---

## 坑 3：`adb` 启动报错 `could not install *smartsocket* listener: Address already in use`

- **现象**：
  运行过第三方一键安装器后，再执行本机 `adb` 报 `5037` 端口已被占用。
- **根因**：
  一键安装器在临时目录启动了自己附带的旧版 `adb` 守护进程，与 Homebrew 安装的 `adb` 冲突。
- **解决方案**：
  ```bash
  pkill -9 adb
  adb connect 192.168.0.1:5555
  ```

---

## 坑 4：`scrcpy` 投屏后看不到 Magisk / UFI-TOOLS 图标，且 1.38 寸屏幕太小点不到按钮

- **现象**：
  U30 Pro 原厂小屏桌面不展示第三方 App 图标，且默认分辨率极小。
- **解决方案**：
  无需在桌面找图标，直接用命令临时放大分辨率并拉起指定 App：
  ```bash
  # 临时放大分辨率
  adb -s 192.168.0.1:5555 shell wm size 840x840
  # 拉起 Magisk
  adb -s 192.168.0.1:5555 shell monkey -p com.topjohnwu.magisk -c android.intent.category.LAUNCHER 1
  # 拉起 UFI-TOOLS
  adb -s 192.168.0.1:5555 shell am start -n com.minikano.f50_sms/.MainActivity
  # 操作完成后务必还原小屏分辨率
  adb -s 192.168.0.1:5555 shell wm size reset
  ```

---

## 坑 5：`adb shell` 执行 `su` 报 `/system/bin/sh: su: inaccessible or not found`

- **现象**：
  在 Mac 端通过 `adb shell "su -c ..."` 报找不到 `su`（加 Mac 端的 `sudo` 也无效）。
- **根因**：
  U30 Pro 的 `adb shell` 默认 `PATH` 未包含 `/debug_ramdisk`，而 Magisk 的 `su` 符号链接实际位于 `/debug_ramdisk/su -> ./magisk`。
- **解决方案**：
  在设备上调用 Root 时使用完整路径 **`/debug_ramdisk/su`**（本仓库 `mac/` 下的所有脚本均已自动探测兼容）。

---

## 坑 6：`wu138di-global-tools v1.1.0-alpha.2` 核心服务启动失败并回滚

- **现象**：
  在 `https://192.168.0.1:9088/` 点击启动核心服务失败；查看 `/data/adb/u30proxy/run/core.log` 显示 Mihomo 4ms 已启动完成，但 `/data/adb/u30proxy/run/control.log` 在 20 秒后报：
  ```text
  core authenticated API readiness failed
  transaction rolled back (exit=1)
  ```
- **根因（上游真实 Bug）**：
  1. 中兴原厂 `iptables` `INPUT` 链默认有一条 `-A INPUT -p tcp --dport 9090 -j DROP`。
  2. 虽然 `control.sh` 的 `install_protection()` 放行了 `9090`，但在紧接着的 `api_ready()` 健康检查中，脚本向自研 `http-tool`（`wu138di-http 1.1.0`）传入了合并参数 `-fsS`：
     ```sh
     "$CURL" --noproxy '*' -fsS --connect-timeout 2 --max-time 4 ...
     ```
  3. `http-tool` 不支持合并短参数 `-fsS`（仅支持 `--fail -sS`），直接返回 `HTTP_TOOL_OPTION_REJECTED`（exit code 2），导致 20 次探测全失败并触发回滚。
- **解决方案**：
  将 `/data/adb/u30proxy/control.sh` 中的 ` -fsS ` 替换为 ` --fail -sS `（或直接运行本仓库的 `./mac/hotfix_u30pro_mac.sh`）。

---

## 坑 7：网页端导入 YAML 报 `导入 YAML失败 · DEVICE_COMMAND_FAILED`

- **现象**：
  核心已启动，但在 `9088` 网页点「导入 YAML」仍报 `DEVICE_COMMAND_FAILED`；在终端直接运行 `update.sh yaml` 返回 `invalid_mode`。
- **根因**：
  设备上的旧版 `/data/adb/u30proxy/update.sh` 仅支持 `set|refresh`，不支持 `yaml` 模式。
- **解决方案**：
  使用本仓库中的新版 `device/u30/update.sh` 覆盖设备上的 `/data/adb/u30proxy/update.sh`（执行 `./mac/hotfix_u30pro_mac.sh` 会自动完成备份与更新）。

---

## 坑 8：导入 VLESS 节点后测速返回 `204`，但手机/电脑连 Wi-Fi 访问推特/Google 不通

- **现象**：
  本机 `http-tool --proxy http://127.0.0.1:7890 https://www.gstatic.com/generate_204` 返回 `204`，节点本身完全通畅，但连上 Wi-Fi 的设备依然打不开外网。
- **根因**：
  `control.sh status` 显示 `transparent=off`，透明代理尚未开启，局域网设备流量未接管进 Mihomo。
- **解决方案**：
  在 `https://192.168.0.1:9088/` 的「设置」中打开 **透明代理**，或在终端执行：
  ```bash
  adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/u30proxy/control.sh enable'"
  ```

---

## 坑 9：自建 VPS `vless://` 转 Mihomo YAML 的细节坑

- **纯数字 `short-id` 必须加双引号**：例如 `sid=88` 必须写成 `short-id: "88"`，否则 YAML 会将其解析为整数导致 Mihomo 校验失败。
- **`support-x25519mlkem768` 兼容性**：若遇到较旧版 Mihomo 内核不识别该字段，使用 `python3 mac/vless_to_mihomo.py --no-mlkem ...` 去掉即可。

---

## 坑 10：长期使用的两条铁律

1. **严禁升级设备上的 Magisk 28103**：升级或覆盖安装其他版本 Magisk 会破坏 `magisk.img` 内置的「永久禁用系统更新（OTA）」补丁；若不小心自动升级系统到更高版本，可能导致 Root 失效。
2. **保留原厂 `trustos_a` 与 `init_boot_a` 备份**：如未来需要恢复原厂状态，可通过 `spd_dump` 直接刷回备份分区。

---

## 坑 11：设备重启后 `https://192.168.0.1:9088/` 无法访问

- **现象**：
  U30 Pro 断电或重启后，无法打开 `9088` 控制台，透明代理也未自动生效。
- **根因**：
  `wu138di-global-tools` 安装器默认**不开启**管理端与代理核心的开机自启（且可能缺少 `/data/adb/service.d/u30proxy.sh` 启动钩子）。
- **解决方案**：
  运行本仓库一键自启脚本：
  ```bash
  ./mac/enable_autostart_mac.sh 192.168.0.1:5555
  ```
  之后每次重启设备，开机等待约 **30 秒**，`9088` 控制台与透明代理都会自动拉起。

---

## 坑 12：5G 满血信号下实测网速卡在 ~200Mbps 的排查

- **现象**：
  UFI-TOOLS 或原厂后台显示 5G 信号极佳（如 `N41`、`100MHz` 带宽、低 RSRP、高 SINR、签约 500Mbps），但测速一直停在 200Mbps 左右。
- **排查顺序**：
  1. **透明代理性能天花板验证**：在 `https://192.168.0.1:9088/` 临时关闭「透明代理」，立刻再测一次国内 Speedtest。若关掉后飙升至 400~500Mbps，说明硬件与 5G 均满血，~200Mbps 为便携随身 Wi-Fi 芯片跑 Mihomo 用户态透明代理转发的正常算力上限。
  2. **检查 Wi-Fi 频段与频宽**：Mac 按住 `Option` 点击顶部 Wi-Fi 图标，确认连接的是 **5GHz / Wi-Fi 6（802.11ax）** 而非 2.4GHz；可在原厂后台关闭「双频合一」，单独连接 5GHz 并开启 80MHz 频宽。
  3. **检查频段锁定**：若在 UFI-TOOLS 中手动开启了「锁定频段」，在部分区域可能影响基站自动载波聚合（CA），可尝试关闭锁定频段对比测试。

---

## 坑 13：投屏调大分辨率后机身 1.38 寸小屏字体变得极小

- **现象**：
  调试阶段执行过 `wm size 840x840` 后忘记还原，导致机身自带屏幕显示极小。
- **解决方案**：
  执行以下命令即可恢复出厂默认分辨率（`240x240` / `160 dpi`），然后按机身按键熄屏再亮屏刷新：
  ```bash
  adb -s 192.168.0.1:5555 shell "wm size reset; wm density reset"
  ```
