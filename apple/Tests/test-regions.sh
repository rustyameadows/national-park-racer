#!/bin/bash
# Offline. Requires Xcode Command Line Tools, Node.js 22.7+ and the checkout's
# WebGPU pages. Do not point this at the smaller application bundle.
set -euo pipefail
if (( $# > 1 )); then echo "Usage: $0 [GPU_BUNDLES]" >&2; exit 2; fi
bundles="${1:-${PARKBOUND_GPU:-}}"
if [[ -n "$bundles" ]]; then bundles="$(cd "$bundles" && pwd)"; fi
cd "$(dirname "$0")/.."
if [[ -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
fi
bundles="${bundles:-../web/gpu/bundles}"
mkdir -p .build
temp="$(mktemp -d "$PWD/.build/regions.XXXXXXXX")"
trap 'rm -rf "$temp"' EXIT
xcrun --sdk macosx swiftc -swift-version 6 -O -warnings-as-errors -module-cache-path "$PWD/.build/RegionModules" \
  World/ParkContent.swift Tests/RegionTests.swift -lz -o "$temp/regions"
node --no-warnings --max-old-space-size=96 Tests/RegionReference.mjs "$bundles" > "$temp/oracle.json"
"$temp/regions" "$bundles" "$temp/oracle.json"
