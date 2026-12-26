#!/bin/bash
# Builds build/Coolomb.app, signed for this Mac only.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product Coolomb
app=build/Coolomb.app
mkdir -p "$app/Contents/MacOS"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp "$(swift build -c release --show-bin-path)/Coolomb" "$app/Contents/MacOS/Coolomb"
codesign --force --sign - "$app"
echo "$app"
