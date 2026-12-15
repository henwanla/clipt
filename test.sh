#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build/modules
xcrun swiftc -parse-as-library -swift-version 5 -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$PWD/.build/modules" \
    -framework Carbon -framework Security -framework CryptoKit -framework AppKit \
    Sources/History.swift Sources/Vault.swift Sources/Shortcut.swift Tests/Checks.swift -o .build/Checks
.build/Checks
