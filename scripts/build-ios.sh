#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
DEV="${DEV:-/Volumes/Xcode/Xcode.app/Contents/Developer}"
export SDK="${SDK:-$DEV/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS6.1.sdk}"
export LD64="${LD64:-$DEV/Toolchains/XcodeDefault.xctoolchain/usr/bin/ld}"
export LDID="${LDID:-$(command -v ldid || true)}"
if [[ -z "$LDID" && -x "$HOME/Legacy-iOS-Kit/bin/macos/ldid" ]]; then
    export LDID="$HOME/Legacy-iOS-Kit/bin/macos/ldid"
fi
[[ -f "$SDK/SDKSettings.plist" ]] || { echo "Mount Xcode 4.6.3 or set SDK to iPhoneOS6.1.sdk"; exit 1; }
[[ -x "$LD64" && -x "$LDID" ]] || { echo "Set LD64 and LDID to legacy ld and bundle-capable ldid"; exit 1; }
"$LD64" -v
python3 scripts/build.py ios
