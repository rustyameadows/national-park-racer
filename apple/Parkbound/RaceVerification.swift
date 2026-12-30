import AppKit
import CoreGraphics
import simd
import Foundation
import ImageIO
import MetalKit
import UniformTypeIdentifiers

/// Runs the same race, camera and Metal passes as Watch, without a window.
/// GPU times cover completed command buffers, excluding PNG readback and I/O.
@MainActor
enum RaceVerification {
    private static let dimensions = ReplayCapture(allowRetina: true)
    private struct Report: Encodable {
        var code: String
        var driver: String
        var loadSeconds: Double
        var station: Double
        var speed: Double
        var changedFraction: Double
        var gpuMilliseconds: [Double]
        var usedBadge: String?
    }

    static func run(output: URL) throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw ParkContentError.invalid("No Metal device") }
        let flags = CommandLine.arguments
        let courses:[String]
        if let i=flags.firstIndex(of:"--course"), flags.indices.contains(i+1), RaceLandscape.allCodes.contains(flags[i+1]) {
            courses=[flags[i+1]]
        } else if let trip=DesertDistrict.reviewTrip(flags) {
            courses=trip.races
        } else if flags.contains("--stages") || flags.contains("--stage-tour") {
            courses=RaceRoute.stages
        } else { courses=flags.contains("--all-courses") ? RaceLandscape.allCodes : ["JOTR","YOSE","OLYM"] }
        let profile = flags.contains("--profile")
        let width = dimensions.width, height = dimensions.height
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.format,
            width: width, height: height, mipmapped: false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let target = device.makeTexture(descriptor: spec) else {
            throw ParkContentError.invalid("Could not allocate race capture texture")
        }
        print("Metal • \(device.name) • \(width) × \(height) • \(courses.count) Watch races")
        if flags.contains("--ferry-smoke") { try crossing(device,target,output); return }
        if flags.contains("--fold-sightline") {
            try fold(device,target,output)
            return
        }
        if flags.contains("--stage-tour") || flags.contains("--sunset") {
            if flags.contains("--sunset") {
                guard [1280,1920,3840].contains(width), width*9 == height*16 else {
                    throw ParkContentError.invalid("Use --720p, --1080p or --4k with --sunset")
                }
            } else if width != 3840 || height != 2160 { throw ParkContentError.invalid("Stage review requires --4k") }
            _ = NSApplication.shared
            DeskArt.register()
            for code in courses {
                try autoreleasepool { try tour(code,device:device,target:target,output:output) }
            }
            print(flags.contains("--sunset") ? "PASS • live lights, driving, pause and map HUD" : "PASS • every selected race section, pins, maps and finishes")
            return
        }
        if flags.contains("--stability") {
            var results=[Stability]()
            for code in courses {
                try autoreleasepool {
                    results += try stability(code,device:device,target:target,output:output)
                }
            }
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted,.sortedKeys]
            try enc.encode(results).write(to:output.appendingPathComponent("stability.json"))
            return
        }
        var reports = [Report]()
        for code in courses {
            // A course owns a large set of meshes and textures. Drain all GPU
            // work and release that course before loading the next one.
            let report = try autoreleasepool {
                try replay(code, device: device, target: target, output: output, profile: profile)
            }
            reports.append(report)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(reports).write(to: output.appendingPathComponent("race-smoke.json"), options: .atomic)
        }
        let captures = reports.count * 2 + reports.filter { $0.usedBadge != nil }.count * 3
        print("PASS • \(reports.count) Watch races • \(captures) verified captures")
    }

    private static func crossing(_ device:MTLDevice,_ target:MTLTexture,_ output:URL) throws {
        let code="EBEY"
        for other:Int? in [nil,5] {
            let assets=try DriveAssets.load(driver:1,course:code,rivals:true,secondDriver:other)
            let session=try RaceSession(code:code,driver:1,secondDriver:other)
            let renderer=try Renderer(device:device,assets:assets,secondDriver:other,highDetail:dimensions.highDetail)
            guard let line=renderer.ridge?.sailing else { throw ParkContentError.invalid("Missing ferry track") }
            let pass=MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture=target
            let kart=session.karts[0],camera=Chase.racing(kart)
            let dashboard=Dashboard(trip:Trip())
            dashboard.saveTrip={ _ in }
            dashboard.passage=line
            dashboard.trip.course=Course.all.firstIndex(where:{ $0.code==code })!
            dashboard.splitSetup=session.isSplit
            dashboard.screen(.finish,3)
            dashboard.input(.accept)
            guard dashboard.mode == .crossing else { throw ParkContentError.invalid("Missing boarding action") }
            var ride=FerryRide(path:line,next:0)
            let prefix=other==nil ? "Solo":"Pair"
            let moments:[Double]=other==nil ? [0,5.5,10.9,11,17,22.9,23,30,36.9,37,43,48.9,49,54,59.99]:[0,5.5,10.9,49,59.99]
            for (i,t) in moments.enumerated() {
                try autoreleasepool {
                    ride.elapsed=t
                    let view=ride.view(scale:Float(session.route.scale),two:session.isSplit)
                    guard let cmd=try renderer.render(pose:kart.pose,camera:camera,ground:assets.ground,
                              descriptor:pass,race:session,ferry:view) else { throw ParkContentError.invalid("No ferry pass") }
                    cmd.waitUntilCompleted()
                    guard cmd.status == .completed else { throw ParkContentError.invalid("Ferry GPU failure") }
                    let name=String(format:"%@-%02d",prefix,i)
                    _=try capture(target,output:output,name:name)
                    if i==0 || i==5 || i==moments.count-1 {
                        guard let overlay=dimensions.overlay(Overlay(state:dashboard)) else {
                            throw ParkContentError.invalid("Missing boarding overlay")
                        }
                        try VisitVerification.save(target,overlay:overlay,file:output.appendingPathComponent(name+"-HUD.png"))
                    }
                    print(name,t,ride.shot.metres,ride.shot.angle)
                }
            }
        }
    }

    private static func replay(_ code: String, device: MTLDevice, target: MTLTexture,
                               output: URL, profile: Bool) throws -> Report {
        let driver = (RaceLandscape.codes.firstIndex(of: code) ?? 0) % 12
        let name = ParkGeometry.driverNames[driver]
        let begin = ProcessInfo.processInfo.systemUptime
        let assets = try DriveAssets.load(driver: driver, course: code, rivals: true)
        let race = try RaceSession(code: code, driver: driver, mode: .watch, backRow: true, itemSeed: 1, rules: .full)
        guard race.karts.count == 12, race.karts[0].driver == driver,
              assets.race?.code == code, assets.actor == driver, assets.opponents.count == 11,
              Set(race.karts.dropFirst().map(\.driver)) == Set(assets.opponents.keys)
        else { throw ParkContentError.invalid("Incomplete race grid at \(code)") }
        let renderer = try Renderer(device: device, assets: assets, highDetail: dimensions.highDetail)
        if profile && CommandLine.arguments.contains("--gpu-phases") {
            renderer.timings=try PassTimings(device:device)
        }
        if CommandLine.arguments.contains("--local-forecast") {
            let conditions = Conditions(time:0,weather:1,code:code)
            renderer.conditions = conditions
            let w = conditions.uniforms
            race.setWeather(damp:Double(w.x),frost:Double(w.y),grit:Double(w.z))
        }
        let loadSeconds = ProcessInfo.processInfo.systemUptime - begin
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        var camera = Chase.racing(race.karts[0])
        var times = [Double]()
        func draw(measure: Bool) throws {
            try autoreleasepool {
                guard let command = try renderer.render(pose: race.karts[0].pose, camera: camera,
                    ground: assets.ground, descriptor: pass, race: race)
                else { throw ParkContentError.invalid("Skipped \(code) race frame") }
                command.waitUntilCompleted()
                if let error = command.error { throw error }
                guard command.status == .completed else { throw ParkContentError.invalid("Unfinished race frame") }
                try renderer.timings?.finish(measure:measure)
                if measure {
                    let start = command.gpuStartTime, end = command.gpuEndTime
                    guard start > 0, end > start, end.isFinite else {
                        throw ParkContentError.invalid("Missing Metal timestamps at \(code)")
                    }
                    times.append((end - start) * 1000)
                }
            }
        }

        // Resolve a full jitter cycle before the first grid capture. Every
        // motion sample advances exactly one simulation step, including the
        // warm-up frames before the optional two-second timing interval.
        for _ in 0..<8 { try draw(measure: false) }
        let grid = try capture(target, output: output, name: code + "-grid")
        let start = race.karts[0].station
        for frame in 0..<411 {
            race.step(1.0 / 60)
            camera.update(1.0 / 60, pose: race.karts[0].pose)
            if (profile && frame >= 283) || frame >= 403 {
                try draw(measure: profile && frame >= 291)
            }
        }
        let kart = race.karts[0]
        guard kart.speed > 5, kart.station > start + 20, race.hud.elapsed > 3,
              race.hud.watching, !profile || times.count == 120 else {
            throw ParkContentError.invalid("Watch replay did not advance at \(code)")
        }
        let motion = try capture(target, output: output, name: code + "-motion")
        let changed = zip(grid, motion).reduce(0) { $0 + (abs(Int($1.0) - Int($1.1)) > 14 ? 1 : 0) }
        let fraction = Double(changed) / Double(grid.count)
        guard fraction > 0.12 else { throw ParkContentError.invalid("Stale motion capture at \(code)") }
        print(String(format: "%@ • %@ • load %.2f s • %.1f m • %.1f%% of samples changed",
                     code, name, loadSeconds, kart.station - start, fraction * 100))
        if profile {
            try renderer.timings?.report(code)
            let sorted = times.sorted()
            let p = [50, 95, 99].map { sorted[(sorted.count * $0 + 99) / 100 - 1] }
            print(String(format: "%@ • %d sequential offscreen frames • GPU p50 %.2f, p95 %.2f, p99 %.2f ms",
                         code, times.count, p[0], p[1], p[2]))
        }
        var usedBadge: String?
        if code == "JOTR" {
            // Watch has to reach the row, win a lane, reveal the driver's award
            // and activate that exact power. No pickups or effects are injected.
            guard let row = race.pickups.first?.station else {
                throw ParkContentError.invalid("Missing Hidden Valley supply row")
            }
            var pins = false, revealed = false
            var prize: RaceItem?
            for _ in 0..<1300 {
                race.step(1.0 / 60)
                let hero = race.karts[0]
                camera.update(1.0 / 60, pose: hero.pose)
                let distance = row - hero.station
                if !pins && distance < 20 && distance > 0 {
                    try draw(measure: false)
                    if distance <= 12 && race.pickups.prefix(4).contains(where: { $0.ready }) {
                        _ = try capture(target, output: output, name: code + "-pins")
                        pins = true
                    }
                }
                if !revealed, let caught = race.pickups.first(where: {
                    $0.owner == driver && $0.age < 0.25 && $0.award != nil
                }) {
                    guard race.hud.pickups > 0, race.hud.item == caught.award else {
                        throw ParkContentError.invalid("Award did not reach the player's item slot")
                    }
                    try draw(measure: false)
                    if caught.age >= 0.13 {
                        _ = try capture(target, output: output, name: code + "-catch")
                        prize = caught.award
                        revealed = true
                    }
                }
                if revealed, let prize, let effect = race.effects.first(where: {
                    $0.owner == driver && $0.kind == prize && !$0.trail
                }) {
                    try draw(measure: false)
                    if effect.age >= 0.20 && effect.age < effect.duration {
                        guard race.hud.uses > 0 && race.hud.item == nil else {
                            throw ParkContentError.invalid("Race effect without a spent pickup")
                        }
                        _ = try capture(target, output: output, name: code + "-power")
                        usedBadge = prize.name
                        break
                    }
                }
            }
            guard pins, revealed, let usedBadge else {
                throw ParkContentError.invalid("Hidden Valley pickup or use did not occur")
            }
            print("PASS • \(name) collected and activated \(usedBadge) in Hidden Valley")
        }
        return Report(code: code, driver: name, loadSeconds: loadSeconds, station: kart.station,
                      speed: kart.speed, changedFraction: fraction, gpuMilliseconds: times, usedBadge: usedBadge)
    }

    /// A clear, a clipped surface, a flat gradient, or an unchanged previous
    /// frame should fail even when the command buffer itself succeeded.
    private static func capture(_ texture: MTLTexture, output: URL, name: String) throws -> [UInt8] {
        let w = texture.width, h = texture.height
        var bytes = Data(count: w * h * 4)
        bytes.withUnsafeMutableBytes { raw in
            texture.getBytes(raw.baseAddress!, bytesPerRow: w * 4,
                             from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        var samples = [UInt8]()
        samples.reserveCapacity((w / 5 + 1) * (h / 5 + 1))
        var histogram = [Int](repeating: 0, count: 256)
        var below = 0, edges = 0
        bytes.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            for y in stride(from: 0, to: h, by: 5) {
                var previous: Int?
                for x in stride(from: 0, to: w, by: 5) {
                    let i = (y * w + x) * 4
                    let luminance = (2 * Int(b[i]) + 7 * Int(b[i + 1]) + 3 * Int(b[i + 2])) / 12
                    samples.append(UInt8(luminance))
                    histogram[luminance] += 1
                    if y >= h / 2, let previous {
                        below += 1
                        if abs(luminance - previous) >= 10 { edges += 1 }
                    }
                    previous = luminance
                }
            }
        }
        func percentile(_ p: Int) -> Int {
            var count = 0
            for bin in histogram.indices {
                count += histogram[bin]
                if count * 100 >= samples.count * p { return bin }
            }
            return 255
        }
        // Keep the offending frame for diagnosis, even on a failed tour.
        let bitmap = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        let path = output.appendingPathComponent(name + ".png")
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let source = CGDataProvider(data: bytes as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                                  space: space, bitmapInfo: CGBitmapInfo(rawValue: bitmap), provider: source,
                                  decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let sink = CGImageDestinationCreateWithURL(path as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw ParkContentError.invalid("Could not encode \(name)") }
        CGImageDestinationAddImage(sink, image, nil)
        guard CGImageDestinationFinalize(sink) else { throw ParkContentError.invalid("Could not write \(name)") }
        guard histogram.filter({ $0 > 1 }).count > 60, percentile(95) - percentile(5) > 42,
              edges * 100 > below, histogram[0] + histogram[255] < samples.count / 2 else {
            throw ParkContentError.invalid("Blank or clipped race image in \(name)")
        }
        return samples
    }
}

// Compare the same pixels with the same camera, time and inputs. A plain
// difference between consecutive moving frames would count intended motion.
extension RaceVerification {
    struct Stability: Codable {
        let code, test: String
        let pairs: Int
        let width, height: Int
        let rms, over12, over32, meanEdge: Double
        let meanEdgeAt900: Double
        let skyPercent, sceneryPercent, sceneryEdgeAt900: Double?
        let p99, p999: Int
    }
    struct Drift {
        let width, height: Int
        var bins = [Int](repeating:0,count:256)
        var pairs = 0, edge = 0, referenceEdge = 0
        var measured=0, sky=0, scenery=0, sceneryEdge=0
        // Measure the far landscape independently of the sky. Exclude the
        // kart and the silhouette itself, so a sharp hat or horizon cannot
        // stand in for actual texture on a slope beyond the driver.
        mutating func measureScenery(_ image:[UInt8],depth:MTLBuffer) {
            let values=depth.contents().assumingMemoryBound(to:Float.self)
            let step=height/900,part=height%900
            let near:Float=0.035/5
            measured+=image.count
            for i in image.indices {
                if values[i]==0 { sky+=1; continue }
                guard values[i]<near,i%width>step,
                      values[i-step]>0,values[i-step]<near,values[i-step-1]>0,values[i-step-1]<near else { continue }
                let other=(900-part)*Int(image[i-step])+part*Int(image[i-step-1])
                sceneryEdge+=abs(900*Int(image[i])-other)
                scenery+=1
            }
        }
        /// Read only the sky and landscape above the driver. Keep the
        /// original drawable's sampling grid, including the final sRGB pass.
        func landscape(_ target: MTLTexture,fullFrame:Bool=false) -> [UInt8] {
            let rows = fullFrame ? height:height*45/100
            var rgba = [UInt8](repeating:0,count:width*rows*4)
            rgba.withUnsafeMutableBytes {
                target.getBytes($0.baseAddress!,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,rows),mipmapLevel:0)
            }
            var value = [UInt8](repeating:0,count:width*rows)
            for i in value.indices {
                let k = i*4
                value[i] = UInt8((Int(rgba[k])+6*Int(rgba[k+1])+3*Int(rgba[k+2]))/10)
            }
            return value
        }
        mutating func compare(_ a:[UInt8],_ b:[UInt8]) {
            // At UHD a one-pixel step covers 1/2.4 of the angle used for our
            // 900p detail floor. Interpolate at a constant angular distance.
            // Keep the original adjacent-pixel score and all temporal deltas.
            let step = height / 900, part = height % 900
            for i in a.indices {
                bins[abs(Int(a[i])-Int(b[i]))] += 1
                if i%width != 0 { edge += abs(Int(a[i])-Int(a[i-1])) }
                if height != 900 && i%width > step {
                    let other = (900-part)*Int(a[i-step]) + part*Int(a[i-step-1])
                    referenceEdge += abs(900*Int(a[i])-other)
                }
            }
            pairs += 1
        }
        func result(_ code:String,_ test:String) -> Stability {
            let n = Double(max(1,bins.reduce(0,+)))
            func pct(_ q:Double) -> Int {
                var sum=0
                for (i,v) in bins.enumerated() { sum+=v; if Double(sum)>=q*n { return i } }
                return 255
            }
            func above(_ value:Int) -> Double { Double(bins[(value+1)...].reduce(0,+))*100/n }
            let rms = sqrt(Double(bins.indices.reduce(0) { $0+bins[$1]*$1*$1 })/n)
            let reference = height == 900 ? Double(edge)/n : Double(referenceEdge)/(900*n)
            let item = Stability(code:code,test:test,pairs:pairs,width:width,height:height,
                                 rms:rms,over12:above(12),over32:above(32),meanEdge:Double(edge)/n,
                                 meanEdgeAt900:reference,
                                 skyPercent:measured>0 ? 100*Double(sky)/Double(measured):nil,
                                 sceneryPercent:measured>0 ? 100*Double(scenery)/Double(measured):nil,
                                 sceneryEdgeAt900:scenery>0 ? Double(sceneryEdge)/Double(900*scenery):nil,
                                 p99:pct(0.99),p999:pct(0.999))
            print(String(format:"%@ %@ • %d pairs • RMS %.3f • p99 %d • p99.9 %d • >12 %.4f%% • >32 %.4f%% • edge %.3f • angular detail %.3f",
                         code,test,pairs,rms,item.p99,item.p999,item.over12,item.over32,item.meanEdge,item.meanEdgeAt900))
            if let sky=item.skyPercent,let land=item.sceneryPercent,let detail=item.sceneryEdgeAt900 {
                print(String(format:"%@ %@ • %.1f%% sky • %.1f%% scenery beyond 5 m • landscape detail %.3f",code,test,sky,land,detail))
            }
            return item
        }
    }
    private static func stability(_ code:String,device:MTLDevice,target:MTLTexture,output:URL) throws -> [Stability] {
        let assets = try DriveAssets.load(driver:0,course:code,rivals:true)
        let renderer = try Renderer(device:device,assets:assets,highDetail:dimensions.highDetail)
        print("\(code) • \(renderer.samples)× MSAA")
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        var still=Drift(width:target.width,height:target.height),motion=Drift(width:target.width,height:target.height)
        func draw(_ session:RaceSession,_ camera:Chase) throws -> [UInt8] {
            try autoreleasepool {
                guard let cmd=try renderer.render(pose:session.karts[0].pose,camera:camera,ground:assets.ground,
                                                 descriptor:pass,race:session) else { throw ParkContentError.invalid("No stability frame") }
                cmd.waitUntilCompleted()
                if let error=cmd.error { throw error }
                return still.landscape(target)
            }
        }
        var reference = [[UInt8]]()
        for attempt in 0...1 {
            let race=try RaceSession(code:code,driver:0,mode:.watch,backRow:true,itemSeed:1,rules:.full)
            var camera=Chase.racing(race.karts[0])
            renderer.resetSampling(phase:attempt*3)
            var last=[UInt8]()
            if attempt==0 {
                for i in 0..<33 {
                    let frame=try draw(race,camera)
                    if i>16 { still.compare(frame,last) }
                    if i==24 || i==25 { _ = try capture(target,output:output,name:"\(code)-still-\(i)") }
                    last=frame
                }
                renderer.resetSampling(phase:0)
            }
            for i in 0..<384 {
                race.step(1.0/60)
                camera.update(1.0/60,pose:race.karts[0].pose)
                guard i>=336 else { continue }
                let frame=try draw(race,camera)
                guard i>=352 else { continue }
                if i==373 { _ = try capture(target,output:output,name:"\(code)-moving-\(attempt)") }
                if attempt==0 { reference.append(frame) }
                else { motion.compare(reference[i-352],frame) }
            }
        }
        return [still.result(code,"fixed"),motion.result(code,"moving")]
    }
}

extension RaceVerification {

    /// Let the field get away on a genuine full-rules race. Measure pixels
    /// at rival positions against a second draw with the distant field
    /// omitted. The matching camera, shadow history and sample phases
    /// exclude motion, particles and subpixel jitter as false positives.
    private static func fold(_ device:MTLDevice,_ target:MTLTexture,_ output:URL) throws {
        let assets=try DriveAssets.load(driver:0,course:"BURR",rivals:true)
        let renderer=try Renderer(device:device,assets:assets)
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=target
        let w=target.width,h=target.height
        guard w==3840 && h==2160 else {throw ParkContentError.invalid("Check the Fold at --4k")}
        var most=0
        for (start,marks) in [(3300,[11980,11988,11992,11996,12000,12004,12008,12012,12016,12020,12024,12032]),
                              (3000,[11724,11736,11740,11744,11756]),(3600,[12852,12860,12868])] {
            let race=try RaceSession(code:"BURR",driver:0,mode:.race,backRow:true,itemSeed:126315,rules:.full)
            let scale=Float(race.route.scale)
            var camera=Chase.racing(race.karts[0])
            for tick in 0...(marks.last ?? 0) {
                if tick==start {race.toggleAutomatic();race.touring=false}
                _=race.step(1/60)
                let driver=race.karts[0]
                camera.update(1/60,pose:driver.pose)
                if !marks.contains(tick) {continue}
                let (_,view,_)=camera.raceView(driver)
                let fov=race.chaseFieldOfView(seat:0,aspect:Float(w)/Float(h))
                let matrix=perspective(aspect:Float(w)/Float(h),fov:fov)*view
                var candidates=[(Int,Int,Int,Int,Int)]()
                for car in race.karts where car.visible && car.station-driver.station > 380*race.route.scale {
                    let range=simd_distance(car.position,driver.position)/scale
                    let drop=(driver.position.y-car.position.y)/scale
                    guard range>110 && drop>40 else {continue}
                    let v=matrix*V4(car.position+V3(0,1.2,0),1)
                    if v.w<1 {continue}
                    let x=Int((1+v.x/v.w)*Float(w)/2),y=Int((1-v.y/v.w)*Float(h)/2)
                    guard x>20 && x<w-20 && y>20 && y<h-20 else {continue}
                    candidates.append((car.driver,x,y,Int(range),Int(drop)))
                }
                if candidates.isEmpty {continue}
                try autoreleasepool {
                    @MainActor func draw(_ limit:Float) throws -> [UInt8] {
                        renderer.resetSampling(phase:0)
                        for _ in 0..<6 {
                            guard let buffer=try renderer.render(pose:driver.pose,camera:camera,ground:assets.ground,
                                                                descriptor:pass,race:race,rivalLimit:limit) else {
                                throw ParkContentError.invalid("No switchback capture")
                            }
                            buffer.waitUntilCompleted()
                            if let error=buffer.error {throw error}
                        }
                        var bytes=[UInt8](repeating:0,count:4*w*h)
                        bytes.withUnsafeMutableBytes {
                            target.getBytes($0.baseAddress!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
                        }
                        return bytes
                    }
                    let control=try draw(145)
                    let original=try draw(.infinity)
                    var count=0
                    var occupied=[SIMD2<Float>]()
                    for (id,x,y,range,drop) in candidates {
                        let center=SIMD2<Float>(Float(x),Float(y))
                        if occupied.contains(where:{simd_distance_squared(center,$0)<324}) {continue}
                        var changed=0
                        for row in y-9...y+9 {
                            for col in x-9...x+9 {
                                let p=4*(w*row+col)
                                if (p...p+2).contains(where:{abs(Int(control[$0])-Int(original[$0]))>14}) {changed+=1}
                            }
                        }
                        if changed>=12 {
                            count+=1
                            occupied.append(center)
                            print("Burr \(tick) • driver \(id) at \(x),\(y) • \(range) m across • \(drop) m down • \(changed) pixels")
                        }
                    }
                    print("Burr \(tick) • \(count)/\(candidates.count) visible")
                    if count>most {
                        most=count
                        _=try capture(target,output:output,name:"BURR-TwoTurns")
                    }
                }
            }
            if most>=2 {break}
        }
        guard most>=2 else {throw ParkContentError.invalid("No clear view of two rivals across the Fold")}
        print("PASS • \(most) separate rivals over 40 m below the live chase camera")
    }

    /// Simulate the entire field at 60 Hz. Warm the real moving camera
    /// before two exposures per section, the grid and the finish.
    private static func tour(_ code:String,device:MTLDevice,target:MTLTexture,output:URL) throws {
        let sunset=CommandLine.arguments.contains("--sunset")
        let race=try RaceSession(code:code,driver:0,mode:sunset ? .race:.watch,backRow:!sunset || code=="YOSE" || CommandLine.arguments.contains("--back-row"),itemSeed:126315,rules:.full)
        let route=race.route
        guard let course=Course.all.firstIndex(where:{ $0.code==code }),
              race.karts.count==12, !race.pickups.isEmpty,
              route.stage.map({ race.pickups.count==$0.rows.count*4 }) ?? true else {
            throw ParkContentError.invalid("Invalid stage field for "+code)
        }
        let assets=try DriveAssets.load(driver:0,course:code,rivals:true)
        let renderer=try Renderer(device:device,assets:assets)
        let stream=renderer.territory
        guard stream != nil || renderer.ridge != nil || assets.race?.code==code else { throw ParkContentError.invalid("Missing race landscape") }
        var trip=Trip()
        trip.driver=0
        trip.course=course
        trip.rules=RaceRules.full.rawValue
        let panel=Dashboard(trip:trip)
        panel.saveTrip = { _ in }
        panel.passage=renderer.ridge?.sailing
        panel.circuit=route.mapTrace
        panel.screen(.driving)
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=target
        var camera=Chase.racing(race.karts[0])
        var queue=[(Double,String)]()
        let distance=route.length*Double(route.lapCount)
        // Review a complete circuit lap in eighths before following the
        // pack to the real third-lap finish. A stage uses surveyed sectors.
        let sectors=route.stage?.sectors ?? (0..<8).map { route.length*Double($0)/8 }
        for (i,start) in sectors.enumerated() {
            let end=i+1<sectors.count ? sectors[i+1]:route.length
            let name=String(format:"%@-%02d",code,i+1)
            queue.append((start+(end-start)*0.05,name+"-Entry"))
            queue.append(((start+end)*0.5,name+"-Middle"))
        }
        // Inspect both approaches to the same overpass, plus the high
        // crossings, with the live pursuit camera after its settling frames.
        let landmarks:[(String,Double)]
        switch code {
        case "SEQU": landmarks=[("Grove",759),("Meadow",3791),("Approach",6740),("Trunk",6762.32),
                                ("Exit",6771),("Cleared",6785)]
        case "KICA": landmarks=[("Zumwalt",1055),("Sentinel",2833),("Roaring",3586),("Fork",8720)]
        case "TIOG": landmarks=[("Grass",2222),("River",4609),("Dome",5411),("Dana",13778),("Crest",15755)]
        case "DIAB": landmarks=[("Dam",197),("Shelf",1920),("Approach",4205),("Arm",4436),("Overlook",6675)]
        case "DECP": landmarks=[("Canoe",3640),("Island",3749),("Long",3935),("Lake",5772)]
        case "EBEY": landmarks=[("Farm",1102),("Bluff",2760),("Beach",3505),("Hill",3842)]
        case "GOOS": landmarks=[("Elbow",214),("Overlook",2950),("Rim",3615)]
        case "VALL": landmarks=[("Castle",158),("Wash",8280),("Shelf",13376)]
        case "MOKI": landmarks=[("FirstTurn",1235),("Valley",3060),("Cap",3920)]
        case "NABR": landmarks=[("Sipapu",938),("Kachina",5525),("Owachomo",8680)]
        case "HOGB": landmarks=[("River",616),("Crest",8078)]
        case "LCYN": landmarks=[("Narrows",932),("Wingate",6972)]
        case "BURR": landmarks=[("Lip",3640),("Return",4125),("Shelf",4830)]
        case "LEOC":
            landmarks=[("Junction",6662),("Deck",6740),("Gate",6945),
                       ("Approach",7364),("Underpass",7394),("Ocean",7419),("Point",7606)]
        case "MEND": landmarks=[("Bluff",838)]
        case "PSUR":
            landmarks=[("Rocky",776),("Castle",1677),("Bixby",1830),("River",7164)]
        default: landmarks=[]
        }
        for (name,metres) in landmarks { queue.append((route.isStage ? route.chain(metres):metres*route.scale,code+"-"+name)) }
        queue.sort { $0.0 < $1.0 }
        queue.append((distance-36,code+"-Line"))
        var captures=Set<String>()
        let recording = sunset && CommandLine.arguments.contains("--motion")
        let movie = recording ? try ReplayMovie(url:output.appendingPathComponent(code+"-Start.mp4"),
            width:target.width,height:target.height,fps:30):nil
        func draw(_ name:String?=nil,mode:Screen = .driving,record:Bool=false) throws {
            try autoreleasepool {
                let kart=race.karts[0]
                let pose=kart.pose
                guard let buffer=try renderer.render(pose:pose,camera:camera,ground:assets.ground,descriptor:pass,race:race) else {
                    throw ParkContentError.invalid("Missing stage frame for "+code)
                }
                buffer.waitUntilCompleted()
                if let error=buffer.error { throw error }
                let point=SIMD2(Double(kart.position.x),Double(kart.position.z))/route.scale
                let valid=stream.map { !$0.needsRefresh(at:point) && $0.draws.active && $0.lastError==nil }
                    ?? (assets.ground.ridge.map { $0.gap(point)>0 } ?? RaceRoute.codes.contains(code))
                guard buffer.status == .completed, valid else {
                    throw ParkContentError.invalid("Missing terrain under driver on "+code)
                }
                guard name != nil || record else { return }
                let hud=race.hud
                if mode == .driving, !sunset, let name { _ = try capture(target,output:output,name:name) }
                if sunset || mode != .driving || ["-Middle","-Grid","-Line"].contains(where:{ name?.hasSuffix($0) == true }) {
                    if panel.mode != mode { panel.screen(mode) }
                    panel.race=hud
                    panel.speed=mph(hud.kph)
                    panel.racers=race.karts.map { SIMD2($0.position.x,$0.position.z) }
                    panel.order=race.standings
                    panel.boosted=pose.boosting != 0
                    panel.charge=pose.charge
                    panel.heading=pose.heading
                    guard let overlay=dimensions.overlay(Overlay(state:panel)) else {
                        throw ParkContentError.invalid("Missing stage HUD on "+(name ?? code))
                    }
                    if record, let movie {
                        try movie.append(target) { context in
                            context.draw(overlay,in:CGRect(x:0,y:0,width:target.width,height:target.height))
                        }
                    }
                    if let name {
                        try VisitVerification.save(target,overlay:overlay,file:output.appendingPathComponent(name+"-HUD.png"))
                    }
                }
                guard let name else { return }
                captures.insert(name)
                print(name,"•",hud.section ?? "lap \(hud.lap)","•",Int(hud.remainingMetres ?? max(0,distance-kart.station)/route.scale),"m remaining")
            }
        }
        if sunset {
            let frames=[32:"3",88:"2",148:"1",196:"Go",342:"Drive",462:"Speed"]
            var gas=PBInput()
            gas.throttle=1
            for tick in 1...462 {
                let hud=race.step(1/60,gas)
                camera.update(1/60,pose:race.karts[0].pose)
                let record=recording && tick.isMultiple(of:2)
                if let title=frames[tick] {
                    if tick<180 && title != String(hud.countdown) || (tick==196 && !hud.go) {
                        throw ParkContentError.invalid("Start lights out of sync")
                    }
                    try draw(code+"-"+title,record:record)
                } else if record {
                    try draw(record:true)
                } else if !recording && frames.keys.contains(where:{ $0>tick && $0-tick<=8 }) {
                    try draw()
                }
            }
            try movie?.finish()
            guard panel.speed>0 && !race.hud.watching && panel.racers.count==12 else {
                throw ParkContentError.invalid("No manual drive in "+code)
            }
            try draw(code+"-Pause",mode:.paused)
            try draw(code+"-Map",mode:.map)
            return
        }
        let compare=["SEQU-Grove","SEQU-Meadow","SEQU-Approach","SEQU-Trunk","SEQU-Exit","SEQU-Cleared","KICA-Zumwalt","KICA-Sentinel","KICA-Fork",
                     "TIOG-Grass","TIOG-River","TIOG-Dana","DIAB-Dam","DIAB-Arm","DIAB-Overlook","DECP-Canoe","DECP-Long","DECP-Lake",
                     "EBEY-Farm","EBEY-Bluff","EBEY-Beach","PSUR-Bixby","LEOC-Point","MEND-Bluff",
                     "HOGB-River","HOGB-Crest","LCYN-Narrows","LCYN-Wingate",
                     "GOOS-Elbow","GOOS-Overlook","GOOS-Rim","VALL-Castle","VALL-Wash","VALL-Shelf",
                     "MOKI-FirstTurn","MOKI-Valley","MOKI-Cap","NABR-Sipapu","NABR-Kachina","NABR-Owachomo",
                     "BURR-Lip","BURR-Return","BURR-Shelf"].filter { $0.hasPrefix(code+"-") }
        let arrival=RaceScenic.hasArrival(code)
        let finale=arrival || code=="GRCA" || code=="LEOC" || code=="BURR"
        var warm=0
        for tick in 1...Int(60*(distance/11+120)) {
            let hud=race.step(1/60)
            camera.update(1/60,pose:race.karts[0].pose)
            if (146...158).contains(tick) { try draw(tick==158 ? code+"-Grid":nil) }
            if let next=queue.first,race.karts[0].station>=next.0 {
                if warm==0 { renderer.resetSampling(phase:0) }
                warm+=1
                if warm>=12 {
                    try draw(next.1)
                    if compare.contains(next.1) {
                        guard race.scenic != nil else { throw ParkContentError.invalid("Missing Watch view on "+code) }
                        race.touring=false
                        renderer.resetSampling(phase:0)
                        for _ in 0..<8 { try draw() }
                        try draw(next.1+"-Drive")
                        race.touring=true
                    }
                    if next.1.hasSuffix("01-Middle") { try draw(code+"-Map",mode:.map) }
                    queue.removeFirst()
                    warm=0
                } else { try draw() }
            }
            if hud.finished {
                if finale {
                    let title=arrival ? "Arrival":code=="GRCA" ? "Rim":code=="BURR" ? "Fold":"Beach"
                    for (label,time) in [("Flag",0.0),("Climb",0.89),(title,arrival || code=="BURR" ? 3.08:2.47)] {
                        camera = .finishing(race,seat:0,extra:time)
                        renderer.resetSampling(phase:0)
                        for _ in 0..<8 { try draw() }
                        try draw(code+"-"+label)
                    }
                }
                for _ in 0..<8 { try draw() }
                try draw(code+"-Finish",mode:.finish)
                break
            }
        }
        let count=sectors.count*2+4+landmarks.count+(finale ? 3:0)+compare.count
        guard captures.count==count,queue.isEmpty,race.hud.laps.count==route.lapCount,
              race.hud.remainingMetres==(route.isStage ? 0:nil),race.hud.uses>0,race.hud.finished else {
            throw ParkContentError.invalid("Incomplete stage tour on "+code)
        }
        print("PASS •",code,"•",sectors.count,"sectors •",race.hud.uses,"uses •",Int(race.hud.elapsed),"s")
    }
}
