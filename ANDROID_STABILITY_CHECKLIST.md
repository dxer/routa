# Android 稳定性与省电真机验证清单

> 目标：验证 Routa 在真实设备上的连接稳定、状态一致、省电与覆盖升级。每组设备/ROM 建议完整走一遍并记录结果。

## 准备

- 安装 release 签名 APK（或同签名 debug 构建），记录设备型号、Android 版本、ROM。
- 电脑执行 `adb devices` 确认在线。
- 测试前确保至少导入一个可用订阅并能正常连接。
- 每项测试后记录：日期 / 设备 / 用例编号 / 结果（通过/失败）/ 现象与日志。

## 用例

| 编号 | 场景 | 操作步骤 | 预期 |
| :--- | :--- | :--- | :--- |
| S1 | 正常连接/断开 | 连接 → 观察通知与首页 → 断开 | 通知显示节点/模式/速率/计时；断开后通知与前台服务消失，首页回到未连接 |
| S2 | UI 进程被回收后恢复 | 连接后按 Home / 划掉最近任务（保留 `:vpn` 进程）→ 重新打开 App（可用 `adb shell am kill app.routa.routa` 模拟仅杀 UI 进程） | App 显示已连接，计时继续；节点、模式、通知内容一致；可正常断开/切换节点 |
| S3 | Wi-Fi ↔ 蜂窝切换 | 连接状态下切换 Wi-Fi 与移动数据（开关 Wi-Fi / 飞行模式 5 秒再关） | 网络恢复后自动可用；无需手动重连；通知速率恢复；必要时验证出口 IP 变化 |
| S4 | 息屏 / 亮屏 | 连接后锁屏 10 分钟再解锁 | 锁屏期间通知速率停止刷新（无高频更新）；解锁后速率恢复；网络正常 |
| S5 | 强杀 App | 连接后执行 `adb shell am force-stop app.routa.routa` → 重新打开 | 重新打开显示未连接（不能“假已连接”）；重新连接成功 |
| S6 | 系统回收 / 后台限制 | 开启开发者选项“不保留活动”或系统省电限制后，后台放置 10 分钟再返回 | 返回后状态与实际一致（已连接可操作 / 被杀则显示未连接可重连） |
| S7 | 权限撤销 / 被其他 VPN 抢占 | 连接后在系统设置撤销 VPN 权限，或启动另一个 VPN App | Routa 断开并清理通知；回到 Routa 显示未连接，重新连接时重新弹权限确认 |
| S8 | Always-on VPN | 设置 → 系统 VPN 设置 → 为 Routa 打开 Always-on（如系统支持）→ 重启手机 → 解锁 | 重启后通知出现、网络可用；关闭 Always-on 后恢复普通模式 |
| S9 | 更新覆盖安装 | 构建更高版本号且同一签名的 APK → App 内检查更新 → 下载并安装 | 覆盖安装成功；配置、订阅与凭据保留；连接功能正常 |
| S10 | 端口配置冷启动 | 修改 Clash API / 混合端口为非默认值 → 连接 → 杀 UI 进程 → 重新打开 | 首页/连接列表/实时流量正常刷新（端口未回退到 9090） |
| S11 | TUN 高级设置 | 连接状态下修改 MTU（如 1400）或开启/关闭严格路由 | 自动重启 VPN 后重新连接成功、流量正常；MTU 配置生效；严格路由开启后应用无法绕过 VPN |
| S12 | 首次离线规则集 | 清除应用数据后断网（或直连受限）首次启动 | 规则集页显示 17 个内置 `.srs` 规则集可用（来自安装包，不等待 CDN）；连接后缺失规则集会经本地代理自动补齐并提示/热重载 |
| S13 | 配色与动态取色 | 分别切换浅色/深色/跟随系统与 Android 12+ 动态取色 | 连接表盘、导航指示、分段控件、开关、折线/箭头使用同一主色；旧 `obsidian` 设置自动迁移为 Google Blue；无硬编码色块造成的冲突 |

## 省电与内存采样

在连接稳定后依次采样：前台亮屏 5 分钟、退到后台 10 分钟、息屏 30 分钟。

```bash
# UI 进程与 :vpn 进程内存（Windows PowerShell 用 Select-String "TOTAL PSS"）
adb shell dumpsys meminfo app.routa.routa | grep -E "TOTAL PSS|App SUMMARY"
adb shell dumpsys meminfo app.routa.routa:vpn | grep -E "TOTAL PSS|App SUMMARY"

# CPU / 唤醒情况（对比息屏前后）
adb shell dumpsys cpuinfo | grep -i routa
adb shell dumpsys power | grep -E "mWakefulness|Wake Locks"

# 电量统计（测试前先 reset）
adb shell dumpsys batterystats --reset
adb shell dumpsys batterystats --since 0 | grep -i -A3 routa

# 关键日志
adb logcat -d -s RoutaVpnService
```

记录模板：

| 场景 | UI 进程 PSS | `:vpn` 进程 PSS | 备注（CPU/唤醒/异常） |
| :--- | :--- | :--- | :--- |
| 前台亮屏 5 分钟 | | | |
| 后台 10 分钟 | | | |
| 息屏 30 分钟 | | | |

关注点：

- 息屏/后台不应存在由通知速率流、遥测、连接轮询或自动更新定时器引起的周期性唤醒。
- `:vpn` 进程应保持独立且内存稳定，长时间挂机无持续上涨。
- 出现异常时保留 `adb logcat -d -s RoutaVpnService` 输出并记录复现步骤。
