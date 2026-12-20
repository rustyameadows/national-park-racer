#!/bin/bash
# All tests run without an account, a device simulator or a window.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build
bundle="${PARKBOUND_GPU:-../web/gpu/bundles}"
cxx=(xcrun --sdk macosx clang++ -std=c++20 -O2 -Wall -Wextra -Werror)
swift=(xcrun --sdk macosx swiftc -swift-version 6 -O -warnings-as-errors -module-cache-path .build/Modules)
"${cxx[@]}" -c Core/Explore.cpp -o .build/Explore.o
"${cxx[@]}" Tests/CoreTests.cpp .build/Explore.o -o .build/core-tests
.build/core-tests
"${swift[@]}" World/*.swift Tests/WorldTests.swift -lz -o .build/world-tests
.build/world-tests "$bundle"
"${swift[@]}" World/*.swift Tests/DriveTests.swift -import-objc-header Core/Explore.h .build/Explore.o -lc++ -lz -o .build/drive-tests
.build/drive-tests "$bundle"
Geometry/Tests/run.sh "$bundle"
if [[ ${1:-} == --metal ]]; then
  Tools/build.sh
  .build/DerivedData/Build/Products/Release/Parkbound.app/Contents/MacOS/Parkbound --smoke "$PWD/.build/Frames"
fi
