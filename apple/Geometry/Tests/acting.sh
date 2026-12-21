#!/bin/sh
# Exercise every pose curve, corresponding Metal kernel and both split-screen
# grooms without building or launching the application.
set -eu
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build
/usr/bin/python3 -B Tools/stage_routes.py .. .build/routes
xcrun swiftc -O -swift-version 6 -warnings-as-errors -module-cache-path .build/GeometryModules \
    -import-objc-header Core/Explore.h World/ParkContent.swift World/RaceRoute.swift World/Freestyle.swift World/FreestyleChallenges.swift \
    Renderer/Mesh.swift Renderer/DriverActing.swift Renderer/Coat.swift Parkbound/RaceSession.swift \
    Geometry/ParkGeometry.swift Geometry/ActingTracks.swift Geometry/Tests/ActingTests.swift \
    -lz -o .build/acting-tests
.build/acting-tests "${1:-../web/gpu/bundles}" Geometry/Resources/cast-poses.json Renderer .build/routes
