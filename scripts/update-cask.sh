#!/bin/bash
# Points the Homebrew cask at a released DMG.
# Usage: scripts/update-cask.sh <version> <dmg>
set -euo pipefail

version=$1
sha256=$(shasum -a 256 "$2" | cut -d ' ' -f 1)
cask=$(dirname "$0")/../Casks/coolomb.rb

VERSION=$version SHA256=$sha256 perl -pi -e '
    s/^  version ".*"$/  version "$ENV{VERSION}"/;
    s/^  sha256 ".*"$/  sha256 "$ENV{SHA256}"/;
' "$cask"
