#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="${1:-.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/Resources/bundles}"
out=.build/region-contacts
mkdir -p "$out"
node --no-warnings Tests/ContactReference.mjs "$root/JOTR-atlas.json" > "$out/reference.json"
xcrun --sdk macosx clang++ -std=c++20 -O2 -Wall -Wextra -Werror -c Core/Explore.cpp -o "$out/Explore.o"
xcrun --sdk macosx swiftc -swift-version 6 -O -warnings-as-errors -module-cache-path .build/Modules \
  -import-objc-header Core/Explore.h World/*.swift Renderer/Mesh.swift Parkbound/Lookout.swift Parkbound/Overlook.swift \
  Tests/RegionContactTests.swift "$out/Explore.o" -lc++ -lz -o "$out/probe"
codesign --force --sign - --options runtime --entitlements Parkbound.entitlements "$out/probe"
"$out/probe" "$root" "$out/reference.json"
