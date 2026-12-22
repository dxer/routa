# Routa 迭代路线图（对标 Karing）

> 更新：2026-12-23
> 对标基准：Karing 公开仓库的页面/模块清单（`lib/screens`、`lib/app/modules`）、README 与 FAQ。
> 说明：Karing 迭代较快，本清单是差距分析，不是逐项照搬；Routa 的定位是“精密、轻量、低耗电、场景优先分流”，并坚持纯 Flutter 原生绘制（不内嵌 WebView）。

## 状态图例

- `[ ]` 未开始
- `[~]` 进行中 / 部分具备
- `[x]` 已完成

## 一、现状快照

| 维度 | 现状 |
| :--- | :--- |
| Android | 核心闭环基本完整：:vpn 独立进程、分应用代理（排除/包含）、磁贴、通知、扫码/深链/剪贴板导入、备份导入导出 |
| Windows | 仅有系统代理（含备份恢复）、基础托盘（显示/连接/退出）、开机自启；TUN 与提权服务未实现 |
| 配置模型 | 单一 `store.json`（订阅池 + 场景 + 规则 + 设置），无多 Profile |
| 分流 | 场景卡片三层优先级、自定义规则（7 种匹配器）、`.srs` 规则集、路由透视 |
| 策略组 | 仅 `selector` / `urltest` |
| 监控 | 实时连接、200 条最近历史、环形日志、实时波形；无持久化统计 |
| DNS | 远程/直连 DNS 预设 + 自定义 DoH/DoT/UDP、FakeIP、IPv6；无 DNS 规则与服务器测速面板 |
| 备份 | 手动导出/导入 JSON；无 WebDAV/局域网同步 |
| 分发 | 仓库自带 CI；无 App 内自动更新 |
| 语言 | 简体中文 / English（内联 `isZh`），无多语言框架 |

## 二、P0 — 日常可用性闭环（优先）

### 1. [ ] Windows TUN + Wintun 提权服务
- **对标**：Karing 桌面端完整 TUN。
- **现状**：`AppSettings.tunEnabled` 字段已有，但 Windows 仅实现系统代理；`lib/core/engine/engine_service.dart` 无 Windows TUN 接管与提权路径。
- **内容**：集成 Wintun 驱动；Windows Service / 提权辅助进程完成网卡与路由配置，避免每次切换弹 UAC；异常退出自动回收。
- **验收**：开启 TUN 后全局流量走内核；注销/休眠唤醒/强杀进程后网络自动恢复；无残留路由与虚拟网卡。

### 2. [ ] Windows UWP 回环豁免
- **对标**：Karing `uwp_loopback_exemption_windows_screen`。
- **现状**：未实现。UWP 应用默认无法访问本机代理端口（127.0.0.1）。
- **内容**：设置页提供「修复 UWP 应用代理」动作，调用 `CheckNetIsolation LoopbackExempt` 批量豁免，并支持恢复。
- **验收**：开启系统代理后，UWP 应用（如商店版浏览器）可正常经 Routa 联网。

### 3. [ ] App 内自动更新
- **对标**：Karing `auto_update_manager` + `version_update_screen`。
- **现状**：只有订阅自动更新（6 小时周期 + 启动 3 秒检查），App 自身无版本检查。
- **内容**：从 GitHub Releases / 分发源拉取版本清单，静默检查、手动检查、下载与安装（Windows 安装包 / Android APK）；设置项控制自动检查。
- **验收**：发新版本后旧客户端能提示并完成升级；检查失败不打断使用。

### 4. [ ] 多 Profile（配置文件包）管理
- **对标**：Karing `my_profiles_screen` / `my_profiles_merge_screen` / `my_profiles_reorder_screen`。
- **现状**：单一 `store.json`，无 Profile 概念；订阅、场景、规则、出口选择全部全局混用。
- **内容**：每套 Profile 独立保存（订阅池、场景、自定义规则、节点组、设置可覆盖项）；支持新建、复制、重命名、排序、切换、合并；现有 `store.json` 迁移为默认 Profile。
- **验收**：切换 Profile 后订阅/场景/规则/当前出口一起切换，内核按新配置重载；旧数据无损迁移。

### 5. [ ] 备份与多端同步
- **对标**：Karing `backup_and_sync_webdav_screen` / `backup_and_sync_lan_sync_screen` / 自动备份。
- **现状**：仅设置页手动导出/导入 JSON（`buildBackupJson` 等）。
- **内容**：至少 WebDAV 同步（配置、Profile、规则集索引）与局域网同步/二维码互传；自动备份保留最近 N 份；冲突策略（时间戳/手动选择）。
- **验收**：两台设备通过同一 WebDAV 可互相恢复；断网时跳过并稍后重试；备份不含明文越权数据。

### 6. [ ] 持久化统计与分析
- **对标**：Karing 统计记录（按分流规则/目标/应用包/进程的流量统计，流量趋势、内存/goroutine 曲线）。
- **现状**：内存环形缓冲（`TrafficPoint`、连接历史 200 条、日志 1000 条），重启清零。
- **内容**：轻量本地持久化（SQLite 或按天滚动的 JSONL）；按天聚合流量、按规则/出口/应用维度统计、Top 目标；限制库体积与写入频率以省电。
- **验收**：重启后统计延续；提供日/周趋势与分布图；长期挂机内存与磁盘增长有上限。

## 三、P1 — 核心能力深度

### 7. [ ] 分流规则引擎增强
- **对标**：Karing 自定义分流组、规则集、`diversion_rule_detect`、地区设置。
- **现状**：`MatchKind` 仅 7 种（domainSuffix / domain / domainKeyword / ipCidr / port / processName / packageName）；有 `.srs` 场景绑定与路由透视。
- **内容**：
  - 新匹配器：域名正则、端口范围、规则集直接引用、逻辑组合（and/or/not）、入站、网络类型、嗅探协议等；
  - 规则分组/嵌套优先级；
  - 路由透视接入规则检测模式（输入任意目标给出命中链路与修改建议）。
- **验收**：新匹配器编译为合法 sing-box 规则并有单测；路由透视与内核行为一致。

### 8. [ ] DNS 专业设置
- **对标**：Karing `dns_settings_screen` / `dns_auto_setup_screen` / DNS 服务器延迟检测。
- **现状**：远程/直连 DNS 预设 + 自定义 DoH/DoT/UDP；FakeIP 仅全局开关。
- **内容**：DNS 服务器列表管理（增删改、启用、排序、延迟测试）；DNS 分流规则（按域名/规则集指定服务器）；FakeIP 范围与过滤；DNS 缓存/独立查询设置。
- **验收**：DNS 设置编译为合法 sing-box DNS 段；可在界面内测速并自动选择最优服务器。

### 9. [ ] 策略组能力补齐
- **对标**：Karing `urltest_group_custom_screen` / `urltest_settings_screen`。
- **现状**：`NodeGroupKind` 仅 `selector` / `urltest`；无 `fallback`、`load_balance`、链式代理（`detour` / dialer-proxy）。
- **内容**：新增 fallback / load_balance；URLTest 参数可编辑（interval、tolerance、idle_timeout、URL）；条件/嵌套出口与链式代理编排。
- **验收**：策略组模型、编译器、节点页编辑三处一致；热切换不中断连接。

### 10. [ ] 完整 Clash 配置兼容
- **对标**：Karing 支持 Clash 完整配置、部分 Clash.Meta、Stash、Karing、V2ray 批量、GitHub 订阅等格式。
- **现状**：Clash YAML 只取 `proxies`；支持 Base64 分享链接、sing-box JSON、Clash Provider（节点）。
- **内容**：评估完整 Clash profile 导入（`proxy-groups` / `rules` / `rule-providers`）并映射到 Routa 模型（场景 + 规则 + 节点组）；至少给出导入预览与不兼容项清单；其余格式（V2ray 批量、Stash）按需补齐。
- **验收**：常见机场 Clash 订阅导入后节点、策略组、规则可用；不可映射项明确提示。

### 11. [ ] 每订阅抓取控制
- **对标**：Karing `useragent_settings_screen`。
- **现状**：自动轮询多个 User-Agent（`SubscriptionFetcher.userAgents`），无单订阅覆盖与界面配置。
- **内容**：每订阅自定义 User-Agent、请求头、更新间隔、启用/禁用自动更新；更新失败保留旧节点并提示。
- **验收**：设置后立即生效并持久化；不同 UA 可区分返回不同格式的机场。

### 12. [ ] 协议差距评估（SSR / Hysteria v1）
- **对标**：Karing 通过改版内核支持 ShadowsocksR、Hysteria v1。
- **现状**：`subscription_parser.dart` 解析 SSR 与 Hysteria v1 时直接跳过并给出 warning（上游 sing-box 不支持）。
- **内容**：评估引入内核 fork/扩展的成本与 GPL/命名合规影响，或明确不支持并在 UI 中解释；其余协议（Mieru、Juicity、TrustTunnel、AnyTLS、XHTTP、REALITY、WireGuard、TUIC 等）已覆盖。
- **验收**：给出决策记录（是否支持及原因）。

### 13. [ ] 网络诊断工具
- **对标**：Karing `net_check_screen` / `net_interfaces_screen` / 连接筛选 / 测速设置。
- **现状**：有出口 IP 刷新、路由透视、连接列表、日志；无独立诊断页。
- **内容**：域名可达性与 DNS 延迟检测、连通性/出口 IP/地区、网卡接口信息、测速地址与参数设置；日志导出诊断包（可包含脱敏配置）。
- **验收**：断网类问题可在诊断页定位到 DNS / 节点 / 规则中的一环。

## 四、P2 — 平台与生态（按需）

### 14. [ ] 多语言与 i18n 基础设施
- Karing 支持 40+ 语言；Routa 仅 zh/en 且为内联 `isZh ? ...`。
- 先迁移到 ARB / 统一词典，再按需扩语言；顺带减少漏译。

### 15. [ ] 平台扩展
- Karing：Windows、macOS、Linux、Android、iOS、Apple TV；Routa 当前 Android + Windows。
- 对应 `FEATURES.md` 中 v1.2 规划（macOS/Linux/iOS），先补齐 Windows 体验再扩平台。

### 16. [ ] Android TV / 遥控器模式
- Karing 有 TV 模式页面；Routa 如需覆盖 TV 端，需焦点导航、遥控器按键与 TV 布局适配。

### 17. [ ] 商业化 / 供应方能力（按需）
- Karing 有远程配置、ISP 配置、公告板、账号登录等；不属于纯客户端核心，视业务决定。

### 18. [ ] Web 面板查看
- Karing 内置 WebView 打开 zashboard；Routa 禁止内嵌 WebView。
- 折中方案：设置页提供“在外部浏览器打开 Clash API 面板”的入口与地址复制（注意默认仅监听 127.0.0.1）。

### 19. [ ] 周边页面与分发
- 无障碍/大字体、反馈入口、用户协议与关于页、Windows 便携版、安装包体验。
- 注意：根目录尚未添加 `LICENSE`，对外分发前需补齐（内核为 GPLv3，见 `windows/core/CORE-LICENSE.txt`）。

## 五、Routa 差异化（必须保留，不照搬 Karing）

- 场景卡片式分流 + 「自定义规则 > 场景规则集 > 兜底」三层优先级 + 路由透视
- 活跃连接一键建规则 + 最近连接历史
- 一键“换更稳线路” + 节点健康微点
- 精密仪器风设计系统、曜石主题、简约/专业双信息密度
- Android `:vpn` 独立进程低内存架构
- 前后台休眠、惰性测速、有界缓存与 `RepaintBoundary` 隔离的省电铁律

## 六、建议迭代批次

### 第一批：补齐日常可用闭环
1. Windows TUN + Wintun 提权服务（P0-1）
2. Windows UWP 回环豁免（P0-2）
3. App 内自动更新（P0-3）
4. 备份与同步：WebDAV + 局域网（P0-5）
5. 每订阅抓取控制（P1-11）
6. 策略组补齐 fallback / load_balance（P1-9）

### 第二批：架构与数据能力
7. 多 Profile 管理（P0-4）
8. 持久化统计与分析（P0-6）
9. 分流规则引擎增强（P1-7）
10. DNS 专业设置（P1-8）
11. 网络诊断工具（P1-13）

### 第三批：兼容与生态
12. 完整 Clash 配置兼容（P1-10）
13. 协议差距决策：SSR / Hysteria v1（P1-12）
14. i18n 重构与多语言（P2-14）
15. 平台扩展、TV、周边页面（P2-15 ~ P2-19）

> 每批次开始前按 `REDESIGN_PLAN.md` 的方式做现状复核，完成后同步更新此处勾选状态与 `README.md` 的平台状态说明。
