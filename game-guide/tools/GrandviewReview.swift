import Metal
import simd

// Follow the same surface through a real finish, including the change in
// focal length. The two-phase camera sweeps separately check sampling noise.
// Work before the HUD and video encoder, at the native output resolution.
private struct RimFrame {
    let space: CameraSpace
    let value: [UInt8]
    let depth: MTLBuffer
    init(_ shot: RaceScenic, _ target: MTLTexture, _ z: MTLBuffer) {
        let w = target.width, h = target.height
        let clip = perspective(aspect: Float(w)/Float(h), fov: shot.fov * .pi/180)*lookAt(shot.eye,shot.target)
        space = CameraSpace(clip:clip, eye:V4(shot.eye,1), remainder:.zero, model:matrix_identity_float4x4, relative:.zero)
        value = RaceVerification.Drift(width:w,height:h).landscape(target,fullFrame:true)
        depth = z
    }
}

private struct RimDelta: Codable {
    let frame: Int
    let points: Int
    let rms, over12, over32, offsetRMS: Double
    let p99: Int
}

private struct RimSeries: Codable {
    let width, height, fps, minimumMetres, riseFrames: Int
    let pairs: [RimDelta]
}

private func reprojection(_ last: RimFrame, _ now: RimFrame, number: Int, scale: Float,
                          width: Int, height: Int, metres: Int) -> RimDelta {
    // Reversed Z is near / forward distance. Discard sky and moving
    // foreground geometry, then reject surfaces hidden one frame earlier.
    let limit: Float = 0.035/(scale*Float(metres))
    let history = now.space.history(from:last.space).world
    let newer = now.depth.contents().assumingMemoryBound(to:Float.self)
    let older = last.depth.contents().assumingMemoryBound(to:Float.self)
    let halfW = Float(width)*0.5, halfH = Float(height)*0.5
    var count=0, dots=0, control=0
    var histogram = [Int](repeating:0,count:256)
    last.value.withUnsafeBufferPointer { old in
        for row in 0..<height {
            let y = 1-(Float(row)+0.5)/halfH
            for col in 0..<width {
                let i = row*width+col
                let depth = newer[i]
                if depth<=0 || depth>=limit { continue }
                let x = (Float(col)+0.5)/halfW-1
                let q = history*V4(x,y,depth,1)
                guard q.w>0 else { continue }
                let u = (1+q.x/q.w)*halfW-0.5, v = (1-q.y/q.w)*halfH-0.5
                guard u>=0, v>=0, u<Float(width-4), v<Float(height-1) else { continue }
                let left=Int(u), top=Int(v), j=top*width+left
                let a=u-Float(left), b=v-Float(top)
                let expected=q.z/q.w
                let k=j+(a<0.5 ? 0:1)+(b<0.5 ? 0:width)
                if abs(older[k]-expected)>0.03*expected { continue }
                let light=Float(now.value[i])
                func difference(_ start: Int) -> Int {
                    let high=Float(old[start])*(1-a)+Float(old[start+1])*a
                    let low=Float(old[start+width])*(1-a)+Float(old[start+width+1])*a
                    return Int(abs(light-(high*(1-b)+low*b)).rounded())
                }
                let delta=difference(j)
                // A two-pixel registration error must make the result worse.
                // This catches a flat or empty field passing the motion test.
                let offset=difference(j+2)
                dots+=delta*delta
                control+=offset*offset
                histogram[delta]+=1
                count+=1
            }
        }
    }
    let n=Double(max(1,count))
    var subtotal=0
    let p99=histogram.firstIndex { subtotal+=$0; return Double(subtotal)>=n*0.99 } ?? 255
    return RimDelta(frame:number,points:count,rms:sqrt(Double(dots)/n),
                    over12:100*Double(histogram[13...].reduce(0,+))/n,
                    over32:100*Double(histogram[33...].reduce(0,+))/n,
                    offsetRMS:sqrt(Double(control)/n),p99:p99)
}

extension Studio {
    static func checkGrandview(at dest: URL, device: MTLDevice, pass: MTLRenderPassDescriptor,
                               target: MTLTexture) throws {
        let code="GRCA", fps=60, rise=159, metres=500
        let race=try RaceSession(code:code,driver:0,mode:.watch,backRow:true,itemSeed:126315,rules:.full)
        let assets=try DriveAssets.load(driver:0,course:code,rivals:true)
        let renderer=try Renderer(device:device,assets:assets)
        let layers = try (0..<2).map { _ in
            guard let buffer=device.makeBuffer(length:w*h*4,options:.storageModeShared) else {
                throw ParkContentError.invalid("Grandview depth")
            }
            return buffer
        }
        var camera=Chase.racing(race.karts[0])
        var frame=0, pairs=[RimDelta](), previous:RimFrame?
        for _ in 0..<18000 {
            let hud=race.step(1/Double(fps))
            let kart=race.karts[0]
            camera.update(1/Double(fps),pose:kart.pose)
            if !hud.finished && kart.station < (race.route.length-24*race.route.scale) { continue }
            if hud.finished {
                renderer.finishTime=Double(frame)/Double(fps)
                camera = .finishing(race,seat:0,extra:renderer.finishTime)
            }
            try autoreleasepool {
                guard let job=try renderer.render(pose:kart.pose,camera:camera,ground:assets.ground,
                                                  descriptor:pass,race:race) else {
                    throw ParkContentError.invalid("Missing Grandview frame")
                }
                job.waitUntilCompleted()
                if let error=job.error { throw error }
                guard job.status == .completed else { throw ParkContentError.invalid("Grandview GPU command") }
                guard hud.finished else { return }
                guard let shot=camera.finishShot else { throw ParkContentError.invalid("Missing finish shot") }
                let buffer=layers[frame%2]
                try renderer.readLandscapeDepth(buffer,rows:h)
                let current=RimFrame(shot,target,buffer)
                if let last=previous {
                    pairs.append(reprojection(last,current,number:frame,scale:Float(race.route.scale),
                                              width:w,height:h,metres:metres))
                }
                previous=current
                frame+=1
            }
            if frame>rise+24 { break }
        }
        guard pairs.count==rise+24 else { throw ParkContentError.invalid("Incomplete Grandview rise") }
        let series=RimSeries(width:w,height:h,fps:fps,minimumMetres:metres,riseFrames:rise,pairs:pairs)
        try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
        let encoder=JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        try encoder.encode(series).write(to:dest.appendingPathComponent("grandview-lift.json"),options:.atomic)
        // Reuse the per-pixel limits in apple/Tests/test-stability.py.
        // Check every pair so a single bad transition cannot average out.
        for sample in pairs {
            guard sample.points>=w*h/10, sample.over12<=3, sample.over32<=1, sample.p99<=30,
                  sample.rms<=6, sample.offsetRMS>sample.rms*1.2 else {
                throw ParkContentError.invalid("Unstable or missing Grandview wall at frame "+String(sample.frame))
            }
        }
        for land in [pairs.prefix(rise),pairs.suffix(24)] {
            guard let worst=land.max(by:{ $0.rms<$1.rms }) else { throw ParkContentError.invalid("No far wall") }
            print(String(format:"Grandview • %d visible pairs • worst RMS %.3f at frame %d • >12 %.3f%% • p99 %d",
                         land.count,worst.rms,worst.frame,worst.over12,worst.p99))
        }
    }
}
