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
echo "Built $PWD/.build/DerivedData/Build/Products/Release/Parkbound.app"
