#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir=.build/road-trip-check
mkdir -p "$dir"
# Pull actual course IDs from the desk. The fixture only supplies UI prompt labels.
echo 'import Foundation' > "$dir/Fixtures.swift"
sed -n '/^struct Course: Sendable {/,/^}/p; /^enum RenderQuality:/,/^}/p; /^struct Trip: Codable, Equatable {/,/^}/p; /^func raceTime(/,/^}/p' Platform/Dashboard.swift >> "$dir/Fixtures.swift"
sed -n '/^struct ExploreStop: Sendable {/,/^}/p' Parkbound/ExploreSession.swift >> "$dir/Fixtures.swift"
cat >> "$dir/Fixtures.swift" <<'SWIFT'
@MainActor final class Dashboard {
    let trip=Trip()
    let pad=false, ok="Enter", back="Esc", padKind=PadKind.generic
}
SWIFT
xcrun --sdk macosx swiftc -swift-version 6 -warnings-as-errors -module-cache-path .build/Modules \
    World/ParkContent.swift Platform/GamePad.swift Platform/DeskArt.swift Platform/Sunset.swift Platform/SunsetLandscape.swift Platform/Road*.swift "$dir/Fixtures.swift" Tests/RoadTripTests.swift -lz -o "$dir/validate"
"$dir/validate"
