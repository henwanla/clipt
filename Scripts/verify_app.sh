#!/bin/bash
set -euo pipefail
app="${1:?Pass the packaged app path}"
codesign --verify --deep --strict --all-architectures --verbose=2 "$app"
fw="$app/Contents/Frameworks/Sparkle.framework"
for binary in "$app/Contents/MacOS/ClipNest" "$fw/Sparkle" "$fw/Autoupdate" \
    "$fw/Updater.app/Contents/MacOS/Updater" "$fw"/XPCServices/*.xpc/Contents/MacOS/*; do
    xcrun lipo "$binary" -verify_arch x86_64 arm64
    xcrun lipo -info "$binary"
done
