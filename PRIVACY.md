# Routa 隐私说明 / Privacy Policy

最后更新：2026-02-08（随版本发布更新）

Routa 是一个本地优先的代理客户端：**无账号、无遥测、无广告、无远程配置**。本说明解释应用会处理哪些数据、何时联网以及权限用途。

## 1. 我们不收集什么

- 不收集账号信息（Routa 没有账号系统）
- 不收集使用统计、崩溃遥测、设备标识、广告 ID 或行为分析
- 不上传节点配置、订阅链接、分流规则、日志或备份
- 应用内没有第三方分析 SDK / 广告 SDK

## 2. 仅保存在本机的数据

以下数据默认只保存在设备本地应用目录：

- 应用设置（主题、语言、DNS、端口、TUN 参数等）
- 订阅链接、自定义请求头、User-Agent、解析后的节点
- 自定义节点组、场景卡片、分流规则、规则集索引
- 本地自动快照与备份文件
- Tailscale Auth Key 与 WebDAV 凭据（WebDAV 密码与 Tailscale Auth Key 会从导出/同步备份中剔除）
- WebDAV 同步信息、诊断日志缓冲（仅内存与用户主动导出的文件）

卸载应用或清除应用数据后，上述本地数据会一并删除。

## 3. 何时会联网

只有在你主动操作或连接代理时才会联网：

| 场景 | 目标 |
| :--- | :--- |
| 导入/更新订阅 | 你填写的订阅 URL（及自定义请求头、User-Agent） |
| 下载规则集（`.srs`） | SagerNet 规则集下载源（raw.githubusercontent.com / cdn.jsdelivr.net / ghfast.top 镜像） |
| 检查应用更新 | 你配置的更新源地址（GitHub Releases API 或 JSON 清单） |
| WebDAV 同步 | 你填写的 WebDAV 服务器地址 |
| 局域网二维码/链接互传 | 同一局域网内直接连接，不经过互联网；链接 5 分钟内有效且单次使用 |
| 出口 IP 检测 | 点击「获取出口信息」时访问 `http://ip-api.com/json/`（第三方公开 IP 查询服务） |
| 网络自检 / DNS 测速 | 直连你选择/预设的节点、DNS 服务器 |
| 连接代理 / Tailscale | 你的代理服务商节点；如启用 Tailscale，则连接你配置的控制面（默认 `controlplane.tailscale.com`） |

上述请求不经过 Routa 自有服务器（Routa 没有自有后端）。

## 4. 权限用途（Android）

- **VPN（BIND_VPN_SERVICE）**：创建系统 VPN 隧道，承载代理流量
- **通知**：显示前台连接状态、当前模式、实时速率（仅亮屏刷新）与快捷操作
- **相机**：仅在你主动扫描二维码导入订阅/节点、或局域网备份互传时使用
- **已安装应用列表（QUERY_ALL_PACKAGES）**：用于分应用代理、应用分流规则列表；列出应用名称/包名与按需读取图标，均不上传
- **安装未知应用（REQUEST_INSTALL_PACKAGES）**：应用内下载并校验更新 APK 后调起系统安装器
- **网络 / 前台服务**：代理连接与前台通知

Windows 端仅使用系统代理、托盘与开机自启相关能力。

## 5. 第三方服务

当你使用相关功能时，对应数据会发送给以下第三方：代理服务提供商、订阅提供商、WebDAV 服务商、GitHub/jsDelivr/ghfast.top 规则集源、ip-api.com、Tailscale 控制面（如启用）。其数据处理受各自隐私政策约束。Routa 会尽量减少请求：备份剔除敏感凭据、诊断日志导出前脱敏、日志默认低详细级别。

## 6. 安全与删除

- 删除应用数据即可清除本机保存的全部配置、订阅、快照与日志
- WebDAV 远端备份文件由你自行管理与删除
- 导出的诊断日志不包含密钥、WebDAV 密码、Tailscale Auth Key 或节点配置

## 7. 变更与联系

隐私说明变更会随版本发布更新于本文件；如有疑问请通过项目仓库 Issue 联系维护者。

---

## English summary

Routa is a local-first proxy client with **no account system, no telemetry, no ads and no remote configuration**. It does not collect analytics, device identifiers or upload your nodes, subscriptions, rules, logs or backups. Local settings, subscriptions, rules, snapshots and credentials stay on your device (WebDAV password and Tailscale auth key are stripped from backups).

Routa connects to the network only for actions you trigger: subscription and rule-set downloads, your configured update feed, your WebDAV server, same-LAN transfer, the public `ip-api.com` exit-IP lookup when you tap detect, your selected DNS/proxy nodes, and Tailscale if enabled. Android permissions are used for the VPN tunnel, ongoing notification, QR scanning, per-app proxy app listing and in-app APK installation. See the Chinese sections above for the complete policy.
