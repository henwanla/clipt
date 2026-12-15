#!/bin/bash
# Opt-in local UI test, not part of unattended builds. Requires ./build.sh first.
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/.build/CliptUITest.app"
mkdir -p "$app/Contents/"{MacOS,Resources,Frameworks}
ditto dist/拾贴.app/Contents/Frameworks "$app/Contents/Frameworks"
ditto Resources "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier local.clipnest.uitest' "$app/Contents/Info.plist"
xcrun swiftc -DCLIPT_UI_TESTS -parse-as-library -swift-version 5 -target "$(uname -m)-apple-macosx14.0" \
    -module-cache-path "$PWD/.build/modules" -F "$app/Contents/Frameworks" -framework Sparkle \
    -framework Carbon -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' \
    Sources/*.swift Tests/PanelSmoke.swift -o "$app/Contents/MacOS/ClipNest"
codesign --force --sign - --timestamp=none "$app"
if [[ ${1:-} == --run ]]; then exec "$app/Contents/MacOS/ClipNest"; fi
