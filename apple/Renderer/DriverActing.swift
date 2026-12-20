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
    var freestyle = FreestyleHUD()
    var studioCue: Int? {
        didSet { if studioCue != oldValue { replaySide = 0; playback?.restart() } }
    }
    var emptyCockpit = false
    private var replaySide = 0.0
    private var playback: StudioPlayback?
    private let portraitURL: URL
    private let pipeline: MTLComputePipelineState
    private let drivers: [Int: Performer]
    private let hero: Int

    /// Replaying an unchanged cue starts from the first sample too. Changing
    /// camera angle on its own leaves a performance running.
    func replay(_ cue: Int?, side: Double = 0) {
        studioCue = cue
        replaySide = side
        playback?.restart()
    }

    init(device: MTLDevice, library: MTLLibrary, content: ParkContent, pose: URL,
         driver: Int, vertices: [Int: MTLBuffer]) throws {
        guard let kernel = library.makeFunction(name: "performDriver"), vertices[driver] != nil else {
            throw ParkContentError.invalid("Missing driver animation kernel or mesh")
        }
        hero = driver
        portraitURL = pose.deletingLastPathComponent().appendingPathComponent("cast-studio.json")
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
            input.inWater = surface == 4
            input.loose = surface == 0 || surface == 6
            input.pickups = collected
            input.returned = stamps
            if !studio && freestyle.active {
                input.landings = freestyle.landed
                input.badges = freestyle.discovered
                input.style = freestyle.label
                input.record = freestyle.newBest && freestyle.bankLeft > 0
            }
            guard let driver = drivers[hero] else { return }
            if studio {
                if playback == nil { playback = try StudioPlayback(portraitURL, driver:hero, tracks:driver.tracks) }
                let frame = playback?.sample(driver.tracks, time:input.time, cue:studioCue,
                                             side:replaySide, empty:emptyCockpit)
                driver.encode(pass, pipeline, pose, input, emptyCockpit ? nil : coat, override:frame)
            } else {
                playback = nil
                driver.encode(pass, pipeline, pose, input, coat)
            }
        }
    }
}

/// A studio take starts at the source's six-second mark and settles after
/// the gesture. A portrait holds its original gaze through every turnaround.
private struct StudioPlayback {
    private struct Portrait: Decodable {
        let id: Int
        let poses: [[Float]]
        let weights: [Float]
        let hidden: [Int]
    }
    private let rest: [Float], cockpit: [Float]
    private let handedness: Double
    private var last: Double?
    private var age = 0.0

    init(_ url: URL, driver: Int, tracks: ActingTracks) throws {
        let cast = try JSONDecoder().decode([Portrait].self, from:Data(contentsOf:url))
        guard cast.indices.contains(driver), cast[driver].id == driver else {
            throw ParkContentError.invalid("Missing studio portrait")
        }
        let actor = cast[driver]
        guard actor.poses.count == tracks.parts, actor.poses.allSatisfy({ $0.count == 12 }),
              actor.weights.count == tracks.weights, !actor.hidden.isEmpty,
              actor.hidden.allSatisfy(actor.poses.indices.contains) else {
            throw ParkContentError.invalid("Studio rig and driver do not match")
        }
        let portrait = actor.poses.flatMap { $0 } + actor.weights
        rest = portrait
        var empty = portrait
        // Each mesh is drawn with one local transform. Collapsing hidden
        // meshes makes their triangles degenerate in the shadow pass too.
        for slot in actor.hidden {
            for k in (slot*12)..<(slot*12+12) { empty[k] = 0 }
        }
        cockpit = empty
        handedness = [1.0,-1,-1,1,-1,1,1,-1,1,-1,1,-1][driver]
    }

    mutating func restart() { age = 0; last = nil }

    mutating func sample(_ tracks: ActingTracks, time: Double, cue: Int?, side: Double, empty: Bool) -> [Float] {
        guard let cue, let action = ActingCue(rawValue:cue) else { return empty ? cockpit : rest }
        let key = tracks.key(action, side:abs(side) > 0.01 ? side : handedness)
        let duration = tracks.curve(key).duration
        if let last {
            age = time < last ? 0 : min(duration+0.27,age+min(0.085,time-last))
        }
        last = time
        if empty { return cockpit }
        let reaction = age < duration ? tracks.sample(key,age/duration) : nil
        // Idle and full-speed takes start at 3.2 s with a 0.5 s loop overlap.
        // Car.pose(6 + age, 0, 0) supplies 22 units of forward speed.
        let u = 21.0/31.0
        return tracks.ride(time:2.3+age, pace:u*u*(3-2*u), steer:0, air:0, load:0,
                           brake:0, reaction:reaction)
    }
}

private struct PerformanceInput {
    var time = 0.0, side = 1.0, neighbor = 0.0, speed = 0.0
    var place = 1, lap = 1, hits = 0, uses = 0, pickups = 0
    var racing = false, grid = false, finished = false, beside = false
    var drifting = false, drafting = false, air = false, landed = false, boosting = false
    var blocks = 0, returned = 0
    var badges = 0, landings = 0, style = "", record = false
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
                _ input: PerformanceInput, _ coat: Coat?, override: [Float]? = nil) {
        var frame = override ?? performance.evaluate(tracks, id: id, pose: pose, input: input)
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
    private static let tempo = [1.05, 0.85, 1.16, 0.93, 0.94, 0.89, 1.0, 0.91, 1.2, 1.08, 0.96, 0.84]
    private static let hand = [1.0, -1, -1, 1, -1, 1, 1, -1, 1, -1, 1, -1]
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
                              side: Double = 0) {
        let key = tracks.key(action, side: side)
        let clip = tracks.curve(key)
        guard time-stamped[action.rawValue] >= clip.cooldown else { return }
        if let active {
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
        // Reward a new stamp or a clean stunt using the cast's own gestures.
        // Sample the same clock as the kart, including during replay.
        if now.record && !old.record { cue(.lead,t,tracks) }
        else if now.badges > old.badges && now.landings>old.landings { cue(.win,t,tracks) }
        else if now.landings == old.landings+1 && !now.racing {
            switch now.style.split(separator:"·").first?.split(separator:"+").first?.trimmingCharacters(in:.whitespaces) {
            case "Barrel roll": cue(.pass,t,tracks,side:pose.steer)
            case "Backflip": cue(.lead,t,tracks)
            case "Salute": cue(.lap,t,tracks)
            case "Boost jump": cue(.launch,t,tracks)
            default: cue(.land,t,tracks)
            }
        }
        else if now.lap > old.lap { cue(.lap, t, tracks) }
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
            || previous.racing != input.racing {
            self = Performance()
        }
        if previous?.time == t { return lastFrame }
        let dt = t - (previous?.time ?? t)
        var now = input
        now.speed = abs(pose.speed) * (input.racing ? 1 : 1.62/0.62)
        now.air = pose.airborne != 0 && pose.rebounding == 0 && pose.lift > (input.racing ? 0.068 : 0.026)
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
        if !input.racing && now.air {
            // As in rider.gd, a long drop extends the airborne performance.
            // A second press asks for a deliberate flourish. Reuse the cast's
            // authored handed gestures, keeping all movement off the chassis.
            func ramp(_ low: Double, _ high: Double, _ x: Double) -> Double {
                let u = min(1, max(0, (x - low) / (high - low)))
                return u*u*(3-2*u)
            }
            let age = pose.airAge
            let fall = ramp(0, 0.21, age) * ramp(1.45, 7.2, -pose.verticalSpeed)
            let brace = fall * (1 - ramp(0.05, 1.4, pose.lift))
            let ride = ramp(0.24, 0.53, age) * max(pose.jumpPower, ramp(1.28, 3.24, pose.lift))
            let weight = max(ride * (1-brace), pose.trick)
            if weight > 0.0001 {
                let side = Self.hand[id] * (pose.launchNumber.isMultiple(of: 2) ? -1 : 1)
                let beat = age * 2 * Double.pi * 1.41 / Self.tempo[id]
                let soar = tracks.sample(tracks.key(.air, side: side), 0.44 + 0.18 * sin(beat))
                var accent = soar
                if pose.trick > 0 {
                    let key = tracks.key(.pass, side: -side)
                    let flourish = tracks.sample(key, 0.19 + min(0.6, pose.gesture / Self.tempo[id]))
                    accent = ActingTracks.blend(soar, flourish, pose.trick / weight)
                }
                let raised = tracks.ride(time: t, pace: speed*speed*(3-2*speed), steer: turn,
                                         air: air, load: load, brake: brake, reaction: accent)
                lastFrame = ActingTracks.blend(lastFrame, raised, weight)
            }
        }
        previous = now
        return lastFrame
    }
}
