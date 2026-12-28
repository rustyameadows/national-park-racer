import AVFAudio
import Foundation

/// The physical voices share a short, damped return in each seat.
/// Keep UI pings, race instructions and music off this bus.
@MainActor
final class CanyonEcho {
    let physical=AVAudioMixerNode()
    private let delay=AVAudioUnitDelay()
    private var level=0.0

    func attach(to engine:AVAudioEngine) {
        engine.attach(physical)
        engine.attach(delay)
        let stereo=AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)
        engine.connect(physical,to:delay,format:stereo)
        engine.connect(delay,to:engine.mainMixerNode,format:stereo)
        delay.delayTime=0.084
        delay.lowPassCutoff=4400
        delay.feedback=37
        delay.wetDryMix=0
    }

    func set(_ value:Double,dt:Double) {
        let old=level
        level+=(value-level)*(1-exp(-min(dt,0.15)*9))
        if level<0.0001 {level=0}
        if old != level { delay.wetDryMix=Float(34*level) }
    }

    func reset() {
        level=0
        delay.wetDryMix=0
        delay.reset()
    }
}

/// One mix per drive. The main actor publishes changes at the display rate.
/// AVAudioEngine keeps looping the source buffers between draws.
@MainActor
final class DriveAudio {
    private enum Clip: String, CaseIterable {
        case sand_l, sand_r, loam_l, loam_r, boards_l, boards_r, dispatch, patch, stow
        case road, sand, wash_run, snow_run
        case block, `return`, engine, valves, charge1, charge2, charge3, boost, hop, land, tick, go, lap, finish, clean_pass, drift, pickup, bump, canopy, firefly, gust, stone, weed, aurora, sun
    }

    private struct Voice {
        let player: AVAudioPlayerNode
        let buffer: AVAudioPCMBuffer
    }

    private let engine = AVAudioEngine()
    let echo=CanyonEcho()
    private let motorRate = AVAudioUnitVarispeed()
    private let intakeRate = AVAudioUnitVarispeed()
    private var voices: [Clip: Voice] = [:]
    private static let steps: [Clip] = [.sand_l,.sand_r,.loam_l,.loam_r,.boards_l,.boards_r]
    private static let tires: [Clip] = [.road,.sand,.wash_run,.snow_run]
    private var mix=DriveMix()
    private var rolling = false
    private var stepRates: [Clip: AVAudioUnitVarispeed] = [:]
    private var phase = 0.47, foot = 0
    private var noise: UInt64 = 82766
    private var beds = [Int: AVAudioPlayer]()
    private var preparedAir = false
    private var previous: PBPose?
    private var fading: Task<Void, Never>?
    private var running = false

    var pan: Float = 0 { didSet { engine.mainMixerNode.pan = pan } }
    var muted = false {
        didSet { if muted { pause() } }
    }

    init() {
        // Offscreen verification must never open an audio device.
        guard Bundle.main.bundleURL.pathExtension == "app",
              !CommandLine.arguments.contains(where: { $0.hasPrefix("--") }) else { return }
        echo.attach(to:engine)
        for clip in Clip.allCases {
            let file = Bundle.main.url(forResource: clip.rawValue, withExtension: "wav")
                ?? Bundle.main.url(forResource: clip.rawValue, withExtension: "wav", subdirectory: "sounds")
                ?? Bundle.main.url(forResource: clip.rawValue, withExtension: "wav", subdirectory: "explore")
            guard let file, let source = try? AVAudioFile(forReading: file),
                  source.length > 0, source.length <= 480_000,
                  let buffer = AVAudioPCMBuffer(pcmFormat: source.processingFormat,
                                                frameCapacity: AVAudioFrameCount(source.length)),
                  (try? source.read(into: buffer)) != nil else { continue }
            let player = AVAudioPlayerNode()
            engine.attach(player)
            if clip == .engine || clip == .valves || Self.steps.contains(clip) || Self.tires.contains(clip) {
                let rate: AVAudioUnitVarispeed
                switch clip {
                case .engine: rate = motorRate
                case .valves: rate = intakeRate
                default:
                    rate = AVAudioUnitVarispeed()
                    stepRates[clip] = rate
                }
                engine.attach(rate)
                engine.connect(player, to: rate, format: buffer.format)
                engine.connect(rate, to: echo.physical, format: buffer.format)
            } else {
                let physical: [Clip] = [.boost,.hop,.land,.drift,.bump,.stone,.weed]
                engine.connect(player, to: physical.contains(clip) ? echo.physical:engine.mainMixerNode, format: buffer.format)
            }
            voices[clip] = Voice(player: player, buffer: buffer)
        }
    }

    private func start() -> Bool {
        guard !voices.isEmpty else { return false }
        if running && engine.isRunning { return true }
        fading?.cancel()
        fading = nil
        engine.mainMixerNode.outputVolume = 0
        for voice in voices.values { voice.player.stop() }
        do {
            if !engine.isRunning { try engine.start() }
        } catch {
            // Missing output hardware is not a reason to interrupt the drive.
            muted = true
            return false
        }
        for clip in [Clip.engine, .valves] {
            guard let voice = voices[clip] else { continue }
            voice.player.volume = 0
            voice.player.scheduleBuffer(voice.buffer, at: nil, options: .loops, completionHandler: nil)
            voice.player.play()
        }
        rolling = false
        running = true
        return true
    }

    private func cue(_ clip: Clip, _ level: Double) {
        guard let voice = voices[clip] else { return }
        voice.player.volume = Float(level)
        voice.player.scheduleBuffer(voice.buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !voice.player.isPlaying { voice.player.play() }
    }

    func event(_ name: String) {
        guard !muted, let clip = Clip(rawValue:name), start() else { return }
        engine.mainMixerNode.outputVolume = 1
        cue(clip, name == "tick" ? 0.13 : 0.32)
    }

    // Stereo loops from explore/breeze.gd. Explore and the Arizona and
    // California races use one mix, including during split-screen races.
    func atmosphere(conditions: Conditions, dt: Double, pose: PBPose? = nil,
                    ridge: RidgeGround.Ambience? = nil) {
        guard !muted, !voices.isEmpty, dt.isFinite, dt > 0 else { return }
        if !preparedAir {
            preparedAir = true
            for (i, name) in DriveMix.ambience.enumerated() {
                let url = Bundle.main.url(forResource: name, withExtension: "m4a")
                    ?? Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Audio")
                guard let url, let player = try? AVAudioPlayer(contentsOf: url) else { continue }
                player.enableRate = true
                player.numberOfLoops = -1
                player.volume = 0
                beds[i] = player
            }
        }
        mix.atmosphere(conditions:conditions,dt:dt,pose:pose,ridge:ridge)
        for (i, player) in beds {
            let rate=Float(mix.bedRate(i))
            if player.rate != rate { player.rate = rate }
            player.volume = Float(mix.bedGain(i))
            if i>=3 && player.volume<0.0001 {
                if player.isPlaying { player.pause() }
                continue
            }
            if !player.isPlaying { player.play() }
        }
    }

    private func variation(_ low: Double, _ high: Double) -> Double {
        noise = noise &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return low + (high-low)*Double(noise >> 40)/16_777_216
    }

    /// The phase advances with actual travel. A paused visitor, a blocked
    /// step, and a camera turning in place all remain silent.
    func walk(pose: PBPose, surface: UInt8, code: String, snow: Bool, dt: Double) {
        guard !muted, dt.isFinite, dt > 0 else { return }
        previous = nil
        mix.gain = 0
        mix.load = 0
        voices[.engine]?.player.volume = 0
        voices[.valves]?.player.volume = 0
        stopTires()
        let speed = abs(pose.speed)
        guard speed >= 0.065 else { phase = 0.47; return }
        phase += min(dt,0.15)*min(speed/0.76,3.56)
        guard phase >= 1 else { return }
        phase -= variation(0.95,1.05)
        let index = surface == 2 ? 4 : (["JOTR","SKUL","JUMB"].contains(code) ? 0 : 2)
        let sample = Self.steps[index+foot]
        foot = 1-foot
        guard start() else { return }
        engine.mainMixerNode.outputVolume = 1
        let strength = 0.187*DriveMix.smooth(0.05,0.88,speed)*(snow ? 0.7 : 1)
        let level = max(0.0001,strength*variation(0.82,1.06))
        stepRates[sample]?.rate = Float(variation(0.91,1.06))
        cue(sample,level)
    }

    private func stopTires() {
        guard rolling else { return }
        rolling = false
        mix.tireGains = .zero
        for clip in Self.tires { voices[clip]?.player.stop() }
    }

    private func roll() {
        if mix.tireGains.max()<0.00001 { stopTires(); return }
        let pitch=Float(mix.tireRate)
        for (i,clip) in Self.tires.enumerated() {
            guard let voice = voices[clip] else { continue }
            stepRates[clip]?.rate = pitch
            voice.player.volume = Float(mix.tireGains[i])
            if !rolling {
                voice.player.scheduleBuffer(voice.buffer,at:nil,options:.loops,completionHandler:nil)
                voice.player.play()
            }
        }
        rolling = true
    }

    func update(pose: PBPose, throttle: Double, dt: Double, surface:UInt8? = nil,
                phenomenon:Int = 0) {
        phase = 0.47
        guard !muted, dt.isFinite, dt > 0 else { return }
        let prior = previous
        // A display sample can carry button state before physics advances.
        // Keep the last simulated state for the next accepted tick.
        if prior?.ticks != pose.ticks { previous = pose }
        let speed = abs(pose.speed)
        guard running || speed > 0.01 || pose.charging != 0 || pose.airborne != 0 else { return }
        guard start() else { return }
        let t=min(0.1,dt)
        mix.drive(pose,throttle:throttle,dt:t,surface:surface,phenomenon:phenomenon)
        motorRate.rate = Float(mix.rpm)
        intakeRate.rate = Float(mix.intakeRate)
        roll()
        voices[.engine]?.player.volume = Float(mix.gain)
        voices[.valves]?.player.volume = Float(mix.intakeGain)
        engine.mainMixerNode.outputVolume = min(1, engine.mainMixerNode.outputVolume + Float(t * 32))

        guard let prior, pose.ticks > prior.ticks else { return }
        if pose.boosting != 0 && prior.boosting == 0 { cue(.boost, 0.15) }
        for (threshold, clip) in [(0.10, Clip.charge1), (0.55, .charge2), (0.995, .charge3)]
            where prior.charge < threshold && pose.charge >= threshold {
            cue(clip, 0.11)
        }
        // A landing spring can briefly put the wheels in the air again.
        // Only the original takeoff and primary contact get sound cues.
        if pose.airborne != 0 && prior.airborne == 0 && prior.landing == 0 && pose.verticalSpeed > 2.5 {
            cue(.hop, 0.27)
        }
        if pose.landing > prior.landing && pose.airborne == 0 {
            cue(.land, 0.085 + 0.4 * pose.landing)
        }
    }

    func fadeAir() {
        for player in beds.values where player.isPlaying {
            player.setVolume(0,fadeDuration:3.08)
        }
    }

    func pause(keepAir: Bool = false) {
        phase = 0.47
        mix.tireGains = .zero
        if !keepAir {
            echo.reset()
            mix.air = .zero
            mix.water = .zero
            for player in beds.values { player.pause() }
        }
        previous = nil
        mix.rpm = 0.52
        mix.gain = 0
        mix.load = 0
        guard running else { return }
        running = false
        let initial = engine.mainMixerNode.outputVolume
        fading = Task { [weak self] in
            guard let self else { return }
            for step in (0..<5).reversed() {
                guard !Task.isCancelled else { return }
                engine.mainMixerNode.outputVolume = initial * Float(step) / 5
                do { try await Task.sleep(for: .milliseconds(4)) } catch { return }
            }
            for voice in voices.values { voice.player.stop() }
            engine.pause()
        }
    }

    func reset() {
        pause()
    }
}

/// A circuit can have a different origin from its Explore district.
/// Build this seat's listener in the same frame as its own wheels.
struct RaceListener {
    private let point:SIMD2<Double>
    private let height:Double
    private let grove:Bool
    private let region:RidgeGround?
    let surface:UInt8?

    init(_ car:PBPose,ground:SkullRockGround,route:RaceRoute) {
        point=SIMD2(car.x,car.z)/route.scale
        height=car.floorY/route.scale
        region=ground.district?.hasWalkingStarts==true ? ground.ridge:nil
        grove=route.code=="REDW"
        if let road=ground.ridge {
            surface=road.rollingSurface(road.sample(point,cap:height+0.25).kind)
        } else {
            // The original grove loop has a paved racing ribbon. There is
            // no creek, exposed beach or dirt trail in this race frame.
            surface=grove ? 5:nil
        }
    }

    func ambience(with other:Self?=nil) -> RidgeGround.Ambience? {
        if grove { return RidgeGround.Ambience(wind:0.82,leaves:1.21) }
        return region?.roadAir(point,other?.point,floor:height,otherFloor:other?.height ?? .infinity)
    }
}

/// Continuous controls shared by the real-time players and the offline
/// race recorder. All values advance on simulated time, independently
/// of the sample rate or the availability of a hardware output.
struct DriveMix {
    static let ambience=["open_air","leaf_air","soft_rain","ridge_flow","ridge_shore","island_surf","island_vents"]
    var tireGains = SIMD4<Double>.zero
    var water = SIMD4<Double>.zero
    var air = SIMD3<Double>.zero
    var rpm = 0.52
    var gain = 0.0
    var load = 0.0
    var tireRate=1.0
    var windRate=1.0
    var leafRate=1.0
    var intakeRate:Double { rpm+0.14*load }
    var intakeGain:Double { 0.032*load }

    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1,max(0,(x-a)/(b-a)))
        return t*t*(3-2*t)
    }

    mutating func atmosphere(conditions:Conditions,dt:Double,pose:PBPose?=nil,ridge:RidgeGround.Ambience?=nil) {
        let desert = ["JOTR","SKUL","JUMB"].contains(conditions.code)
        let hoh = conditions.code == "OLYM"
        var target = desert ? SIMD3(0.217,0.045,0) : hoh ? SIMD3(0.109,0.206,0) : SIMD3(0.165,0.136,0)
        switch conditions.phenomenon {
        case 1: target.z = 0.286
        case 6: target.z = 0.171
        case 3: target *= SIMD3(1.6,1.8,1)
        case 2: target *= SIMD3(0.85,0.48,1)
        default: break
        }
        if let pose, pose.airborne != 0 {
            target.x += 0.094*Self.smooth(0.09,0.53,pose.airAge) + 0.09*Self.smooth(3,12,-pose.verticalSpeed)
        }
        if conditions.time == 2 { target *= SIMD3(0.81,0.7,0.92) }
        if conditions.time==1 && conditions.daybreak<1 {
            let t=Self.smooth(0,1,Double(conditions.daybreak))
            target.x *= 0.42+0.58*t
            target.y *= 0.54+0.46*t
        }
        if let ridge { target *= SIMD3(ridge.wind, ridge.leaves, ridge.rain) }
        let approach = 1-exp(-min(dt,0.15)*2.6)
        air += (target-air)*approach
        let landscape = SIMD4(ridge?.flow ?? 0, ridge?.shore ?? 0, ridge?.surf ?? 0, ridge?.steam ?? 0)
        water += (landscape-water)*approach
        windRate=hoh ? 0.86:1
        leafRate=desert ? 1.15:0.92
    }
    func bedRate(_ index:Int) -> Double { index==0 ? windRate:index==1 ? leafRate:1 }
    func bedGain(_ index:Int) -> Double { index<3 ? air[index]:water[index-3] }

    mutating func drive(_ pose:PBPose,throttle:Double,dt:Double,surface:UInt8?,phenomenon:Int) {
        let speed=abs(pose.speed)
        let t = min(0.1, dt)
        let rate = min(1, speed / 13.5)
        let pedal = pose.boosting != 0 ? 1 : min(1, max(0, throttle))
        // Explore's quiet motor fades to silence at rest. The valves add
        // intake noise under acceleration, independent of the road speed.
        let power = min(1, speed / 0.93)
        let pitch = 0.52 + 0.72 * rate + (pose.airborne != 0 ? 0.135 : 0)
        rpm += (pitch - rpm) * (1 - exp(-7.5 * t))
        gain += ((0.039 + 0.029 * rate) * power - gain) * (1 - exp(-13 * t))
        load += (pedal * power - load) * (1 - exp(-10 * t))
        tireRate=0.71+0.462*rate
        guard let surface else { tireGains = .zero;return }
        let target=RidgeGround.tires(kind:surface,phenomenon:phenomenon,
                                     speed:pose.speed,airborne:pose.airborne != 0)
        tireGains += (target-tireGains)*(1-exp(-t*13))
    }
}
