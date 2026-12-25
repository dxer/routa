<p align="center">
  <img src="assets/images/routa_logo.png" width="112" alt="Routa logo" />
</p>

<h1 align="center">Routa</h1>

<p align="center">精密、轻量的通用代理客户端<br/>Flutter · <code>hiddify-sing-box</code></p>

Routa（*Route + Aura*）把“线路管理”和“分流策略”彻底拆开：订阅只提供节点池，场景卡片、自定义规则和出口选择则独立保存、随改随生效。界面采用 **Google Material 3** 舒展布局：三底栏（连接 / 线路 / 设置）、设置纯入口 + 二级页面、胶囊按钮、圆角 tonal 卡片（0 阴影、无多余边框）；全局配色统一为 Google Blue 主色 + Google 中性表面（深色 `#131314` / `#1E1F20`、浅色 `#F0F4F9` / 白色），Tonal Hero 连接卡片、导航指示、平面分段控件、开关与图表都跟随同一主色，Android 12+ 支持跟随壁纸动态取色。优先保证低内存、低耗电和单手可用性。

## 功能特性

- **全协议订阅解析**：订阅 URL / 剪贴板 / 扫码 / `routa://`、`clash://` 深链导入；解析 Clash YAML、Base64 分享链接列表、原生 `sing-box` JSON、Clash Provider，覆盖 VLESS、VMess、Trojan、Shadowsocks、Hysteria2、TUIC、WireGuard、AnyTLS、SOCKS/HTTP 及 XHTTP/REALITY/Encryption 等扩展参数；支持每订阅自定义 User-Agent、请求头与自动更新间隔，更新失败保留旧节点并标记；订阅导入只取节点，忽略订阅内的 `proxy-groups` / `rules`（分流统一由 Routa 场景与规则管理）
- **统一配置编译器**：把节点池、场景分流、自定义规则、DNS 与 Tailscale 输出为标准 `sing-box` JSON，并在运行时热重载
- **场景化分流**：按「自定义规则 > 场景规则集 > 兜底策略」三层匹配；内置 AI / 开发 / 流媒体 / 国内直连 / 广告拦截等场景卡片，支持二进制 `.srs` 规则集（17 个内置默认规则集随包离线内置，约 130 KB，首次启动自动补齐；连接后经本地代理自动补齐缺失项，并提供 jsDelivr Fastly/Gcore 与 ghfast 镜像回退）与自定义远程规则集
- **分流透视与实时监控**：输入域名或 IP 查询命中的规则、场景与出口；首页展示实时活动卡片，点击进入「活动与日志」二级页，提供活跃连接、最近连接历史、一键分流和环形日志缓冲；自定义规则支持多条件组合（不同类型需同时满足 AND，同类型多个值任一满足 OR），新增规则不再暴露端口项但兼容旧端口规则；支持域名正则匹配，提供轻量网络自检、DNS 预设测速自动选择与脱敏诊断日志导出
- **节点与策略组**：Selector / URLTest / Fallback 策略组（URLTest 自动优选、Fallback 自动故障转移）、自定义节点组、并发延迟测速；当前出口必须是具体节点，节点切换统一在线路页进行（订阅分区在前、节点组分区在后，支持节点/订阅测速与搜索）；不提供一键优选，自动切换交由 URLTest / Fallback 策略组；节点组不再作为当前出口，但仍保留为规则/场景目标；节点组编辑页提供类型说明、动态关键词/地区成员、按订阅分组的紧凑节点勾选、整组全选/清除与实时匹配预览；通知栏可一键循环切换规则 / 全局 / 直连模式
- **系统集成**：Android 端支持原生 `VpnService`（独立 `:vpn` 进程）、分应用代理、TUN 高级设置（MTU / strict_route 默认开启）、IPv6 捕获防绕过、快捷设置磁贴（独立 `:tile` 进程）、可选『一键省电』（默认关闭；开启后暂停非活动页/后台实时遥测与自动更新、降低轮询频率，Android 已连接时退后台约 2.5 秒释放 UI 进程，仅保留 VPN 内核；旧『后台释放界面进程』配置自动迁移）、中英双语前台通知（节点 / 模式 / 实时速率，亮屏 3s 刷新且内容未变不更新、息屏自动停刷）；Windows 端支持单实例保护、系统代理（完整内网绕过 + 崩溃/关机恢复 + 热切换不重启内核）、系统托盘（右键菜单含状态/模式/系统代理/启停、托盘驻留自动停刷遥测）、开机静默自启（`--minimized`）、内置 Wintun TUN 模式（管理员提权重启引导）、Win32 原生内存统计与版本号读取
- **DNS 防泄露与内核优化**：IPv6 关闭时 AAAA 返回 NODATA、路由拒绝 IPv6 目标、Android 强制捕获 `::/0`；DNS 页提供『严格 DNS』（所有域名经远程 DNS 解析，不使用直连 DNS 解析 `.cn` / 国内域名）；sniff 仅保留 http/tls/quic/dns 减少解析开销
- **Google 式设置与二级页面**：设置页只保留入口与当前状态摘要，宽屏自动切换左分类 + 右内容双栏；分应用代理（真实应用图标、搜索与系统应用筛选、白名单内置规则开关默认开启并自动加入已安装的内置应用，常用应用与 Google 服务合并为单一预设）、DNS、高级连接、Tailscale、通知、外观与语言、自动化、更新与关于（含隐私说明）、备份与同步、分流与规则（高级）、诊断与内核均为二级页面；订阅/节点/场景/规则等编辑器、网络自检、配置预览、校验结果、局域网互传与连接操作均改为整页，仅保留确认框与快速选节点弹层
- **多语言（gen_l10n）**：集中式 ARB 目录（`lib/l10n/app_zh.arb` / `app_en.arb`），Flutter 官方 `gen_l10n` 生成类型安全的 `AppLocalizations`（占位符/复数/格式化可扩展），UI 通过 `context.l10n`、非 UI 层通过 `L10n` 门面读取；Android 原生通知/磁贴字符串由 `tools/gen_native_l10n.py` 从同一份 ARB 生成 `RoutaStringsData.kt`，新增语言只需加 ARB + 枚举并重跑生成
- **体验细节**：简体中文 / English、深浅主题、Google Material 3 统一配色（默认 Google Blue，旧版 `obsidian` 设置自动迁移；可选翡翠 / 琥珀强调色）、Android 12+ 跟随壁纸动态取色、预测返回与页面过渡动效；`ui_state.json` 持久化上次主 tab、设置分类与可恢复二级页面栈（Android 进程回收或省电释放 UI 后重进回到上次页面，临时编辑输入不恢复，损坏文件回退首页）；配置备份与恢复、本地自动快照（保留 N 份）、WebDAV 同步（时间戳/手动冲突策略）与局域网二维码互传（备份自动剔除 Tailscale Auth Key 与 WebDAV 密码）；首页采用「只读仪表盘 + 底部固定操作区」结构：实时流量卡展示上下行实时速度、迷你趋势线、本次流量环形图与累计值；网络检测/出口 IP 卡默认脱敏、支持显隐/复制/网络自检入口并显示地区与 ISP，未取得出口 IP 时以紧凑的 `accentSoft` 重试胶囊显示“检测出口 IP”（检测中显示 spinner 与“正在检测出口 IP…”）；下方双列显示活跃连接（总数/TCP/UDP，保留活动与日志入口）与内存信息（应用总内存/内核堆，首页可见时 30s 采样、省电模式 60s）；`自动 / 全局 / 直连` 无阴影分段控件 `RoutaSegmented` 独立成卡并位于当前线路卡上方；当前线路卡显示当前订阅/节点组来源、当前节点协议与延迟，点击卡片直接进入线路页；VPN 控制悬浮胶囊（最大宽度 300，正常状态区只读不可点，仅右侧固定 44×44 圆形图标按钮触发连接/断开/取消，无二次确认；播放=连接、暂停=断开、关闭=取消连接、停止=断开中，Tooltip 与无障碍语义保留完整文案，英文长文案不挤压布局；显示连接状态、已连接时长与省电中提示，且计时紧跟“已连接时长”标签；已连接暂停按钮采用柔和 tonal error 底色降低视觉压迫），360×780 紧凑一屏容纳全部卡片；底栏统一为盾牌连接 / `route` 线路 / 齿轮设置图标（线路替换原 `hub`，选中态与指示器由 `navigationBarTheme` 统一），首页 VPN 胶囊左侧显示状态盾牌、右侧显示播放/暂停操作图标；全站统一无阴影平面分段控件、无边框卡片与克制的 `w500`–`w600` 字重

> 产品能力与迭代计划见 [`ROADMAP.md`](ROADMAP.md)；[`FEATURES.md`](FEATURES.md) 与 [`REDESIGN_PLAN.md`](REDESIGN_PLAN.md) 为立项期功能基线与重设计记录（保留原始勾选框用于对照），不再逐项回填状态，当前行为以实际代码、测试与 `ROADMAP.md` 为准。更多说明见 [`RELEASE.md`](RELEASE.md)、[`PRIVACY.md`](PRIVACY.md) 与 [`ANDROID_STABILITY_CHECKLIST.md`](ANDROID_STABILITY_CHECKLIST.md)。

## 平台状态

> 当前迭代优先级：**Android 优先**，持续打磨稳定性、省电与日常体验；Windows 桌面端已完成并随版本同步构建，后续仅做维护性修复（后台提权服务与 UWP 回环豁免暂缓）。详见 [`ROADMAP.md`](ROADMAP.md)。

| 平台 | 状态 | 说明 |
| :--- | :--- | :--- |
| **Android (arm64-v8a)** | 主要平台 | 通过 `libbox.aar` 拉起内核；`minSdk 24`，仅打包 `arm64-v8a`；3 个底部导航（连接/线路/设置），分流与诊断收进设置二级页，Edge-to-edge 全面屏与预测返回；发布包启用 R8 代码与资源压缩，使用 `android/key.properties` 正式签名 |
| **Windows (x64)** | 已完成 | 单实例保护、系统代理（完整内网绕过 / 关机与崩溃恢复 / 运行时无感开关）、完整托盘右键菜单与驻留低开销、`--minimized` 静默开机自启、内置 Wintun 的 TUN 模式（管理员提权重启）、Win32 原生内存与版本读取、`tools/package_windows.ps1` 打包脚本（输出 `dist/routa-<version>-windows-x64.zip`） |

## 快速开始

### 环境要求

- Flutter **3.50.4**（对应 `pubspec.yaml` 中 Dart SDK `^3.14.4`）
- JDK 17（构建 Android）
- Android SDK（`compileSdk` 由 Flutter 提供，当前环境为 SDK 36）
- Windows 构建需要 Visual Studio 2022（Desktop development with C++）
- 运行 `flutter doctor` 确认工具链就绪

### 获取代码与依赖

```bash
git clone <your-repo-url> routa
cd routa
flutter pub get
```

### 内核二进制准备

业务层只生成标准 `sing-box` JSON，内核以 `hiddify-sing-box` 为运行时：

- **Android**：`android/app/libs/libbox.aar` 已随仓库提供，无需额外操作。
- **Windows**：内核可执行文件**不入库**（`windows/core/*.exe` 已被忽略）。请将匹配版本的 `routa-core.exe` 放到 `windows/core/`（保留 `CORE-LICENSE.txt`）。当前内核基于 `hiddify-sing-box` v5（1.15.0-beta.1.h5）重新裁剪构建，已无需 `libcronet.dll`；内核源码以 Git submodule 固定在 `third_party/hiddify-sing-box`（`git submodule update --init --recursive --depth 1`），裁剪补丁与一键构建见 [`tools/core/README.md`](tools/core/README.md)。
  - 开发态（从项目根目录运行）会自动在 `windows/core/` 查找内核；安装包旁则查找 `routa-core.exe` 或 `core/routa-core.exe`。
  - 也可以用环境变量 `ROUTA_CORE_PATH` 指定内核可执行文件的绝对路径。

### 运行与构建

```bash
# 静态检查与测试
flutter analyze
flutter test

# 运行
flutter run -d windows
flutter run -d <android-device-id>

# 构建
flutter build windows --release
flutter build apk --release     # 产物：build/app/outputs/flutter-apk/app-release.apk

# Windows 发布包（ZIP + SHA-256）
powershell -NoProfile -ExecutionPolicy Bypass -File tools/package_windows.ps1
# 产物：dist/routa-<version>-windows-x64.zip
```

#### Android 应用内更新（可选）

设置页「更新」分区可以配置更新源（也可在构建时用 `ROUTA_UPDATE_URL` 预置），支持两种格式：

- **GitHub Releases API**：`https://api.github.com/repos/<owner>/<repo>/releases/latest`
- **JSON 清单**：

```json
{
  "version": "1.1.0",
  "notes": "更新说明",
  "apkUrl": "https://example.com/routa-1.1.0-arm64.apk",
  "sha256": "<64 位十六进制，可选>",
  "pageUrl": "https://example.com/release"
}
```

```bash
flutter build apk --release --dart-define=ROUTA_UPDATE_URL=https://api.github.com/repos/<owner>/<repo>/releases/latest
```

自动检查每 24 小时最多一次，忽略某个版本后不会再次自动弹窗，手动检查仍可看到。下载后会在原生层校验 SHA-256、包名与签名是否与当前安装包一致，通过后才调起系统安装器；因此发布新版本必须使用同一签名，并递增 `pubspec.yaml` 的版本号。CI 产出的 debug 签名包不能用于正式版本的覆盖更新。

#### Android 发布签名（可选）

`android/app/build.gradle.kts` 会在缺少签名配置时回退到 debug 签名。正式发布时把 keystore 放到 `android/app/`，并创建 `android/key.properties`（GitHub Actions 会自动从 secrets 生成，详见 [`RELEASE.md`](RELEASE.md)）：

```properties
storePassword=<store password>
keyPassword=<key password>
keyAlias=routa
storeFile=routa-release.jks
```

`storeFile` 相对于 `android/app/` 解析（也可填绝对路径）。`android/key.properties` 与 `*.jks` / `*.keystore` 已加入 `.gitignore`，切勿提交。

状态管理使用 **Riverpod 3**，持久化为单个 `store.json`（写入时保留 `.bak`），不依赖数据库。

### 多语言（i18n）

本地化基于 Flutter 官方 `gen_l10n`（配置见根目录 `l10n.yaml`）：

- 文案集中在 `lib/l10n/app_zh.arb` / `lib/l10n/app_en.arb`（约 680 条），由 `flutter gen-l10n` 生成类型安全的 `AppLocalizations`（`lib/l10n/generated/`）。
- Widget 通过 `context.l10n` 读取；控制器、核心模型与内核错误等非 UI 代码通过 `lib/core/l10n.dart` 的 `L10n` 门面（`L10n.current` / `L10n.resolve`）读取。`AppLanguage` 枚举维护支持的语言（当前 `zh` / `en`），设置页语言选项由枚举驱动。
- Android 原生通知、磁贴与校验错误由 `tools/gen_native_l10n.py` 从同一份 ARB 生成 `RoutaStringsData.kt`。
- 新增语言：添加 `lib/l10n/app_<code>.arb`，在 `l10n.yaml` 与 `AppLanguage` 中登记后运行 `flutter gen-l10n` 与 `python tools/gen_native_l10n.py`。
- 测试中包含 ARB key/占位符一致性检查，防止中英文文案漂移。

## 本地数据位置

| 平台 | 配置与缓存目录 |
| :--- | :--- |
| Windows | `%APPDATA%\Routa` |
| Android | 应用私有目录 `filesDir/routa` |

目录下包含 `store.json`、`runtime/`（运行时配置与系统代理备份）、`rulesets/`（`.srs` 缓存）、`logs/`、`backups/`、`core/`。设置页也提供配置备份导出 / 导入。

## 测试与 CI

- `flutter analyze` 与 `flutter test` 应保持零问题、全部通过；修改解析器、编译器、路由逻辑时请补充对应测试。
- GitHub Actions 配置见 [`.github/workflows/ci.yml`](.github/workflows/ci.yml)，包含三个 job：
  1. **Analyze & Test**（ubuntu-latest）
  2. **Build Android APK**（ubuntu-latest + JDK 17；配置 `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD` secrets 后产出正式签名包，否则回退 debug 签名仅作编译验证；artifact 命名为 `routa-<version>-arm64.apk`，流程见 [`RELEASE.md`](RELEASE.md)）
  3. **Build Windows**（windows-latest；验证 Flutter 侧编译并上传 Release 目录 artifact，不含未入库的内核二进制）

## 真机验证

稳定性、省电与网络切换的真机验证步骤与记录模板见 [`ANDROID_STABILITY_CHECKLIST.md`](ANDROID_STABILITY_CHECKLIST.md)。

## 第三方与许可

- Routa 应用代码遵循 **GPL-3.0**；完整许可证见根目录 [`LICENSE`](LICENSE)。
- 内核运行时来自 `hiddify-sing-box`（`libbox`），遵循 GPLv3 及附加命名限制，详见 [`windows/core/CORE-LICENSE.txt`](windows/core/CORE-LICENSE.txt)。
- 隐私说明见 [`PRIVACY.md`](PRIVACY.md)（应用内「更新与关于 → 隐私说明」也可查看）；发布流程见 [`RELEASE.md`](RELEASE.md)。
