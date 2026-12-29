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
Geometry/Tests/cast.sh "$bundle"
"${swift[@]}" Platform/GamePad.swift Tests/PadTests.swift -o .build/pad-tests
.build/pad-tests
"${swift[@]}" Platform/DisplayCadence.swift Tests/DisplayCadenceTests.swift -o .build/cadence-tests
.build/cadence-tests
/usr/bin/python3 -B Tools/stage_routes.py .. .build/routes
"${swift[@]}" World/ParkContent.swift World/RaceRoute.swift Parkbound/RaceSession.swift Tests/RaceTests.swift \
    -import-objc-header Core/Explore.h -lz -o .build/race-tests
.build/race-tests .build/routes
"${swift[@]}" World/ParkContent.swift World/RaceRoute.swift Parkbound/RaceSession.swift Tests/OpenStageTests.swift \
    -import-objc-header Core/Explore.h -lz -o .build/open-stages
.build/open-stages .build/routes
"${swift[@]}" World/ParkContent.swift World/RaceRoute.swift Parkbound/RaceSession.swift Tests/RacePresentationTests.swift \
    -import-objc-header Core/Explore.h -lz -o .build/presentation-tests
.build/presentation-tests .build/routes ../game-guide/measurements/canyon-country-4k.json
bash Tests/test-controls.sh .build/routes
"${swift[@]}" World/ParkContent.swift World/RaceRoute.swift Renderer/RaceLandscape.swift \
    Tests/RaceLandscapeTests.swift -lz -o .build/course-tests
.build/course-tests "$bundle" .build/routes
"${swift[@]}" World/ParkContent.swift World/RaceRoute.swift Renderer/Mesh.swift Renderer/RaceLandscape.swift \
    Parkbound/RaceSession.swift Renderer/RaceItems.swift Tests/RaceItemsTests.swift \
    -import-objc-header Core/Explore.h -lz -o .build/item-tests
.build/item-tests "$bundle" .build/routes
if [[ ${1:-} == --metal ]]; then
  Geometry/Tests/acting.sh "$bundle"
  # Verify an already signed app in place, without rebuilding it or
  # mixing a new run with review frames retained from an earlier build.
  if [[ -z ${PARKBOUND_TEST_APP:-} ]]; then
    Tools/build.sh
  fi
  app="${PARKBOUND_TEST_APP:-$PWD/.build/DerivedData/Build/Products/Release/Parkbound.app}"
  executable="$app/Contents/MacOS/Parkbound"
  codesign --verify --deep --strict "$app"
  mkdir -p "${PARKBOUND_TEST_OUTPUT:-$PWD/.build}"
  out=$(cd "${PARKBOUND_TEST_OUTPUT:-$PWD/.build}" && pwd)
  "$executable" --smoke "$out/Frames" --4k
  "${swift[@]}" World/*.swift Geometry/*.swift Renderer/Mesh.swift Renderer/RaceLandscape.swift \
      Renderer/ExploreLandscape.swift Platform/GamePad.swift Parkbound/Lookout.swift Parkbound/Overlook.swift Parkbound/Drive.swift Parkbound/ExploreSession.swift \
      Parkbound/RaceSession.swift Tests/ExploreTests.swift -import-objc-header Core/Explore.h \
      .build/Explore.o -lc++ -lz -o .build/explore-tests
  .build/explore-tests "$bundle" "$(dirname "$executable")/../Resources/bundles"
  "${swift[@]}" World/ParkContent.swift World/RegionContact.swift World/RidgeGround.swift World/RidgeBanks.swift World/SkullRockGround.swift Renderer/Mesh.swift \
      Parkbound/Lookout.swift Tests/LookoutTests.swift -import-objc-header Core/Explore.h -lz -o .build/lookout-tests
  .build/lookout-tests "$bundle" "$(dirname "$executable")/../Resources/bundles"
  Tests/test-atlas.sh "$(dirname "$executable")/../Resources/bundles" --quick
  "$executable" --region-smoke "$out/Region" --4k --quick
  Tests/Utah.sh "$app/Contents/Resources/bundles" --deserts
  "$executable" --region-smoke "$out/CedarMesa" --4k --utah --viewpoints ../geography/fieldwork/cedar-mesa/cameras.json
  Tests/RoadTripTests.sh
  Tests/BlueRidge.sh "$app/Contents/Resources"
  Tests/Freestyle.sh "$app/Contents/Resources/bundles"
  Tests/FieldbookTests.sh "$app/Contents/Resources/bundles"
  "$executable" --freestyle-smoke "$out/Freestyle-Demo" --4k
  "$executable" --flight-smoke "$out/Flight" --4k
  "$executable" --visit-smoke "$out/Visits" --4k
  "$executable" --split-smoke "$out/Split" --4k
  "$executable" --menu-smoke "$out/Menu" --4k
  "$executable" --menu-smoke "$out/Records" --trip-bests --4k
  "$executable" --race-smoke "$out/Stability" --4k --stability --all-courses
  /usr/bin/python3 -B Tests/test-stability.py "$out/Stability/stability.json" --all-courses --4k
  "$executable" --race-smoke "$out/Races" --4k --all-courses
fi
