import AppKit
import Metal
import SwiftUI
import simd

/// The trailer uses the live fixed-step solver, camera, driver rig, passport
/// and HUD. The editorial captions are only composited in this capture mode.
@MainActor enum FreestyleTrailer {
    static let width = 1920, height = 1080
    enum Display { case clean, score, tape, book }

    static func capture(output:URL,proof:Bool) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let device = MTLCreateSystemDefaultDevice(), let target = device.makeTexture(descriptor:spec) else {
            throw ParkContentError.invalid("Freestyle trailer • Metal target")
        }
        let assets = try DriveAssets.load(driver:0,rivals:false,exploreCode:"SKUL")
        let ground = assets.ground
        let car = try Drive(ground:ground,defaults:nil)
        let renderer = try Renderer(device:device,assets:assets)
        let state = Dashboard(trip:Trip())
        state.saveTrip = { _ in }
        state.explore = car.explore
        state.exploreCode = ground.code
        state.image = assets.map
        state.screen(.driving)
        guard let stream = renderer.territory, let atlas = state.parkAtlas else {
            throw ParkContentError.invalid("Freestyle trailer • atlas")
        }
        stream.attach(car.explore,atlas:atlas)
        try stream.travel(car.explore.absolute)
        let start = car.explore.position, bearing = car.pose.heading
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        let movie = try proof ? nil : ReplayMovie(url:output.appendingPathComponent("Freestyle-picture.mp4"),
                        width:width,height:height,fps:60,bitRate:34_000_000)
        func check(_ valid:Bool,_ message:String) throws {
            guard valid else { throw ParkContentError.invalid("Freestyle trailer • "+message) }
        }
        var events = [String]()
        func log(_ frame:Int,_ text:String) {
            let line = String(format:"%04d %.3f ",frame,Double(frame)/60)+text
            events.append(line)
            print(line)
        }
        func smooth(_ n:Int,_ lo:Int,_ hi:Int) -> Float {
            let t = max(0,min(1,Float(n-lo)/Float(hi-lo)))
            return t*t*(3-2*t)
        }
        func rig(_ angle:Float,_ distance:Float,_ altitude:Float,_ offset:Float = 0,_ fov:Float = 0.78) -> Chase {
            let p = car.pose.position
            let center = p + V3(0,0.46,0)
            let axis = Float(car.pose.heading) + angle
            var eye = center + V3(-sin(axis)*distance,altitude,cos(axis)*distance)
            let floor = ground.elevation([Double(eye.x),Double(eye.z)])
            if floor.isFinite { eye.y = max(eye.y,Float(floor)+0.24) }
            let right = normalize(cross(center-eye,V3(0,1,0)))
            let target = center-right*offset*distance
            var camera = Chase()
            camera.sight = Sight(eye:eye,direction:normalize(target-eye),fov:fov,showKart:true,shadowCenter:p)
            return camera
        }
        // This is a real input script. In particular, release and second tap
        // are independent edges. No score, award, pose or progress is injected.
        enum Route { case skull, belle, west, retry }
        var moves = 0
        func drive(_ route:Route,_ ticks:Int,_ frame:Int) {
            for _ in 0..<ticks {
                let i = Int(car.pose.ticks)
                let before = car.freestyle.hud
                var a = PBInput()
                a.throttle = 1
                if route == .skull {
                    a.jump = (144..<252).contains(i) ? 1:0
                    if i == 282 { a.jumpPressed = 1 }
                    if i > 404 { a.throttle = 0; a.brake = i<456 ? 0.72:0 }
                } else {
                    let part = i%310
                    a.jump = (16..<130).contains(part) ? 1:0
                    if route == .west || route == .retry { a.boost = 1 }
                    if part == 172 { a.jumpPressed = 1 }
                    if (route == .belle || route == .retry) && (144..<192).contains(part) { a.steer = 0.8 }
                }
                let p = car.step(1/120,a), score = car.freestyle.hud
                if before.label != score.label || before.score != score.score || before.discovered != score.discovered {
                    log(frame,"\(score.label) • \(score.score) ×\(score.multiplier) • \(score.notice) • stamps \(score.discovered)")
                }
                if abs(p.stuntRoll)>6 { moves |= 1 }
                if abs(p.stuntFlip)>6 { moves |= 2 }
            }
        }
        let keyframes:Set<Int> = [0,30,72,113,160,208,238,264,332,360,390,422,460,494,510,521,534,547,558,574,594,620,643,666,682,703,
            742,789,817,844,884,915,955,992,1041,1082,1128,1160,1206,1231,1280,1321,1370,1397,1424,1458,
            1496,1530,1590,1660,1715,1780,1812,1857,1901,1926,1953,2006,2036,2064,2132,2190,2252,2292,2340,2383]
        let cuts:Set<Int> = [0,240,382,509,720,780,929,1020,1085,1200,1440,1512,1800,1860,2040,2280]
        var lastStamp = -1
        var passport:CGImage?
        var replayEnd = 0.0
        var chase = Chase(orbit:0,elevation:0.2,distance:3.6,yaw:Float(bearing),keepOrbit:true)
        for f in 0..<2400 {
            var camera = Chase(), display = Display.score
            switch f {
            case 0..<240:
                if f == 0 {
                    renderer.conditions = Conditions(time:1,weather:0,code:"JOTR")
                    drive(.skull,276,f)
                }
                if f < 92 || f >= 228 { drive(.skull,1,f) }
                let t = smooth(f,0,240)
                camera = rig(-1.78-1.84*t,2.60+0.34*t,-0.22+0.65*t,0.31,0.73)
                display = .clean
            case 240..<720:
                let n = f-240
                if n == 0 {
                    try check(car.relocate(start,heading:bearing),"start")
                    renderer.conditions = Conditions()
                }
                drive(.skull,n<120 ? 2:1,f)
                chase.update(n<120 ? 1/60:1/120,pose:car.pose)
                if f<382 { camera = chase }
                else if f<509 {
                    let t = smooth(f,378,515)
                    camera = rig(-2.22-1.10*t,2.12+0.65*t,-0.05+0.45*t,0,0.76)
                } else {
                    // Stay on the open side of the boulder. Sweep the boom against
                    // the contact mesh as in the playable chase camera.
                    let t = smooth(f,506,720)
                    camera = Chase(orbit:0.36-0.84*t,elevation:0.45+0.35*t,distance:3.35+1.24*t,
                                   yaw:Float(bearing),keepOrbit:true)
                }
                if f == 576 {
                    try check(car.freestyle.cards.contains { $0.id=="gap" && $0.unlocked } && car.bank(),"Skull Rock Gap and bank")
                    log(f,"Bank • \(car.freestyle.hud.best)")
                }
            case 720..<1020:
                let n = f-720
                if n==0 {
                    try check(car.explore.visitStop(21),"Belle")
                    renderer.conditions = Conditions(time:1,weather:0,code:"JOTR")
                }
                drive(.belle,n<60 || n>=248 ? 2:1,f)
                if f<780 { camera = rig(0.38,3.80,0.65) }
                else if f<929 {
                    let t = smooth(n,60,209)
                    camera = rig(-0.57-0.68*t,3.17-0.42*t,0.15-0.32*t)
                } else { camera = rig(-1.25-0.7*smooth(n,209,300),3.8,0.65) }
            case 1020..<1440:
                let n = f-1020
                if n == 0 {
                    try check(moves & 1 != 0 && car.freestyle.cards.contains { $0.id=="belle" && $0.unlocked },"Belle Barrel")
                    try check(car.explore.visitStop(14),"West Entrance")
                    renderer.conditions = Conditions()
                }
                drive(.west,(65..<185).contains(n) ? 1:2,f)
                if n==29 { try check(car.markRetry(),"mark") }
                if n<65 { camera = rig(0.12,3.85,0.84) }
                else if n<180 {
                    let t = smooth(n,65,180)
                    camera = rig(-1.40-0.64*t,3.42-0.45*t,0.25-0.43*t)
                } else {
                    let t = smooth(n,180,420)
                    camera = rig(-0.34+0.55*t,4.53-0.74*t,1.13-0.32*t)
                }
                if n==362 {
                    try check(moves & 2 != 0 && car.freestyle.hud.multiplier>=3 && car.bank(),"bank a linked backflip")
                    log(f,"Bank • \(car.freestyle.hud.best)")
                }
            case 1440..<1800:
                let n = f-1440
                if n==0 {
                    try check(car.beginReplay(),"begin replay")
                    replayEnd = car.replay.duration
                }
                if n<72 {
                    car.scrub(to:replayEnd+(1.82-replayEnd)*Double(smooth(n,0,71)))
                    camera = rig(0.21,3.79,0.81)
                } else {
                    if n==72 { try check(abs(car.pose.stuntFlip)>1.4,"freeze the inversion") }
                    if n==258 { car.playReplay(true) }
                    if n>=258 { car.replayStep(1/120) }
                    let t = smooth(n,50,315)
                    camera = rig(-0.80-3.65*t,2.68+0.71*t,0.18+0.59*t)
                }
                display = .tape
                state.message = n<150 ? "Hold [ to rewind   ·   Or open Replay in Explore activities" : ""
            case 1800..<2040:
                let n = f-1800
                if n==0 { try check(car.retry() && car.pose.ticks==60 && car.pose.speed>0,"moving retry") }
                drive(.retry,(60..<168).contains(n) ? 1:2,f)
                if n<60 { camera = rig(0.15,3.22,0.63) }
                else {
                    let t = smooth(n,60,240)
                    camera = rig(0.22+1.21*t,3.21+0.5*t,0.63-0.57*t)
                }
            case 2040..<2280:
                if f==2040 {
                    try check(car.freestyle.hud.landed>0 && car.freestyle.hud.best>0,"retry landing and saved best")
                    state.outings.cards = car.freestyle.cards
                    state.outings.panel = .passport
                }
                state.outings.stamp = f<2160 ? 3:14
                display = .book
            default:
                if f==2280 {
                    state.outings.panel = nil
                    renderer.conditions = Conditions(time:1,weather:0,code:"JOTR")
                    try check(car.explore.visitStop(21),"final shot")
                    drive(.belle,145,f)
                }
                drive(.belle,1,f)
                camera = rig(-1.75-0.90*smooth(f,2280,2400),3.09,0.12,0.31)
                display = .clean
            }
            if proof && !keyframes.contains(f) { continue }
            try autoreleasepool {
                let pose = car.pose
                state.outings.score = car.freestyle.hud
                state.outings.replay = car.replay
                renderer.freestyle = state.outings.score
                if proof || cuts.contains(f) { renderer.resetSampling(phase:0) }
                if display != .book {
                    let samples = proof || cuts.contains(f) ? 5:1
                    for _ in 0..<samples {
                        guard let command = try renderer.render(pose:pose,camera:camera,ground:ground,descriptor:pass,explore:car.explore) else {
                            throw ParkContentError.invalid("Skipped frame \(f)")
                        }
                        command.waitUntilCompleted()
                        if let error = command.error { throw error }
                    }
                }
                let overlay:CGImage?
                if display == .book && lastStamp == state.outings.stamp {
                    overlay = passport
                } else {
                    let layer = TrailerOverlay(state:state,frame:f,display:display)
                        .frame(width:CGFloat(width),height:CGFloat(height)).environment(\.colorScheme,.dark)
                    overlay = ImageRenderer(content:layer).cgImage
                    if display == .book { passport = overlay; lastStamp = state.outings.stamp }
                }
                if keyframes.contains(f) { try save(target,overlay:overlay,file:output.appendingPathComponent(String(format:"cut-%04d.png",f))) }
                try movie?.append(target) { context in
                    if let overlay { context.draw(overlay,in:CGRect(x:0,y:0,width:width,height:height)) }
                }
            }
        }
        try movie?.finish()
        try events.joined(separator:"\n").write(to:output.appendingPathComponent("events.txt"),atomically:true,encoding:.utf8)
        print("PASS • Freestyle • Skull Rock, Belle, West Entrance, bank, freeze, retry and passport")
    }

    private static func save(_ target:MTLTexture,overlay:CGImage?,file:URL) throws {
        let flags = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:space,bitmapInfo:flags),
              let data = c.data else { throw ParkContentError.invalid("Trailer capture") }
        target.getBytes(data,bytesPerRow:c.bytesPerRow,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
        if let overlay { c.draw(overlay,in:CGRect(x:0,y:0,width:width,height:height)) }
        guard let image=c.makeImage(), let bytes=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else {
            throw ParkContentError.invalid("Missing trailer frame")
        }
        try bytes.write(to:file)
    }
}

private struct TrailerOverlay: View {
    let state: Dashboard
    let frame: Int
    let display: FreestyleTrailer.Display
    private let ink = Color(red:0.023,green:0.126,blue:0.109)
    private let gold = Color(red:1,green:0.787,blue:0.188)
    private let cream = Color(red:1,green:0.974,blue:0.854)

    private struct Tip {
        let start:Int, end:Int
        let action:String, keys:String, pad:String
        init(_ start:Int,_ end:Int,_ action:String,_ keys:String,_ pad:String) {
            self.start=start; self.end=end; self.action=action; self.keys=keys; self.pad=pad
        }
    }
    private static let tips = [
        Tip(240,379,"Hold, then release to jump","SPACE","Either bumper"),
        Tip(382,509,"Tap again in the air to salute","SPACE","Either bumper"),
        Tip(512,720,"Bank the line","K","Or let the timer run out"),
        Tip(720,927,"Steer and tap in the air","A / D  +  SPACE","Stick + bumper"),
        Tip(930,1020,"Land a barrel roll at Belle","","Earn a stamp"),
        Tip(1020,1244,"Boost, jump, then tap again","SHIFT  +  SPACE","Keep steering neutral"),
        Tip(1248,1381,"Link moves before time runs out","","Each link raises the multiplier"),
        Tip(1382,1440,"Bank it","K",""),
        Tip(1800,1938,"Retry the same approach","]","LB in replay"),
        Tip(1941,2040,"Take a different line","","Your best stays saved")
    ]
    private func ease(_ f:Int,_ duration:Int = 12) -> Double {
        let x = min(1,max(0,Double(f)/Double(duration)))
        return 1-(1-x)*(1-x)*(1-x)
    }
    private func black(_ size:CGFloat) -> Font { .custom("Lato-Black",fixedSize:size) }
    private func italic(_ size:CGFloat) -> Font { .custom("Lato-HeavyItalic",fixedSize:size) }
    var body: some View {
        ZStack {
            if display == .book {
                OutingMenu(state:state,outing:state.outings)
            } else if display == .tape {
                ReplayHUD(state:state,outing:state.outings)
            } else if display == .clean {
                lockup
            } else {
                FreestyleToast(state:state,score:state.outings.score)
                if let tip = Self.tips.first(where:{ ($0.start..<$0.end).contains(frame) }) {
                    caption(tip)
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    private var lockup: some View {
        let end = frame>=2280
        let age = end ? frame-2280:frame
        let visible = min(ease(age,15),ease((end ? 2400:240)-frame,11))
        return ZStack(alignment:.leading) {
            LinearGradient(stops:[.init(color:ink.opacity(0.88),location:0),.init(color:ink.opacity(0.57),location:0.39),
                                  .init(color:ink.opacity(0),location:0.70)],startPoint:.leading,endPoint:.trailing)
            VStack(alignment:.leading,spacing:12) {
                HStack(spacing:17) {
                    Image(systemName:"mountain.2.fill").font(.system(size:42,weight:.bold))
                    Text(end ? "FREESTYLE":"PARKBOUND").tracking(6).font(black(34))
                }.foregroundStyle(gold)
                Text(end ? "PARKBOUND":"FREESTYLE").font(italic(end ? 127:150)).tracking(-5)
                    .foregroundStyle(cream).shadow(color:ink.opacity(0.84),radius:0,x:0,y:8)
                HStack(spacing:18) {
                    Rectangle().fill(gold).frame(width:68,height:6)
                    Text(end ? "E   Explore   /   Skull Rock" : "Joshua Tree National Park").font(black(34)).foregroundStyle(cream)
                }.padding(.top,16)
            }.fixedSize().rotationEffect(.degrees(-4),anchor:.leading)
                .offset(x:113-32*(1-visible),y:32).opacity(visible)
            if end { ink.opacity(1-ease(2400-frame,15)) }
        }
    }

    private func caption(_ t:Tip) -> some View {
        let reveal = ease(frame-t.start)
        let alpha = min(reveal,ease(t.end-frame,8))
        return ZStack(alignment:.bottomLeading) {
            LinearGradient(colors:[.clear,ink.opacity(0.85)],startPoint:UnitPoint(x:0.5,y:0.66),endPoint:.bottom)
                .opacity(alpha)
            VStack(alignment:.leading,spacing:13) {
                HStack(spacing:16) {
                    if !t.keys.isEmpty {
                        Text(t.keys).font(black(25)).tracking(1.2).foregroundStyle(ink).padding(.horizontal,16)
                            .frame(height:46).background(gold,in:RoundedRectangle(cornerRadius:9))
                    } else {
                        Rectangle().fill(gold).frame(width:54,height:5)
                    }
                    Text(t.pad).font(black(27)).foregroundStyle(cream)
                }
                Text(t.action).font(italic(56)).foregroundStyle(cream)
            }.shadow(color:.black.opacity(0.3),radius:5,y:3)
                .padding(.leading,88).padding(.bottom,68).offset(y:16*(1-reveal)).opacity(alpha)
        }
    }
}
