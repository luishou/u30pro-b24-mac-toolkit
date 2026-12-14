# 中兴 U30 Pro (MU5358 / B24) 玩机日常速查卡片

## 一、常用后台入口

| 入口 | 地址 | 默认口令 | 说明 |
| :--- | :--- | :--- | :--- |
| **中兴原厂后台** | `http://192.168.0.1` | 机身原厂密码 | SIM 卡状态、流量统计、Wi-Fi 设置 |
| **UFI-TOOLS 高级后台** | `http://192.168.0.1:2333` | `admin` | 锁频、信号监测、短信转发、插件扩展 |
| **Clash (Mihomo) 控制台** | `https://192.168.0.1:9088/` | `2007` | 订阅/YAML 导入、测速、规则分流、透明代理 |

---

## 二、Mac 日常常用命令

### 1. 连接无线 ADB（仅连 U30 Pro Wi-Fi，不插 USB 线，关本机代理 TUN）
```bash
adb connect 192.168.0.1:5555
```
*(若提示 `5037` 端口冲突，先运行 `pkill -9 adb`。)*

### 2. 投屏操控（含临时放大与还原小屏分辨率）
```bash
adb -s 192.168.0.1:5555 shell wm size 840x840
scrcpy -s 192.168.0.1:5555
# 操作完成后还原：
adb -s 192.168.0.1:5555 shell wm size reset
```

### 3. 拉起设备端 App
```bash
# UFI-TOOLS
adb -s 192.168.0.1:5555 shell am start -n com.minikano.f50_sms/.MainActivity
# Magisk
adb -s 192.168.0.1:5555 shell monkey -p com.topjohnwu.magisk -c android.intent.category.LAUNCHER 1
```

### 4. Mihomo 核心与透明代理控制
```bash
# 查看状态
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/u30proxy/control.sh status'"
# 开启透明代理
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/u30proxy/control.sh enable'"
# 仅关闭透明代理（保留核心）
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/u30proxy/control.sh disable'"
# 重启核心（修改自定义规则后执行）
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/u30proxy/control.sh restart'"
```

### 5. `9088` 独立管理端启停与自启
```bash
# 开启开机自启
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/wu-global/manager.sh boot-on'"
# 查看状态 / 启动 / 停止
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/wu-global/manager.sh status'"
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/wu-global/manager.sh start'"
adb -s 192.168.0.1:5555 shell "/debug_ramdisk/su -c '/system/bin/sh /data/adb/wu-global/manager.sh stop'"
```

---

## 三、分流规则与自定义规则

内置规则模式（Rule）默认即实现 **局域网直连 + 中国大陆直连 + 其余全部走代理**。如需添加个人自定义规则（优先级最高）：

- **强制走代理**：`/data/adb/u30proxy/mihomo/rules/custom-proxy.yaml`
- **强制直连**：`/data/adb/u30proxy/mihomo/rules/custom-direct.yaml`

示例格式：
```yaml
payload:
  - DOMAIN-SUFFIX,example.com
```
修改后重启核心即可生效。

---

## 四、离线转换自建 VPS `vless://` 节点

```bash
python3 mac/vless_to_mihomo.py "vless://<your-link-1>" "vless://<your-link-2>" -o my_nodes.yaml
./mac/import_yaml_mac.sh my_nodes.yaml 192.168.0.1:5555
```

---

## 五、`2333` 与 `9088` 共存与日常建议

- **端口独立、互不冲突**：UFI-TOOLS（`2333`）与 Mihomo 独立控制台（`9088`）为两个独立服务，可放心同时运行，不影响网速或透明代理；如不需要锁频/短信/信号监测功能，也可随时停止 `2333` 略微省电。
- **及时修改默认口令**：建议修改 `2333`（默认 `admin`）与 `9088`（默认 `2007`）的登录口令，避免同局域网设备误操作。
- **机身小屏还原命令**：若调试后机身屏幕字体过小，执行 `adb -s 192.168.0.1:5555 shell "wm size reset; wm density reset"` 即可恢复出厂 `240x240 / 160 dpi`。
