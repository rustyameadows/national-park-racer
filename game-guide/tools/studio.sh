#!/bin/bash
# Independent offscreen target. The built game supplies resources and shaders.
set -euo pipefail
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
base="$PWD/game-guide/.work"
bundle="$base/Studio.app/Contents"
extras=()
if [[ "${1:-}" == "--type-study" ]]; then
  bundle="$base/type-study/TypeStudy.app/Contents"
  node game-guide/tools/prepare-type-study.mjs
  extras=(-D TYPE_STUDY game-guide/tools/TypeStudy.swift)
fi
resources="${PARKBOUND_APP:-$PWD/build/Parkbound.app}/Contents/Resources"
test -f "$resources/default.metallib"
mkdir -p "$bundle/MacOS" "$base/studio"
ln -sfn "$resources" "$bundle/Resources"
xcrun --sdk macosx clang++ -std=c++20 -O2 -c apple/Core/Explore.cpp -o "$base/explore.o"
sources=(apple/Parkbound/[A-Z]*.swift apple/{Platform,Renderer,World,Geometry}/*.swift)
if [[ "${1:-}" == "--type-study" ]]; then
  for i in "${!sources[@]}"; do
    case "${sources[$i]}" in
      apple/Platform/Overlay.swift|apple/Platform/FieldbookView.swift|apple/Platform/RoadTrips.swift|apple/Platform/RoadMapArt.swift|apple/Platform/RaceOverlay.swift|apple/Platform/ItemGuide.swift)
        sources[$i]="$base/type-study/source/${sources[$i]##*/}" ;;
    esac
  done
fi
# Atlas links choose the active pin in the browser. Only --map-base also
# leaves off the labels for an interactive overlay. Keep game sources intact.
if [[ " $* " == *" --maps "* || " $* " == *" --map-base "* ]]; then
  edits=(-e 's/active=trips.index/active = -1/')
  if [[ " $* " == *" --map-base "* ]]; then
    grep -q 'if !m.box.isEmpty {' apple/Platform/RoadMapArt.swift
    edits+=(-e 's/if !m.box.isEmpty {/if route == nil, !m.box.isEmpty {/')
  fi
  for i in "${!sources[@]}"; do
    if [[ "${sources[$i]}" == apple/Platform/RoadMapArt.swift ]]; then
      grep -q 'active=trips.index' "${sources[$i]}"
      sed "${edits[@]}" "${sources[$i]}" > "$base/RoadMapArt.swift"
      sources[$i]="$base/RoadMapArt.swift"
    fi
  done
fi
xcrun --sdk macosx swiftc -swift-version 6 -O -parse-as-library -module-cache-path "$base/modules" -j 5 \
  -import-objc-header apple/Core/Explore.h "$base/explore.o" -lc++ -lz \
  "${sources[@]}" ${extras[@]+"${extras[@]}"} \
  game-guide/tools/Studio.swift game-guide/tools/InterfaceCapture.swift game-guide/tools/CourseAtlas.swift game-guide/tools/RidgeFilm.swift game-guide/tools/RaceSound.swift game-guide/tools/GrandviewReview.swift -o "$bundle/MacOS/Studio"
if [[ "${1:-}" == "--build-only" || "${1:-}" == "--type-study" ]]; then exit; fi
"$bundle/MacOS/Studio" "$base/studio" "$@" --4k
