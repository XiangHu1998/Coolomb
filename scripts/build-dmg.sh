#!/bin/bash
# Builds the app and packs it into build/Coolomb-<version>.dmg, with a shortcut to Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
dmg=build/Coolomb-$version.dmg
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT

scripts/build-app.sh release
cp -R build/Coolomb.app "$staging/"
ln -s /Applications "$staging/Applications"
hdiutil create -volname Coolomb -srcfolder "$staging" -format UDZO -ov "$dmg"
echo "$dmg"
