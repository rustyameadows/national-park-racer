import Foundation
import Metal
import simd

/// One clock and one pose per driver, shared by the contact shadows, glass,
/// both split-screen cameras and facial fibres. No simulation state is written.
@MainActor final class DriverActing {
    static let cueNames = [
        "Roll call", "Go!", "Side by side", "Overtake", "Passed", "Carve",
        "Drift exit", "Pickup", "Item play", "Block", "Tagged", "Boost",
        "Hard brake", "Bump", "Airtime", "Landing", "Splash", "Loose ground",
        "Back on track", "Lap stamp", "Take the lead", "Victory", "Finish", "Slipstream"
    ]
    var studioCue: Int?
    private let pipeline: MTLComputePipelineState
    private let drivers: [Int: Performer]
    private let hero: Int

    init(device: MTLDevice, library: MTLLibrary, content: ParkContent, pose: URL,
         driver: Int, vertices: [Int: MTLBuffer]) throws {
        guard let kernel = library.makeFunction(name: "performDriver"), vertices[driver] != nil else {
            throw ParkContentError.invalid("Missing driver animation kernel or mesh")
        }
        hero = driver
        pipeline = try device.makeComputePipelineState(function: kernel)
        let url = pose.deletingLastPathComponent().appendingPathComponent("cast-acting.bin")
        let tracks = try ActingTracks.read(url, drivers: Set(vertices.keys))
        var cast = [Int: Performer]()
        for (id, buffer) in vertices {
            let rig = try ParkGeometry.DriverRig(id: id, content: content, pose: pose)
            cast[id] = try Performer(device: device, vertices: buffer, content: content, rig: rig, tracks: tracks[id]!)
        }
        drivers = cast
    }

    func encode(command: MTLCommandBuffer, pose: PBPose, race: RaceSession?, coat: Coat,
                secondCoat: Coat? = nil, studio: Bool = false, finishTime: Double = 0, surface: Int = -1,
                collected: Int = 0, stamps: Int = 0) throws {
        guard let pass = command.makeComputeCommandEncoder() else { throw ParkContentError.invalid("Driver motion pass") }
        pass.label = "Driver performances and moving fibres"
        defer { pass.endEncoding() }
        if let race {
            let order = race.standings
            for (seat, kart) in race.karts.enumerated() {
                guard let driver = drivers[kart.driver] else { continue }
                let near = simd_distance_squared(kart.position, race.karts[0].position) <= 150*150
                    || (race.isSplit && simd_distance_squared(kart.position, race.karts[1].position) <= 150*150)
                guard near || seat == 0 || (seat == 1 && race.isSplit) else { continue }
                let hud = seat == 0 ? race.hud : seat == 1 ? race.secondHUD : nil
                let close = race.karts.filter {
                    $0.driver != kart.driver && $0.path == kart.path && $0.visible
                        && abs($0.station-kart.station) < 3.35 && (0.46...5.6).contains(abs($0.lane-kart.lane))
                }.min { abs($0.station-kart.station) < abs($1.station-kart.station) }
                var input = PerformanceInput()
                input.time = Double(kart.pose.ticks)/60 + finishTime
                input.racing = true
                input.grid = race.hud.countdown > 0
                input.place = hud?.place ?? (order.firstIndex(of: kart.driver) ?? 0) + 1
                input.lap = hud?.lap ?? Int(max(0, kart.station)/race.route.length) + 1
                input.finished = hud?.finished ?? !kart.visible
                input.side = -kart.lane
                if let close {
                    input.neighbor = close.lane-kart.lane
                    input.beside = abs(close.station-kart.station) < 1.65 && kart.speed > 8
                }
                input.drifting = (hud?.drift ?? kart.pose.charge) > 0.47 && kart.speed > 9
                input.drafting = hud?.drafting == true
                input.hits = hud?.hits ?? 0
                input.blocks = hud?.blocks ?? 0
                input.loose = abs(kart.lane) > (kart.path == 0 ? 3.69:2.39)
                input.uses = hud?.uses ?? 0
                input.pickups = hud?.pickups ?? 0
                driver.encode(pass, pipeline, kart.pose, input, seat == 0 ? coat : seat == 1 ? secondCoat : nil)
            }
        } else {
            var input = PerformanceInput()
            input.time = Double(pose.ticks)/120
            input.studio = studio
            input.inWater = surface == 4
            input.loose = surface == 0 || surface == 6
            input.pickups = collected
            input.returned = stamps
            if studio { input.studioCue = studioCue }
            drivers[hero]?.encode(pass, pipeline, pose, input, coat)
        }
    }
}

private struct PerformanceInput {
    var studioCue: Int?
    var time = 0.0, side = 1.0, neighbor = 0.0, speed = 0.0
    var place = 1, lap = 1, hits = 0, uses = 0, pickups = 0
    var racing = false, studio = false, grid = false, finished = false, beside = false
    var drifting = false, drafting = false, air = false, landed = false, boosting = false
    var blocks = 0, returned = 0
    var loose = false, inWater = false
    var braking = false, blocked = false, crouched = false
}

@MainActor private final class Performer {
    let tracks: ActingTracks
    let output, source, morphs: MTLBuffer
    let count, id: Int
    let lids: [Range<Int>]
    var performance = Performance()

    init(device: MTLDevice, vertices: MTLBuffer, content: ParkContent, rig: ParkGeometry.DriverRig,
         tracks: ActingTracks) throws {
        let actor = rig.actor
        guard tracks.parts == actor.parts, tracks.weights == rig.frame.weights.count,
              vertices.storageMode == .shared, vertices.length.isMultiple(of: MemoryLayout<MeshVertex>.stride)
        else { throw ParkContentError.invalid("Driver motion rig mismatch") }
        self.tracks = tracks
        id = rig.frame.driver
        lids = rig.shapeRanges.values.filter { $0.count == 2 }
        output = vertices
        let vb = try content.load(actor.files.vb)
        let number = vertices.length / MemoryLayout<MeshVertex>.stride
        let mesh = vertices.contents().assumingMemoryBound(to: MeshVertex.self)
        var points = [UInt32]()
        points.reserveCapacity(number * 5)
        try vb.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let words = raw.bindMemory(to: UInt32.self)
            for index in 0..<number where mesh[index].part < 0 {
                let original = Int(mesh[index].part.bitPattern & 0x007f_ffff)
                let i = original * 8
                guard i <= words.count-8 else { throw ParkContentError.invalid("Invalid driver source index") }
                let slot = Int(words[i+7] >> 16) - actor.start
                guard (0..<actor.parts).contains(slot) else { throw ParkContentError.invalid("Invalid acting slot") }
                var delta: UInt32 = 0, span: UInt32 = 0
                if let range = rig.shapeRanges[slot] {
                    guard let base = UInt32(exactly: Float(bitPattern: words[i+5])),
                          Int(base)+range.count <= rig.morph.size/32 else {
                        throw ParkContentError.invalid("Invalid acting morph span")
                    }
                    delta = base
                    span = UInt32(range.lowerBound * 16 + range.count)
                }
                points.append(contentsOf: words[i..<(i+4)])
                points.append(UInt32(index))
                points.append(UInt32(slot))
                points.append(delta)
                points.append(span)
            }
        }
        let deltas = try content.load(rig.morph)
        guard !points.isEmpty, let source = points.withUnsafeBytes({
            device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
        }), let morphs = deltas.withUnsafeBytes({
            device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
        }) else { throw ParkContentError.invalid("Failed to allocate driver animation streams") }
        self.source = source
        self.morphs = morphs
        count = points.count / 8
        source.label = actor.name + " • unposed vertices"
        morphs.label = actor.name + " • expressions"
    }

    func encode(_ pass: MTLComputeCommandEncoder, _ pipeline: MTLComputePipelineState, _ pose: PBPose,
                _ input: PerformanceInput, _ coat: Coat?) {
        var frame = performance.evaluate(tracks, id: id, pose: pose, input: input)
        let rows = tracks.parts * 12
        // Each pair represents an intermediate and a shut lid, sharing a
        // single weight budget when an expression coincides with a blink.
        for pair in lids {
            let a = rows + pair.lowerBound
            let total = frame[a] + frame[a+1]
            if total > 1 { frame[a] /= total; frame[a+1] /= total }
        }
        pass.setComputePipelineState(pipeline)
        pass.setBuffer(source, offset: 0, index: 0)
        pass.setBuffer(morphs, offset: 0, index: 1)
        frame.withUnsafeBytes {
            pass.setBytes($0.baseAddress!, length: rows * 4, index: 2)
            pass.setBytes($0.baseAddress!.advanced(by: rows * 4), length: tracks.weights * 4, index: 3)
        }
        pass.setBuffer(output, offset: 0, index: 4)
        pass.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                             threadsPerThreadgroup: MTLSize(width: 128, height: 1, depth: 1))
        if let coat, coat.driver == id { coat.follow(pass, frame: frame) }
    }
}

/// Counterpart of racer_acting.gd's watch() and cue(). Priorities, cooldowns,
/// tempos and the individual left/right gestures travel with the source data.
private struct Performance {
    private var previous: PerformanceInput?
    private var lastFrame = [Float]()
    private var active: Int?
    private var started = -100.0
    private var stamped = [Double](repeating: -100, count: ActingCue.allCases.count)
    private var held: [Float]?
    private var neighbor = 1.0
    private var turn = 0.0, turnVelocity = 0.0
    private var air = 0.0, load = 0.0, brake = 0.0

    private func reaction(_ tracks: ActingTracks, _ time: Double) -> [Float]? {
        guard let active else { return nil }
        let age = time-started
        let duration = tracks.curve(active).duration
        guard age >= 0 && age < duration else { return nil }
        let pose = tracks.sample(active, age/duration)
        guard let held, age < 0.135 else { return pose }
        let t = age / 0.135
        return ActingTracks.blend(held, pose, t*t*(3-2*t))
    }

    private mutating func cue(_ action: ActingCue, _ time: Double, _ tracks: ActingTracks,
                              side: Double = 0, preview: Bool = false) {
        let key = tracks.key(action, side: side)
        let clip = tracks.curve(key)
        guard preview || time-stamped[action.rawValue] >= clip.cooldown else { return }
        if let active, !preview {
            let age = time-started, old = tracks.curve(active)
            if age < old.duration {
                if clip.priority < old.priority && age < old.duration*0.78 { return }
                if clip.priority <= old.priority && age < old.duration*0.57 { return }
                if age < 0.24 && clip.priority < 7 { return }
            }
            if clip.priority <= 2 && age < old.duration+0.39 { return }
        }
        held = reaction(tracks, time)
        started = time
        active = key
        stamped[action.rawValue] = time
    }

    private mutating func watch(_ tracks: ActingTracks, id: Int, now: PerformanceInput, pose: PBPose) {
        let t = now.time
        if now.neighbor != 0 { neighbor = now.neighbor }
        if now.studio {
            if let key = now.studioCue, let action = ActingCue(rawValue: key) {
                if previous?.studioCue != key || t >= started + max(3.5, tracks.curve(key).duration + 1) {
                    cue(action, t, tracks, preview: true)
                }
                return
            }
            // Leave time for a clear portrait between the driver's own
            // greeting, overtaking flourish, finish wave and victory take.
            let beats: [ActingCue] = [.grid, .pass, .finish, .win]
            let interval = 6.5
            let beat = Int(t / interval)
            let at = Double(beat)*interval+2.4
            if t >= at && (previous?.time ?? -1) < at {
                cue(beats[beat % beats.count], at, tracks, side: beat.isMultiple(of: 2) ? 1 : -1, preview: true)
            }
            return
        }
        if now.grid {
            let at = 0.06+Double(id%5)*0.094
            if t >= at && active == nil { cue(.grid, at, tracks, side: now.side) }
            return
        }
        if now.finished {
            if previous?.finished != true { cue(now.place == 1 ? .win : .finish, t, tracks) }
            return
        }
        guard let old = previous else { return }
        if now.lap > old.lap { cue(.lap, t, tracks) }
        else if old.grid { cue(.launch, t, tracks) }
        else if now.landed && !old.landed { cue(.land, t, tracks) }
        else if now.air && !old.air { cue(.air, t, tracks) }
        else if now.inWater && !old.inWater { cue(.splash, t, tracks) }
        else if now.returned > old.returned { cue(.win, t, tracks) }
        else if now.blocks > old.blocks { cue(.block, t, tracks) }
        else if now.hits > old.hits { cue(.tag, t, tracks) }
        else if now.uses > old.uses { cue(.use, t, tracks) }
        else if now.boosting && !old.boosting { cue(.boost, t, tracks) }
        else if now.blocked && !old.blocked { cue(.bump, t, tracks, side: pose.steer) }
        else if now.place < old.place && t > 3.85 { cue(now.place == 1 ? .lead : .pass, t, tracks, side: neighbor) }
        else if now.pickups > old.pickups { cue(.pick, t, tracks) }
        else if now.place > old.place && t > 3.85 { cue(.lose, t, tracks, side: neighbor) }
        else if now.braking && !old.braking { cue(.brake, t, tracks) }
        else if now.drifting && !old.drifting { cue(.drift, t, tracks, side: pose.steer) }
        else if !now.drifting && old.drifting && now.speed > 8 { cue(.release, t, tracks) }
        else if now.loose && !old.loose && now.speed > 7 { cue(.loose, t, tracks, side: now.side) }
        else if !now.loose && old.loose && now.speed > 7 { cue(.rejoin, t, tracks) }
        else if now.beside && !old.beside { cue(.check, t, tracks, side: neighbor) }
        else if now.drafting && !old.drafting { cue(.draft, t, tracks) }
    }

    mutating func evaluate(_ tracks: ActingTracks, id: Int, pose: PBPose, input: PerformanceInput) -> [Float] {
        let t = input.time
        if let previous, t < previous.time || t-previous.time > 0.2
            || previous.studio != input.studio || previous.racing != input.racing {
            self = Performance()
        }
        if previous?.time == t && previous?.studioCue == input.studioCue { return lastFrame }
        let dt = t - (previous?.time ?? t)
        var now = input
        now.speed = abs(pose.speed) * (input.racing ? 1 : 1.62/0.62)
        now.air = pose.airborne != 0 && pose.lift > (input.racing ? 0.068 : 0.026)
        now.landed = pose.landing > 0.19
        now.boosting = pose.boosting != 0
        now.blocked = pose.blocked != 0
        now.crouched = !input.racing && pose.charging != 0
        let deceleration = ((previous?.speed ?? now.speed)-now.speed) / max(0.001, dt)
        now.braking = deceleration > 21 && now.speed > 8 && !now.landed
        watch(tracks, id: id, now: now, pose: pose)

        // Keep the original damped neck response stable at low render rates.
        if previous == nil { turn = pose.steer }
        let steps = max(1, Int(ceil(dt*60)))
        let h = dt/Double(steps)
        for _ in 0..<steps {
            turnVelocity += ((pose.steer-turn)*218 - turnVelocity*18) * h
            turn += turnVelocity*h
        }
        func smooth(_ value: Double, _ target: Double, _ rate: Double) -> Double {
            previous == nil ? target : target+(value-target)*exp(-rate*dt)
        }
        air = smooth(air, now.air ? 1 : 0, now.air ? 13 : 24)
        load = smooth(load, max(pose.landing, now.crouched ? pose.charge*0.56 : 0), 22)
        brake = smooth(brake, now.braking ? 1 : 0, 13)
        let speed = min(1, max(0, (now.speed-1)/31))
        lastFrame = tracks.ride(time: t, pace: speed*speed*(3-2*speed), steer: turn,
                                air: air, load: load, brake: brake, reaction: reaction(tracks, t))
        previous = now
        return lastFrame
    }
}
