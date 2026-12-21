#!/bin/bash
# CPU-only replay of the same bridge and steering decisions used by the app.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
out=.build/controls
mkdir -p "$out"
routes="${1:-$out/routes}"
if [[ $# == 0 ]]; then /usr/bin/python3 -B Tools/stage_routes.py .. "$routes"; fi
xcrun --sdk macosx clang++ -std=c++20 -O2 -Wall -Wextra -Werror -c Core/Explore.cpp -o "$out/Explore.o"
xcrun --sdk macosx swiftc -swift-version 6 -O -warnings-as-errors -module-cache-path .build/Modules \
    -import-objc-header Core/Explore.h Parkbound/KartControls.swift Parkbound/RaceSession.swift \
    World/ParkContent.swift World/RaceRoute.swift Tests/ControlTests.swift "$out/Explore.o" -lc++ -lz -o "$out/test"
"$out/test" "$routes"
