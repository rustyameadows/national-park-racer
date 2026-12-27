import AVFAudio
import Foundation

/// One arrangement per race, in real metres before Grandview Point.
/// Separate the mix logic from playback so a test can drive it at any frame rate.
struct GrandviewCue {
    private(set) var resolved = false
    struct Mix {
        let strings, percussion: Float
        let resolve: Bool
    }

    mutating func follow(_ first: Double, _ second: Double? = nil) -> Mix {
        // The first player to clear the trees opens the music up for both.
        // A respawn, reversing or the second finish must not play it twice.
        let metres = min(first,second ?? .infinity,resolved ? 32 : .infinity)
        let arrive = !resolved && metres <= 32
        resolved = resolved || arrive
        func ramp(_ a: Double, _ b: Double) -> Float {
            let t = Float(max(0,min(1,(metres-a)/(b-a))))
            return t*t*(3-2*t)
        }
        let strings = ramp(695,535)*(0.204 + 0.095*ramp(482,139))*ramp(3,59)
        let percussion = ramp(515,240)*ramp(45,124)*0.258
        return Mix(strings:strings,
                   percussion:resolved ? 0 : percussion,resolve:arrive)
    }
}

/// The stereo stems share the hardware clock. They are independent of either
/// kart's engine speed and pan. Pausing parks both loops at the same sample.
@MainActor
final class GrandviewMusic {
    private let strings, percussion, chord: AVAudioPlayer
    private var cue = GrandviewCue()
    private var rolling = false
    private var ringing = false

    init?() {
        guard Bundle.main.bundleURL.pathExtension == "app",
              !CommandLine.arguments.contains(where: { $0.hasPrefix("--") }) else { return nil }
        func player(_ part: String) -> AVAudioPlayer? {
            let key = "grandview_"+part
            guard let file = Bundle.main.url(forResource:key,withExtension:"m4a")
                  ?? Bundle.main.url(forResource:key,withExtension:"m4a",subdirectory:"Audio") else { return nil }
            return try? AVAudioPlayer(contentsOf:file)
        }
        guard let pine = player("pines"), let beat = player("pulse"), let end = player("point"),
              abs(pine.duration-beat.duration) < 0.001 else { return nil }
        strings = pine
        percussion = beat
        chord = end
        for loop in [pine,beat] {
            loop.numberOfLoops = -1
            loop.volume = 0
            loop.prepareToPlay()
        }
        end.volume = 0.284
        end.prepareToPlay()
    }

    func advance(first: Double?, second: Double?, muted: Bool) {
        guard let first, !muted else { pause(); return }
        let mix = cue.follow(first,second)
        if mix.strings > 0 || mix.percussion > 0 {
            if !rolling {
                let when = strings.deviceCurrentTime+0.048
                percussion.currentTime = strings.currentTime
                let a = strings.play(atTime:when)
                let b = percussion.play(atTime:when)
                if !(a && b) { strings.pause(); percussion.pause(); return }
                rolling = true
            }
            strings.volume = mix.strings
            percussion.volume = mix.percussion
        } else if rolling {
            strings.pause()
            percussion.pause()
            rolling = false
        }
        if mix.resolve || ringing {
            chord.play()
            ringing = false
        }
    }

    func pause() {
        if chord.isPlaying { ringing = true; chord.pause() }
        if rolling { strings.pause(); percussion.pause(); rolling = false }
    }

    func reset() {
        pause()
        for player in [strings,percussion,chord] { player.currentTime = 0 }
        cue = GrandviewCue()
        ringing = false
    }
}
