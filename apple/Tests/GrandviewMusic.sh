#!/bin/bash
# Decode the bundled tracks and test the mix offscreen. Optional second
# argument writes a 27-second listening example at 30 m/s in float WAV.
# A third argument supplies the per-frame remaining distances of a 60 fps run.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build/Modules
xcrun --sdk macosx swiftc -swift-version 6 -parse-as-library -warnings-as-errors \
  -module-cache-path .build/Modules Platform/GrandviewMusic.swift Tests/GrandviewMusicTests.swift \
  -o .build/grandview-music
.build/grandview-music "${1:-Audio}" "${@:2}"
