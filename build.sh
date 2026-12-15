#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build/modules dist
app="dist/拾贴.app"
ARCH="$(uname -m)"
case "$ARCH" in arm64|x86_64) ;; *) echo '请在 Mac 上运行。' >&2; exit 1 ;; esac
plutil -lint Resources/Info.plist
xcrun swiftc -parse-as-library -swift-version 5 -target "$ARCH-apple-macosx14.0" -O -whole-module-optimization \
    -module-cache-path "$PWD/.build/modules" -framework Carbon -framework AppKit -framework ApplicationServices \
    -framework SwiftUI -framework Security -framework CryptoKit -framework ServiceManagement -framework ImageIO -framework Vision \
    Sources/*.swift -o .build/ClipNest
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 .build/ClipNest "$app/Contents/MacOS/ClipNest"
install -m 644 Resources/Info.plist "$app/Contents/Info.plist"
install -m 644 Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
for loc in Resources/*.lproj; do
    plutil -lint "$loc/Localizable.strings"
    ditto "$loc" "$app/Contents/Resources/${loc##*/}"
done
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
ditto -c -k --norsrc --keepParent "$app" "dist/ClipNest-macOS-$ARCH.zip"
echo "Built $PWD/$app"
