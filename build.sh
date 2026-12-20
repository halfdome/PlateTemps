#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/cache
SDK="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
# Some command line tool installations ship the macOS 27 SDK without SwiftUI macros.
if [[ "$SDK" == /Library/Developer/CommandLineTools/* && -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ]]; then
    SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
fi
flags=(-sdk "$SDK" -module-cache-path "$PWD/build/cache" -swift-version 5)
if [[ "${1:-}" == test ]]; then
    shift
    swiftc "${flags[@]}" Sources/Profiles.swift Sources/Storage.swift Tests/main.swift -o build/tests
    build/tests "$@"
    exit
fi
stage=$(mktemp -d "${TMPDIR:-/tmp}/platetemps.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/PlateTemps.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/AppIcon.iconset
cp Info.plist "$app/Contents/"
swiftc "${flags[@]}" Tools/Icon.swift -o build/icon
build/icon build/AppIcon.iconset "$app/Contents/Resources/AppIcon.icns"
for arch in arm64 x86_64; do
    swiftc "${flags[@]}" -target "$arch-apple-macosx13.0" -O -whole-module-optimization Sources/*.swift -o "build/PlateTemps-$arch"
done
lipo -create build/PlateTemps-arm64 build/PlateTemps-x86_64 -output "$app/Contents/MacOS/PlateTemps"
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict --verbose "$app"
ditto -c -k --keepParent --norsrc "$app" build/PlateTemps-macOS.zip
ditto --norsrc "$app" build/PlateTemps.app
shasum -a 256 build/PlateTemps-macOS.zip
