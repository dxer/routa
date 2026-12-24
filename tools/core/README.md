# 内核裁剪与构建 / Core build & trim

本目录记录 Routa 使用的 `hiddify-sing-box` 内核裁剪补丁与可复现构建方式。

## 当前基线

- 源码：`hiddify/hiddify-sing-box` `origin/v5`，作为 Git submodule 固定在 `third_party/hiddify-sing-box`，提交 `f45d520572c914df1d5960990d22f14455aa06bd`
- Go：`1.27.5`（要求 Go 1.27+）
- Android NDK：`28.2.13676358`，`minSdk 24`，仅构建 `arm64-v8a`
- JDK 17 + kotlinc 2.5.0（构建 Android AAR 的 Kotlin 绑定需要）
- 版本号覆盖：`1.15.0-beta.1.h5`

## 初始化子模块

Routa 通过 `.gitmodules` 固定内核源码版本，首次检出后执行：

```bash
git submodule update --init --recursive --depth 1
```

Linux/macOS/Windows Git Bash 也可直接运行一键重建脚本（自动应用补丁、构建并复制产物）：

```bash
tools/core/build_core.sh
```

脚本默认使用本机 `D:\dev\go`、`D:\dev\jdk-17`、`D:\dev\kotlinc` 和 `D:\dev\android-sdk`，可通过环境变量 `GO_BIN`、`JDK_BIN`、`KOTLINC_BIN`、`ANDROID_HOME`、`ANDROID_NDK_HOME` 覆盖。

## 裁剪补丁

`hiddify-core-slim.patch` 对应当前本地 `hiddify-sing-box` 工作区的两个修改：

- `experimental/libbox/ffi.json`
  - 排除不需要的 FFI 导出（OOM/Power/Context 等）
  - 移除不支持的入站/出站：`openvpn / openconnect / ikev2 / sstp / usbip / naive_outbound`
  - Android 追加 `with_kcp`（生产性能优先，不启用 `with_low_memory` 缓冲降级）
  - Tailscale 省略：`logtail / ssh / drive / taildrop / webclient / doctor / capture / kube / aws / synology / bird / cliconndiag / completion / completion_scripts / qrcodes / systray / clientmetrics / clientupdate / linkspeed / favorites / netlog / syslog`
- `experimental/libbox/setup.go`
  - OOM killer 启用且 Android/iOS 有内存上限时设置 GC 百分比
- `experimental/clashapi/proxies.go`、`experimental/clashapi/api_meta_group.go`
  - 保留 `http://` 测速地址，不再强制改写为默认 HTTPS 地址；HTTP 204 延迟测试更接近真实基础延迟
  - 从 `server.ctx` 透传 `experimental.unified_delay` 标记，使手动测速（Clash API `/proxies/{tag}/delay` 与 `/group/{tag}/delay`）在开启 `unified_delay` 时同样测量连接复用后的纯 HTTP 往返 RTT

未编入且当前不需要：`with_gvisor`（sing-tun 默认 Go 栈，`stack` 选项已 deprecated）、`with_dhcp`、`with_grpc`（使用内置 gRPC-lite）、`with_awg`（App 侧尚未生成 `awg` endpoint）、`with_masque / with_sudoku / with_bond / with_call / with_xdrive`、`with_acme / with_v2ray_api`。

### 更新内核源码流程

在 Routa 根目录执行：

```bash
cd third_party/hiddify-sing-box
git fetch --depth=1 origin v5
git reset --hard FETCH_HEAD
git submodule update --init --recursive --depth 1
cd ../..
git -C third_party/hiddify-sing-box apply "$(pwd)/tools/core/hiddify-core-slim.patch"
```

如果补丁冲突，先根据最新 `ffi.json` / `setup.go` 手工合并，再重新导出补丁并提交 Routa 与 submodule 指针：

```bash
cd third_party/hiddify-sing-box
git diff > ../../tools/core/hiddify-core-slim.patch
git checkout -- experimental/libbox/ffi.json experimental/libbox/setup.go experimental/clashapi/proxies.go experimental/clashapi/api_meta_group.go
cd ../..
git add third_party/hiddify-sing-box tools/core/hiddify-core-slim.patch
```

构建完成后可用以下命令还原子模块工作区（构建脚本会自动还原自己应用的补丁）：

```bash
git -C third_party/hiddify-sing-box checkout -- experimental/libbox/ffi.json experimental/libbox/setup.go experimental/clashapi/proxies.go experimental/clashapi/api_meta_group.go
```


## Android AAR

```bash
cd third_party/hiddify-sing-box
export PATH="/d/dev/go/bin:/d/dev/kotlinc/bin:/d/dev/jdk-17/bin:$PATH"
export JAVA_HOME='D:\dev\jdk-17'
export ANDROID_HOME='D:\dev\android-sdk'
export ANDROID_NDK_HOME='D:\dev\android-sdk\ndk\28.2.13676358'

go tool sing-ffi build experimental/libbox/ffi.json \
  --platform android-main --target android/arm64 \
  --set VERSION=1.15.0-beta.1.h5 \
  --set OUT='D:\workspace\karing\third_party\hiddify-sing-box\build\ffi-slim' -j 0

cp build/ffi-slim/libbox.aar ../../android/app/libs/libbox.aar
```

- 产物：`build/ffi-slim/libbox.aar`（仅 `arm64-v8a`）
- SHA-256：`7ebbb9927c4572e8e5fb964daa1f9a66391de5ab125dc174a8248048f203a01e`
- `libbox.so` 约 81.3 MB（APK 内压缩后约 28.7 MB）

## Windows 内核

```bash
cd third_party/hiddify-sing-box
export PATH="/d/dev/go/bin:$PATH"
TAGS="with_quic,with_wireguard,with_utls,with_clash_api,badlinkname,tfogo_checklinkname0,with_tailscale,ts_omit_logtail,ts_omit_ssh,ts_omit_drive,ts_omit_taildrop,ts_omit_webclient,ts_omit_doctor,ts_omit_capture,ts_omit_kube,ts_omit_aws,ts_omit_synology,ts_omit_bird,ts_omit_cliconndiag,ts_omit_completion,ts_omit_completion_scripts,ts_omit_qrcodes,ts_omit_systray,ts_omit_clientmetrics,ts_omit_clientupdate,ts_omit_linkspeed,ts_omit_favorites,ts_omit_netlog,ts_omit_syslog,with_kcp"

CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build \
  -trimpath -buildvcs=false -tags "$TAGS" \
  -ldflags "-X github.com/sagernet/sing-box/constant.Version=1.15.0-beta.1.h5 -X runtime.godebugDefault=multipathtcp=0,tlssha1=1 -checklinkname=0 -s -w -buildid=" \
  -o build/ffi-slim/routa-core.exe ./cmd/sing-box

cp build/ffi-slim/routa-core.exe ../../windows/core/routa-core.exe
```

- 全平台不启用 `with_low_memory`：使用标准缓冲，优先吞吐与延迟
- 新内核是独立静态 Go 可执行文件（`CGO_ENABLED=0`，无 `with_purego` / cronet），**不再需要 `libcronet.dll`**
- SHA-256：`94e023783ba7cf7baa526d82eda1b2c106d593f75da84ba18a86d650b25bcc99`
- 已实测：`routa-core.exe version`、`check -c`、`run -c`、Clash API `/version` 正常

## 版本号同步

更新内核版本时需同步更新两处 bundled 版本常量，避免首次启动或旧状态残留时显示错误版本：

- `android/app/src/main/kotlin/app/routa/routa/RoutaVpnState.kt` 的 `BUNDLED_CORE_VERSION`
- `lib/core/engine/engine_service.dart` 的 `bundledCoreVersion`

`RoutaVpnService` 启动 libbox 后会调用 `libboxVersion()` 并通过 `RoutaVpnState.updateCoreVersion()` 持久化、广播真实版本；`vpn_state.json` 中旧的 `unknown` 占位值会被忽略。

## App 侧配套

- `lib/core/compiler/singbox_config_compiler.dart` 的 `experimental.debug.procs.enabled = true`，启用自适应 GOMAXPROCS（空闲 1 核，负载升高自动增加）
- Android `RoutaVpnService` 通过 `SetupOptions` 启用 OOM killer（128MB 预算）；不覆盖 Go GC（默认 GCPercent=100，避免 50 造成的高频 GC 抖动）
