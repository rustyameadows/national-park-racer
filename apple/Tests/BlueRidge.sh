#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
dir=.build/blue-ridge
mkdir -p "$dir"
xcrun --sdk macosx clang++ -std=c++20 -O2 -Wall -Wextra -Werror -c Core/Explore.cpp -o "$dir/Explore.o"
xcrun --sdk macosx swiftc -swift-version 6 -O -warnings-as-errors -module-cache-path .build/Modules \
  Geometry/*.swift Renderer/{CinderShade,Mesh,ExploreLandscape,RaceLandscape,RidgeDetail,SurveyLight}.swift \
  World/*.swift Parkbound/{Conditions,Drive,ExploreSession,RaceSession,Lookout,Overlook,StampVerification}.swift \
  Platform/{DriveAudio,FieldbookPhoto,GamePad}.swift Tests/{BlueRidgeTests,RidgeDetailTests}.swift "$dir/Explore.o" -lc++  -import-objc-header Core/Explore.h -lz -o "$dir/check"
root="${1:-.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/Resources}"
"$dir/check" "$root"
"$dir/check" "$root" --island-time
"$dir/check" "$root" --big-bend
"$dir/check" "$root" --grand-canyon
"$dir/check" "$root" --california
"$dir/check" "$root" --grand-staircase
"$dir/check" "$root" --canyon-country
"$dir/check" "$root" --pacific-passage
"$dir/check" "$root" --high-sierra
