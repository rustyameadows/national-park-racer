#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build
xcrun swiftc -O -swift-version 6 -module-cache-path .build/GeometryModules \
    Renderer/Mesh.swift World/ParkContent.swift World/RegionContact.swift World/RidgeGround.swift World/RidgeBanks.swift World/SkullRockGround.swift \
    Geometry/*.swift Geometry/Tests/GeometryTests.swift -lz -o .build/geometry-tests
.build/geometry-tests "${1:-../web/gpu/bundles}" Geometry/Resources/maple-pose.json
