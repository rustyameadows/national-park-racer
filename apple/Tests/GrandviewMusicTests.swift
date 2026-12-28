import AVFAudio
import Foundation

@main struct GrandviewMusicTests {
    // A clock without an audio device. The same two stems and frame-by-frame
    // gains that run on the Mac can be auditioned in a local reference file.
    static func sample(_ name: String, at root: URL, seconds: Int) throws -> [[Float]] {
        let src = root.appendingPathComponent("grandview_"+name+".m4a")
        let file = try AVAudioFile(forReading:src)
        let fmt = file.processingFormat
        precondition(fmt.channelCount == 2 && fmt.sampleRate == 48000,name)
        let n = 48000*seconds
        guard let b = AVAudioPCMBuffer(pcmFormat:fmt,frameCapacity:AVAudioFrameCount(n+8192)) else { fatalError(name) }
        try file.read(into:b)
        precondition(abs(Int(b.frameLength)-n)<1024,"AAC duration "+name+" "+String(b.frameLength))
        let data = b.floatChannelData!
        let count = Int(b.frameLength)
        for i in 0...1 {
            var square = 0.0, peak: Float = 0
            for sample in UnsafeBufferPointer(start:data[i],count:count) {
                precondition(sample.isFinite,name)
                square += Double(sample*sample)
                peak = max(peak,abs(sample))
            }
            precondition(peak < 0.983 && peak > 0.2 && (0.035...0.16).contains(sqrt(square/Double(count))),name)
        }
        print("\(name) · \(count) frames, stereo 48 kHz")
        return (0...1).map { Array(UnsafeBufferPointer(start:data[$0],count:count)) }
    }

    // Optional listening copy. Use the actual mix function, the AAC loops and
    // the settling chord. Drive at 30 m/s or match a Watch pass, without kart FX.
    static func render(to path: String, _ a: [[Float]], _ b: [[Float]], _ end: [[Float]],
                       distances: [Double]?) throws {
        let fmt = AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)!
        var fileSettings = fmt.settings
        fileSettings[AVLinearPCMIsNonInterleaved] = false
        let out = try AVAudioFile(forWriting:URL(fileURLWithPath:path),settings:fileSettings)
        let tick = AVAudioPCMBuffer(pcmFormat:fmt,frameCapacity:800)!
        tick.frameLength = 800
        var arrangement = GrandviewCue()
        var ring: Int?
        var peak: Float = 0
        let approach = distances ?? (0..<27*60).map { max(0,695-Double($0)/2) }
        var playing = distances == nil ? 0 : Int.max
        for (frame,metres) in approach.enumerated() {
            let mix = arrangement.follow(metres)
            if mix.strings>0 && playing==Int.max {
                // Both loops start together 48 ms after their first request.
                playing = frame*800+2304
            }
            if mix.resolve { precondition(ring==nil); ring=frame*800 }
            for ear in 0...1 {
                let samples=tick.floatChannelData![ear]
                for i in 0..<800 {
                    let j = frame*800+i
                    var v: Float = 0
                    if j>=playing {
                        let k = (j-playing)%a[ear].count
                        v = a[ear][k]*mix.strings+b[ear][k]*mix.percussion
                    }
                    if let ring, j-ring<end[ear].count { v+=end[ear][j-ring]*0.284 }
                    samples[i] = v*1.78
                    peak = max(peak,abs(samples[i]))
                }
            }
            try out.write(from:tick)
        }
        precondition(playing<approach.count*800 && ring != nil && peak<0.99 && peak>0.31)
        print("Grandview · \(approach.count) frames · chord at \((ring ?? 0)/800) · peak \(peak)")
    }

    static func main() throws {
        let args = CommandLine.arguments
        let root = URL(fileURLWithPath:args[1])
        let strings = try sample("pines",at:root,seconds:24)
        let pulse = try sample("pulse",at:root,seconds:24)
        let point = try sample("point",at:root,seconds:4)
        precondition(strings[0].count==pulse[0].count)
        if args.count>2 {
            var distances:[Double]?
            if args.count>3 {
                let data=try Data(contentsOf:URL(fileURLWithPath:args[3]))
                let run=try JSONDecoder().decode([Double].self,from:data)
                precondition(run.first ?? 0 > 695 && run.firstIndex(of:0)==run.count-186)
                distances=run
            }
            try render(to:args[2],strings,pulse,point,distances:distances)
        }
        for rate in [30,60,120] {
            for pace in [8.0,25.0,41.0] {
                var single = GrandviewCue(), left = single, right = single
                var endings = 0
                let interval = pace/Double(rate)
                for frame in 0...Int(900/interval)+1 {
                    let pos = max(0,900-Double(frame)*interval)
                    let mix = single.follow(pos)
                    let a = left.follow(pos,pos+75), b = right.follow(pos+75,pos)
                    precondition(mix.strings==a.strings && mix.percussion==b.percussion)
                    precondition(mix.resolve==a.resolve && a.resolve==b.resolve)
                    if pos>=695 || pos<=3 { precondition(mix.strings==0) }
                    if pos>=515 || pos<=45 { precondition(mix.percussion==0) }
                    if (130...239).contains(pos) { precondition(mix.strings>0.25 && mix.percussion>0.25) }
                    if mix.resolve { endings+=1; precondition(pos<=32 && pos+interval>32) }
                }
                precondition(endings==1)
                for at in [110.0,55.0,30.0,0] {
                    let step = left.follow(0,at)
                    precondition(!step.resolve && step.percussion==0 && step.strings==0)
                }
                precondition(!single.follow(123).resolve && !single.follow(12).resolve)
                var restart = GrandviewCue()
                precondition(!restart.follow(706).resolve && restart.follow(15).resolve)
            }
        }
        print("PASS • Grandview cue at three speeds and frame rates, both seat orders, second finish, reversal and restart")
    }
}
