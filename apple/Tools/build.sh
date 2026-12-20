#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
if [[ ${1:-} == --generate || ! -f Parkbound.xcodeproj/project.pbxproj ]]; then
  xcodegen generate
fi
xcodebuild -project Parkbound.xcodeproj -scheme Parkbound -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath "$PWD/.build/DerivedData" \
  ONLY_ACTIVE_ARCH=YES CODE_SIGN_IDENTITY=- build
# A Metal-only incremental build can relink default.metallib without
# re-running Xcode's CodeSign step. Seal the actual final resource set.
app="$PWD/.build/DerivedData/Build/Products/Release/Parkbound.app"
codesign --force --sign - --timestamp=none --options runtime --entitlements Parkbound.entitlements "$app"
codesign --verify --deep --strict "$app"
echo "Built $app"
