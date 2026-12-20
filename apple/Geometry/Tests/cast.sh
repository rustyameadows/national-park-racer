#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build
xcrun swiftc -O -swift-version 6 -warnings-as-errors -module-cache-path .build/GeometryModules \
    Renderer/Mesh.swift World/ParkContent.swift Geometry/ParkGeometry.swift \
    Geometry/Tests/CastTests.swift -lz -o .build/cast-tests
.build/cast-tests "${1:-../web/gpu/bundles}" Geometry/Resources/cast-poses.json
