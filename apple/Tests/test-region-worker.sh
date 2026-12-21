#!/bin/bash
# Compile the JSCore path in isolation and compare with the original Node
# reference. Does not launch the game or open a GPU device.
# REGION_ALL_STARTS=1 Tests/test-region-worker.sh JOTR VOGS checks every start.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build
tmp="$(mktemp -d "$PWD/.build/region-worker.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
if [[ $# == 0 ]]; then set -- JOTR VOGS OLYM YOSE AMBO KELS ARTD AMBO-stage KELS-stage ARTD-stage; fi
python3 -B Tools/bundle_region.py ../web/gpu "$tmp/region-worker.js"
node --no-warnings Tests/RegionWorkerReference.mjs "$@" >"$tmp/reference.json"
xcrun --sdk macosx swiftc -O -swift-version 6 -warnings-as-errors -module-cache-path "$PWD/.build/RegionModules" \
  World/ParkContent.swift World/RegionWorker.swift Tests/RegionWorkerTests.swift -lz -o "$tmp/worker"
# Run the test executable with the same JavaScriptCore entitlement as the app.
cat >"$tmp/worker.entitlements" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>com.apple.security.cs.allow-jit</key><true/></dict></plist>
PLIST
codesign --force --sign - --options runtime --entitlements "$tmp/worker.entitlements" "$tmp/worker"
"$tmp/worker" ../web/gpu/bundles "$tmp/region-worker.js" "$tmp/reference.json"
