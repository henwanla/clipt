#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source Scripts/sparkle.sh
mkdir -p .build/modules dist
stage="$(mktemp -d "$PWD/.build/assemble.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
extract_sparkle "$stage/sparkle"
frameworks="$stage/sparkle/Sparkle.xcframework/macos-arm64_x86_64"
app="$stage/拾贴.app"
zip=Clipt-macOS-universal.zip
plutil -lint Resources/Info.plist
minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Resources/Info.plist)
for arch in arm64 x86_64; do
    echo "Building $arch for macOS $minimum+"
    xcrun swiftc -parse-as-library -swift-version 5 -target "$arch-apple-macosx$minimum" -O -whole-module-optimization \
        -module-cache-path "$PWD/.build/modules" -framework Carbon -framework AppKit -framework ApplicationServices \
        -framework SwiftUI -framework Security -framework CryptoKit -framework ServiceManagement -framework ImageIO -framework Vision \
        -F "$frameworks" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' \
        Sources/*.swift -o "$stage/ClipNest-$arch"
done
mkdir -p "$app/Contents/"{MacOS,Resources,Frameworks}
xcrun lipo -create "$stage/ClipNest-arm64" "$stage/ClipNest-x86_64" -output "$app/Contents/MacOS/ClipNest"
ditto "$frameworks/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
install -m 644 "$stage/sparkle/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE.txt"
install -m 644 Resources/Info.plist "$app/Contents/Info.plist"
install -m 644 Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
for loc in Resources/*.lproj; do
    plutil -lint "$loc/Localizable.strings"
    ditto "$loc" "$app/Contents/Resources/${loc##*/}"
done
codesign --force --sign - --timestamp=none "$app"
ditto -c -k --norsrc --keepParent "$app" "$stage/$zip"
ditto -x -k "$stage/$zip" "$stage/unpacked"
bash Scripts/verify_app.sh "$stage/unpacked/拾贴.app"
cmp "$app/Contents/MacOS/ClipNest" "$stage/unpacked/拾贴.app/Contents/MacOS/ClipNest"
if [[ -d dist/拾贴.app ]]; then mv dist/拾贴.app "$stage/previous.app"; fi
if [[ -f dist/appcast.xml ]]; then mv dist/appcast.xml "$stage/previous-appcast.xml"; fi
mv "$app" dist/
mv "$stage/$zip" dist/
(cd dist && shasum -a 256 "$zip" > SHA256SUMS)
echo "Built $PWD/dist/$zip"
