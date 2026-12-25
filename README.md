<p align="center">
  <img src="assets/images/routa_logo.png" width="112" alt="Routa logo" />
</p>

<h1 align="center">Routa</h1>

<p align="center">精密、轻量的通用代理客户端<br/>Flutter · <code>hiddify-sing-box</code></p>

Routa（*Route + Aura*）是一个基于 Flutter 的轻量、通用代理客户端，核心设计是将「线路管理」与「分流策略」解耦：订阅提供节点池，场景、自定义规则与出口选择独立保存并即时生效。界面采用 Google Material 3 设计，支持深浅主题、动态取色、三底栏导航与单手操作，优先保证低内存、低耗电与网络稳定性。

## 功能特性

- **多格式订阅与节点管理**：支持订阅 URL、剪贴板、扫码和深链导入，解析 Clash YAML、Clash Provider、Base64 分享链接及原生 `sing-box` JSON，覆盖常见代理协议与扩展参数；支持自定义 User-Agent、请求头、自动更新间隔与手动节点管理。
- **统一配置编译**：将节点、场景、自定义规则、DNS 与 Tailscale 配置编译为标准 `sing-box` JSON，并在运行时热重载。
- **场景化分流**：按「自定义规则 > 场景规则集 > 兜底策略」优先级匹配；内置 AI、开发、流媒体、国内直连、广告拦截等场景，支持远程/本地 `.srs` 规则集与自定义规则。
- **路由透视与实时监控**：支持域名/IP 路由查询、活跃连接、连接历史、日志查看、网络自检、DNS 测速与脱敏诊断导出。
- **节点与策略组**：支持 Selector / URLTest / Fallback 策略组、自定义节点组、并发延迟测速与本地缓存；节点切换在线路页完成，自动切换由策略组负责，节点组可作为规则/场景目标。
- **系统集成**：Android 支持独立 `VpnService` 进程、分应用代理、TUN 设置、IPv6 防绕过、快捷设置磁贴、可选省电模式与中英双语通知；Windows 支持单实例、系统代理、系统托盘、开机自启与 Wintun TUN 模式。
- **DNS 与隐私保护**：支持 IPv6 DNS 泄漏防护、严格 DNS 模式、本地/远程 DNS 配置与脱敏日志；应用不上传用户配置，敏感凭据不进入备份。
- **完整设置与编辑体验**：首页仪表盘展示实时流量、网络检测、活跃连接与内存信息，并提供当前线路与 VPN 控制；线路管理、分流规则、DNS、Tailscale、通知、外观、自动化、备份同步与诊断均提供独立页面。
- **多语言**：内置简体中文与 English，基于 Flutter `gen_l10n` 与 ARB 目录生成，支持原生 Android 通知/磁贴文案同步。
- **数据与备份**：支持配置备份恢复、本地自动快照、WebDAV 同步与局域网二维码互传；界面与导航状态会持久化并在重启后恢复。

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
