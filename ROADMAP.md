# Routa 迭代路线图（Android 优先 · 实用、简单、稳定、省电）

> 更新：2026-12-24
> 对标对象：Karing（仅作参考，不追求功能数量对齐）
> 定位：精密、轻量的代理客户端；纯 Flutter 原生绘制，不内嵌 WebView。

## 产品原则（最高约束）

1. **实用**：只做真实高频痛点；不为“对标 Karing”堆功能。
2. **简单易用**：默认配置就是最优配置；不把高级参数和选择抛给用户。
3. **稳定**：网络切换、休眠唤醒、息屏、进程被杀、升级覆盖后都要能自动恢复。
4. **省电低内存**：亮屏才刷新、惰性测速、有界缓存、无后台轮询与常驻定时器。
5. **准入四问**：新增功能前先回答——解决什么高频痛点？会不会增加默认复杂度？会不会增加耗电/内存？会不会引入不稳定？答不清楚就不做。

## 平台优先级

- **Android 是唯一主战场**：先保证稳定、省电、日常好用。
- **Windows 桌面端已完善**：单实例保护、完整系统代理绕过与关机/崩溃恢复（`WM_ENDSESSION`）、运行时无感切换系统代理、系统托盘右键菜单（状态/节点/模式/系统代理/启停）与驻留暂停遥测、`--minimized` 静默开机自启、内置 Wintun 的 TUN 模式（管理员提权重启引导）、Win32 原生内存/版本/URL 启动（零 PowerShell 轮询）、文件导出筛选器与 UTF-8 路径修复、`tools/package_windows.ps1` 打包脚本；后台提权服务与 UWP 回环豁免暂缓。
- 其他平台（macOS / Linux / iOS / TV）暂不纳入计划。

## 一、已交付（已编译/测试通过，待 Android 真机验证）

| 功能 | 状态 |
| :--- | :--- |
| 通知栏增强：中英本地化、节点名 + 代理模式 + 实时速率（亮屏 2s 刷新、息屏自动停刷）、系统计时器、单色图标、断开操作 | `[~]` 待真机验证 |
| 每订阅抓取控制：独立 User-Agent、请求头、更新间隔（含关闭）；失败保留旧节点并标记 | `[~]` 待真机验证 |
| 应用内更新：GitHub Releases / JSON 清单、APK 下载与取消、SHA-256 + 包名 + 签名校验、未知来源授权引导 | `[~]` 待真机验证 |
| 备份与同步：本地自动快照（保留 N 份）、WebDAV（测试/上传/恢复/智能同步、时间戳或手动冲突策略）、局域网一次性二维码/链接互传；备份剔除 Tailscale Auth Key 与 WebDAV 密码 | `[~]` 待两台设备验证 |
| 多订阅池：多订阅并存，每订阅独立配置并合并为统一节点池（等价满足多配置来源需求） | `[x]` |
| 多语言抽象：`AppLanguage` + `L10n` 注册表 + `tr(zh, en)` / `context.tr`；原生 `RoutaStrings`；设置语言选项由枚举驱动 | `[x]` |
| TUN 高级设置：MTU（1280–9000，默认 1500）与 strict_route（禁止应用绕过 VPN）；修改后自动重启 VPN 使参数生效 | `[~]` 待真机验证 |
| 实用增强：`fallback` 自动故障转移组、域名正则匹配、通知栏模式切换快捷 Action、DNS 预设 TCP 测速并自动选择、轻量网络自检、诊断日志导出（脱敏）、Clash 配置常用组/规则映射导入、动态文案 `trArgs` 参数化 | `[~]` 待真机验证 |
| 内核更新与再裁剪：基于 `hiddify-sing-box` v5 `f45d520`（Git submodule `third_party/hiddify-sing-box`）重建 Android `libbox.aar`（arm64、性能优先生产参数：标准缓冲不启用 with_low_memory、with_kcp、128MB OOM 预算、Go 默认 GC；gVisor/AWG 等无关模块排除、更多 Tailscale omit、Clash API 保留 `http://` 与透传 `unified_delay`）与 Windows `routa-core.exe`（去掉 gvisor/dhcp/acme/v2ray_api/naive/purego，无需 libcronet.dll）；App 侧启用 `experimental.debug.procs` 与 `experimental.unified_delay` | `[x]` 已完成构建（待真机验证） |
| Google 版 Material 3 Expressive 重设计：三底栏（连接 / 线路 / 设置），分流并入设置「高级」；首页实时活动卡片 → 活动与日志二级页；设置改纯入口 + 二级页面（分应用代理真实图标/搜索/筛选、DNS 单选与测速、动态取色、高级连接、Tailscale、通知、外观语言、自动化、更新关于、备份文件、诊断内核），宽屏双栏设置；弹窗改整页（订阅/节点/场景/规则/应用规则/规则集/文本输入/网络自检/配置预览/校验/局域网互传/连接操作）；场景 emoji 改 Material Symbols，模式文案改「自动」；动态取色融合中性色阶、Android 12+ 预测返回、备份/线路页视觉刷新；补充 LICENSE/PRIVACY/RELEASE 与应用内隐私说明，CI 支持签名 secrets 与 `routa-<version>-arm64.apk` 命名 | `[x]` 已完成（待真机视觉验收） |
| 全局配色统一（Google Material 3）：默认主色改为 Google Blue（浅 `#0B57D0` / 深 `#A8C7FA`），旧 `obsidian` 设置自动迁移为 `cobalt`；深/浅中性色对齐 Google token（深色 `#131314` / `#1E1F20` / `#282A2C` / `#E3E3E3`、浅色 `#F0F4F9` / `#444746`）；连接表盘、状态点、实时活动折线、下载/上传箭头、进度条、导航指示与分段控件统一使用 `accent`，绿色仅保留在延迟/成功语义；移除活动日志、目标选择、场景图标、底部栏与表盘渐变的硬编码颜色；`accent_cobalt` 文案更新为「Google 蓝 / Google Blue」 | `[x]` |
| 首页体验打磨：首屏高度自适应（短屏自动收紧留白与表盘，实时活动卡片完整显示不被底栏裁切）、连接时长加「时长」标签避免误读为时间、延迟阈值色与节点卡统一、「活跃连接」文案、出口 IP 行去除重复地球图标；首页不展示订阅信息 | `[x]` |
| 首页改版（Plan A · Google Material 3）与全站视觉统一：将原三层渐变圆盘改为 VPN by Google 式 Tonal Hero 连接卡（已连接态整卡转为 `accentContainer`，左侧盾牌与状态、右侧 `HH:MM:SS` 时长与「已连接时长」、出口 IP 显隐与复制、全宽胶囊主按钮）；节点卡与模式切换改为 M3 Expressive 分组卡片（节点协议徽章独立成行、自动/策略组来源标签、直连降权、高延迟与超时统一触发优选、单节点测速 loading）；实时活动卡补齐 `>` 入口箭头、去掉竖线、数值/单位分级并收窄 `telemetryProvider.select`；新增 `RoutaPalette.accentContainer` / `segmentedSelected` 与公共平面无阴影 `RoutaSegmented<T>`（统一首页、活动页、设置页分段控件，无 `✓` 跳动、无描边 `surfaceAlt` 槽底）；首页复用 `RoutaPageBar(title: 'Routa')` 并去掉浅色多余外框；移除侧栏状态点发光与 `RoutaLogo` 重阴影，收敛全站剩余 `w700`/`w800` 字重至 `w600` | `[x]` |
| 现有基础：`:vpn` 独立进程、分应用代理（黑/白名单，白名单内置规则合并为单一「常用应用与 Google 服务」预设并带默认开启的自动加入开关）、快捷磁贴、场景分流 + 自定义规则 + `.srs` + 路由透视、一键优选线路、连接历史、日志、Tailscale、中/英双语 | 已具备 |
| 省电与内存优化（P0）：移除前台全局 8 秒内存采样（改为诊断页按需 + 30 秒刷新）、移除全局 5 秒 `/proxies` 轮询（切换线路页/连接/切换节点时按需刷新）、规则集仅预取已启用场景、规则集下载流式落盘（并发 4→2、去掉整文件内存缓冲）、启动网络任务延后到前台并去重；首次未连接时不直连预取，连接后经本地代理重试所有缺失规则集，并增加 jsDelivr Fastly/Gcore 镜像回退；17 个内置 `.srs` 规则集（约 130 KB）随安装包内置，启动时自动补齐缓存实现首次离线可用 | `[x]` |
| 多语言架构迁移（方案 A）：接入 Flutter 官方 `gen_l10n` + ARB（`lib/l10n/app_zh.arb` / `app_en.arb`，约 680 条消息），全量迁移 `tr/trArgs/trForBool/_t/_ta` 调用到生成目录（UI 用 `context.l10n`、控制器/核心用 `L10n` 门面与 `L10n.resolve`），移除旧 `L10nScope`/`tr`/`AppText`/`trForBool` 体系；Android 原生字符串改由 `tools/gen_native_l10n.py` 从 ARB 生成 `RoutaStringsData.kt`；新增 ARB key/占位符一致性测试 | `[x]` |
| 省电与内存优化（P1）：仅「连接」页或活动页打开时开启流量/日志/连接遥测（设置、线路页停止全部监控流）、活动页连接列表 2.5 秒 / 首页 5 秒自适应轮询、Android 通知栏速率刷新 3 秒并跳过内容未变更新、缓存 PendingIntent、日志双缓冲 1000/800 → 500/500、趋势线按值比较重绘并加 RepaintBoundary | `[x]` |
| 订阅自动更新简化：移除「设置 → 自动化」的全局「自动更新订阅」开关及 `subAutoUpdate` 设置项，改为完全以线路页每个订阅自己的更新频率（0 = 关闭）为准 | `[x]` |
| DNS 泄露与 sing-box 配置优化：IPv6 关闭时 DNS 对 AAAA 返回 NODATA（predefined NOERROR）、路由规则拒绝 IPv6 目标；Android VpnService 即使未启用 IPv6 也添加 `::/0` 捕获路由防止 IPv6 DNS/流量绕过 VPN；sniff 限定为 http/tls/quic/dns 减少无谓协议解析 | `[x]` |
| 防泄露与后台低内存：`strict_route` 新装默认开启；DNS 页新增「严格 DNS」开关（全部域名经远程 DNS，不直连解析 .cn / geosite-cn）；Android「设置 → 自动化 → 后台」新增「后台释放界面进程」开关（连接时退后台约 2 秒后杀死 UI 进程，仅保留 `:vpn` 内核进程；磁贴移入独立 `:tile` 进程；外部跳转时暂缓释放） | `[x]` 待真机验证 |

## 二、下一阶段：稳定性与省电优先（不新增堆砌型功能）

### 1. [~] 连接稳定性加固（Android）
- **不做**：新增更多 TUN 高级旋钮（MTU / `strict_route` 已提供且默认最优；内核未编入 gVisor，`stack` 不做伪开关）；**不做**“按流量计费网络”开关（系统已有，客户端不重复）。
- **做实**：
  - 真机验证并加固：Wi-Fi ↔ 蜂窝切换、休眠/亮屏、强杀进程与系统回收、系统 VPN 权限撤销后的状态恢复与重连；
  - 验证 `:vpn` 独立进程与 UI 进程状态/选项文件同步，杜绝残留的“假已连接”状态；
  - 仅在设置页提供“打开系统 VPN 设置”的轻量入口（便于用户自行开启 Always-on），不新增客户端开关；
  - 发现实际问题再针对性修改，不预先加配置项。
- **已做修复（待真机验证）**：
  - 冷启动进入已连接状态时从本地设置恢复 Clash API / 混合端口，避免 UI 重连后读错端口；
  - Android 启动超时若仍处于 connecting 时主动停止 VPN 服务，避免“UI 报错但 VPN 残留”；启动失败路径也会清理服务；
  - 回到前台时主动重读原生 VPN 状态（补收可能错过的广播/网络变化），并同步通知显示配置；
  - 后台不执行订阅自动更新与更新检查定时任务，仅在回到前台时补检查；
  - 设置页新增“系统 VPN 设置”跳转入口（用于开启系统 Always-on VPN，不新增客户端开关）；
  - Android 自身请求（订阅/规则集/更新/网络自检/WebDAV）接入代理感知 HTTP 客户端，已连接时自动走本地混合端口（私网/回环直连）；
  - 本地 Clash API 自动生成并持久化随机 `secret`，共享给 Dart 与 `:vpn` 通知栏 WebSocket（配置预览脱敏）；
  - 收紧 Android 默认网络回调，仅在最优非 VPN 接口变化时更新与 `resetNetwork()`，避免 RSSI/副网抖动；
  - Android OOM 限额由 36 MiB 调整为 64 MiB，原生应用图标加载改为 2 线程 `ExecutorService` + 4 MiB `LruCache`（`onTrimMemory` 释放）；
  - 通知栏「切换模式」改为 Service 静默切换（不再把 App 拉回前台，UI 已杀时也能在 `:vpn` 进程内切换路由）；
  - 首次连接成功后自动静默补齐缺失的核心规则集（`geosite-cn` / `geoip-cn`）并热重载；
  - Release 包启用 R8 代码与资源压缩（APK 从 44.5 MB 降至 40.9 MB），移除未使用的 `cupertino_icons`；
  - 首页各卡片改用 Riverpod `.select(...)` 收窄重建范围；`AppController` 按订阅/分流/诊断拆分为 mixin `part` 文件；
  - CI 支持通过 `vars.ROUTA_UPDATE_URL` 自动注入更新源；
  - 真机验证步骤见 [`ANDROID_STABILITY_CHECKLIST.md`](ANDROID_STABILITY_CHECKLIST.md)。

### 2. [ ] 省电与内存实测专项
- 长时挂机（亮屏 / 息屏 / 后台）内存与耗电抽测，核对 `:vpn` 进程与 UI 进程占用；
- 确认后台/息屏时：通知速率流已关闭、遥测/连接/日志订阅已停止、无高频 Timer；
- 确认所有缓存/历史仍为固定上限，长时间运行无泄漏；
- 输出一份真机验证清单并修复发现的问题。

### 3. [~] 发布与合规（Android）
- [x] 根目录补充 `LICENSE`（GPL-3.0）、`PRIVACY.md` 与应用内隐私说明页；
- [x] CI 支持签名 secrets 构建正式包并统一产物命名 `routa-<version>-arm64.apk`，发布流程写入 `RELEASE.md`；
- [~] 实际配置仓库签名 secrets、递增 `version:` 并由 GitHub Release 发布可覆盖更新的 APK（需仓库远程与真机验证）。

## 三、按明确痛点再做的实用项（不预设优先级）

- `[x]` **策略组自动故障转移**：已支持 `fallback` 节点组（仅此一种自动切换策略，不做 `load_balance`、链式编排）。
- `[x]` **轻量网络自检**：设置 → 网络自检，一键检测内核状态、DNS 解析、HTTP 连通性、出口 IP 与当前节点延迟。
- `[x]` **规则匹配补充**：新增域名正则（`domain_regex`）；端口范围此前已支持（如 `8000:9000`）；逻辑组合（and/or/not）暂不做，避免模型与界面复杂化。
- `[x]` **DNS 测速并自动选择**：对内置远程/直连 DNS 预设做 TCP 延迟探测，自动选择最快预设（尊重自定义 DNS 配置）。
- `[x]` **完整 Clash 配置导入**：解析并映射 `proxy-groups`（select/url-test/fallback，子组展开为节点集合）与常见规则（DOMAIN / DOMAIN-SUFFIX / DOMAIN-KEYWORD / DOMAIN-REGEX / IP-CIDR / DST-PORT / PROCESS-NAME）及 `MATCH` 兜底；GEOIP / GEOSITE / RULE-SET 等跳过并计数，在导入通知中提示。
- `[x]` **i18n 动态文案与原生字符串生成**：已迁移到 Flutter 官方 `gen_l10n` + ARB（约 680 条，支持占位符/复数/格式化），Android 原生字符串由 `tools/gen_native_l10n.py` 从 ARB 生成；ARB key/占位符一致性测试保障中英文同步。
- `[x]` **通知栏模式切换**：通知新增“切换模式”快捷 Action，点击后由 App 循环 规则 → 全局 → 直连 → 规则 并热重载。
- `[x]` **诊断日志导出**：设置 → 导出诊断日志，生成脱敏文本（状态、配置摘要、最近日志），不含密钥、密码、节点凭据或配置 JSON。
- **多语言/多平台/TV**：不做，除非产品方向变化。

## 四、明确不做（已决策）

| 项目 | 原因 |
| :--- | :--- |
| 按流量计费网络设置 | Android 系统已有该控制，重复且增加复杂度 |
| TUN stack 选择（gvisor/mixed） | 未编入 gVisor；当前内核默认使用 sing-tun 的 Go 栈，`stack` 选项已 deprecated，不做无效的伪开关 |
| 持久化统计/趋势数据库 | 持续写入与图表违背省电、低内存原则；保留实时波形与 200 条最近历史即可 |
| SSR / Hysteria v1 内核 fork | 需要维护改版内核，影响稳定性与省电投入，保留跳过提示即可 |
| `load_balance`、链式代理编排 | 低频高级需求，复杂度高；只保留最有用的 `fallback` 备选 |
| 商业化/供应方远程配置、账号登录、公告板 | 非客户端核心，不做 |
| 外置 Web 面板入口 | Clash API 已存在；默认仅本地监听即可，不增入口 |
| Android TV / 遥控器模式 | 非主场景，不为此增加适配复杂度 |
| 多语言扩张（40+ 语言） | 先保证中英完整、简洁 |
| 多 Profile 整套配置包切换 | 多订阅池已满足；分流与订阅解耦是产品核心设计 |
| Windows 后台提权服务、UWP 回环豁免 | Wintun TUN 已提供（管理员提权重启引导）；常驻提权服务与 UWP 豁免收益低、复杂度高，暂缓 |

## 五、Routa 必须保留的差异化

- 场景卡片式分流 + 「自定义规则 > 场景规则集 > 兜底」三层优先级 + 路由透视
- 活跃连接一键建规则 + 最近连接历史
- 一键“优选线路”（当前节点参与比较，已较优则不切）+ 节点健康微点
- Google Material 3 统一设计系统（Google Blue 主色 + Google 中性表面 + 动态取色、同心圆角、克制动效），简约/专业双信息密度
- Android `:vpn` 独立进程低内存架构
- 前后台休眠、惰性测速、有界缓存与 `RepaintBoundary` 隔离的省电铁律

## 六、当前迭代顺序

1. **连接稳定性加固 + 真机验证清单**（不新增设置项）
2. **省电与内存实测专项**
3. **发布与合规**
4. 后续只在真实反馈出现时，从第三节挑一项做

> 每完成一项同步更新状态与 `README.md`；不新增未经“准入四问”通过的功能。
