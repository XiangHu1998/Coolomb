#!/bin/bash
# Builds build/Coolomb.app, signed for this Mac only.
# Usage: scripts/build-app.sh [release|debug]
set -euo pipefail
cd "$(dirname "$0")/.."

configuration=${1:-release}
app=build/Coolomb.app
[ "$configuration" = debug ] && app=build/debug/Coolomb.app

swift build -c "$configuration" --product Coolomb
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp -R Resources/*.lproj Resources/Glyphs Resources/AppIcon.icns "$app/Contents/Resources/"
cp "$(swift build -c "$configuration" --show-bin-path)/Coolomb" "$app/Contents/MacOS/Coolomb"
codesign --force --sign - "$app"
echo "$app"
