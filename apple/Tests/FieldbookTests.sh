#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="${1:-.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/Resources/bundles}"
out=.build/fieldbook
mkdir -p "$out"
xcrun --sdk macosx clang++ -std=c++20 -O2 -Wall -Wextra -Werror -c Core/Explore.cpp -o "$out/Explore.o"
xcrun --sdk macosx swiftc -swift-version 6 -warnings-as-errors \
  -module-cache-path .build/Modules -import-objc-header Core/Explore.h \
  World/*.swift Geometry/*.swift Renderer/{Mesh,ExploreLandscape,RaceLandscape}.swift \
  Parkbound/{Drive,ExploreSession,RaceSession,Lookout,Overlook,KartControls,Conditions}.swift \
  Platform/{GamePad,Dashboard,VisitCamera,Flight,StudioRig}.swift Platform/Road*.swift Platform/Fieldbook*.swift \
  Tests/FieldbookTests.swift "$out/Explore.o" -lc++ -lz -o "$out/tests"
codesign --force --sign - --options runtime --entitlements Parkbound.entitlements "$out/tests"
"$out/tests" "$root" "${@:2}"
