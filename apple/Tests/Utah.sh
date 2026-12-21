#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="${1:-.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/Resources/bundles}"
out=.build/utah-tests
mkdir -p "$out"
sources=()
if [[ "${2:-}" == "--drives" || "${2:-}" == "--mojave" || "${2:-}" == "--deserts" ]]; then
  sources=(-D UTAH_DRIVES Geometry/*.swift Renderer/{Mesh,ExploreLandscape,RaceLandscape}.swift
           Parkbound/{Drive,ExploreSession,RaceSession,Lookout,Overlook,StampVerification}.swift Platform/GamePad.swift)
fi
xcrun --sdk macosx clang++ -std=c++20 -O2 -Wall -Wextra -Werror -c Core/Explore.cpp -o "$out/Explore.o"
xcrun --sdk macosx swiftc -swift-version 6 -O -whole-module-optimization -warnings-as-errors \
  -module-cache-path .build/Modules -import-objc-header Core/Explore.h \
  Renderer/SurveyLight.swift World/*.swift ${sources[@]+"${sources[@]}"} Tests/{UtahTests,MojaveTests}.swift "$out/Explore.o" -lc++ -lz -o "$out/verify"
codesign --force --sign - --options runtime --entitlements Parkbound.entitlements "$out/verify"
if [[ "${2:-}" == "--deserts" ]]; then
  NSUnbufferedIO=YES "$out/verify" "$root" --drives
  NSUnbufferedIO=YES "$out/verify" "$root" --mojave
else
  NSUnbufferedIO=YES "$out/verify" "$root" "${@:2}"
fi
