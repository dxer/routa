#!/usr/bin/env bash
# Rebuild Routa's trimmed Android AAR and Windows core from the pinned submodule.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CORE="$ROOT/third_party/hiddify-sing-box"
PATCH="$ROOT/tools/core/hiddify-core-slim.patch"
VERSION="${CORE_VERSION:-1.15.0-beta.1.h5}"

export PATH="${GO_BIN:-/d/dev/go/bin}:${KOTLINC_BIN:-/d/dev/kotlinc/bin}:${JDK_BIN:-/d/dev/jdk-17/bin}:$PATH"
export JAVA_HOME="${JAVA_HOME:-D:\\dev\\jdk-17}"
export ANDROID_HOME="${ANDROID_HOME:-D:\\dev\\android-sdk}"
export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-D:\\dev\\android-sdk\\ndk\\28.2.13676358}"

if [ ! -f "$CORE/experimental/libbox/ffi.json" ]; then
  echo "Core submodule missing. Run: git submodule update --init --recursive" >&2
  exit 1
fi

git -C "$CORE" submodule update --init --recursive --depth 1

APPLIED_HERE=0
if git -C "$CORE" apply --reverse --check "$PATCH" >/dev/null 2>&1; then
  echo "Core trim patch already applied."
else
  git -C "$CORE" apply "$PATCH"
  APPLIED_HERE=1
  restore_patch() {
    git -C "$CORE" checkout -- experimental/libbox/ffi.json experimental/libbox/setup.go experimental/clashapi/proxies.go experimental/clashapi/api_meta_group.go
  }
  trap restore_patch EXIT
fi

OUT_DIR="$CORE/build/ffi-slim"
mkdir -p "$OUT_DIR"
if command -v cygpath >/dev/null 2>&1; then
  OUT_WIN="$(cygpath -w "$OUT_DIR")"
else
  OUT_WIN="$OUT_DIR"
fi

echo "==> Building Android AAR ($VERSION)"
(
  cd "$CORE"
  go tool sing-ffi build experimental/libbox/ffi.json \
    --platform android-main --target android/arm64 \
    --set "VERSION=$VERSION" \
    --set "OUT=$OUT_WIN" -j 0
)
cp "$OUT_DIR/libbox.aar" "$ROOT/android/app/libs/libbox.aar"

echo "==> Building Windows core ($VERSION)"
TAGS="with_quic,with_wireguard,with_utls,with_clash_api,badlinkname,tfogo_checklinkname0,with_tailscale,ts_omit_logtail,ts_omit_ssh,ts_omit_drive,ts_omit_taildrop,ts_omit_webclient,ts_omit_doctor,ts_omit_capture,ts_omit_kube,ts_omit_aws,ts_omit_synology,ts_omit_bird,ts_omit_cliconndiag,ts_omit_completion,ts_omit_completion_scripts,ts_omit_qrcodes,ts_omit_systray,ts_omit_clientmetrics,ts_omit_clientupdate,ts_omit_linkspeed,ts_omit_favorites,ts_omit_netlog,ts_omit_syslog,with_kcp"
(
  cd "$CORE"
  CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build \
    -trimpath -buildvcs=false -tags "$TAGS" \
    -ldflags "-X github.com/sagernet/sing-box/constant.Version=$VERSION -X runtime.godebugDefault=multipathtcp=0,tlssha1=1 -checklinkname=0 -s -w -buildid=" \
    -o build/ffi-slim/routa-core.exe ./cmd/sing-box
)
cp "$OUT_DIR/routa-core.exe" "$ROOT/windows/core/routa-core.exe"
rm -f "$ROOT/windows/core/libcronet.dll"

echo "Done. If you changed the patch, re-run 'git submodule update --init --recursive' after committing."
