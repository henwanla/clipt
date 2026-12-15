#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
python3 Scripts/check_locales.py
mkdir -p .build/modules
arch="$(uname -m)"
echo "Testing $arch"
xcrun swiftc -parse-as-library -swift-version 5 -target "$arch-apple-macosx14.0" -module-cache-path "$PWD/.build/modules" \
    -framework Carbon -framework Security -framework CryptoKit -framework AppKit \
    -framework Vision -framework ImageIO Sources/Access.swift Sources/Images.swift Sources/TextTools.swift Sources/Localization.swift Sources/History.swift Sources/Vault.swift Sources/Shortcut.swift Tests/Checks.swift -o ".build/Checks-$arch"
".build/Checks-$arch" "$@"
