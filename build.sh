#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
app="$PWD/build/linkrate.app"
architecture="$(uname -m)"
module_cache="${TMPDIR:-/tmp}/linkrate-swift-module-cache"

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$module_cache"
/bin/cp Sources/Info.plist "$app/Contents/Info.plist"
/bin/cp assets/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
xcrun swiftc -O -target "$architecture-apple-macosx13.0" \
    -module-cache-path "$module_cache" \
    -import-objc-header Sources/EthernetCarrier.h \
    Sources/main.swift -o "$app/Contents/MacOS/linkrate"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
printf '%s\n' "$app"
