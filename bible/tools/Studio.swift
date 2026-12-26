import AppKit
import SwiftUI
import MetalKit
import ImageIO
import UniformTypeIdentifiers

/// Reuse the game's Metal renderer, cameras, actors and physics. This target
/// never opens the player's app, loads a save or changes a game setting.
@MainActor @main
struct Studio {
    static let w = 3840, h = 2160
    static func main() async throws {
        let args = CommandLine.arguments
        let dest = URL(fileURLWithPath: args[1], isDirectory: true)
        guard let device = MTLCreateSystemDefaultDevice() else { throw ParkContentError.invalid("Metal") }
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.format, width: w, height: h, mipmapped: false)
        spec.storageMode = .shared
        spec.usage = .renderTarget
        guard let target = device.makeTexture(descriptor: spec) else { throw ParkContentError.invalid("Texture") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        func save(_ name: String) throws {
            var bytes = Data(count: w*h*4)
            bytes.withUnsafeMutableBytes {
                target.getBytes($0.baseAddress!, bytesPerRow: w*4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            }
            let format = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
            guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: bytes as CFData),
                  let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w*4,
                    space: space, bitmapInfo: CGBitmapInfo(rawValue: format), provider: data, decode: nil,
                    shouldInterpolate: false, intent: .defaultIntent),
                  let sink = CGImageDestinationCreateWithURL(dest.appendingPathComponent(name+".png") as CFURL,
                    UTType.png.identifier as CFString, 1, nil) else { throw ParkContentError.invalid(name) }
            CGImageDestinationAddImage(sink, image, nil)
            guard CGImageDestinationFinalize(sink) else { throw ParkContentError.invalid(name) }
            print(name)
        }
        func take(_ renderer: Renderer, _ ground: SkullRockGround, _ pose: PBPose, _ camera: Chase,
                  _ race: RaceSession? = nil, repeats: Int = 8, explore: ExploreSession? = nil) throws {
            for _ in 0 ..< repeats {
                try autoreleasepool {
                    guard let cmd = try renderer.render(pose: pose, camera: camera, ground: ground,
                        descriptor: pass, race: race, explore: explore) else { throw ParkContentError.invalid("Render") }
                    cmd.waitUntilCompleted()
                    if let error = cmd.error { throw error }
                }
            }
        }
        if args.contains("--photo-study") {
            _ = NSApplication.shared
            DeskArt.register()
            let a = try DriveAssets.load(driver: 0, rivals: false, exploreCode: "SKUL")
            let r = try Renderer(device: device, assets: a)
            let drive = try Drive(ground: a.ground, defaults: nil)
            let state = Dashboard(trip: Trip())
            state.saveTrip = { _ in }
            state.explore = drive.explore
            state.exploreCode = a.ground.code
            state.image = a.map
            state.screen(.driving)
            guard let stream = r.territory, let atlas = state.parkAtlas else { throw ParkContentError.invalid("Atlas") }
            stream.attach(drive.explore, atlas: atlas)
            try stream.travel(drive.explore.absolute)
            try stream.prepareCapture()
            let visit = VisitCamera(drive, state: state)
            let book = Fieldbook(visit: visit, folder: dest.appendingPathComponent("empty"))
            await book.load()
            for (name, page) in [("cases",Fieldbook.Page.cases),("assignments",.assignments)] {
                book.show(page)
                let view = FieldbookView(state:state,book:book).frame(width:1920,height:1080)
                    .environment(\.colorScheme,.dark).environment(\.displayScale,2.0)
                let renderer = ImageRenderer(content:view)
                renderer.scale = 2
                guard let image = renderer.cgImage, image.width == w, image.height == h,
                      let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else {
                    throw ParkContentError.invalid(name)
                }
                try data.write(to:dest.appendingPathComponent(name+".png"))
            }
            let p = drive.pose.position, yaw = Float(drive.pose.heading)
            let eye = p + V3(-sin(yaw)*6, 2.6, cos(yaw)*6)
            let aim = p + V3(0, 1.1, 0)
            let frame = Sight(eye:eye, direction:normalize(aim-eye), fov:0.91,showKart:true)
            let stamp = visit.postmark(sight: frame)
            var camera = Chase()
            for (time, name) in ["day","golden","night"].enumerated() {
                guard visit.returnToShot(stamp) else { throw ParkContentError.invalid("Revisit") }
                state.trip.time = time
                r.conditions = state.conditions
                camera.sight = visit.sight
                try stream.prepareCapture()
                try take(r,a.ground,drive.pose,camera,explore:drive.explore)
                try save(name)
                try visit.postmark().save(beside: dest.appendingPathComponent(name+".png"))
                visit.returnFromFlight()
            }
            let shots = try FieldPhoto.album(in:dest,park:visit.fieldPark)
            let jobs = PhotoAssignment.evaluate(shots,atlas:atlas)
            guard shots.count == 3, jobs.contains(where: { $0.id=="again" && $0.matches.count==2 }) else {
                throw ParkContentError.invalid("Same frame, different light")
            }
            print("Matched photos at "+stamp.place)
            return
        }
        if args.contains("--tricks") {
            _ = NSApplication.shared
            DeskArt.register()
            for move in ["salute","roll","short","flip"] {
                try autoreleasepool {
                    let a = try DriveAssets.load(driver: 0, rivals: false, exploreCode: "SKUL")
                    let r = try Renderer(device: device, assets: a)
                    let d = try Drive(ground: a.ground, defaults: nil)
                    let state = Dashboard(trip:Trip())
                    state.saveTrip = { _ in }
                    state.explore = d.explore
                    state.exploreCode = a.ground.code
                    state.image = a.map
                    state.screen(.driving)
                    guard let stream = r.territory, let atlas = state.parkAtlas else { throw ParkContentError.invalid("Atlas") }
                    stream.attach(d.explore,atlas:atlas)
                    try stream.travel(d.explore.absolute)
                    if move == "flip" {
                        guard d.explore.visitStop(14) else { throw ParkContentError.invalid("West Entrance") }
                        try stream.travel(d.explore.absolute)
                    }
                    try stream.prepareCapture()
                    let helper = ReplayCapture()
                    var peak = 0.0, captured = false
                    for i in 0..<268 {
                        var action = PBInput()
                        action.throttle = 1
                        action.jump = (72..<126).contains(i) ? 1 : 0
                        if move == "short", i >= 111 && i <= 129 { action.boost = 1 }
                        if move == "roll", i >= 134 && i <= 145 { action.steer = 0.59 }
                        if move == "flip" {
                            action.jump = (8..<65).contains(i) ? 1 : 0
                            action.boost = 1
                            if i == 86 { action.jumpPressed = 1 }
                        } else if i == 141 { action.jumpPressed = 1 }
                        let pose = d.step(1/60,action)
                        let angle = max(abs(pose.stuntRoll),abs(pose.stuntFlip))
                        peak = max(peak,angle)
                        let landed = d.freestyle.hud.landed > 0
                        let inAir = !captured && (angle > 2.48 || (move == "salute" && i == 160))
                        guard landed || inAir else { continue }
                        captured = true
                        let side: Float = move == "roll" ? 2.73 : (move == "salute" ? 2.33 : 1.88)
                        let p = pose.position, yaw = Float(pose.heading) + (landed && move != "short" ? -0.41 : side)
                        let eye = p + V3(-sin(yaw)*3.15, landed ? 1.25 : 0.62, cos(yaw)*3.15)
                        var camera = Chase()
                        camera.sight = Sight(eye:eye, direction:normalize(p+V3(0,0.56,0)-eye),
                                             fov:0.89,showKart:true,shadowCenter:p)
                        let score = d.freestyle.hud
                        state.outings.score = score
                        state.outings.replay = d.replay
                        r.freestyle = score
                        state.speed = mph(abs(pose.speed)*3.6)
                        state.charge = pose.charge
                        state.boosted = pose.boosting != 0
                        try take(r,a.ground,pose,camera,explore:d.explore)
                        let name = move + (landed ? "-land" : "-air")
                        guard let hud = helper.overlay(FreestyleToast(state:state,score:score)) else {
                            throw ParkContentError.invalid(name)
                        }
                        try VisitVerification.save(target,overlay:hud,file:dest.appendingPathComponent(name+".png"))
                        print(name, score.label, score.notice, score.score)
                        if landed { break }
                    }
                    let expected = move == "roll" ? "Barrel roll" : (move == "flip" ? "Backflip" : "Salute")
                    guard captured, d.freestyle.hud.landed>0, d.freestyle.hud.label.hasPrefix(expected),
                          move == "salute" || move == "short" || peak>6 else { throw ParkContentError.invalid(move) }
                }
            }
            return
        }
        if args.contains("--course") {
            for code in ["JOTR", "BRCA", "YOSE", "ACAD", "MORA"] {
                try autoreleasepool {
                    let a = try DriveAssets.load(driver: 0, course: code)
                    let r = try Renderer(device: device, assets: a)
                    let race = try RaceSession(code: code, driver: 0, mode: .watch, backRow: false, itemSeed: 1, rules: .full)
                    var camera = Chase.racing(race.karts[0])
                    for frame in 1...720 {
                        race.step(1.0 / 60)
                        camera.update(1.0 / 60, pose: race.karts[0].pose)
                        guard [1, 314, 435, 720].contains(frame) else { continue }
                        for (angle, yaw) in [Float(2.88), -2.46].enumerated() {
                            camera.orbit = yaw
                            camera.elevation = 0.10
                            camera.distance = angle == 0 ? 4.45 : 5.6
                            try take(r, a.ground, race.karts[0].pose, camera, race)
                            try save("\(code)-\(frame)-\(angle)")
                        }
                    }
                }
            }
            return
        }
        let selected = args.dropFirst(2).compactMap { Int($0) }
        for id in selected.isEmpty ? Array(0..<12) : selected {
            try autoreleasepool {
                let a = try DriveAssets.load(driver: id, rivals: false)
                let r = try Renderer(device: device, assets: a)
                let drive = try Drive(ground: a.ground, defaults: nil)
                r.studio = true
                var camera = Chase(), rig = StudioRig()
                rig.clean = true
                let prefix = ParkGeometry.driverNames[id].lowercased()
                var pose = drive.pose
                if args.contains("--gestures") {
                    let movie = try ReplayMovie(url: dest.appendingPathComponent(prefix+".mp4"),
                                                width: w, height: h, fps: 30, bitRate: 40_000_000)
                    rig.performing = true
                    rig.frame(0, driver: id)
                    rig.apply(to: &camera, pose: pose, aspect: Float(w)/Float(h))
                    r.setupStudio(side: rig.side, empty: false)
                    for cue in [ActingCue.pass, ActingCue.win] {
                        r.studioCue = cue.rawValue
                        try take(r, a.ground, pose, camera)
                        for _ in 0..<48 {
                            pose.ticks += 4
                            try take(r, a.ground, pose, camera, repeats: 1)
                            try movie.append(target)
                        }
                    }
                    try movie.finish()
                    return
                }
                for (label, angle, detail) in [("hero",0,0), ("face",0,1), ("front",1,0), ("side",2,0),
                                               ("rear",4,0), ("cab",0,3), ("wheel",0,2), ("badge",0,5)] {
                    rig.angle = angle
                    rig.frame(detail, driver: id)
                    rig.apply(to: &camera, pose: pose, aspect: Float(w)/Float(h))
                    r.setupStudio(side: rig.side, empty: rig.emptyCockpit)
                    try take(r, a.ground, pose, camera)
                    try save(prefix+"-"+label)
                }
                rig.angle = 0
                rig.performing = true
                rig.frame(0, driver: id)
                rig.apply(to: &camera, pose: pose, aspect: Float(w)/Float(h))
                r.setupStudio(side: rig.side, empty: false)
                for (label, cue) in [("pass", ActingCue.pass), ("win", .win)] {
                    r.studioCue = cue.rawValue
                    for _ in 0...7 {
                        pose.ticks += 6
                        try take(r, a.ground, pose, camera, repeats: 1)
                    }
                    try take(r, a.ground, pose, camera)
                    try save(prefix+"-"+label)
                }
            }
        }
    }
}
