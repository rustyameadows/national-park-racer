import AppKit
import Metal
import SwiftUI
import simd

/// Exercise the same input edges, contact grid, saved approach and optional
/// replay used by a visit. The movie follows game time rather than GPU speed.
@MainActor enum FreestyleVerification {
    static func run(output: URL, film: Bool) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let width = 1440, height = 900, dt = 1.0/60
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.usage = .renderTarget; spec.storageMode = .shared
        guard let device = MTLCreateSystemDefaultDevice(), let target = device.makeTexture(descriptor:spec) else {
            throw ParkContentError.invalid("Freestyle Metal target")
        }
        let assets = try DriveAssets.load(driver:0,rivals:false,exploreCode:"SKUL")
        let ground = assets.ground
        let d = try Drive(ground:ground,defaults:nil)
        let renderer = try Renderer(device:device,assets:assets)
        let state = Dashboard(trip:Trip())
        state.saveTrip = { _ in }
        state.explore = d.explore
        state.exploreCode = ground.code
        state.image = assets.map
        state.screen(.driving)
        guard let stream = renderer.territory, let atlas = state.parkAtlas else {
            throw ParkContentError.invalid("Freestyle needs the regional atlas")
        }
        stream.attach(d.explore,atlas:atlas)
        try stream.travel(d.explore.absolute)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        let movie = try film ? ReplayMovie(url:output.appendingPathComponent("Freestyle.mp4"),width:width,height:height,fps:60) : nil
        func check(_ ok:Bool,_ message:String) throws {
            if !ok { throw ParkContentError.invalid("Freestyle • "+message) }
        }
        var chase = Chase(orbit:0,elevation:0.205,distance:3.55,yaw:Float(d.pose.heading),keepOrbit:true)
        func track(_ angle:Float, distance:Float, height:Float) -> Chase {
            let p = d.pose.position
            var camera = Chase()
            let aim = p+V3(0,0.44,0)
            let axis = Float(d.pose.heading)+angle
            var eye = aim + V3(-sin(axis)*distance,height,cos(axis)*distance)
            let level = ground.elevation([Double(eye.x),Double(eye.z)])
            if level.isFinite { eye.y = max(eye.y,Float(level)+0.32) }
            camera.sight = Sight(eye:eye,direction:normalize(aim-eye),fov:0.89,showKart:true,shadowCenter:p)
            return camera
        }
        func frame(_ camera:Chase,still:String? = nil,prime:Bool = false) throws {
            guard film || still != nil else { return }
            try autoreleasepool {
                let pose = d.pose
                state.outings.score = d.freestyle.hud
                state.outings.replay = d.replay
                renderer.freestyle = state.outings.score
                state.speed = mph(abs(pose.speed)*3.6)
                state.charge = pose.charge; state.boosted = pose.boosting != 0
                let samples = (!film || prime) ? 6 : 1
                for sample in 0..<samples {
                    guard let command = try renderer.render(pose:pose,camera:camera,ground:ground,descriptor:pass,explore:d.explore)
                    else { throw ParkContentError.invalid("Skipped Freestyle frame") }
                    var hud: CGImage?
                    if sample==samples-1 {
                        let layer = Group {
                            if state.outings.replay.active {
                                ReplayHUD(state:state,outing:state.outings)
                            } else {
                                FreestyleToast(state:state,score:state.outings.score)
                            }
                        }.frame(width:CGFloat(width),height:CGFloat(height)).environment(\.colorScheme,.dark)
                        hud = ImageRenderer(content:layer).cgImage
                    }
                    command.waitUntilCompleted()
                    if let error=command.error { throw error }
                    try check(command.status == .completed,"GPU did not finish")
                    guard sample==samples-1 else { continue }
                    if let still {
                        guard let hud else { throw ParkContentError.invalid("Missing Freestyle overlay") }
                        try VisitVerification.save(target,overlay:hud,file:output.appendingPathComponent(still+".png"))
                    }
                    try movie?.append(target) { [hud] context in
                        if let hud { context.draw(hud,in:CGRect(x:0,y:0,width:width,height:height)) }
                    }
                }
            }
        }
        func input(_ i:Int,roll:Bool = false) -> PBInput {
            var actions = PBInput()
            actions.throttle = 1
            actions.jump = (72..<126).contains(i) ? 1 : 0
            if roll {
                if (134...145).contains(i) { actions.steer = 0.59 }
                if i==141 { actions.jumpPressed = 1 }
            }
            return actions
        }
        // The straight, full-charge line tested in Tests/FreestyleTests.swift.
        var crossed = false
        for i in 0..<223 {
            let pose = d.step(dt,input(i))
            if i==59 { try check(d.markRetry(),"Could not mark a moving approach") }
            chase.update(dt,pose:pose)
            var still: String?
            if i==161 { still = "01-Air" }
            if !crossed && d.freestyle.hud.notice=="Skull Rock Gap" {
                crossed = true; still = "02-Skull-Rock-Gap"
            }
            try frame(chase,still:still,prime:i==0)
        }
        try check(crossed && d.freestyle.cards.contains(where:{$0.id=="gap" && $0.unlocked}),"No named granite landing")
        let journal = d.explore.book, cards = d.freestyle.cards, live = d.pose
        try check(d.beginReplay(),"No replay")
        let end = d.replay.duration
        for i in 0..<48 {
            let t = Double(i+1)/48
            d.scrub(to:end+(2.70-end)*t*t*(3-2*t))
            try frame(chase)
        }
        try check(d.pose.airborne != 0,"Frozen jump is grounded")
        for i in 0..<69 {
            let t = Float(i)/68
            let camera = track(-0.42-1.71*t,distance:3.5-0.90*t,height:0.34-0.61*t)
            try frame(camera,still:i==55 ? "03-Freeze":nil,prime:i==0)
        }
        d.playReplay(true)
        for i in 0..<119 {
            d.replayStep(dt*0.55)
            try frame(track(-2.13+Float(i)*0.005,distance:2.6+Float(i)*0.012,height:-0.27+Float(i)*0.009))
        }
        try check(!d.replay.playing && d.pose.ticks==live.ticks && d.explore.book==journal && d.freestyle.cards==cards,
                  "Replay affected the live session")
        try check(d.retry() && d.pose.ticks==120 && d.pose.speed>0,"Retry lost the approach")
        var rolled = false, peak = 0.0
        for i in 60..<225 {
            let pose = d.step(dt,input(i,roll:true))
            peak = max(peak,abs(pose.stuntRoll))
            let turn = min(1,max(0,Float(i-108)/46))
            let shot = track(-0.46-0.76*turn,distance:3.5-0.64*turn,height:0.55-0.57*turn)
            let still = !rolled && abs(pose.stuntRoll)>2.77
            if still { rolled = true }
            try frame(shot,still:still ? "04-Barrel-Roll":nil,prime:i==60)
        }
        try check(rolled && peak>6 && d.freestyle.hud.landed>0,"Second run did not land a barrel roll")
        try movie?.finish()
        print("PASS • Real Skull Rock Gap, freeze, playback, moving retry and full barrel roll • four Metal captures")
    }
}
