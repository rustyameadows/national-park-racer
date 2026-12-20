import AppKit
import Metal
import SwiftUI

/// Offline Full race capture. The two cuts share a presentation clock, but
/// each has its own renderer, temporal history and seeded 12-driver session.
@MainActor enum RaceMovie {
    private static let width = 1440, height = 900, fps = 60
    private struct Shot {
        let code: String
        let driver: Int
        let seed: UInt64
        let ticks: Range<Int>
        let still: Int
        let takeOverOnPickup: Bool
    }

    static func run(output: URL) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        guard let device = MTLCreateSystemDefaultDevice() else { throw ParkContentError.invalid("No Metal device") }
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.format, width: width,
                                                            height: height, mipmapped: false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let target = device.makeTexture(descriptor: spec) else {
            throw ParkContentError.invalid("Could not allocate race movie texture")
        }
        let movie = try ReplayMovie(url: output.appendingPathComponent("Parkbound.mp4"),
                                    width: width, height: height, fps: fps)
        // Start on the last countdown light. The second cut joins Fern on
        // the move, then switches to ordinary throttle, item and boost inputs.
        let shots = [
            Shot(code: "JOTR", driver: 0, seed: 17, ticks: 120..<840, still: 411, takeOverOnPickup: false),
            Shot(code: "YOSE", driver: 6, seed: 16, ticks: 390..<870, still: 717, takeOverOnPickup: true)
        ]
        for shot in shots {
            try autoreleasepool {
                try film(shot, device: device, target: target, movie: movie, output: output)
            }
        }
        try movie.finish()
        print("Saved Parkbound.mp4 • \(shots.reduce(0) { $0 + $1.ticks.count }) frames • \(width) × \(height) at \(fps) fps")
    }

    private static func film(_ shot: Shot, device: MTLDevice, target: MTLTexture,
                             movie: ReplayMovie, output: URL) throws {
        guard let course = Course.all.firstIndex(where: { $0.code == shot.code }) else {
            throw ParkContentError.invalid("Unknown race course " + shot.code)
        }
        let trip = Trip(driver: shot.driver, course: course, format: 1, rules: RaceRules.full.rawValue, lastRow: true)
        let state = Dashboard(trip: trip)
        state.screen(.driving)
        let race = try RaceSession(code: shot.code, driver: shot.driver, mode: .watch, difficulty: trip.level,
                                   backRow: trip.lastRow, itemSeed: shot.seed, rules: .full)
        state.circuit = stride(from: 0, to: race.route.points.count, by: 4).map {
            let point = race.route.points[$0]
            return SIMD2(point.x, point.z)
        }
        let assets = try DriveAssets.load(driver: shot.driver, course: shot.code, rivals: true)
        guard race.karts.count == 12, assets.actor == shot.driver, assets.race?.code == shot.code,
              Set(race.karts.dropFirst().map(\.driver)) == Set(assets.opponents.keys) else {
            throw ParkContentError.invalid("Incomplete race grid at " + shot.code)
        }
        let renderer = try Renderer(device: device, assets: assets)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        var camera = Chase.racing(race.karts[0])
        let dt = 1 / Double(fps)
        var takeover: Int?
        for tick in 1..<shot.ticks.upperBound {
            if shot.takeOverOnPickup && race.hud.watching && race.hud.item != nil {
                race.takeOver()
                takeover = tick
            }
            var input = PBInput()
            if let takeover {
                input.throttle = 1
                if tick == takeover + 49 { race.useItem() }
                if tick == takeover + 130 { input.boost = 1 }
            }
            let hud = race.step(dt, input)
            let pose = race.karts[0].pose
            camera.update(dt, pose: pose)
            // Advance the full camera and simulation even through trimmed
            // footage. Prime one complete temporal jitter cycle before the cut.
            guard tick >= shot.ticks.lowerBound - 8 else { continue }
            try autoreleasepool {
                guard let command = try renderer.render(pose: pose, camera: camera, ground: assets.ground,
                                                        descriptor: pass, race: race) else {
                    throw ParkContentError.invalid("Skipped \(shot.code) frame \(tick)")
                }
                // Draw the actual window overlay concurrently with Metal. Its
                // live positions and instrument readings come from this tick.
                var overlay: CGImage?
                if shot.ticks.contains(tick) {
                    state.race = hud
                    state.speed = Int(hud.kph.rounded())
                    state.racers = race.karts.map { SIMD2($0.position.x, $0.position.z) }
                    state.order = race.standings
                    state.boosted = pose.boosting != 0
                    state.charge = pose.charge
                    let view = Overlay(state: state).frame(width: CGFloat(width), height: CGFloat(height))
                        .environment(\.colorScheme, .dark)
                    overlay = ImageRenderer(content: view).cgImage
                }
                command.waitUntilCompleted()
                if let error = command.error { throw error }
                guard command.status == .completed else { throw ParkContentError.invalid("Incomplete Metal frame") }
                guard shot.ticks.contains(tick) else { return }
                guard let overlay, overlay.width == width, overlay.height == height else {
                    throw ParkContentError.invalid("Missing \(shot.code) HUD at frame \(tick)")
                }
                try movie.append(target) { context in
                    context.draw(overlay, in: CGRect(x: 0, y: 0, width: width, height: height))
                    if tick == shot.still {
                        guard let image = context.makeImage(),
                              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                        else { throw ParkContentError.invalid("Could not capture " + shot.code) }
                        try data.write(to: output.appendingPathComponent(shot.code + ".png"), options: .atomic)
                    }
                }
            }
        }
        guard race.hud.uses > 0, race.hud.watching != shot.takeOverOnPickup else {
            throw ParkContentError.invalid("Missing item or takeover in " + shot.code)
        }
        print("\(shot.code) • \(state.name) • \(shot.ticks.count) frames • \(race.hud.pickups) collected • \(race.hud.uses) used")
    }
}
