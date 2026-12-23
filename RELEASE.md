# Routa 发布流程 / Release Guide

## 1. 版本号

在 `pubspec.yaml` 更新：

```yaml
version: 1.2.3+4   # versionName+versionCode，versionCode 每次发布必须递增
```

同步更新 `android/app/build.gradle.kts` 无需改动（由 `flutter.versionName/versionCode` 注入）。

## 2. 签名配置（仓库外）

正式包需要自己的 Android 签名 keystore。本地放置：

- `android/key.properties`
- keystore 文件（默认放 `android/app/keystore.jks`，`key.properties` 内 `storeFile=keystore.jks`）

```properties
storeFile=keystore.jks
storePassword=******
keyAlias=routa
keyPassword=******
```

`key.properties` 与 `*.jks` 均已在 `.gitignore` 排除，**严禁提交**。

GitHub Actions 在 `build-android` job 中读取以下 secrets；未配置时自动退回 debug 签名构建，仅作编译/打包冒烟测试，不能用于覆盖安装正式包：

| Secret | 说明 |
| :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | keystore 文件的 base64（`base64 -w0 keystore.jks`） |
| `ANDROID_KEYSTORE_PASSWORD` | storePassword |
| `ANDROID_KEY_ALIAS` | keyAlias |
| `ANDROID_KEY_PASSWORD` | keyPassword |

## 3. 构建与命名

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release

# Windows 发布包（ZIP + SHA-256）
powershell -NoProfile -ExecutionPolicy Bypass -File tools/package_windows.ps1
```

本地/CI 产物：

```
build/app/outputs/flutter-apk/app-release.apk      # 本地 Android APK（release 签名）
dist/routa-<version>-arm64.apk                     # CI 上传的 Android artifact
dist/routa-<version>-windows-x64.zip               # Windows 发布 ZIP（含 core/routa-core.exe）
```

（Android 版本号取自 `pubspec.yaml` 的 `versionName`，仅含 `arm64-v8a`；CI 未配置签名 secrets 时会回退 debug 签名，仅用于编译验证，不能用于覆盖安装。）

## 4. 应用内更新源

- 默认可通过 `--dart-define=ROUTA_UPDATE_URL=https://...` 指定更新清单；也支持在设置 →「更新与关于」中配置。
- 清单支持 GitHub Releases API 或自定义 JSON（`version` / `versionCode` / `apkUrl` / `sha256` / `notes` 等字段，详见 `lib/core/update/update_service.dart`）。
- 上传的 APK 必须与证书 SHA-256、包名、版本号校验一致，否则客户端拒绝安装。
- 发版前在 `ROADMAP.md` / Release Notes 记录变更，并确认 `PRIVACY.md` 与实际行为一致。

## 5. 发布前检查清单

- [ ] `flutter analyze` 0 问题
- [ ] `flutter test` 全部通过
- [ ] `flutter build apk --release` 成功，记录版本号与 SHA-256
- [ ] Windows：`tools/package_windows.ps1` 成功，记录 ZIP 大小与 SHA-256
- [ ] Android 真机验证 `ANDROID_STABILITY_CHECKLIST.md` 与新增功能
- [ ] 正式签名 secrets 已在仓库配置，CI 产物可覆盖安装旧版本
- [ ] 根目录 `LICENSE`、`PRIVACY.md`、`README.md` 与版本信息一致
- [ ] 更新源清单已更新（版本、下载地址、SHA-256、说明）
