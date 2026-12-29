import AppKit
import Metal
import QuartzCore
import SwiftUI
import simd

/// Drive the production atlas, contacts and Metal renderer from a single
/// session. Never write a visit, trip setting or postcard into the live profile.
@MainActor enum RegionVerification {
    static func run(output:URL,film:Bool,shot:DesertReel?=nil) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let flags=CommandLine.arguments
        let sampleFilm=flags.contains("--sample-film")
        let recording=film || sampleFilm
        let profiling=flags.contains("--profile")
        let stability=flags.contains("--stability")
        let panning=flags.contains("--view-sweep")
        if panning && !(flags.contains("--views-only") && flags.contains("--district") && !stability && !flags.contains("--crossings")) {
            throw ParkContentError.invalid("Use --view-sweep with --district, --4k, --viewpoints and --views-only")
        }
        let weather=flags.contains("--weather")
        let contacts=weather || flags.contains("--contact-check")
        let crossings=flags.contains("--crossings")
        if crossings && (stability || contacts || profiling || flags.contains("--quick")) {
            throw ParkContentError.invalid("Run --crossings separately. Use --drive-index to select a single guide.")
        }
        let dimensions=ReplayCapture(regionalFilm:recording || shot != nil)
        let width=dimensions.width,height=dimensions.height
        let spec=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let device=MTLCreateSystemDefaultDevice(),let target=device.makeTexture(descriptor:spec) else { throw ParkContentError.invalid("Regional target") }
        let utah=shot.map { $0.district.code=="VOGS" } ?? (sampleFilm || flags.contains("--utah"))
        let code = flags.firstIndex(of:"--district").flatMap { i in flags.indices.contains(i+1) ? flags[i+1]:nil }
        let district = shot?.district ?? (utah ? DesertDistrict.cedar : code.flatMap(DesertDistrict.find))
        if flags.contains("--district") {
            guard !utah, district != nil, width==3840, height==2160, !recording else {
                throw ParkContentError.invalid("Choose a valid --district code and --4k without recording")
            }
        }
        if stability || contacts || crossings {
            guard district != nil, !recording, width == 3840, height == 2160 else {
                throw ParkContentError.invalid("Choose a district and --4k for regional image checks, without recording.")
            }
        }
        let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:district?.code ?? (flags.contains("--east") ? "SKUL":"JOTR"))
        let g=assets.ground
        let d=try Drive(ground:g,defaults:nil)
        let s=d.explore
        let view=try Renderer(device:device,assets:assets)
        let dashboard=Dashboard(trip:Trip())
        dashboard.saveTrip={ _ in }
        dashboard.explore=s
        dashboard.exploreCode=g.code
        dashboard.image=assets.map
        dashboard.screen(.driving)
        let stream=view.territory
        guard stream != nil || view.ridge != nil else { throw ParkContentError.invalid("No terrain for "+g.code) }
        guard let atlas=dashboard.parkAtlas else {
            throw ParkContentError.invalid("Could not open "+g.code+" atlas • "+s.mapError)
        }
        if let stream { stream.attach(s,atlas:atlas) } else { s.installAtlas(atlas) }
        if crossings {
            guard let stream else { throw ParkContentError.invalid("This district has no streamed chunk boundaries") }
            try traverse(output:output,drive:d,dashboard:dashboard,renderer:view,stream:stream,atlas:atlas,target:target)
            return
        }
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=target
        let filename=sampleFilm ? "Cedar-Mesa-Sample.mp4":utah ? "Cedar-Mesa.mp4":"Joshua-Tree.mp4"
        let clip=recording ? try ReplayMovie(url:output.appendingPathComponent(filename),width:width,height:height,fps:60):nil
        var timings=[String:[Double]]()
        func finish() throws {
            try clip?.finish()
            if recording { print("Saved \(filename) • \(width) × \(height) at 60 fps") }
            for name in timings.keys.sorted() {
                guard let values=timings[name]?.sorted(), !values.isEmpty else { continue }
                func percentile(_ p:Int) -> Double { values[(values.count*p+99)/100-1] }
                print(String(format:"%@ • %d × %d • %d frames • GPU p50 %.2f, p95 %.2f, p99 %.2f ms",
                             name,width,height,values.count,percentile(50),percentile(95),percentile(99)))
            }
        }
        func check(_ ok:Bool,_ what:String) throws {
            if !ok { throw ParkContentError.invalid(what+" • "+(stream?.lastError ?? s.mapError)) }
        }
        func draw(_ camera:Chase,_ frames:Int=4,shot:String?=nil,pose:PBPose?=nil) throws {
            for sample in 0..<frames {
                try autoreleasepool {
                    guard let command=try view.render(pose:pose ?? d.pose,camera:camera,ground:g,descriptor:pass,explore:s) else {
                        throw ParkContentError.invalid("Missed frame")
                    }
                    command.waitUntilCompleted()
                    if let error=command.error { throw error }
                    try check(command.status == .completed,"GPU did not finish")
                    // Count the final render only. Priming passes, HUD composition,
                    // readback, disk writes and video encoding are outside this timing.
                    if profiling, let shot, sample == frames-1 {
                        let start=command.gpuStartTime, end=command.gpuEndTime
                        try check(start>0 && end>start && end.isFinite,"Missing Metal timing for "+shot)
                        timings[shot,default:[]].append((end-start)*1000)
                    }
                }
            }
        }
        func capture(_ name:String,menu:Bool=false) throws {
            if menu {
                guard let overlay=dimensions.overlay(Overlay(state:dashboard)) else { throw ParkContentError.invalid("Missing HUD "+name) }
                try VisitVerification.save(target,overlay:overlay,file:output.appendingPathComponent(name+".png"))
            } else {
                let url=try Postcard.save(Postcard.image(target),code:name,to:output)
                let file=output.appendingPathComponent(name+".png")
                let data=try Data(contentsOf:url)
                try data.write(to:file,options:.atomic)
                try FileManager.default.removeItem(at:url)
            }
        }
        func forecast(_ camera:Chase,_ name:String) throws {
            let normal = view.conditions
            defer { view.conditions = normal; view.resetSampling(phase:0) }
            for (time,sky,label) in [(1,0,"Golden"),(2,0,"Night"),(0,1,"Local"),(0,2,"Rain"),(0,3,"Snow")] {
                view.conditions = Conditions(time:time,weather:sky,code:atlas.code)
                view.resetSampling(phase:0)
                try draw(camera,8)
                try capture(name+"-"+label)
            }
        }
        // Keep the lens and light projection fixed. Moving an invisible
        // parked kart away from the ground must not erase a contact mark
        // or switch off lights in an otherwise identical landscape.
        func clearLens(_ camera:Chase,_ pose:PBPose) throws {
            let normal=view.conditions
            defer { view.conditions=normal; view.resetSampling(phase:0) }
            var survey=camera
            // Fill the image with the road from behind the rear tires
            // through the headlight beams. A distant cliff in the chase
            // view can vary on its own by a few quantization levels.
            let z=pose.model.columns.2
            let back=normalize(V3(z.x,0,z.z))
            let eye=pose.position+V3(0,5,0)+back*0.8
            let ray=normalize(pose.position-back*0.8-eye)
            func lens(_ visible:Bool)->Sight {
                Sight(eye:eye,direction:ray,fov:1.03,showKart:visible,shadowCenter:pose.position)
            }
            var lifted=pose
            lifted.y+=4
            lifted.lift=4
            lifted.airborne=1
            func pixels(_ body:PBPose) throws -> [UInt8] {
                view.resetSampling(phase:0)
                try draw(survey,6,pose:body)
                var bytes=[UInt8](repeating:0,count:width*height*4)
                bytes.withUnsafeMutableBytes {
                    guard let address=$0.baseAddress else { return }
                    target.getBytes(address,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
                }
                return bytes
            }
            for (time,name) in [(0,"Clear-Day"),(2,"Clear-Night")] {
                view.conditions=Conditions(time:time,weather:0,code:atlas.code)
                survey.sight=lens(true)
                view.resetSampling(phase:0)
                try draw(survey,6,pose:pose)
                try capture(time==0 ? "Contact-Day":"Contact-Night")
                survey.sight=lens(false)
                let parked=try pixels(pose)
                try capture(name)
                let raised=try pixels(lifted)
                var changed=0
                for i in stride(from:0,to:parked.count,by:4) {
                    if abs(Int(parked[i])-Int(raised[i]))>3 ||
                        abs(Int(parked[i+1])-Int(raised[i+1]))>3 ||
                        abs(Int(parked[i+2])-Int(raised[i+2]))>3 { changed+=1 }
                }
                print("\(atlas.code) • \(name) • \(changed) pixels changed with kart hidden")
                try check(changed==0,"Hidden kart affects "+name)
            }
        }
        if let district {
            var results = [RaceVerification.Stability]()
            print("\(district.name) • \(width) × \(height) • \(view.samples)× coverage")
            // A parked comparison catches shimmer. Record poses once, then
            // replay each instant with two different sampling phases. This
            // separates flicker from the intended motion of the guide.
            func compare(_ index:Int,_ slug:String,_ start:Chase) throws {
                var fixed = RaceVerification.Drift(width:width,height:height)
                var moving = RaceVerification.Drift(width:width,height:height)
                let rows=height*45/100
                guard let depth=device.makeBuffer(length:rows*width*4,options:.storageModeShared) else {
                    throw ParkContentError.invalid("Landscape depth buffer")
                }
                view.resetSampling(phase:0)
                try draw(start,16)
                var last = fixed.landscape(target)
                for _ in 0..<16 {
                    try draw(start,1)
                    let frame = fixed.landscape(target)
                    try view.readLandscapeDepth(depth,rows:rows)
                    fixed.measureScenery(frame,depth:depth)
                    fixed.compare(last,frame)
                    last = frame
                }
                let guided=atlas.canGuide(index)
                try check(s.visitStop(index,guided:guided),"Start for motion check "+slug)
                var camera = start
                let visit = VisitCamera(d,state:dashboard)
                var poses = [(PBPose,Chase)]()
                var action = PBInput()
                if !guided {
                    // The two waterfall stops face a guardrail. Pull away the
                    // same way a visitor does, then compare moving frames.
                    if atlas.code=="AKAK" && (index==1 || index==3) {
                        action.brake=1
                    } else { action.throttle=1 }
                }
                let startPoint=s.position
                for frame in 0..<180 {
                    let pose = visit.step(1/60,input:action,controls:KartControls())
                    camera.sight = visit.sight
                    if frame>=132 { poses.append((pose,camera)) }
                }
                let travelled=guided ? s.touring && s.tourMetres>4 : simd_distance(startPoint,s.position)>2
                try check(travelled && g.ready(s.position,margin:1),"No movement during stability check "+slug)
                var reference = [[UInt8]]()
                for attempt in 0...1 {
                    view.resetSampling(phase:attempt*3)
                    for (frame,sample) in poses.enumerated() {
                        try draw(sample.1,1,pose:sample.0)
                        guard frame>=16 else { continue }
                        let luma = moving.landscape(target)
                        if attempt == 0 {
                            try view.readLandscapeDepth(depth,rows:rows)
                            moving.measureScenery(luma,depth:depth)
                            reference.append(luma)
                            if flags.contains("--review-stops") && frame == 32 {
                                try capture(slug+"-Motion")
                            }
                        }
                        else { moving.compare(reference[frame-16],luma) }
                    }
                }
                results.append(fixed.result(atlas.code+"-"+slug,"fixed"))
                results.append(moving.result(atlas.code+"-"+slug,"moving"))
                try check(s.visitStop(index),"Return from motion check "+slug)
                view.resetSampling(phase:0)
            }
            try check(atlas.stops.count==district.stops && atlas.guides.count==district.guides &&
                      dashboard.arrivals.count==district.stops,"Incomplete "+district.name+" atlas")
            view.conditions.code=district.code
            if flags.contains("--daybreak") {
                guard let index=["LCYN":8,"GOOS":9,"NABR":3][district.code], s.visitStop(index) else {
                    throw ParkContentError.invalid("Camp arrival "+district.code)
                }
                let visit=VisitCamera(d,state:dashboard)
                let start=s.position
                let activities=dashboard.outings
                try check(visit.atCamp,"Wake action missing at camp")
                dashboard.arrivalByPark[atlas.code]=index
                dashboard.position=start
                activities.camp=visit.camp
                activities.index=0
                activities.panel = .activities
                activities.input(.up)
                try check(activities.campSelected,"D-pad camp selection")
                try draw(Chase(sight:visit.sight))
                try capture("Camp",menu:true)
                activities.act={ action in
                    if action == .sunrise { _=visit.wakeAtCamp() }
                }
                activities.input(.accept)
                activities.act={ _ in }
                activities.panel=nil
                activities.camp=nil
                try check(visit.flight != nil && visit.daybreak==0 && !activities.campSelected,"Camp confirmation")
                var dawnMark: Postmark?
                let sun=district.code=="GOOS" ? 468:district.code=="NABR" ? 625:568
                let marks=[0:"Tent",148:"Lantern",331:"Pan",sun-102:"Horizon",sun-35:district.code=="LCYN" ? "Pennell":"Rim",
                           sun:"Sunrise",sun+73:"Above",sun+152:district.code=="LCYN" ? "Henry":"Mesa",961:"Morning"]
                for frame in 0...961 {
                    let pose=visit.step(frame==0 ? 0:1/60,input:PBInput(),controls:KartControls())
                    guard let name=marks[frame] else {continue}
                    let shot=visit.sight
                    if frame==sun { dawnMark=visit.postmark() }
                    let base=g.elevation([Double(shot.eye.x),Double(shot.eye.z)])
                    try check(Double(shot.eye.y)>base+0.52 && s.position==start,"Camp camera or parked kart")
                    view.conditions=dashboard.conditions
                    view.conditions.daybreak=visit.daybreak
                    view.resetSampling(phase:0)
                    try draw(Chase(sight:shot),7,pose:pose)
                    try capture(name)
                }
                try check(visit.daybreak==1 && dashboard.trip.time==1,"Sunrise clock")
                let memory=visit.postmark()
                visit.returnFromFlight()
                try check(visit.atCamp && visit.returnToShot(memory),"Return to a sunrise photograph")
                visit.returnFromFlight()
                guard let dawnMark, let light = dawnMark.dawn else { throw ParkContentError.invalid("Missing dawn exposure") }
                let memoryData=try JSONEncoder().encode(dawnMark)
                let saved=try JSONDecoder().decode(Postmark.self,from:memoryData)
                try check(visit.returnToShot(saved) && light>0 && light<1,"Mid-sunrise photograph")
                for _ in 0..<70 { _=visit.step(1/60,input:PBInput(),controls:KartControls()) }
                try check(visit.daybreak==light && visit.sight.fov==saved.fov,"Recall dawn light and lens")
                visit.returnFromFlight()
                try check(visit.daybreak==1 && visit.wakeAtCamp(),"Second morning")
                let old=visit.sight
                visit.look(0.68,0.19)
                for _ in 0..<140 { _=visit.step(1/60,input:PBInput(),controls:KartControls()) }
                try check(simd_distance(old.direction,visit.sight.direction)>0.12,"Camera takeover at daybreak")
                visit.returnFromFlight()
                try check(s.visitStop(0) && !visit.atCamp && !visit.wakeAtCamp(),"Camp action outside the site")
                print("PASS • D-pad camp action, sunrise, free camera takeover, return photograph, original kart")
                return
            }
            if flags.contains("--ranger") {
                try check(district.isRidge && s.hasRangerCases,"Missing mountain ranger")
                let visit=VisitCamera(d,state:dashboard)
                let index=district.code=="SMKY" ? 2:0
                func proof(_ name:String) throws {
                    dashboard.position=s.position
                    dashboard.heading=d.pose.heading
                    dashboard.trail=[s.position]
                    let camera=Chase(sight:visit.sight)
                    view.resetSampling(phase:0)
                    try draw(camera,8)
                    try capture(name,menu:true)
                }
                let book=Fieldbook(visit:visit,folder:output)
                book.showCases()
                book.selectCase(index)
                try check(book.cases.count==5 && book.currentCase != nil,"Case index")
                dashboard.fieldbook=book
                dashboard.outings.panel = .book
                try proof("Letter")
                dashboard.outings.panel=nil
                dashboard.fieldbook=nil
                for n in 0..<2 {
                    try check(visit.searchCase(index,travel:true),"Local trip")
                    try proof(n==0 ? "Search":"Station")
                    var input=PBInput()
                    input.throttle=1
                    for _ in 0..<300 {
                        _=visit.step(1/60,input:input,controls:KartControls())
                        if n==0 ? s.book.bag>0:s.caseFile.solved.contains(index) {break}
                    }
                    try check(n==0 ? s.caseFile.carried.contains(index):s.caseFile.solved.contains(index),"Ranger interaction")
                    for _ in 0..<10 { _=visit.step(1/60,input:PBInput(),controls:KartControls()) }
                    try proof(n==0 ? "Found":"Returned")
                }
                print("PASS • "+district.name+" letter, pickup and ranger return in live camera")
                return
            }
            if let shot,let stream {
                try shot.render(drive:d,state:dashboard,atlas:atlas,stream:stream,renderer:view,target:target,
                                draw:{ try draw($0,$1) },capture:{ try capture($0) })
                return
            }
            // Use the same surveyed camera positions as the desktop reference set.
            struct Views: Decodable { let stops:[[Double]] }
            let survey=CommandLine.arguments.firstIndex(of:"--viewpoints").flatMap { i in
                CommandLine.arguments.indices.contains(i+1) ? URL(fileURLWithPath:CommandLine.arguments[i+1]):nil
            }
            let views=try survey.flatMap { file -> [[Double]]? in
                let data=try Data(contentsOf:file)
                if utah { return try JSONDecoder().decode(Views.self,from:data).stops }
                return try JSONDecoder().decode([String:[[Double]]].self,from:data)[atlas.code]
            }
            if weather {
                try check((views?.count ?? 0)>=atlas.stops.count && views?.allSatisfy { $0.count == 7 } == true,
                          "Supply all district cameras with --viewpoints")
            }
            let selected:[Int]
            if flags.contains("--views-only") {
                try check(views?.isEmpty == false && !recording && !utah && !flags.contains("--review-stops"),"Supply district cameras with --viewpoints")
                selected=[]
            } else if let arg=flags.firstIndex(of:"--review-stops") {
                guard !recording, !flags.contains("--quick"), flags.indices.contains(arg+1) else {
                    throw ParkContentError.invalid("Choose --review-stops 0,5,6 without film or quick mode")
                }
                let parts=flags[arg+1].split(separator:",",omittingEmptySubsequences:false)
                selected=parts.compactMap { Int($0) }
                try check(!selected.isEmpty && selected.count==parts.count && Set(selected).count==selected.count &&
                          selected.allSatisfy { atlas.stops.indices.contains($0) },"Invalid stop list")
            } else {
                selected = sampleFilm ? [8,0,3] : film ? [8,0,7,1,3,4,5,6,9,2] : flags.contains("--quick") ? [0,2,3,7].filter { atlas.stops.indices.contains($0) }:Array(atlas.stops.indices)
            }
            func viewpoint(_ index:Int) -> [Double]? {
                if let views, views.indices.contains(index), views[index].count == 7 { return views[index] }
                // geography/fieldwork/cedar-mesa/cameras.json, stops[8]. A
                // standalone sample keeps its opening even without the repo.
                if sampleFilm && index==8 { return [358,-48,223,304,36,-11,28] }
                return nil
            }
            for i in selected {
                try autoreleasepool {
                    let stop=atlas.stops[i], slug=String(format:"%02d",i)
                    dashboard.arrivalByPark[atlas.code]=i
                    try check(dashboard.selectedRegionStop?.i == i,"Arrival menu")
                    if let stream {
                        try stream.travel(stop.point)
                        try stream.prepareCapture()
                        try check(stream.draws.towerCount==(utah ? 15:1) && stream.draws.detailedTowers==(utah ? 14:0),"Missing skyline or rock mesh")
                    } else {
                        try check(view.ridge != nil && g.ready(stop.point),"Missing regional terrain")
                    }
                    try check(s.visitStop(i) && g.ready(s.position,margin:2) && simd_distance(s.position,stop.point)<6,"Drive start "+stop.name)
                    let initial=d.pose
                    var camera=Chase()
                    camera.orbit=0
                    camera.keepOrbit=true
                    camera.yaw=Float(initial.heading)
                    // The live Explore view uses VisitCamera for the lens,
                    // suspension, terrain avoidance and guide orientation.
                    camera.sight=VisitCamera(d,state:dashboard).sight
                    dashboard.trail=[s.position]
                    view.resetSampling(phase:0)
                    try draw(camera,6)
                    if !sampleFilm { try capture(slug+"-Drive") }
                    // The Hairpin includes both the paint and the shoulder.
                    // The middle of the Palette parking lot is all asphalt.
                    if contacts && i==(atlas.code=="ARTD" ? 5:0) { try clearLens(camera,initial) }
                    if stability { try compare(i,slug,camera) }
                    if weather { try forecast(camera,slug+"-Road") }
                    if !sampleFilm && (weather || [0,2,3,7].contains(i) || (district.usesSparseRelief && atlas.canGuide(i))) {
                        if stability || weather { try draw(camera,6) }
                        try capture(slug+"-HUD",menu:true)
                        s.openAtlas()
                        dashboard.screen(.map)
                        try capture(slug+"-Atlas",menu:true)
                        if district.usesSparseRelief, atlas.canGuide(i) {
                            s.focusStop(i)
                            try check(s.atlasCanGuide && s.atlasStop==i,"Guide selection "+stop.name)
                            try capture(slug+"-Guide",menu:true)
                        }
                        dashboard.screen(.destinations,ExploreStop.all.firstIndex { $0.code==atlas.code } ?? 0)
                        try capture(slug+"-Menu",menu:true)
                        dashboard.screen(.driving)
                    }
                    if let path=stop.walk, !recording {
                        // Check both spawns with the live camera. The driver
                        // gets directions to the path, the visitor starts on it.
                        s.walking=true
                        try check(s.visitStop(i) && simd_distance(s.position,path.point)<0.3,
                                  "Foot arrival "+stop.name)
                        let visit=VisitCamera(d,state:dashboard)
                        var walker=Chase()
                        walker.sight=visit.sight
                        view.resetSampling(phase:0)
                        try draw(walker,8,shot:slug+" • walk")
                        try capture(slug+"-Walk")
                        s.walking=false
                        try check(s.visitStop(i) && simd_distance(s.position,stop.point)<0.3,
                                  "Parked return "+stop.name)
                    }
                    var input=PBInput()
                    input.throttle=1
                    for _ in 0..<60 { d.step(1/60,input) }
                    let moved=simd_distance(initial.position,d.pose.position)
                    try check(moved>1 && d.pose.floorY.isFinite && g.ready(s.position),"No movement "+stop.name)
                    if utah && i==4 {
                        try check(s.visitStop(i),"Roll approach")
                        let visit=VisitCamera(d,state:dashboard)
                        var received=false, banked=false, airborne=false
                        view.resetSampling(phase:0)
                        for frame in 0..<300 {
                            var action=PBInput()
                            action.throttle=frame<211 ? 1:0
                            action.jump=(72..<126).contains(frame) ? 1:0
                            if (134...145).contains(frame) { action.steer=0.59 }
                            if frame==141 { action.jumpPressed=1 }
                            let pose=visit.step(1/60,input:action,controls:KartControls())
                            if d.freestyle.hud.noticeID=="rooster" {
                                received=true
                                if !banked && d.freestyle.hud.noticeLeft < Freestyle.stampDuration-0.32 { banked=d.bank() }
                            }
                            let hud=d.freestyle.hud
                            dashboard.outings.score=hud
                            view.freestyle=hud
                            dashboard.speed=mph(abs(pose.speed)*3.6)
                            camera.sight=visit.sight
                            if contacts && !airborne && pose.airborne != 0 && pose.y-pose.floorY>0.55 {
                                try draw(camera,6,pose:pose)
                                try capture("Rooster-Air")
                                airborne=true
                                print(String(format:"Rooster Roll • %.2f m above the road",pose.y-pose.floorY))
                            }
                            let proof=banked && hud.bankLeft>1.93 && hud.bankLeft<1.96
                            if clip != nil || proof {
                                try draw(camera,frame==0 || clip==nil ? 6:1,shot:"Rooster Roll")
                                if let clip {
                                    try autoreleasepool {
                                        guard let image=dimensions.overlay(Overlay(state:dashboard)) else { throw ParkContentError.invalid("Missing trick overlay") }
                                        try clip.append(target) { $0.draw(image,in:CGRect(x:0,y:0,width:width,height:height)) }
                                    }
                                }
                                if proof { try capture("Rooster-Roll",menu:true) }
                            }
                        }
                        try check(received && banked,"Rooster Roll and bank")
                        try check(!contacts || airborne,"Missed the airborne contact check")
                        dashboard.outings.cards=d.freestyle.cards
                        dashboard.outings.stamp=i
                        view.freestyle = .init()
                        dashboard.outings.panel = .passport
                        try capture("Cedar-Passport",menu:true)
                        dashboard.outings.panel=nil
                        dashboard.outings.score = .init()
                        dashboard.speed=0
                    }
                    // Capture a real earned line and its saved card, using
                    // the same input sequence as the full expedition test.
                    if [ "AMBO":11,"KELS":5,"ARTD":6,"SHEN":0,"ABBT":0,"LINN":0,"SMKY":1,"AKAK":0,"HILO":0,"HAVO":0,"COCR":8,
                         "BOQU":4,"CHIS":1,"ROSS":3,"ELEN":1,"WACA":7,"BONI":3,"WUPA":7,"GRCA":10,
                         "AMPH":1,"HOGB":0,"LCYN":8,"BURR":0,
                         "SEQU":0,"KICA":0,"TIOG":0,
                         "DIAB":0,"DECP":0,"EBEY":0,
                         "GOOS":0,"VALL":0,"MOKI":0,"NABR":11,
                         "BALD":8,"MEND":0,"PSUR":4,"LEOC":2 ][atlas.code] == i {
                        let goal=Freestyle.goals(for:atlas.code)[i]
                        guard let move=goal.move else { throw ParkContentError.invalid("Missing stamp move") }
                        try check(s.visitStop(i),"Stamp approach")
                        let visit=VisitCamera(d,state:dashboard)
                        var banked=false
                        for frame in 0..<405 {
                            let action=StampVerification.input(move,frame:frame)
                            let pose=visit.step(1/60,input:action,controls:KartControls())
                            if !banked && d.freestyle.hud.noticeID==goal.id { banked=d.bank() }
                            let hud=d.freestyle.hud
                            guard banked && hud.bankLeft < Freestyle.bankDuration-0.36 else { continue }
                            try check(hud.bankLeft>0 && hud.noticeID==goal.id && d.freestyle.cards[i].best>0,"Stamp and bank")
                            dashboard.outings.score=hud
                            view.freestyle=hud
                            dashboard.speed=mph(abs(pose.speed)*3.6)
                            camera.sight=visit.sight
                            view.resetSampling(phase:0)
                            try draw(camera,8)
                            try capture(atlas.code+"-Stamp",menu:true)
                            dashboard.outings.cards=d.freestyle.cards
                            dashboard.outings.stamp=i
                            dashboard.outings.panel = .passport
                            try capture(atlas.code+"-Passport",menu:true)
                            dashboard.outings.panel=nil
                            dashboard.outings.score = .init()
                            dashboard.speed=0
                            view.freestyle = .init()
                            break
                        }
                        try check(banked && d.freestyle.hud.bankLeft<Freestyle.bankDuration-0.36,"Stamp proof "+goal.id)
                    }
                    if !atlas.canGuide(i) {
                        print(String(format:"%@ • %@ • %d instances, %.2f m free drive",slug,stop.name,stream?.draws.instanceCount ?? view.ridge?.instanceCount ?? 0,moved))
                        return
                    }
                    try check(s.visitStop(i,guided:true) && s.touring,"No guide "+stop.name)
                    let start=s.position
                    let guideShot=[0,3,7].contains(i)
                    let frames=recording && guideShot ? 240:120
                    let guide=VisitCamera(d,state:dashboard)
                    view.resetSampling(phase:0)
                    for tick in 0..<frames {
                        _=guide.step(1/60,input:PBInput(),controls:KartControls())
                        if recording ? guideShot : profiling {
                            camera.sight=guide.sight
                            try draw(camera,tick==0 ? 5:1,shot:stop.name+" • guide")
                            if sampleFilm && tick == 120 { try capture(slug+"-Chase") }
                            try clip?.append(target)
                        }
                    }
                    try check(simd_distance(start,s.position)>1,"Guide stationary "+stop.name)
                    d.step(1/60,input)
                    try check(!s.touring && d.pose.y.isFinite,"Manual handoff "+stop.name)
                    print(String(format:"%@ • %@ • %d instances, %.2f m driven, guide and handoff OK",slug,stop.name,stream?.draws.instanceCount ?? view.ridge?.instanceCount ?? 0,moved))
                    if utah, let stream,let a=viewpoint(i) {
                        let p=SIMD2(a[0],a[1])
                        try stream.travel(p)
                        try stream.prepareCapture()
                        let eye=V3(Float(a[0]),Float(g.elevation(p)+a[4]),Float(a[1]))
                        let dir=normalize(V3(Float(a[2]-a[0]),0,Float(a[3]-a[1])))+V3(0,Float(tan(a[5] * .pi/180)),0)
                        camera.sight=Sight(eye:eye,direction:normalize(dir),fov:Float(a[6] * .pi/180),showKart:false,shadowCenter:eye)
                        view.resetSampling(phase:0)
                        try draw(camera,8)
                        if !sampleFilm { try capture(slug+"-View") }
                        if weather { try forecast(camera,slug+"-Vista") }
                        if let clip, [2,4,8].contains(i) {
                            let side=normalize(cross(dir,V3(0,1,0)))
                            for k in 0..<180 {
                                let t=Float(k)/179
                                let shift:Float = i == 8 ? 23 : i == 4 ? 9:3
                                let lens = eye + side*(shift*t) + V3(0,t*(i == 8 ? 14:3),0)
                                let focus = eye+normalize(dir)*(i == 8 ? 298:850)
                                camera.sight=Sight(eye:lens,direction:normalize(focus-lens),fov:Float(a[6] * .pi/180)*(1-t*0.085),showKart:false,shadowCenter:eye)
                                try draw(camera,1,shot:stop.name+" • aerial")
                                if sampleFilm && k==60 { try capture("Moki-Aerial") }
                                try clip.append(target)
                            }
                        }
                    }
                }
            }
            // Long lenses and water extend below the driver's horizon. Pan
            // across the full image twice with identical positions and time,
            // offsetting only the subpixel sequence. Advance the real waves,
            // clouds and steam. Comparing adjacent frames would count their
            // deliberate motion (and the camera motion) as instability.
            // Above the east rim looking west the entire lower frame is
            // continuous ground. At this height there are no trees over the
            // skyline. A cleared depth sample well below it means daylight
            // between terrain tiles, even if the temporal pass hides it.
            func checkSummitSeams(_ depth:MTLBuffer,frame:Int) throws {
                let values=depth.contents().assumingMemoryBound(to:Float.self)
                var first=Array(repeating:height,count:width)
                var holes=0,firstGap=(0,0)
                for row in 0..<height {
                    for x in 0..<width {
                        let z=values[row*width+x]
                        if z>0 {
                            if first[x]==height { first[x]=row }
                        } else if row>first[x]+8 {
                            if holes==0 { firstGap=(x,row) }
                            holes+=1
                        }
                    }
                }
                try check(holes==0 && first.max()! < height,
                    "Summit sweep \(frame) • \(holes) sky samples below horizon, first at \(firstGap)")
            }
            func sweep(_ sight:Sight,_ slug:String) throws {
                guard let depth=device.makeBuffer(length:height*width*4,options:.storageModeShared) else {
                    throw ParkContentError.invalid("Panorama depth buffer")
                }
                var drift=RaceVerification.Drift(width:width,height:height)
                var samples=[[UInt8]]()
                let right=normalize(cross(sight.direction,V3(0,1,0)))
                for passIndex in 0...1 {
                    view.resetSampling(phase:passIndex*3)
                    for frame in 0..<48 {
                        try autoreleasepool {
                            let t=Float(frame-32)/32
                            let eye=sight.eye+right*(t*0.34)
                            let direction=normalize(sight.direction+right*(t*sight.fov*0.108))
                            let shot=Sight(eye:eye,direction:direction,fov:sight.fov,showKart:false,shadowCenter:eye)
                            var pose=d.pose
                            pose.ticks+=UInt64(2*frame)
                            let label=frame<16 ? nil : slug+" • panorama"
                            try draw(Chase(sight:shot),1,shot:label,pose:pose)
                            if frame<16 {return}
                            let y=drift.landscape(target,fullFrame:true)
                            if passIndex==0 {
                                try view.readLandscapeDepth(depth,rows:height)
                                if atlas.code=="HAVO" && sight.eye.y>1050 && sight.direction.x < -0.75 {
                                    try checkSummitSeams(depth,frame:frame)
                                }
                                drift.measureScenery(y,depth:depth)
                                samples.append(y)
                                if frame==43 {try capture(slug+"-Pan")}
                            } else {
                                drift.compare(samples[frame-16],y)
                            }
                        }
                    }
                }
                results.append(drift.result(atlas.code+"-"+slug,"panorama"))
            }
            if !utah, let views, !flags.contains("--review-stops") {
                for (i,a) in views.enumerated() {
                    if flags.contains("--quick") && ![0,1,2,5,views.count-1].contains(i) { continue }
                    try autoreleasepool {
                        try check(a.count==7 && a.allSatisfy(\.isFinite),"Surveyed camera")
                        let p=SIMD2(a[0],a[1])
                        try stream?.prepareCapture(at:p)
                        let eye=V3(Float(p.x),Float(g.elevation(p)+a[4]),Float(p.y))
                        let d=normalize(V3(Float(a[2]-p.x),0,Float(a[3]-p.y)))+V3(0,Float(tan(a[5] * .pi/180)),0)
                        try check(eye.y.isFinite && d.x.isFinite,"Missing elevation for camera "+String(i))
                        let camera=Chase(sight:Sight(eye:eye,direction:normalize(d),fov:Float(a[6] * .pi/180),
                                                      showKart:false,shadowCenter:eye))
                        view.resetSampling(phase:0)
                        let slug=String(format:"%02d",i)
                        try draw(camera,8,shot:slug+" • overlook")
                        try capture(slug+"-View")
                        if panning, let sight=camera.sight { try sweep(sight,slug) }
                        if weather { try forecast(camera,slug+"-Vista") }
                    }
                }
                print("PASS • "+atlas.code+" surveyed views")
            }
            if stability || panning {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
                try encoder.encode(results).write(to:output.appendingPathComponent(panning ? "sweep.json":"stability.json"),options:.atomic)
            }
            try finish()
            if !selected.isEmpty {
                print("PASS • \(selected.count) \(district.name) starts • acceleration, guided drive and live takeover • \(stream?.generation ?? 1) terrain publications")
            }
            return
        }
        guard let stream else {throw ParkContentError.invalid("Missing Joshua Tree stream")}
        let cinematic=[14,4,10,12,20,23,1]
        let indices=CommandLine.arguments.contains("--quick") ? [0,1,11,14,4,10,12,20,23]:Array(atlas.stops.indices)
        try check(atlas.stops.count==25 && atlas.camps.count==517 && atlas.lines.count==650,"Incomplete atlas")
        for i in indices {
            try autoreleasepool {
                let stop=atlas.stops[i]
                let start=CACurrentMediaTime()
                try stream.travel(stop.point)
                try check(s.visitStop(i),"Unable to land at "+stop.name)
                let position=g.toRegion(s.position)
                try check(simd_distance(position,stop.point)<6 && g.ready(s.position) && d.pose.y.isFinite,"Bad location "+stop.name)
                let initial=d.pose
                var camera=Chase()
                camera.orbit=0
                camera.keepOrbit=true
                camera.yaw=Float(initial.heading)
                dashboard.trail=[s.position]
                let slug=String(format:"%02d",i)
                try draw(camera)
                try capture(slug+"-Drive")
                if i==14 || i==1 || i==0 {
                    try capture(slug+"-HUD",menu:true)
                    s.openAtlas()
                    dashboard.screen(.map)
                    try capture(slug+"-Atlas",menu:true)
                    dashboard.screen(.driving)
                }
                if i==12 || i==0 || i==17 || i==22 || cinematic.contains(i) {
                    let aim=initial.position
                    let length=clip != nil && cinematic.contains(i) ? 144:1
                    for frame in 0..<length {
                        let t=length>1 ? Float(frame)/Float(length-1):0.5
                        let h=Float(initial.heading)-0.21+t*0.44
                        let direction=V3(sin(h),0,-cos(h))
                        let v=aim+V3(0,7+18*t,0)-direction*(18-16*t)
                        let local=SIMD2(Double(v.x),Double(v.z))
                        let ground=g.elevation(local)
                        let eye=V3(v.x,max(v.y,Float(ground)+2.3),v.z)
                        camera.sight=Sight(eye:eye,direction:normalize(direction-V3(0,0.32+t*0.31,0)),fov:1.01,showKart:true,shadowCenter:aim)
                        try draw(camera,frame==0 ? 5:1,shot:stop.name+" • aerial")
                        if length>1 { try clip?.append(target) }
                        if frame==length/2 { try capture(slug+"-Air") }
                    }
                }
                var input=PBInput()
                input.throttle=1
                for _ in 0..<60 { _=d.step(1/60,input) }
                try check(g.ready(s.position) && d.pose.floorY.isFinite && d.pose.y.isFinite,"Drive left supported ground")
                let moved=simd_distance(initial.position,d.pose.position)
                print(String(format:"%@ • %@  %.2fs • %d instances, %.2f m travelled",slug,stop.name,CACurrentMediaTime()-start,stream.draws.instanceCount,moved))
            }
        }
        try finish()
        for (key,id) in [("jumbo","14"),("black","7"),("cotton","A22"),("indian","42")] {
            guard let index=atlas.camps.firstIndex(where:{$0.camp==key && $0.id==id}) else { throw ParkContentError.invalid("Missing "+key+" "+id) }
            try stream.travel(atlas.camps[index].point)
            try check(s.visitRegionalCamp(index),"Campsite "+key)
            try check(simd_distance(g.toRegion(s.position),atlas.camps[index].point)<5,"Incorrect site approach "+key)
            var camera=Chase()
            camera.yaw=Float(d.pose.heading)
            try draw(camera)
            try capture(key+"-Camp")
            if key=="cotton" {
                s.openAtlas()
                dashboard.screen(.map)
                s.focusSite(index)
                try capture("Campsites",menu:true)
                dashboard.screen(.driving)
            }
            try check(s.undo(),"Return from "+key)
        }
        print("PASS • \(indices.count) starts, two local survey districts, regional drives, campsite travel and undo, \(stream.generation) terrain publications")
    }
}

// Cross every live streaming boundary on the actual guide. Freeze the lens,
// pose, lighting and sample phase across each publication. A normal video
// conflates terrain changes with camera motion, especially on switchbacks.
extension RegionVerification {
    private struct Crossing: Codable {
        let metres, elevationChange, changedPercent: Double
        let x, z: Double
    }

    private static func traverse(output:URL,drive:Drive,dashboard:Dashboard,renderer:Renderer,
                                 stream:RegionStream,atlas:ParkAtlas,target:MTLTexture) throws {
        let session = drive.explore
        let ground = session.ground
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        let reader = RaceVerification.Drift(width:target.width,height:target.height)
        func sample(_ camera:Chase) throws -> [UInt8] {
            renderer.resetSampling(phase:0)
            guard let command = try renderer.render(pose:drive.pose,camera:camera,ground:ground,
                                                     descriptor:pass,explore:session) else {
                throw ParkContentError.invalid("Missing terrain comparison frame")
            }
            command.waitUntilCompleted()
            if let error = command.error { throw error }
            guard command.status == .completed else { throw ParkContentError.invalid("Terrain frame failed") }
            return reader.landscape(target)
        }

        var stops = atlas.stops.filter { atlas.canGuide($0.i) }
        let args = CommandLine.arguments
        if let flag = args.firstIndex(of:"--drive-index") {
            guard args.indices.contains(flag+1), let index = Int(args[flag+1]), let stop=stops.first(where:{ $0.i==index }) else {
                throw ParkContentError.invalid("Expected a stop with a guided drive")
            }
            stops = [stop]
        }
        // No run loop in this check. Install the same near meshes and
        // contact field synchronously, without speculative background work.
        session.previewTravel = { _ in }
        renderer.conditions = Conditions(code:atlas.code)
        var total = 0, distance = 0.0
        for stop in stops {
            let slug = String(format:"%02d",stop.i)
            try stream.prepareCapture(at:stop.point)
            guard let route = atlas.guide(stop.i), session.visitStop(stop.i,guided:true) else {
                throw ParkContentError.invalid("Cannot start "+stop.name)
            }
            let visit = VisitCamera(drive,state:dashboard)
            var entries = [Crossing]()
            var worst:(score:Double,before:CGImage,after:CGImage)?
            var frames = 0
            let controls = KartControls()
            print("Driving \(stop.name) • \(Int(route.span.rounded())) m")
            while !session.completed && frames < 360_000 {
                let pose = visit.step(1/60,input:PBInput(),controls:controls)
                frames += 1
                let p = session.absolute
                guard pose.y.isFinite, ground.ready(session.position), session.running || session.completed else {
                    throw ParkContentError.invalid("Guide stopped at \(session.tourMetres) m on \(stop.name)")
                }
                if !stream.needsRefresh(at:p) { continue }
                try autoreleasepool {
                    let camera = Chase(sight:visit.sight)
                    let h = ground.elevation(session.position)
                    let old = try sample(camera)
                    let oldImage = try Postcard.image(target)
                    try stream.prepareCapture(at:p)
                    let correction = abs(h-ground.elevation(session.position))
                    guard ground.ready(session.position), correction < 0.05 else {
                        throw ParkContentError.invalid("Ground changed \(correction) m on \(stop.name) at \(session.tourMetres) m")
                    }
                    guard !stream.needsRefresh(at:p) else {
                        throw ParkContentError.invalid("Stale patch at \(p) on \(stop.name) after \(session.tourMetres) m")
                    }
                    let new = try sample(camera)
                    var changed = 0
                    for k in old.indices where abs(Int(old[k])-Int(new[k]))>12 { changed += 1 }
                    let score = 100*Double(changed)/Double(old.count)
                    entries.append(Crossing(metres:session.tourMetres,elevationChange:correction,
                                            changedPercent:score,x:p.x,z:p.y))
                    if score > (worst?.score ?? -1) {
                        worst = (score,oldImage,try Postcard.image(target))
                        if args.contains("--ranges") {
                            let ranges=try renderer.changedRanges(old,new)
                            print(String(format:"%.1f m • %.4f%% • %@",session.tourMetres,score,ranges))
                        }
                    }
                    if entries.count.isMultiple(of:50) {
                        print("\(stop.name) • \(Int(session.tourMetres)) m • \(entries.count) crossings")
                    }
                }
            }
            guard session.completed, !session.touring, simd_distance(session.absolute,route.point(route.span))<5,
                  let worst, entries.count >= max(1,Int(route.span/125)) else { throw ParkContentError.invalid("Incomplete route "+stop.name) }
            for (side,frame) in [("before",worst.before),("after",worst.after)] {
                let url = try Postcard.save(frame,code:slug+"-"+side,to:output)
                let destination = output.appendingPathComponent(slug+"-"+side+".png")
                try Data(contentsOf:url).write(to:destination,options:.atomic)
                try FileManager.default.removeItem(at:url)
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
            try encoder.encode(entries).write(to:output.appendingPathComponent(slug+"-crossings.json"),options:.atomic)
            total += entries.count
            distance += route.span
            print(String(format:"PASS • %@ • %d matched UHD pairs • worst change %.3f%%",stop.name,entries.count,worst.score))
        }
        print("PASS • \(stops.count) drives • \(Int(distance.rounded())) m • \(total) terrain crossings at \(target.width) × \(target.height)")
    }
}
