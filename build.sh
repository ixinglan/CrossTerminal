#!/usr/bin/env bash
# 默认 ad-hoc 本机签名。SIGN_ID 可显式指定 Developer ID。
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/CrossTerminal"
mkdir -p build .build
STAGE="$(mktemp -d .build/app.XXXXXXXX)"
APP="$STAGE/CrossTerminal.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/CrossTerminal"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --options runtime --entitlements Resources/CrossTerminal.entitlements \
  --sign "${SIGN_ID:--}" "$APP"
codesign --verify --strict --verbose=2 "$APP"

# 新包构建、签名成功后再替换旧包。保留上一份产物以便回退。
if [[ -e build/CrossTerminal.app ]]; then
    mv build/CrossTerminal.app "$STAGE/previous.app"
fi
mv "$APP" build/CrossTerminal.app
echo "产物: build/CrossTerminal.app"
echo "按住 ⌘ 拖入访达工具栏，按住 ⌥ 点击可打开设置。"
