# Routa 迭代路线图（Android 优先 · 对标 Karing）

> 更新：2026-12-23
> 对标基准：Karing 公开仓库的页面/模块清单（`lib/screens`、`lib/app/modules`）、README 与 FAQ。
> 说明：Karing 迭代较快，本清单是差距分析，不是逐项照搬；Routa 的定位是“精密、轻量、低耗电、场景优先分流”，并坚持纯 Flutter 原生绘制（不内嵌 WebView）。

## 平台优先级

- **Android 为主战场**：先把 Android 端对标 Karing 的日常闭环和分流深度补齐，作为首个正式发布平台。
- **Windows 维护现状**：保留现有系统代理（含备份恢复）、托盘、开机自启；TUN/Wintun 与 UWP 回环豁免等大项延后到 Android 闭环之后（见 P2「Windows 轨道」）。
- 其他平台（macOS / Linux / iOS / TV）按需评估，不在近期批次内。

## 状态图例

- `[ ]` 未开始
- `[~]` 进行中 / 部分具备
- `[x]` 已完成

## 一、现状快照

| 维度 | 现状 |
| :--- | :--- |
| Android 内核 | 已接入 `libbox.aar`，`RoutaVpnService` 运行在独立 `:vpn` 进程；连接状态与 `connectedAt` 文件持久化；网络变化回调已监听 |
| Android 系统集成 | 前台常驻通知（基础）、快捷设置磁贴（开/关）、开机自启/自动连接设置、Android 13+ 通知权限运行时申请、深链 `routa://` / `clash://`、扫码导入 |
| Android 分应用代理 | 已具备黑/白名单（`exclude`/`include`）与已安装应用搜索；编译侧已有包名规则匹配器 |
| Android 通知 | 已升级：中/英本地化、节点名 + 代理模式 + 实时速率（亮屏 2s 刷新、息屏自动停刷）、系统计时器、单色通知图标、断开操作；待真机验证 |
| Android 更新与发布 | 已支持应用内更新（可配置 GitHub Releases API 或 JSON 清单、下载 APK、SHA-256/包名/签名校验、FileProvider 调起系统安装）；release 构建依赖本地 `key.properties`（缺失时回退 debug 签名） |
| 配置模型 | 单一 `store.json`（订阅池 + 场景 + 规则 + 设置），无多 Profile |
| 订阅抓取 | 支持每订阅自定义 User-Agent、请求头、自动更新间隔；手动更新与自动更新共用配置；失败保留旧节点并标记错误 |
| 分流 | 场景卡片三层优先级、自定义规则（7 种匹配器）、`.srs` 规则集、路由透视 |
| 策略组 | 仅 `selector` / `urltest` |
| 监控 | 实时连接、200 条最近历史、环形日志、实时波形；无持久化统计 |
| DNS | 远程/直连 DNS 预设 + 自定义 DoH/DoT/UDP、FakeIP、IPv6；无 DNS 规则与服务器测速面板 |
| 备份 | 手动导出/导入 JSON + 本地自动快照（保留 N 份）+ WebDAV 同步（冲突策略：时间戳/手动）+ 局域网二维码互传；备份自动剔除 Tailscale Auth Key 与 WebDAV 密码 |
| 语言 | 简体中文 / English（内联 `isZh`），原生通知文案未本地化 |
| Windows | 系统代理（含备份恢复）、基础托盘（显示/连接/退出）、开机自启；TUN 与提权服务未实现 |

## 二、P0 — Android 日常可用闭环（先做）

### 1. [~] Android 通知栏增强
- **对标**：Karing Android 常驻通知与快捷控制。
- **现状**：`RoutaVpnService.buildNotification` 仅“标题 + 节点名 + Disconnect”按钮，硬编码英文；息屏/后台无停刷策略；小图标使用启动图标。
- **内容**：
  - 通知文案随语言（中/英），单色通知小图标；
  - 可选显示当前节点、实时/低频速率与延迟（亮屏约 2s 刷新、息屏与后台停刷，保护电量）；
  - 快捷操作：断开连接、打开 App、可选切换代理模式；
  - 点击通知回到主界面并保持单实例。
- **验收**：Android 8–16 上通知正常驻留与更新；切语言/模式后通知同步；息屏后无定时唤醒；断开后通知与前台服务清理干净。
- **实现状态**：已落地 `RoutaVpnService` 通知重构（本地化、节点/模式/速率、计时器、单色通知图标 `ic_stat_routa`、OkHttp WebSocket 本地 `/traffic` 流、亮屏 2s 节流、息屏关流停刷、`notifyShowSpeed` / `notifyShowNode` 设置与即时同步）；`flutter analyze`、`flutter test`、`flutter build apk --release` 通过，待在 Android 真机验证通知样式与息屏行为。模式快捷切换按钮暂未加入。

### 2. [~] 每订阅抓取控制
- **对标**：Karing `useragent_settings_screen`。
- **现状**：自动轮询多个 User-Agent（`SubscriptionFetcher.userAgents`），无单订阅覆盖与界面配置。
- **内容**：每订阅自定义 User-Agent、请求头、更新间隔、启用/禁用自动更新；更新失败保留旧节点并提示。
- **验收**：设置后立即生效并持久化；同一订阅在不同 UA 下返回不同内容时可正确切换抓取。
- **实现状态**：已落地：`Subscription` 新增 `userAgent` / `extraHeaders` / `autoUpdateMinutes` / `lastUpdateError`；抓取器支持自定义 UA（不再回退内置 UA）与请求头；添加订阅与编辑订阅均支持抓取设置；自动更新按每订阅间隔判断，重试失败保留旧节点并在订阅卡片显示错误提示；补 `test/subscription_fetch_control_test.dart`（含本地 HTTP 服务器测试自定义 UA/请求头、失败保留、成功清除错误、持久化）。`flutter analyze` 与全部测试通过，待真机验证界面交互。

### 3. [~] App 内自动更新（Android APK）
- **对标**：Karing `auto_update_manager` + `version_update_screen`。
- **现状**：无版本检查与下载安装流程；订阅自动更新已有（6 小时周期）。
- **内容**：从 GitHub Releases / 分发源检查版本；提示更新、下载 APK、拉起系统安装（适配 Android 7+ FileProvider 与“安装未知来源应用”权限）；设置项控制自动检查；校验包名与签名，失败时回退浏览器下载。
- **验收**：旧版本收到提示后可完成覆盖安装；网络失败不打断使用；不会反复弹窗。
- **实现状态**：已落地：`UpdateService`（版本比较、GitHub Releases / JSON 清单解析、APK 流式下载与取消）；`UpdateController`（手动/24h 自动检查、忽略版本、下载进度、准备与重试安装）；更新弹窗与设置页「更新」分区（检查更新、自动检查开关、更新源地址，可用 `--dart-define=ROUTA_UPDATE_URL=...` 预置）；原生 `getAppVersion` / `verifyUpdateApk`（SHA-256 + 包名 + 签名一致）/ `installApk`（未知来源授权引导 + FileProvider）/ `openExternalUrl`。`flutter analyze`、`flutter test`、`flutter build apk --release` 通过；待在 Android 真机验证覆盖安装与未知来源授权流程（需同一签名）。

### 4. [~] 备份与多端同步
- **对标**：Karing `backup_and_sync_webdav_screen` / `backup_and_sync_lan_sync_screen` / 自动备份。
- **现状**：仅设置页手动导出/导入 JSON（`buildBackupJson` 等）。
- **内容**：WebDAV 同步（配置、Profile、规则集索引）与局域网/二维码互传；自动备份保留最近 N 份；冲突策略（时间戳 / 手动选择）；Android 上支持导出到系统文件选择器（SAF）。
- **验收**：两台 Android 设备通过同一 WebDAV 可互相恢复；断网时跳过并稍后重试；备份不包含可被越权利用的明文密钥配置。
- **实现状态**：已落地 `BackupService`（`test/backup_sync_test.dart`）：WebDAV 客户端（PROPFIND 测试连接 / GET / PUT + Basic Auth + 错误码）、局域网一次性 HTTP 分享（随机 token、5 分钟有效、取一次后关闭、二维码/链接）、本地快照保留 N 份（3/5/10）与 12h 节流自动备份、备份内容对比忽略 `exportedAt`、`BackupSyncPage`（设置 → 备份与同步：WebDAV 配置/冲突策略/测试/上传/恢复/智能同步、局域网分享与导入、快照列表恢复/删除）；`buildBackupJson` 自动剔除 Tailscale Auth Key 与 WebDAV 密码，`importBackup` 保留本机凭据并在恢复前自动快照，启动时自动备份。**未包含**：多 Profile（待 P0-5）与大体积 `.srs` 二进制同步（规则集按 URL 重新下载；仅 `customRuleSets` 索引随 store JSON 同步）。`flutter analyze`、全部测试（77 项）与 `flutter build apk --release` 通过；待两台设备真机互传验证。

### 5. [ ] 多 Profile（配置文件包）管理
- **对标**：Karing `my_profiles_screen` / `my_profiles_merge_screen` / `my_profiles_reorder_screen`。
- **现状**：单一 `store.json`，订阅、场景、规则、出口选择全部全局混用。
- **内容**：每套 Profile 独立保存（订阅池、场景、自定义规则、节点组、可覆盖设置）；支持新建、复制、重命名、排序、切换、合并；现有 `store.json` 自动迁移为默认 Profile。
- **验收**：切换 Profile 后订阅/场景/规则/当前出口一起切换，内核按新配置重载；旧数据无损迁移。

### 6. [ ] TUN 参数与系统兼容
- **对标**：Karing Android 的 TUN/路由行为设置。
- **现状**：编译器固定 `auto_route=true`、`strict_route=false`、MTU 1500/9000；`openTun` 直接按 libbox 选项配置；无 Always-on VPN 引导。
- **内容**：
  - 可配置 `strict_route`、MTU、IPv4/IPv6、自动路由；评估 `stack`（system / gvisor / mixed）在当前 libbox 的支持情况；
  - 网络切换（Wi-Fi ↔ 蜂窝）与休眠唤醒后的重连策略可配；
  - 设置页提供“在系统 VPN 设置中启用 Always-on / 按流量计费网络”引导入口。
- **验收**：各选项编译进合法配置并实际生效；切换网络后连接可恢复；Always-on VPN 下重启后能自启。

### 7. [ ] 持久化统计与分析
- **对标**：Karing 统计记录（按分流规则/目标/应用包/进程的流量统计，流量趋势、内存/goroutine 曲线）。
- **现状**：内存环形缓冲（`TrafficPoint`、连接历史 200 条、日志 1000 条），重启清零。
- **内容**：轻量本地持久化（SQLite 或按天滚动的 JSONL）；按天聚合流量、按规则/出口/应用维度统计、Top 目标；限制库体积与写入频率以省电。
- **验收**：重启后统计延续；提供日/周趋势与分布图；长期挂机内存与磁盘增长有上限。

## 三、P1 — Android 分流深度与体验

### 8. [ ] 分流规则引擎增强
- **对标**：Karing 自定义分流组、规则集、`diversion_rule_detect`、地区设置。
- **现状**：`MatchKind` 仅 7 种（domainSuffix / domain / domainKeyword / ipCidr / port / processName / packageName）；有 `.srs` 场景绑定与路由透视。
- **内容**：
  - 新匹配器：域名正则、端口范围、规则集直接引用、逻辑组合（and/or/not）、入站、网络类型、嗅探协议等；
  - 规则分组/嵌套优先级；
  - 路由透视接入规则检测模式（输入任意目标给出命中链路与修改建议）。
- **验收**：新匹配器编译为合法 sing-box 规则并有单测；路由透视与内核行为一致。

### 9. [ ] DNS 专业设置
- **对标**：Karing `dns_settings_screen` / `dns_auto_setup_screen` / DNS 服务器延迟检测。
- **现状**：远程/直连 DNS 预设 + 自定义 DoH/DoT/UDP；FakeIP 仅全局开关。
- **内容**：DNS 服务器列表管理（增删改、启用、排序、延迟测试）；DNS 分流规则（按域名/规则集指定服务器）；FakeIP 范围与过滤；DNS 缓存/独立查询设置。
- **验收**：DNS 设置编译为合法 sing-box DNS 段；可在界面内测速并自动选择最优服务器。

### 10. [ ] 策略组能力补齐
- **对标**：Karing `urltest_group_custom_screen` / `urltest_settings_screen`。
- **现状**：`NodeGroupKind` 仅 `selector` / `urltest`；无 `fallback`、`load_balance`、链式代理（`detour` / dialer-proxy）。
- **内容**：新增 fallback / load_balance；URLTest 参数可编辑（interval、tolerance、idle_timeout、URL）；条件/嵌套出口与链式代理编排。
- **验收**：策略组模型、编译器、节点页编辑三处一致；热切换不中断连接。

### 11. [ ] 网络诊断工具
- **对标**：Karing `net_check_screen` / `net_interfaces_screen` / 连接筛选 / 测速设置。
- **现状**：有出口 IP 刷新、路由透视、连接列表、日志；无独立诊断页。
- **内容**：域名可达性与 DNS 延迟检测、连通性 / 出口 IP / 地区、网卡与当前网络类型、测速地址与参数设置；日志导出诊断包（可包含脱敏配置）。
- **验收**：断网类问题可在诊断页定位到 DNS / 节点 / 规则中的一环。

### 12. [ ] 完整 Clash 配置兼容
- **对标**：Karing 支持 Clash 完整配置、部分 Clash.Meta、Stash、Karing、V2ray 批量、GitHub 订阅等格式。
- **现状**：Clash YAML 只取 `proxies`；支持 Base64 分享链接、sing-box JSON、Clash Provider（节点）。
- **内容**：评估完整 Clash profile 导入（`proxy-groups` / `rules` / `rule-providers`）并映射到 Routa 模型（场景 + 规则 + 节点组）；至少给出导入预览与不兼容项清单；其余格式（V2ray 批量、Stash）按需补齐。
- **验收**：常见机场 Clash 订阅导入后节点、策略组、规则可用；不可映射项明确提示。

### 13. [ ] 协议差距评估（SSR / Hysteria v1）
- **对标**：Karing 通过改版内核支持 ShadowsocksR、Hysteria v1。
- **现状**：`subscription_parser.dart` 解析 SSR 与 Hysteria v1 时直接跳过并给出 warning（上游 sing-box 不支持）。
- **内容**：评估引入内核 fork/扩展的成本与 GPL/命名合规影响，或明确不支持并在 UI 中解释；其余协议（Mieru、Juicity、TrustTunnel、AnyTLS、XHTTP、REALITY、WireGuard、TUIC 等）已覆盖。
- **验收**：给出决策记录（是否支持及原因）。

### 14. [ ] Android TV / 遥控器模式
- **对标**：Karing TV 模式页面。
- **内容**：焦点导航与方向键/确认键适配、TV 布局简化、`LEANBACK_LAUNCHER` 启动入口与横屏适配。
- **验收**：在 Android TV 模拟器上仅用遥控器可完成连接、切节点与开关分流。

### 15. [ ] i18n 基础设施与多语言
- **对标**：Karing 40+ 语言（按需扩展，不追求数量对标）。
- **现状**：内联 `isZh ? ...`，原生通知硬编码英文。
- **内容**：迁移到 ARB / 统一词典；先把 Flutter 层与原生通知统一为可扩展的资源；优先补齐英文、简体中文，再按需扩语言。
- **验收**：新增语言不改业务代码；无遗漏硬编码文案。

### 16. [ ] 发布与合规（Android）
- **内容**：正式签名发布流程（keystore 与 CI secrets）、根目录 `LICENSE`、隐私说明、更新源与版本说明；检查 Android 权限与 Play/分发自查项（`QUERY_ALL_PACKAGES` 等敏感权限的说明）。
- **验收**：GitHub Release 提供可签名校验的 APK；仓库根目录补齐许可证；README 发布说明完整。

## 四、P2 — 延后与按需

### 17. [ ] Windows 轨道（Android 闭环后）
- **TUN + Wintun 提权服务**：避免每次切换弹 UAC；异常退出/休眠唤醒自动恢复网络。
- **UWP 回环豁免**：设置页一键调用 `CheckNetIsolation LoopbackExempt`，支持恢复。
- **托盘增强**：代理模式切换、快捷节点、状态显示。

### 18. [ ] 其他平台扩展
- macOS / Linux / iOS（`FEATURES.md` v1.2 规划）；先补齐 Windows 再评估。

### 19. [ ] 商业化 / 供应方能力（按需）
- Karing 有远程配置、ISP 配置、公告板、账号登录等；不属于纯客户端核心，视业务决定。

### 20. [ ] Web 面板查看（不内嵌 WebView）
- 设置页提供“在外部浏览器打开 Clash API 面板”的入口与地址复制（注意默认仅监听 127.0.0.1）。

### 21. [ ] 周边页面
- 无障碍/大字体、反馈入口、用户协议与关于页；Windows 便携版等桌面分发形态。

## 五、Routa 差异化（必须保留，不照搬 Karing）

- 场景卡片式分流 + 「自定义规则 > 场景规则集 > 兜底」三层优先级 + 路由透视
- 活跃连接一键建规则 + 最近连接历史
- 一键“换更稳线路” + 节点健康微点
- 精密仪器风设计系统、曜石主题、简约/专业双信息密度
- Android `:vpn` 独立进程低内存架构
- 前后台休眠、惰性测速、有界缓存与 `RepaintBoundary` 隔离的省电铁律

## 六、建议迭代批次（Android 优先）

### 第一批：Android 日常闭环
1. `[~]` Android 通知栏增强（P0-1）
2. `[~]` 每订阅抓取控制（P0-2）
3. `[~]` App 内自动更新（P0-3，Android APK）
4. `[~]` 备份与同步：WebDAV + 局域网（P0-4）

### 第二批：架构、数据与内核参数
5. 多 Profile 管理（P0-5）
6. TUN 参数与系统兼容（P0-6）
7. 持久化统计与分析（P0-7）
8. DNS 专业设置（P1-9）

### 第三批：分流深度与兼容
9. 分流规则引擎增强（P1-8）
10. 策略组能力补齐（P1-10）
11. 网络诊断工具（P1-11）
12. 完整 Clash 配置兼容（P1-12）
13. 协议差距决策：SSR / Hysteria v1（P1-13）

### 第四批：生态与收尾
14. Android TV / 遥控器模式（P1-14）
15. i18n 与多语言（P1-15）
16. 发布与合规（P1-16）

### Windows 轨道（延后，Android 闭环后启动）
17. Windows TUN + Wintun 提权服务、UWP 回环豁免、托盘增强（P2-17）

> 每批次开始前做现状复核，完成后同步更新此处勾选状态与 `README.md` 的平台状态说明。
