#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/ImageCombobulator.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/AppIcon.iconset
cp Info.plist "$app/Contents/"
swiftc -O -target arm64-apple-macosx14.0 -module-cache-path "$PWD/build/cache" Sources/*.swift -o "$app/Contents/MacOS/ImageCombobulator"
swift -module-cache-path "$PWD/build/cache" Tools/Icon.swift
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$PWD/$app"
