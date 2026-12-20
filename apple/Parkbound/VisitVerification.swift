import AppKit
import Metal
import SwiftUI
import simd

/// Exercises the bundled park surveys, native drive, journal and live SwiftUI
/// overlays together, without opening a game window or using the player's saves.
@MainActor enum VisitVerification {
    private static let width = 1440, height = 900

    static func run(output: URL) throws {
        _ = NSApplication.shared
        DeskArt.register()
        let suite = "Parkbound.VisitVerification." + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite) else {
            throw ParkContentError.invalid("Could not isolate the visit journal")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.format,
                                                           width: width, height: height, mipmapped: false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let device = MTLCreateSystemDefaultDevice(), let target = device.makeTexture(descriptor: spec) else {
            throw ParkContentError.invalid("Could not allocate a Metal visit target")
        }
        let codes = Set(ExploreStop.all.map(\.code))
        guard codes == ["SKUL", "JUMB", "JOTR", "OLYM", "YOSE", "VOGS"] else {
            throw ParkContentError.invalid("Missing an Explore destination")
        }
        // Cedar Mesa has no local scene. RegionVerification tests its atlas-only starts.
        for (index, stop) in ExploreStop.all.enumerated() where stop.code != "VOGS" {
            try autoreleasepool {
                try visit(stop, driver: (index * 5) % 12, defaults: defaults, device: device,
                          target: target, output: output)
            }
        }
        print("PASS • five local visits, two map pins, three ranger returns, journal reloads and Metal captures")
    }

    private static func visit(_ stop: ExploreStop, driver: Int, defaults: UserDefaults,
                              device: MTLDevice, target: MTLTexture, output: URL) throws {
        let code = stop.code
        func failed(_ message: String) -> ParkContentError { .invalid(code + " • " + message) }
        let assets = try DriveAssets.load(driver: driver, rivals: false, exploreCode: code)
        let ground = assets.ground
        let drive = try Drive(ground: ground, defaults: defaults)
        let visit = drive.explore
        let walk = code != "SKUL" && code != "JUMB"
        guard ground.code == code, visit.isWalk == walk, visit.trail.count > 2,
              visit.book == FieldJournal(count: visit.sites.count), !visit.recovered,
              let map = assets.map, map.width > 0, map.height > 0,
              let landscape = assets.explore, landscape.triangleCount > 0 else {
            throw failed("Incomplete park, trail, map or initial journal")
        }
        var trip = Trip()
        trip.driver = driver
        let state = Dashboard(trip: trip)
        state.saveTrip = { _ in }
        state.exploreCode = code
        state.explore = visit
        state.image = map
        state.trail = [visit.position]
        state.screen(.driving)
        let renderer = try Renderer(device: device, assets: assets)
        renderer.conditions = state.conditions
        drive.setWeather(state.conditions.uniforms)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        var camera = Chase()
        camera.yaw = Float(drive.pose.heading)
        camera.keepOrbit = true
        if code != "SKUL" { camera.orbit = 0 }
        var input = PBInput()
        input.throttle = 1
        let dt = 1.0 / 60

        func advance() throws {
            let pose = drive.step(dt, input)
            guard pose.ticks > 0, pose.y.isFinite, ground.contains(x: pose.x, z: pose.z),
                  abs(ground.floor(x: pose.x, z: pose.z) - pose.floorY) < 0.01,
                  [pose.wheelFL, pose.wheelFR, pose.wheelRL, pose.wheelRR].allSatisfy(\.isFinite) else {
                throw failed("Lost terrain contact at tick \(pose.ticks)")
            }
            camera.update(dt, pose: pose)
            if let last = state.trail.last, simd_distance(last, visit.position) > 0.85 {
                state.trail.append(visit.position)
            }
        }

        func capture(_ name: String, panel: String? = nil) throws {
            let pose = drive.pose
            state.position = visit.position
            state.speed = mph(abs(pose.speed) * 3.6)
            state.charge = pose.charge
            state.heading = pose.heading
            state.boosted = pose.boosting != 0
            state.nearEdge = visit.edgeDistance < 7
            for _ in 0..<8 {
                try autoreleasepool {
                    guard let command = try renderer.render(pose: pose, camera: camera, ground: ground,
                                                            descriptor: pass, explore: visit) else {
                        throw failed("Skipped Metal capture")
                    }
                    command.waitUntilCompleted()
                    if let error = command.error { throw error }
                    guard command.status == .completed else { throw failed("Incomplete Metal capture") }
                }
            }
            for screen in panel == nil ? [Screen.driving] : [.driving, .map] {
                try autoreleasepool {
                    state.screen(screen)
                    if screen == .map && panel == "Journal" {
                        visit.openMap(journal:true)
                        guard visit.menuTab == 1 else { throw failed("Could not open the field journal") }
                    }
                    let view = Overlay(state: state).frame(width: CGFloat(width), height: CGFloat(height))
                        .environment(\.colorScheme, .dark)
                    guard let overlay = ImageRenderer(content: view).cgImage,
                          overlay.width == width, overlay.height == height else {
                        throw failed("Missing Explore overlay")
                    }
                    let leaf = code + "-" + (screen == .map ? panel ?? "Map" : name) + ".png"
                    try save(target, overlay: overlay, file: output.appendingPathComponent(leaf))
                }
            }
            state.screen(.driving)
        }

        if walk {
            guard !visit.sites.isEmpty, visit.suggestions().first == 0, visit.kind(0) == visit.request else {
                throw failed("Missing initial ranger request")
            }
            visit.choose(0)
        } else {
            let forward = SIMD2(sin(visit.heading), -cos(visit.heading))
            visit.mark(visit.start + forward * 5.5)
            guard visit.pin != nil else { throw failed("Map pin missing") }
        }
        for _ in 0..<55 { try advance() }
        let distance = simd_distance(visit.start, visit.position)
        guard distance > 2.5, drive.pose.speed > 0, visit.book.bag == 0 else {
            throw failed("Could not drive off the start")
        }
        if !walk {
            guard visit.pin == nil, visit.eventAge < 1 else { throw failed("Drove through pin without arriving") }
            visit.toggleGuide()
            guard visit.guide, visit.destination != nil else { throw failed("Trail guidance unavailable") }
        }
        try capture("Drive", panel: "Map")
        print(String(format: "%@ • %d triangles • %.2f m from start • drive and map", code, landscape.triangleCount, distance))
        guard walk else { return }

        // The map's Visit action places the kart at a surveyed approach. It must
        // never collect anything. Only real throttle and ground contact can do so.
        let request = visit.request
        for id in [0, ExploreSession.desk] {
            let collecting = id == 0
            let before = visit.book
            let title = visit.title(id)
            guard visit.visit(id), visit.book == before,
                  simd_distance(visit.position, visit.point(id)) > 4 else {
                throw failed("Invalid map approach to " + title)
            }
            let origin = visit.position
            camera.yaw = Float(drive.pose.heading)
            state.trail = [origin]
            for _ in 0..<180 {
                try advance()
                if visit.book.bag != before.bag { break }
            }
            let travel = simd_distance(origin, visit.position)
            let book = visit.book
            guard travel > 4, drive.pose.airborne == 0, visit.eventAge < 1 else {
                throw failed("Did not drive to " + title)
            }
            if collecting {
                guard book.bag == 1, book.pockets[request] == 1, book.turns[0] < 0,
                      visit.lastFind == request, visit.requested, book.stamps == 0 else {
                    throw failed("Missing requested item after pickup")
                }
            } else {
                guard book.bag == 0, book.returned == 1, book.bonuses == 1, book.stamps == 2,
                      book.best == 1, book.awards.reduce(0, +) == 1, book.shelf == [request] else {
                    throw failed("Missing ranger delivery, request bonus or patch")
                }
            }
            let restored = try Drive(ground: ground, defaults: defaults)
            guard restored.explore.book == book, !restored.explore.recovered else {
                throw failed("Journal did not survive a new drive after " + title)
            }
            if collecting { try capture("Find") }
            else { try capture("Return", panel: "Journal") }
            print(String(format: "%@ • %.2f m to %@ • %@ • journal reloaded", code, travel, title, visit.notice))
        }
    }

    /// Check the world before adding UI, then check that the overlay actually
    /// changed the image. This catches both a blank Metal pass and an empty HUD.
    static func save(_ target: MTLTexture, overlay: CGImage, file: URL) throws {
        let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space, bitmapInfo: flags),
              let data = context.data else { throw ParkContentError.invalid("Visit capture buffer") }
        target.getBytes(data, bytesPerRow: context.bytesPerRow, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        func samples() -> [Int] {
            stride(from: 0, to: width * height * 4, by: 4 * 67).map { i in
                (Int(bytes[i]) + 2 * Int(bytes[i + 1]) + Int(bytes[i + 2])) / 4
            }
        }
        let world = samples()
        guard let low = world.min(), let high = world.max(), high - low > 20 else {
            throw ParkContentError.invalid("Blank Metal world in " + file.lastPathComponent)
        }
        context.draw(overlay, in: CGRect(x: 0, y: 0, width: width, height: height))
        let changed = zip(world, samples()).filter { abs($0 - $1) > 5 }.count
        guard changed > world.count / 1000, let image = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw ParkContentError.invalid("Missing UI or failed PNG encoding for " + file.lastPathComponent)
        }
        try png.write(to: file, options: .atomic)
    }
}
