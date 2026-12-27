// Headless replay on the real Joshua Tree contact atlas. Pass the directory
// containing JOTR-skull.json and pages/ as the first argument.
import Foundation

private final class Atlas {
    let ground: SkullRockGround
    init(_ url: URL) throws {
        ground = try SkullRockGround(content: ParkContent(root: url))
    }
}

private struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ reason: String) { description = reason }
}

private func require(_ condition: Bool, _ message: @autoclosure () -> String) throws {
    if !condition { throw Failure(message()) }
}

private enum Route {
    case slab, road

    var duration: Int { self == .slab ? 4 : 8 }

    func input(at tick: Int) -> PBInput {
        var input = PBInput()
        input.throttle = 1
        switch self {
        case .slab:
            // Charge from 1.30 through 2.20 s. Approach Skull Rock with
            // the authored heading and release onto the granite ahead.
            input.jump = (156..<264).contains(tick) ? 1 : 0
        case .road:
            // Take the left exit to Park Boulevard and then straighten.
            input.steer = tick < 108 ? -1 : 0
        }
        return input
    }
}

private func checkWheels(_ pose: PBPose, _ ground: SkullRockGround) throws {
    // Axle offsets from maple.gd. Reconstruct expected positions from the
    // published pose independently of the core's footprint calculation.
    let hubs = [(0.78, -0.590, pose.wheelFL), (0.78, 0.590, pose.wheelFR),
                (-0.748, -0.70, pose.wheelRL), (-0.748, 0.70, pose.wheelRR)]
    let sine = sin(pose.heading), cosine = cos(pose.heading)
    for (i, hub) in hubs.enumerated() {
        let x = pose.x + (hub.0 * sine + hub.1 * cosine) * (0.62 / 1.62)
        let z = pose.z + (hub.1 * sine - hub.0 * cosine) * (0.62 / 1.62)
        let support = ground.floor(x: x, z: z)
        try require(abs(support - hub.2) < 1e-7,
                    "Wheel \(i) diverged from ground at tick \(pose.ticks): \(hub.2) vs \(support)")
    }
}

private func replay(_ route: Route, hz: Int, session: OpaquePointer,
                    ground: SkullRockGround, reference: [PBPose]? = nil) throws -> [PBPose] {
    let x = 10_323.76, z = 1_783.71, heading = 2.157
    try require(PBExploreReset(session, x, z, heading) != 0, "Skull Rock arrival rejected")
    let spawn = PBExplorePose(session)
    try require(abs(spawn.y - 46.16375) < 1e-6 && abs(spawn.y - ground.floor(x: x, z: z)) < 1e-8
                && ground.surface(x: x, z: z) == 1, "Wrong spawn height, datum or surface")
    try checkWheels(spawn, ground)
    var result = [spawn]
    let stride = 120 / hz
    for frame in 0..<(route.duration * hz) {
        let tick = frame * stride
        let p = PBExploreStep(session, 1 / Double(hz), route.input(at: tick))
        try require(p.ticks == tick + stride && p.y.isFinite && p.speed.isFinite,
                    "Invalid simulation state at \(hz) Hz, tick \(tick)")
        let support = ground.floor(x: p.x, z: p.z)
        try require(abs(p.floorY - support) < 1e-7 && p.y + 1e-7 >= support,
                    "Tire plane left the contact atlas at tick \(p.ticks)")
        try checkWheels(p, ground)
        if let reference {
            let expected = reference[tick + stride]
            let difference = max(abs(p.x - expected.x), abs(p.y - expected.y), abs(p.z - expected.z),
                                 abs(p.speed - expected.speed), abs(p.heading - expected.heading))
            try require(difference < 1e-7 && p.airborne == expected.airborne && p.blocked == expected.blocked,
                        "\(route) diverged at \(hz) Hz, tick \(p.ticks), surface \(ground.surface(x: p.x, z: p.z)), error \(difference)")
        }
        result.append(p)
    }
    return result
}

@main
struct DriveTests {
    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first ?? "../web/gpu/bundles"
        let atlas = try Atlas(URL(fileURLWithPath: path, isDirectory: true))
        let context = Unmanaged.passUnretained(atlas).toOpaque()
        guard let session = PBExploreCreate({ context, x, z, _, _ in
            // Match the live local scene boundary in Parkbound/Drive.swift.
            guard hypot(x - 10_320, z - 1_800) < 95 else { return .nan }
            let atlas = Unmanaged<Atlas>.fromOpaque(context!).takeUnretainedValue()
            return atlas.ground.floor(x: x, z: z)
        }, context) else { throw Failure("Cannot create Explore session") }
        defer {
            PBExploreDestroy(session)
            withExtendedLifetime(atlas) {}
        }
        PBExploreSetSurfaceQuery(session, { context, x, z, h in
            let atlas = Unmanaged<Atlas>.fromOpaque(context!).takeUnretainedValue()
            return Int32(atlas.ground.surface(x: x, z: z, floorY:h))
        })
        for route in [Route.slab, .road] {
            let frames = try replay(route, hz: 120, session: session, ground: atlas.ground)
            for hz in [30, 60] {
                _ = try replay(route, hz: hz, session: session, ground: atlas.ground, reference: frames)
            }
            switch route {
            case .slab:
                let peak = frames.map(\.lift).max() ?? 0
                guard let launch = frames.first(where: { $0.airborne != 0 }),
                      let landing = frames.first(where: { $0.landing > 0 && $0.airborne == 0 }) else {
                    throw Failure("The jump did not launch and land")
                }
                let aboveBed = landing.floorY - atlas.ground.altitude(x: landing.x, z: landing.z)
                try require(launch.ticks == 265 && frames[264].charge == 1 && (3.5...3.8).contains(peak),
                            "Unexpected charge, launch or apex")
                try require((400...410).contains(landing.ticks) && (25...26).contains(landing.distance)
                            && (2.1...2.4).contains(aboveBed), "Missing granite landing")
                print(String(format: "PASS Skull Rock · takeoff tick %llu · peak lift %.3f m · landing tick %llu, %.3f m travelled, %.3f m above bed",
                             launch.ticks, peak, landing.ticks, landing.distance, aboveBed))
            case .road:
                let end = frames.last!
                try require(end.distance > 60 && !frames.contains(where: { $0.blocked != 0 }),
                            "Open road obstructed after \(end.distance) m")
                try require(frames.contains(where: { atlas.ground.surface(x: $0.x, z: $0.z) == 5 }),
                            "The road replay never reached pavement")
                print(String(format: "PASS Road · %.3f m in 8 s · final x %.3f, z %.3f", end.distance, end.x, end.z))
            }
        }
        print("PASS 30/60/120 Hz · matched poses at common ticks · four independent wheel support checks")
    }
}
