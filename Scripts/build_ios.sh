#!/usr/bin/env bash
set -euo pipefail
repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
if ! command -v xcodebuild >/dev/null 2>&1; then
    echo 'The iOS build requires macOS and Xcode 16 or later with an iOS SDK.' >&2
    exit 2
fi
xcodebuild -project "$repo_root/Layer.xcodeproj" -scheme LAYER \
    -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$repo_root/DerivedData" CODE_SIGNING_ALLOWED=NO build "$@"
