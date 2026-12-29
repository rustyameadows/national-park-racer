import Foundation
import AVFAudio
import simd

/// Print the same delay return used by a seat in the Mac game. Feed it
/// engine and wheels before adding the landscape beds. The unit also runs
/// through the lead-in to each take, so the first echo has a history.
@MainActor private final class Reflections {
    let engine=AVAudioEngine(), send=CanyonEcho(), source=AVAudioPlayerNode()
    let format=AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)!
    let sink:AVAudioPCMBuffer

    init() throws {
        sink=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:800)!
        try engine.enableManualRenderingMode(.offline,format:format,maximumFrameCount:800)
        send.attach(to:engine)
        engine.attach(source)
        engine.connect(source,to:send.physical,format:format)
        try engine.start()
    }

    func reset() {
        source.stop()
        send.reset()
    }

    func printReturn(_ block:inout [SIMD2<Float>],_ walls:Double) throws {
        guard let buf=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:800),
              let input=buf.floatChannelData, let result=sink.floatChannelData, block.count==800
        else { throw ParkContentError.invalid("Incomplete engine block") }
        buf.frameLength=800
        for i in block.indices {
            input[0][i]=block[i].x
            input[1][i]=block[i].y
        }
        send.set(walls,dt:1/60)
        source.scheduleBuffer(buf)
        if !source.isPlaying { source.play() }
        guard try engine.renderOffline(800,to:sink) == .success, sink.frameLength==800
        else { throw ParkContentError.invalid("Incomplete canyon echo") }
        for i in block.indices { block[i]=SIMD2(result[0][i],result[1][i]) }
    }
}

/// Offline rendering of the continuous game voices. No audio device,
/// UI cues, music or new location recordings. Each frame covers exactly
/// 800 stereo samples. Playback rates come from the Watch kart.
@MainActor struct RaceSound {
    private struct Track {
        let frames:[SIMD2<Float>]
        let step:Double
        var position=0.0

        init(_ name:String, _ ext:String) throws {
            guard let url=Bundle.main.url(forResource:name,withExtension:ext)
            else { throw ParkContentError.unreadable(name) }
            let file=try AVAudioFile(forReading:url)
            guard file.length>8, file.length<2_000_000, file.processingFormat.channelCount==2,
                  let data=AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:UInt32(file.length))
            else { throw ParkContentError.invalid(name) }
            try file.read(into:data)
            guard let p=data.floatChannelData, data.frameLength>8 else { throw ParkContentError.invalid(name) }
            frames=(0..<Int(data.frameLength)).map { SIMD2(p[0][$0],p[1][$0]) }
            step=file.processingFormat.sampleRate/48000
        }

        // Cubic interpolation with the same loop boundary at either end.
        mutating func add(to block:inout [SIMD2<Float>],from:Double,to:Double,rate:Double) {
            let count=frames.count, stride=rate*step
            if block.isEmpty || max(from,to)<1e-7 {
                position=(position+stride*800).truncatingRemainder(dividingBy:Double(count))
                return
            }
            for i in block.indices {
                let k=Int(position),f=Float(position-Double(k))
                let a=frames[k==0 ? count-1:k-1],b=frames[k]
                let c=frames[(k+1)%count],d=frames[(k+2)%count]
                let m=(c-a)*0.5,n=(d-b)*0.5
                let u=3*(c-b)-2*m-n,v=2*(b-c)+m+n
                let y=b+f*(m+f*(u+f*v))
                block[i]+=y*Float(from+(to-from)*Double(i+1)/800)
                position+=stride
                if position>=Double(count) {position-=Double(count)}
            }
        }
    }

    private var loops:[Track]
    private var mix=DriveMix()
    private var echo:Reflections?
    private var samples=[SIMD2<Float>]()
    private var levels=[[Double]]()

    init(canyon:Bool=false) throws {
        echo=canyon ? try Reflections():nil
        loops=try ["engine","valves","road","sand","wash_run","snow_run"].map { try Track($0,"wav") }
        for name in DriveMix.ambience { loops.append(try Track(name,"m4a")) }
    }

    mutating func begin() {
        echo?.reset()
        mix=DriveMix()
        for i in loops.indices {loops[i].position=0}
    }

    mutating func advance(_ pose:PBPose,ground:SkullRockGround,route:RaceRoute,conditions:Conditions,
                          station:Double,record:Bool,preroll:Bool=false) throws {
        let old=mix,ear=RaceListener(pose,ground:ground,route:route)
        let room=ear.ambience()
        if let air=room {
            mix.atmosphere(conditions:conditions,dt:1/60,ridge:air)
        }
        // In Watch mode neither controller is pressing the accelerator.
        mix.drive(pose,throttle:0,dt:1/60,surface:ear.surface,phenomenon:conditions.phenomenon)
        var block=[SIMD2<Float>](repeating:.zero,count:record || (preroll && echo != nil) ? 800:0)
        loops[0].add(to:&block,from:old.gain,to:mix.gain,rate:mix.rpm)
        loops[1].add(to:&block,from:old.intakeGain,to:mix.intakeGain,rate:mix.intakeRate)
        if max(old.tireGains.max(),mix.tireGains.max())>=0.00001 {
            for i in 0..<4 {
                loops[2+i].add(to:&block,from:old.tireGains[i],to:mix.tireGains[i],rate:mix.tireRate)
            }
        }
        if !block.isEmpty { try echo?.printReturn(&block,room?.echo ?? 0) }
        for i in DriveMix.ambience.indices where i<3 || max(old.bedGain(i),mix.bedGain(i))>=0.0001 {
            loops[6+i].add(to:&block,from:old.bedGain(i),to:mix.bedGain(i),rate:mix.bedRate(i))
        }
        if record {
            samples.append(contentsOf:block)
            var values=[station,mix.gain,mix.tireGains.max(),mix.air.x,mix.water.x,mix.water.z]
            if echo != nil { values.append(room?.echo ?? 0) }
            levels.append(values.map { ($0*10000).rounded()/10000 })
        }
    }

    mutating func landscape(_ air:RidgeGround.Ambience,_ pose:PBPose,conditions:Conditions,light:Float) {
        let old=mix
        mix.atmosphere(conditions:conditions,dt:1/60,pose:pose,ridge:air)
        var block=[SIMD2<Float>](repeating:.zero,count:800)
        for i in DriveMix.ambience.indices where i<3 || max(old.bedGain(i),mix.bedGain(i))>=0.0001 {
            loops[6+i].add(to:&block,from:old.bedGain(i),to:mix.bedGain(i),rate:mix.bedRate(i))
        }
        samples.append(contentsOf:block)
        levels.append([Double(light),mix.air.x,mix.air.y].map { ($0*10000).rounded()/10000 })
    }

    mutating func write(to root:URL,morning:Bool=false,name:String?=nil,shots:Int=4) throws {
        let stem=name ?? (morning ? "Sunrise":echo == nil ? "Coast":"Staircase")
        let take=(morning ? 960:180)*800
        let count=morning ? 960:180*shots
        guard samples.count==count*800, levels.count==count else { throw ParkContentError.invalid("Short audio") }
        // Fade the film cuts over 16 ms to avoid clicks. Preserve the
        // relative gains between parks with one master trim.
        var peak:Float=0
        for i in samples.indices {
            let j=i%take
            samples[i]*=Float(min(768,j,take-1-j))/768
            peak=max(peak,simd_abs(samples[i]).max())
        }
        guard peak.isFinite,peak>0.001,let format=AVAudioFormat(standardFormatWithSampleRate:48000,channels:2),
              let pcm=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:UInt32(samples.count)),
              let channels=pcm.floatChannelData else {throw ParkContentError.invalid("Invalid race audio")}
        pcm.frameLength=pcm.frameCapacity
        let trim=(morning ? Float(0.16):0.68)/peak
        for i in samples.indices {
            channels[0][i]=samples[i].x*trim
            channels[1][i]=samples[i].y*trim
        }
        let file=try AVAudioFile(forWriting:root.appendingPathComponent(stem+".wav"),settings:format.settings)
        try file.write(from:pcm)
        try JSONEncoder().encode(levels).write(to:root.appendingPathComponent(stem+".json"),options:.atomic)
        print("Continuous sound • \(pcm.frameLength) samples per channel • peak \(peak) • trim \(trim)")
    }
}
