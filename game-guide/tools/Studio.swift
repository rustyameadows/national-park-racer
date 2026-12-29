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
        if args.contains("--interface") {
            try await InterfaceCapture(output: dest.appendingPathComponent("interface"), target: target, pass: pass).run()
            return
        }
        if args.contains("--course-arrivals") {
            try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
            try atlasArrivals(device:device,save:save) {
                try take($0,$1,$2,$3,repeats:16,explore:$4)
            }
            return
        }
        if args.contains("--course-paper") {
            try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
            try atlasPaper(dest)
            return
        }
        if let option=args.firstIndex(where:{ $0=="--course-grids" || $0=="--course-views" }) {
            try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
            let codes=args.dropFirst(option+1).prefix { !$0.hasPrefix("--") }
            guard !codes.isEmpty else { throw ParkContentError.invalid("No course requested") }
            for code in codes {
                try autoreleasepool {
                    try atlasStills(code:code,grid:args[option]=="--course-grids",device:device,save:save) {
                        try take($0,$1,$2,$3,$4,repeats:$5)
                    }
                }
            }
            return
        }
        if args.contains("--sunrise-film") || args.contains("--rim-film") {
            try recordMorning(at:dest,device:device,pass:pass,target:target,rim:args.contains("--rim-film"))
            return
        }
        if args.contains("--canyon-lift") {
            try checkGrandview(at:dest,device:device,pass:pass,target:target)
            return
        }
        let item=args.firstIndex(of:"--course-film").map { args.index(after:$0) }
        if let item, !args.indices.contains(item) || atlasCuts[args[item]]==nil {
            throw ParkContentError.invalid("Supply a course film name")
        }
        if item != nil || args.contains("--sierra-film") || args.contains("--passage-film") || args.contains("--mesa-film") || args.contains("--staircase-film") || args.contains("--california-film") || args.contains("--grandview-film") || args.contains("--ridge-film") || args.contains("--island-film") || args.contains("--texas-film") || args.contains("--canyon-film") {
            try recordRidge(at:dest,device:device,pass:pass,target:target,islands:args.contains("--island-film"),texas:args.contains("--texas-film"),canyon:args.contains("--canyon-film"),california:args.contains("--california-film"),staircase:args.contains("--staircase-film"),sierra:args.contains("--sierra-film"),passage:args.contains("--passage-film"),mesa:args.contains("--mesa-film"),approach:args.contains("--grandview-film"),atlas:item.map {args[$0]})
            return
        }
        if args.contains("--course-plans") || args.contains("--sierra-plans") || args.contains("--passage-plans") || args.contains("--mesa-plans") || args.contains("--staircase-plans") || args.contains("--california-plans") || args.contains("--island-plans") || args.contains("--texas-plans") || args.contains("--canyon-plans") {
            try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
            struct Plan:Decodable { let x,z,y,width:Float }
            let name=args.contains("--course-plans") ? "course":args.contains("--sierra-plans") ? "sierra":args.contains("--passage-plans") ? "passage":args.contains("--mesa-plans") ? "mesa":args.contains("--staircase-plans") ? "staircase":args.contains("--california-plans") ? "california":args.contains("--canyon-plans") ? "canyon":args.contains("--texas-plans") ? "bend":"island"
            let config=URL(fileURLWithPath:"game-guide/measurements/"+name+"-plans.json")
            let plans=try JSONDecoder().decode([String:Plan].self,from:Data(contentsOf:config))
            for code in plans.keys.sorted() where !args.contains("--only") || args.contains(code) {
                try autoreleasepool {
                    guard let p=plans[code],p.width>0 else { throw ParkContentError.invalid(code) }
                    if RaceRoute.codes.contains(code) {
                        // Each original lap has its own origin and scale.
                        // BONI, BALD and AMPH are separate drives.
                        let assets=try DriveAssets.load(driver:0,course:code)
                        let renderer=try Renderer(device:device,assets:assets)
                        let race=try RaceSession(code:code,driver:0,mode:.watch,backRow:true,itemSeed:126315,rules:.full)
                        let k=Float(race.route.scale)
                        let sight=Sight(eye:V3(p.x,p.y,p.z)*k,direction:V3(0,-1,-0.000001),fov:1,showKart:false,
                                        orthoWidth:p.width*k,shadowCenter:V3(p.x,0,p.z)*k)
                        renderer.conditions=Conditions(code:code)
                        renderer.resetSampling(phase:0)
                        try take(renderer,assets.ground,race.karts[0].pose,Chase(sight:sight),race)
                        try save(code+"-Plan")
                        return
                    }
                    let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:code)
                    let renderer=try Renderer(device:device,assets:assets)
                    let drive=try Drive(ground:assets.ground,defaults:nil)
                    guard renderer.ridge != nil || renderer.territory != nil else { throw ParkContentError.invalid("No terrain for "+code) }
                    renderer.conditions=Conditions(code:code)
                    // Local X points east. A one-part-per-million tilt to the
                    // north defines up at the pole without visible parallax.
                    let eye=V3(p.x,p.y,p.z)
                    if let stream=renderer.territory {
                        let state=Dashboard(trip:Trip())
                        state.saveTrip={ _ in }
                        state.explore=drive.explore
                        state.exploreCode=assets.ground.code
                        state.image=assets.map
                        state.screen(.driving)
                        guard let atlas=state.parkAtlas else { throw ParkContentError.invalid("Missing local map") }
                        stream.attach(drive.explore,atlas:atlas)
                        try stream.prepareCapture(at:SIMD2(Double(p.x),Double(p.z)))
                        guard stream.draws.active else { throw ParkContentError.invalid("Empty terrain for "+code) }
                    }
                    let ground=assets.ground.elevation(SIMD2(Double(p.x),Double(p.z)))
                    let sight=Sight(eye:eye,direction:V3(0,-1,-0.000001),fov:1,showKart:false,
                                    orthoWidth:p.width,shadowCenter:V3(p.x,Float(ground),p.z))
                    renderer.resetSampling(phase:0)
                    try take(renderer,assets.ground,drive.pose,Chase(sight:sight),explore:drive.explore)
                    try save(code+"-Plan")
                }
            }
            if args.contains("--sierra-plans") {
                // Use the playable meadow and its walk camera. Bearings are
                // clockwise from grid north. Subtract the survey origin in
                // Double before handing local metres to the renderer.
                struct Look:Decodable {
                    let path,target:String
                    let aim:SIMD2<Double>
                }
                let file=URL(fileURLWithPath:"geography/fieldwork/high-sierra/profiles/sightlines.json")
                let views=try JSONDecoder().decode([String:[Look]].self,from:Data(contentsOf:file))
                // The game distance column includes course scaling. Walk the
                // projected line in real metres so the plate and plan agree.
                let route=URL(fileURLWithPath:"geography/tour/charts/YOSE-line.csv")
                let rows=try String(contentsOf:route,encoding:.utf8).split(whereSeparator:\.isNewline)
                let path=try rows.dropFirst().map { row -> SIMD2<Double> in
                    let v=row.split(separator:",")
                    guard v.count>=3,let x=Double(v[1]),let y=Double(v[2]) else {
                        throw ParkContentError.invalid("Cook’s Meadow chart")
                    }
                    return SIMD2(x,y)
                }
                func at(_ station:Int) throws -> SIMD2<Double> {
                    var remaining=Double(station)
                    for (a,b) in zip(path,path.dropFirst()) {
                        let length=simd_distance(a,b)
                        if remaining<=length && length>0 {return a+(b-a)*(remaining/length)}
                        remaining-=length
                    }
                    throw ParkContentError.invalid("Station outside Cook’s Meadow")
                }
                let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:"YOSE")
                let renderer=try Renderer(device:device,assets:assets)
                let drive=try Drive(ground:assets.ground,defaults:nil)
                renderer.conditions=Conditions(code:"YOSE")
                for (station,target,pitch,span) in [(421,"Half Dome",9.0,33.0),(1007,"Yosemite Falls",20.0,50.0)] {
                    guard let look=views["YOSE"]?.first(where:{$0.path=="classic" && $0.target==target}) else {
                        throw ParkContentError.invalid("Missing Cook’s Meadow sightline to "+target)
                    }
                    let point=try at(station)
                    let x=point.x-271680, z=4180720-point.y
                    let eye=V3(Float(x),Float(assets.ground.elevation(SIMD2(x,z))+1.65),Float(z))
                    let yaw=atan2(look.aim.x-point.x,look.aim.y-point.y)
                    let direction=normalize(V3(Float(sin(yaw)),Float(tan(pitch * .pi/180)),Float(-cos(yaw))))
                    let sight=Sight(eye:eye,direction:direction,fov:Float(span * .pi/180),showKart:false,shadowCenter:eye)
                    renderer.resetSampling(phase:0)
                    try take(renderer,assets.ground,drive.pose,Chase(sight:sight),explore:drive.explore)
                    try save("YOSE-View-\(station)")
                }
            }
            return
        }
        if args.contains("--maps") || args.contains("--map-base") {
            _ = NSApplication.shared
            DeskArt.register()
            let roads = RoadTrips()
            guard let catalog = roads.catalog else { throw ParkContentError.invalid("Road trips") }
            struct Pin: Encodable {
                let name, detail: String
                let race, explore: String?
                let center, box: [Double]
            }
            struct Sheet: Encodable {
                let note: String?
                let pins: [Pin]
            }
            var sheets = [String:Sheet]()
            func record(_ key: String) throws {
                try autoreleasepool {
                    let pins = roads.pins
                    let markers = RoadMap.markers(pins,route:roads.route)
                    let points = markers.map { m in
                        let p = pins[m.index], b = m.box
                        return Pin(name:p.name,detail:p.detail,race:p.race,explore:p.explore,
                                   center:[m.center.x,m.center.y],box:[b.minX,b.minY,b.width,b.height])
                    }
                    sheets[key] = Sheet(note:roads.route.map { RoadRegion.all[$0].note },pins:points)
                    let map = RoadMap(trips:roads).buttonStyle(.plain).environment(\.displayScale,6.0)
                    let renderer = ImageRenderer(content:map)
                    renderer.scale = 6
                    guard let image = renderer.cgImage, image.width == 4524, image.height == 2916,
                          let bytes = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
                    else { throw ParkContentError.invalid(key) }
                    try bytes.write(to:dest.appendingPathComponent(key+".png"))
                    print(key, pins.count)
                }
            }
            if let option = args.firstIndex(of:"--map-base") {
                guard let name = args.dropFirst(option+1).first else {
                    throw ParkContentError.invalid("Expected a trip ID or all after --map-base")
                }
                roads.open(.trips)
                for (index,trip) in catalog.trips.enumerated() where name=="all" || trip.id==name {
                    roads.openTrip(index)
                    try record(trip.id+"-base")
                }
                guard !sheets.isEmpty else { throw ParkContentError.invalid(name) }
                // Label positions must refer to the exact shields rendered here.
                let encoder=JSONEncoder()
                encoder.outputFormatting = [.sortedKeys]
                try encoder.encode(sheets).write(to:dest.appendingPathComponent("map-bases.json"))
                return
            }
            for (section, key) in [(RoadTrips.Section.trips,"trips"),(.races,"courses"),(.explore,"areas")] {
                roads.open(section)
                try record(key)
            }
            roads.open(.trips)
            for (i,trip) in catalog.trips.enumerated() {
                roads.openTrip(i)
                try record(trip.id)
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(sheets).write(to:dest.appendingPathComponent("atlas.json"))
            if !args.contains("--field-views") { return }
        }
        if args.contains("--approaches") {
            // The two alternate route files begin at game station 839 and
            // 1387. Lift a race camera over each branch as the field reaches it.
            let a = try DriveAssets.load(driver: 0, course: "JOTR")
            let renderer = try Renderer(device: device, assets: a)
            let session = try RaceSession(code:"JOTR",driver:0,mode:.watch,backRow:false,itemSeed:1,rules:.full)
            var points = [(830.0, "sand"),(1400.0, "jump")]
            for _ in 0..<6500 {
                session.step(1/60)
                let kart = session.karts[0]
                guard let next = points.first, kart.station >= next.0 else { continue }
                for (suffix,elevation,distance) in [("above",Float(1.49),Float(205)),("road",Float(0.43),Float(19))] {
                    var camera = Chase.racing(kart)
                    camera.elevation = elevation
                    camera.distance = distance
                    if suffix == "above" { camera.orbit = -camera.yaw }
                    renderer.resetSampling(phase:0)
                    try take(renderer,a.ground,kart.pose,camera,session)
                    try save(next.1+"-"+suffix)
                }
                points.removeFirst()
                if points.isEmpty { break }
            }
            guard points.isEmpty else { throw ParkContentError.invalid("Hidden Valley branches") }
        }
        if args.contains("--field-views") || args.contains("--approaches") {
            _ = NSApplication.shared
            DeskArt.register()
            let register = "geography/fieldwork/joshua-tree/skull-rock/views.csv"
            let rows = try String(contentsOfFile: register, encoding: .utf8).split(whereSeparator: \.isNewline)
            let desert = try JSONDecoder().decode([String:[[Double]]].self,
                from:Data(contentsOf:URL(fileURLWithPath:"web/gpu/parks/mojave/lenses.json")))
            let parks = (args.contains("--field-views") ? ["SKUL","VOGS"] : []) +
                        (args.contains("--approaches") ? ["AMBO","KELS","ARTD"] : [])
            for code in parks {
                let a = try DriveAssets.load(driver: 0, rivals: false, exploreCode: code)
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
                r.conditions = state.conditions
                func view(_ name: String, _ p: SIMD2<Double>, lift: Double, yaw: Double, pitch: Double, fov: Double) throws {
                    if desert[code] != nil {
                        try stream.prepareCapture(at:p)
                    } else {
                        try stream.travel(a.ground.toRegion(p))
                        try stream.prepareCapture()
                    }
                    let eye = V3(Float(p.x), Float(a.ground.elevation(p) + lift), Float(p.y))
                    let dir = normalize(V3(Float(sin(yaw)), Float(tan(pitch)), Float(-cos(yaw))))
                    var camera = Chase()
                    camera.sight = Sight(eye:eye, direction:dir, fov:Float(fov * .pi/180), showKart:false, shadowCenter:eye)
                    r.resetSampling(phase:0)
                    try take(r, a.ground, drive.pose, camera, explore:drive.explore)
                    try save(name)
                }
                if let lens = desert[code]?.first {
                    guard lens.count == 7 else { throw ParkContentError.invalid(code) }
                    try view(code.lowercased(), [lens[0],lens[1]], lift:lens[4],
                             yaw:atan2(lens[2]-lens[0],lens[1]-lens[3]), pitch:lens[5] * .pi/180, fov:lens[6])
                } else if code == "SKUL" {
                    // The register gives horizontal position, orientation and lens. Use standing eye height.
                    for name in ["face","fork"] {
                        guard let row = rows.first(where: { $0.hasPrefix(name + ",") }) else { throw ParkContentError.invalid(name) }
                        let fields = row.split(separator: ",", maxSplits: 11)
                        guard fields.count == 12, let x = Double(fields[4]), let z = Double(fields[5]),
                              let yaw = Double(fields[8]), let pitch = Double(fields[9]), let lens = Double(fields[10])
                        else { throw ParkContentError.invalid(name) }
                        try view(name, [x,z], lift:1.6, yaw:yaw, pitch:pitch, fov:lens)
                    }
                } else {
                    // Look down the two stacked bends from the survey's Moki overlook.
                    try view("moki", [358,-48], lift:36, yaw:3.645, pitch:-0.305, fov:30)
                }
            }
            return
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
