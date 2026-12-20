import AVFAudio
import Foundation

/// One mix per drive. The main actor publishes changes at the display rate.
/// AVAudioEngine keeps looping the source buffers between draws.
@MainActor
final class DriveAudio {
    private enum Clip: String, CaseIterable {
        case block, `return`, engine, valves, charge1, charge2, charge3, boost, hop, land, tick, go, lap, finish, clean_pass, drift, pickup, bump, canopy, firefly, gust, stone, weed, aurora, sun
    }

    private struct Voice {
        let player: AVAudioPlayerNode
        let buffer: AVAudioPCMBuffer
    }

    private let engine = AVAudioEngine()
    private let motorRate = AVAudioUnitVarispeed()
    private let intakeRate = AVAudioUnitVarispeed()
    private var voices: [Clip: Voice] = [:]
    private var previous: PBPose?
    private var fading: Task<Void, Never>?
    private var running = false
    private var rpm = 0.52
    private var gain = 0.0
    private var load = 0.0

    var pan: Float = 0 { didSet { engine.mainMixerNode.pan = pan } }
    var muted = false {
        didSet { if muted { pause() } }
    }

    init() {
        // Offscreen verification must never open an audio device.
        guard Bundle.main.bundleURL.pathExtension == "app",
              !CommandLine.arguments.contains(where: { $0.hasPrefix("--") }) else { return }
        for clip in Clip.allCases {
            let file = Bundle.main.url(forResource: clip.rawValue, withExtension: "wav")
                ?? Bundle.main.url(forResource: clip.rawValue, withExtension: "wav", subdirectory: "sounds")
            guard let file, let source = try? AVAudioFile(forReading: file),
                  source.length > 0, source.length <= 480_000,
                  let buffer = AVAudioPCMBuffer(pcmFormat: source.processingFormat,
                                                frameCapacity: AVAudioFrameCount(source.length)),
                  (try? source.read(into: buffer)) != nil else { continue }
            let player = AVAudioPlayerNode()
            engine.attach(player)
            if clip == .engine || clip == .valves {
                let rate = clip == .engine ? motorRate : intakeRate
                engine.attach(rate)
                engine.connect(player, to: rate, format: buffer.format)
                engine.connect(rate, to: engine.mainMixerNode, format: buffer.format)
            } else {
                engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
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

    func update(pose: PBPose, throttle: Double, dt: Double) {
        guard !muted, dt.isFinite, dt > 0 else { return }
        let prior = previous
        // A display sample can carry button state before physics advances.
        // Keep the last simulated state for the next accepted tick.
        if prior?.ticks != pose.ticks { previous = pose }
        let speed = abs(pose.speed)
        guard running || speed > 0.01 || pose.charging != 0 || pose.airborne != 0 else { return }
        guard start() else { return }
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
        motorRate.rate = Float(rpm)
        intakeRate.rate = Float(rpm + 0.14 * load)
        voices[.engine]?.player.volume = Float(gain)
        voices[.valves]?.player.volume = Float(0.032 * load)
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

    func pause() {
        previous = nil
        rpm = 0.52
        gain = 0
        load = 0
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
