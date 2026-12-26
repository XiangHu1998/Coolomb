#!/bin/bash
# Draws every view with made-up data, in each language, into build/screenshots.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/build-app.sh debug
for language in en zh-Hans zh-Hant es; do
    COOLOMB_SCREENSHOTS="$PWD/build/screenshots/$language" \
        build/debug/Coolomb.app/Contents/MacOS/Coolomb -AppleLanguages "($language)"
done
