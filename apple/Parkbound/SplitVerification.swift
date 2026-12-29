import AppKit
import Metal
import SwiftUI
import simd

/// Feeds ordinary split controls into the fixed-step session. Both pilots
/// share the course and pickup board, but steer and deploy badges separately.
private struct SplitPilot {
    let seat: Int
    private var lastCount = 0, caught = 0, lastHop = -240
    private var side = 0.0
    init(_ seat: Int) { self.seat = seat }

    mutating func input(_ race: RaceSession, hud: RaceHUD, frame: Int) -> PBInput {
        guard !hud.finished else { return PBInput() }
        let kart = race.karts[seat], route = race.route
        let corner = route.bend(kart.station + 3, path: kart.path)
        let next = route.bend(kart.station + 14, path: kart.path)
        let direction = seat == 0 ? -1.0 : 1.0
        let lane = kart.station < 12 ? direction * 1.9 : direction * 1.08 + next * 1.14
        var input = PBInput()
        input.throttle = 1
        input.steer = min(1, max(-1, (lane - kart.lane) * 0.43 + 0.25 * corner))
        if frame - lastHop > 115 && kart.speed > 15 && abs(corner) > 0.35 && corner * next > 0.10 {
            lastHop = frame
            side = corner > 0 ? 1 : -1
        }
        if frame - lastHop < 52 && corner * side > 0.08 {
            input.jump = 1
            if frame - lastHop < 3 { input.steer = 0.37 * side }
        }
        if hud.pickups != lastCount { lastCount = hud.pickups; caught = frame }
        if hud.item != nil && frame - caught >= (seat == 0 ? 33 : 54) && !hud.stunned {
            if hud.item == .sun && hud.boosts == 3 { race.requestBoost(seat: seat) }
            else { race.useItem(seat: seat) }
        }
        if frame == (seat == 0 ? 166 : 205) || (frame > 300 && hud.boosts > 0 && hud.boost == 0 && abs(next) < 0.28) {
            race.requestBoost(seat: seat)
        }
        return input
    }
}

/// Offscreen verification with the same two cameras, presentation pass and
/// dashboard as the live window. Neither output path touches saved preferences.
@MainActor enum SplitVerification {
    private static let capture = ReplayCapture(defaultWidth: 1600)
    private static let width = capture.width, height = capture.height, fps = 60

    private struct Shot {
        let code: String
        let time, weather: Int
        let seed: UInt64
        let first: Int
        let stills: [Int: String]
        var frames: Range<Int> { first..<(first + 180) }
    }

    static func run(output: URL, movie: Bool) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.format,
                                                           width: width, height: height, mipmapped: false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let device = MTLCreateSystemDefaultDevice(), let target = device.makeTexture(descriptor: spec) else {
            throw ParkContentError.invalid("Could not allocate a shared Metal split-screen target")
        }
        let trip=DesertDistrict.reviewTrip(CommandLine.arguments)
        let profiling=CommandLine.arguments.contains("--profile")
        if profiling && trip?.races.count != 4 {
            throw ParkContentError.invalid("Split profiling needs four local races")
        }
        if CommandLine.arguments.contains("--stages") || trip != nil {
            guard !movie, width==3840, height==2160 else {
                throw ParkContentError.invalid("Stage splits require --split-smoke --stages --4k")
            }
            let courses = trip?.races ?? RaceRoute.stages
            for (i,code) in courses.enumerated() {
                try autoreleasepool {
                    let circuit = !RaceRoute.stages.contains(code)
                    let shot = Shot(code:code,time:i == 1 ? 1:0,weather:i == 2 ? 1:0,
                                    seed:126315,first:circuit ? 342:0,
                                    stills:circuit ? [152:code+"-Grid",492:code+"-Lap"]:[:])
                    try play(shot,finish:true,device:device,target:target,video:nil,output:output)
                }
            }
            print("PASS •",courses.count,profiling ? "moving split profiles" : "split races with independent cameras")
            return
        }
        let clips = [
            Shot(code: "JOTR", time: 0, weather: 0, seed: 1, first: 145, stills: [149:"Grid", 312:"Day"]),
            Shot(code: "BRCA", time: 1, weather: 0, seed: 1, first: 430, stills: [456:"Golden", 563:"Canopy"]),
            Shot(code: "YOSE", time: 2, weather: 2, seed: 41, first: 510, stills: [537:"Rain", 647:"Night"]),
            Shot(code: "MORA", time: 0, weather: 3, seed: 8, first: 568, stills: [623:"Snow", 704:"Aurora"])
        ]
        let video = movie ? try ReplayMovie(url: output.appendingPathComponent("Parkbound-Split.mp4"),
                                            width: width, height: height, fps: fps) : nil
        for (index, shot) in clips.enumerated() {
            try autoreleasepool {
                try play(shot, finish: index == clips.count - 1, device: device, target: target,
                         video: video, output: output)
            }
        }
        try video?.finish()
        if movie { print("Parkbound-Split.mp4 • 720 frames • \(width) × \(height) at \(fps) fps") }
        print("PASS • two local racers, four courses, independent Metal views, live HUDs and two finish times")
    }

    private static func play(_ shot: Shot, finish: Bool, device: MTLDevice, target: MTLTexture,
                             video: ReplayMovie?, output: URL) throws {
        guard let course = Course.all.firstIndex(where: { $0.code == shot.code }) else {
            throw ParkContentError.invalid("Invalid split replay course " + shot.code)
        }
        var trip = Trip()
        trip.driver = 0
        trip.secondDriver = 6
        trip.course = course
        trip.lastRow = true
        trip.rules = RaceRules.full.rawValue
        trip.time = shot.time
        trip.weather = shot.weather
        let primary = Dashboard(trip: trip)
        var other = trip
        other.driver = trip.secondDriver
        other.secondDriver = trip.driver
        let secondary = Dashboard(trip: other)
        primary.secondary = secondary
        secondary.seat = 1
        let race = try RaceSession(code: shot.code, driver: trip.driver, difficulty: trip.level, backRow: true,
                                   itemSeed: shot.seed, rules: .full, secondDriver: trip.secondDriver)
        let circuit = race.route.mapTrace
        let panels = [primary, secondary]
        for panel in panels {
            panel.saveTrip = { _ in }
            panel.splitSetup = true
            panel.circuit = circuit
            panel.screen(.driving)
        }
        let assets = try DriveAssets.load(driver: trip.driver, course: shot.code, rivals: true, secondDriver: trip.secondDriver)
        guard race.isSplit, race.karts.count == 12, race.karts[0].driver == trip.driver,
              race.karts[1].driver == trip.secondDriver, race.secondHUD != nil,
              Set(race.karts.dropFirst().map(\.driver)) == Set(assets.opponents.keys) else {
            throw ParkContentError.invalid("Incomplete two-player field on " + shot.code)
        }
        let renderer = try Renderer(device: device, assets: assets, secondDriver: trip.secondDriver)
        primary.passage=renderer.ridge?.sailing
        let conditions = Conditions(time: shot.time, weather: shot.weather, code: shot.code)
        renderer.conditions = conditions
        let amounts = conditions.uniforms
        race.setWeather(damp: Double(amounts.x), frost: Double(amounts.y), grit: Double(amounts.z))
        var pilots = [SplitPilot(0), SplitPilot(1)]
        var cameras = [Chase.racing(race.karts[0]), Chase.racing(race.karts[1])]
        let dt = 1 / Double(fps)
        var frame = 0
        var costs = [Double]()

        let measure=CommandLine.arguments.contains("--profile")
        func advance() throws {
            guard let second = race.secondHUD else { throw ParkContentError.invalid("Lost the second local seat") }
            frame += 1
            if race.route.isStage || measure {
                if frame==1 { race.toggleAutomatic(seat:0) }
                if frame==(race.route.isStage ? 3601:901) { race.toggleAutomatic(seat:1) }
                race.step(dt)
            } else {
                let a = pilots[0].input(race, hud: race.hud, frame: frame)
                let b = pilots[1].input(race, hud: second, frame: frame)
                race.step(dt, a, second: b)
            }
            for i in 0...1 { cameras[i].update(dt, pose: race.karts[i].pose) }
        }

        func draw(still: String? = nil, encode: Bool = false) throws {
            try autoreleasepool {
                var shots = cameras
                if race.hud.finished { shots[0] = .finishing(race,seat:0,extra:renderer.finishTime) }
                if race.secondHUD?.finished == true { shots[1] = .finishing(race,seat:1,extra:renderer.finishTime) }
                guard let command = try renderer.split(race: race, cameras: shots, ground: assets.ground, target: target) else {
                    throw ParkContentError.invalid("Missed split render on \(shot.code) at tick \(frame)")
                }
                var overlay: CGImage?
                if still != nil || encode {
                    let positions = race.karts.map { SIMD2($0.position.x, $0.position.z) }
                    let order = race.standings
                    for seat in 0...1 {
                        let state = panels[seat]
                        let hud = seat == 0 ? race.hud : race.secondHUD ?? RaceHUD()
                        let pose = race.karts[seat].pose
                        state.race = hud
                        state.speed = hud.finished ? 0 : mph(hud.kph)
                        state.racers = positions
                        state.order = order
                        state.heading = pose.heading
                        state.charge = pose.charge
                        state.boosted = pose.boosting != 0
                        if race.complete { state.screen(.finish) }
                    }
                    overlay = capture.overlay(Overlay(state: primary))
                }
                command.waitUntilCompleted()
                if let error = command.error { throw error }
                costs.append(1000*(command.gpuEndTime-command.gpuStartTime))
                guard command.status == .completed else { throw ParkContentError.invalid("Incomplete two-player render") }
                guard encode || still != nil else { return }
                guard let overlay, overlay.width == width, overlay.height == height else {
                    throw ParkContentError.invalid("Missing split HUD at frame \(frame)")
                }
                if let still {
                    let file = output.appendingPathComponent("Split-" + still + ".png")
                    try save(target, overlay: overlay, file: file, checkViews: !race.complete)
                }
                if encode {
                    try video?.append(target) { context in
                        context.draw(overlay, in: CGRect(x: 0, y: 0, width: width, height: height))
                    }
                }
            }
        }

        // The five held split pictures exercise two camera histories at
        // fixed points. Measure actual motion in a separate, unvalidated
        // pass. Step both seats for every sample, including the warm-up.
        if measure {
            struct Window: Encodable {
                let name: String
                let startTick, endTick: Int
                let startMetres, endMetres, gpuMilliseconds: [Double]
            }
            func positions() -> [Double] {
                race.karts.prefix(2).map { $0.station / race.route.scale }
            }
            var windows = [Window]()
            let limit=Int(60*(race.route.length*Double(race.route.lapCount)/11+180))
            for name in ["Grid","Lead","Separated","FirstFinish"] {
                while frame < limit && !race.complete {
                    try advance()
                    guard let guest=race.secondHUD else { throw ParkContentError.invalid("Missing split driver") }
                    let start=switch name {
                    case "Grid": frame==180
                    case "Lead": frame==(race.route.isStage ? 3590:895)
                    case "Separated": guest.progress>0.27
                    default: race.hud.finished || guest.finished
                    }
                    if start { break }
                }
                guard frame<limit, !race.complete else { throw ParkContentError.invalid(shot.code+" missed "+name) }
                for _ in 0..<8 { try advance(); try draw() }
                costs.removeAll(keepingCapacity:true)
                let first=frame+1, origin=positions()
                for _ in 0..<120 { try advance(); try draw() }
                let end=positions()
                guard !race.complete, costs.count==120, costs.allSatisfy({ $0.isFinite && $0>0 }),
                      zip(origin,end).contains(where:{ abs($0-$1)>1 }) else {
                    throw ParkContentError.invalid(shot.code+" incomplete moving split at "+name)
                }
                let times=costs.sorted()
                print(String(format:"%@ • %@ • 120 split frames • GPU p50 %.2f, p95 %.2f, p99 %.2f ms",
                             shot.code,name,times[59],times[113],times[118]))
                windows.append(Window(name:name,startTick:first,endTick:frame,startMetres:origin,
                                      endMetres:end,gpuMilliseconds:costs))
            }
            let file=output.appendingPathComponent(shot.code+".json")
            try JSONEncoder().encode(windows).write(to:file,options:.atomic)
            return
        }

        defer {
            let sorted = costs.sorted()
            if sorted.count >= 4 {
                print(String(format:"%@ • both cameras, GPU %.1f ms median, %.1f ms p90, %d samples",shot.code,
                             sorted[sorted.count/2],sorted[sorted.count*9/10],sorted.count))
            }
        }
        if race.route.isStage {
            let streams=[renderer.territory,renderer.secondTerritory].compactMap { $0 }
            guard renderer.ridge != nil || (streams.count==2 && streams[0] !== streams[1]) else {
                throw ParkContentError.invalid("Two independent stage streams required")
            }
            var peak=0.0, frozen=[Double?](repeating:nil,count:2)
            var scenes=Set<String>()
            while !race.complete && frame<Int(60*(race.route.length/11+180)) {
                try advance()
                guard let guest=race.secondHUD else { throw ParkContentError.invalid("Missing second HUD") }
                for (i,hud) in [race.hud,guest].enumerated() where hud.finished {
                    if let old=frozen[i],old != hud.elapsed {
                        throw ParkContentError.invalid("Running clock on a finished seat")
                    }
                    frozen[i]=hud.elapsed
                }
                let gap=abs(race.karts[0].station-race.karts[1].station)/race.route.scale
                peak=max(peak,gap)
                let label:String
                if frame==157 { label="Grid" }
                else if frame==3590 { label="Lead" }
                else if guest.progress>0.27 && !scenes.contains("Separated") { label="Separated" }
                else if !race.complete && (race.hud.finished || guest.finished) && !scenes.contains("FirstFinish") {
                    label="FirstFinish"
                } else if race.complete { label="Results" }
                else { continue }
                for _ in 0..<8 { try draw() }
                try draw(still:shot.code+"-"+label)
                if let land=assets.ground.ridge {
                    for k in race.karts.prefix(2) {
                        let xy=SIMD2(Double(k.position.x),Double(k.position.z))/race.route.scale
                        guard land.gap(xy)>0 else { throw ParkContentError.invalid("Missing Blue Ridge seat terrain") }
                    }
                }
                for (seat,stream) in streams.enumerated() {
                    let pos=race.karts[seat].position
                    let point=SIMD2(Double(pos.x),Double(pos.z))/race.route.scale
                    guard let center=stream.draws.center,simd_abs(point-center).max()<=34.1,
                          stream.lastError==nil else {
                        throw ParkContentError.invalid("Stale stage \(shot.code) at \(label) on seat \(seat+1)")
                    }
                }
                if label=="Lead" {
                    guard gap>600, streams.isEmpty || streams[0].draws.center != streams[1].draws.center, guest.progress==0 else {
                        throw ParkContentError.invalid("Failed to separate split views at \(shot.code)")
                    }
                }
                scenes.insert(label)
                print("\(shot.code) • \(label) • \(Int(gap)) m apart")
            }
            guard scenes.count==5, race.complete, frozen.allSatisfy({ $0 != nil }),
                  race.hud.remainingMetres==0, race.secondHUD?.remainingMetres==0,
                  race.hud.laps.count==1, race.secondHUD?.laps.count==1,
                  streams.allSatisfy({ $0.generation>=4 }) else {
                throw ParkContentError.invalid("Missing stage start, separation or two-player finish on "+shot.code)
            }
            print("\(shot.code) • both clocks stopped • \(Int(peak)) m maximum separation")
            return
        }

        // Simulate trimmed frames too. Prime eight real motion samples before
        // each selected still or clip to resolve both temporal histories.
        for tick in 1..<shot.frames.upperBound {
            try advance()
            let record = video != nil && shot.frames.contains(tick)
            let warm = video != nil ? tick >= shot.first - 8 : shot.stills.keys.contains { (0...8).contains($0 - tick) }
            if record || warm { try draw(still: shot.stills[tick], encode: record) }
        }
        guard let second = race.secondHUD, min(race.karts[0].station, race.karts[1].station) > -10,
              race.hud.elapsed == second.elapsed, race.hud.lap == 1, second.lap == 1 else {
            throw ParkContentError.invalid("Both players must advance on one clock")
        }
        print("\(shot.code) • \(Conditions.times[shot.time]) • \(conditions.title) • P\(race.hud.place) and P\(second.place) • \(race.hud.uses + second.uses) badge uses")
        guard finish else { return }
        let prefix = DesertDistrict.reviewTrip(CommandLine.arguments) != nil ? shot.code+"-" : ""
        var sawFirst = false
        let endFrame=Int(60*(race.route.length*Double(race.route.lapCount)/11+180))
        while !race.complete && frame < endFrame {
            try advance()
            if !sawFirst, !race.complete, race.hud.finished || race.secondHUD?.finished == true {
                sawFirst = true
                for _ in 0..<8 { try draw() }
                try draw(still: prefix+"FirstFinish")
            }
        }
        guard let second = race.secondHUD, race.complete, sawFirst, race.hud.laps.count == 3, second.laps.count == 3,
              race.hud.uses > 0, second.uses > 0, race.standings[race.hud.place - 1] == trip.driver,
              race.standings[second.place - 1] == trip.secondDriver else {
            throw ParkContentError.invalid("Incomplete split timing, item use or finish order")
        }
        for _ in 0..<8 { try draw() }
        primary.victory = true
        for i in 1...28 {
            renderer.finishTime = Double(i)/60
            try draw()
        }
        try draw(still:prefix+"Flag")
        primary.victory = false
        try draw(still: prefix+"Finish")
        print(String(format: "Split result • Maple %.3f s • Fern %.3f s", race.hud.elapsed, second.elapsed))
    }

    /// Read the two camera halves before compositing. A HUD over a clear or
    /// accidentally duplicated viewport must not count as a successful frame.
    private static func save(_ target: MTLTexture, overlay: CGImage, file: URL, checkViews: Bool) throws {
        let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space, bitmapInfo: flags),
              let data = context.data else { throw ParkContentError.invalid("Could not allocate split capture") }
        target.getBytes(data, bytesPerRow: context.bytesPerRow, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        if checkViews {
            let bytes = data.assumingMemoryBound(to: UInt8.self)
            var low = [255, 255], high = [0, 0], changed = 0, count = 0
            for y in stride(from: 0, to: height, by: 12) {
                for x in stride(from: 0, to: width / 2, by: 12) {
                    var delta = 0
                    for seat in 0...1 {
                        let i = y * context.bytesPerRow + (x + seat * (width / 2)) * 4
                        let value = (Int(bytes[i]) + 2 * Int(bytes[i + 1]) + Int(bytes[i + 2])) / 4
                        low[seat] = min(low[seat], value)
                        high[seat] = max(high[seat], value)
                        delta += seat == 0 ? value : -value
                    }
                    if abs(delta) > 5 { changed += 1 }
                    count += 1
                }
            }
            guard high[0] - low[0] > 20, high[1] - low[1] > 20, changed * 40 > count else {
                throw ParkContentError.invalid("Blank or duplicate split cameras in " + file.lastPathComponent)
            }
        }
        context.draw(overlay, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let image = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw ParkContentError.invalid("Could not encode " + file.lastPathComponent)
        }
        try png.write(to: file, options: .atomic)
    }
}
