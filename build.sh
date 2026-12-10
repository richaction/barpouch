#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
name="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' Sources/Info.plist)"
app="$PWD/build/$name.app"
module_cache="${TMPDIR:-/tmp}/$name-swift-module-cache"

case "$#:${1:-}" in
    0:) architectures=("$(uname -m)") ;;
    1:--universal) architectures=(arm64 x86_64) ;;
    *)
        printf 'Usage: %s [--universal]\n' "$0" >&2
        exit 64
        ;;
esac

mkdir -p build "$module_cache"
staging="$(mktemp -d "$PWD/build/.$name.XXXXXX")"
trap '/bin/rm -rf "$staging"' EXIT
staged_app="$staging/$name.app"
mkdir -p "$staged_app/Contents/MacOS" "$staged_app/Contents/Resources"
/bin/cp Sources/Info.plist "$staged_app/Contents/Info.plist"
/bin/cp assets/AppIcon.icns "$staged_app/Contents/Resources/AppIcon.icns"

binaries=()
for architecture in "${architectures[@]}"; do
    binary="$staging/$name-$architecture"
    xcrun swiftc -O -target "$architecture-apple-macosx13.0" \
        -module-cache-path "$module_cache" \
        -import-objc-header Sources/EthernetCarrier.h \
        Sources/main.swift Sources/WindowSnap.swift Sources/PeripheralBattery.swift -o "$binary"
    binaries+=("$binary")
done

executable="$staged_app/Contents/MacOS/$name"
if [ "${#binaries[@]}" -eq 1 ]; then
    /bin/mv "${binaries[0]}" "$executable"
else
    xcrun lipo -create "${binaries[@]}" -output "$executable"
fi
/usr/bin/codesign --force --sign - "$staged_app"
/usr/bin/codesign --verify --strict "$staged_app"

install_lock="$PWD/build/.$name-install.lock"
if ! /usr/bin/shlock -p "$$" -f "$install_lock"; then
    printf 'Another build is installing %s. Try again shortly.\n' "$app" >&2
    exit 1
fi
trap '/bin/rm -f "$install_lock"; /bin/rm -rf "$staging"' EXIT
if [ -e "$app" ]; then
    /bin/mv "$app" "$staging/previous.app"
fi
if ! /bin/mv "$staged_app" "$app"; then
    if [ -e "$staging/previous.app" ]; then
        /bin/mv "$staging/previous.app" "$app"
    fi
    exit 1
fi
printf '%s\n' "$app"
