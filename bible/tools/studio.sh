#!/bin/bash
# Independent offscreen target. The built game supplies resources and shaders.
set -euo pipefail
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
base="$PWD/bible/.work"
bundle="$base/Studio.app/Contents"
resources="${PARKBOUND_APP:-$PWD/build/Parkbound.app}/Contents/Resources"
test -f "$resources/default.metallib"
mkdir -p "$bundle/MacOS" "$base/studio"
ln -sfn "$resources" "$bundle/Resources"
xcrun --sdk macosx clang++ -std=c++20 -O2 -c apple/Core/Explore.cpp -o "$base/explore.o"
xcrun --sdk macosx swiftc -swift-version 6 -O -parse-as-library -module-cache-path "$base/modules" -j 5 \
  -import-objc-header apple/Core/Explore.h "$base/explore.o" -lc++ -lz \
  apple/Parkbound/[A-Z]*.swift apple/{Platform,Renderer,World,Geometry}/*.swift \
  bible/tools/Studio.swift -o "$bundle/MacOS/Studio"
"$bundle/MacOS/Studio" "$base/studio" "$@" --4k
