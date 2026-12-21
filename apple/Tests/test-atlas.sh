#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="${1:-.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/Resources/bundles}"
# Append --quick after the staged bundle path for the short smoke pass.
if [[ $# -gt 0 ]]; then shift; fi
out=.build/atlas-navigation
mkdir -p "$out"
xcrun --sdk macosx clang++ -std=c++20 -O2 -Wall -Wextra -Werror -c Core/Explore.cpp -o "$out/Explore.o"
xcrun --sdk macosx swiftc -swift-version 6 -O -whole-module-optimization -warnings-as-errors \
  -module-cache-path .build/Modules -import-objc-header Core/Explore.h \
  World/*.swift Geometry/*.swift Renderer/{Mesh,ExploreLandscape,RaceLandscape}.swift \
  Parkbound/{Drive,ExploreSession,RaceSession,Lookout,Overlook}.swift Platform/GamePad.swift \
  Tests/AtlasTests.swift "$out/Explore.o" -lc++ -lz -o "$out/navigation"
codesign --force --sign - --options runtime --entitlements Parkbound.entitlements "$out/navigation"
NSUnbufferedIO=YES "$out/navigation" "$root" "$@"
