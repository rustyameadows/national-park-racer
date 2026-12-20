import AppKit
import Metal
import QuartzCore
import SwiftUI
import simd

/// Drive the production atlas, contacts and Metal renderer from a single
/// session. Never write a visit, trip setting or postcard into the live profile.
@MainActor enum RegionVerification {
    static func run(output:URL,film:Bool) throws {
        _ = NSApplication.shared
        DeskArt.register()
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let flags=CommandLine.arguments
        let sampleFilm=flags.contains("--sample-film")
        let recording=film || sampleFilm
        let profiling=flags.contains("--profile")
        let dimensions=ReplayCapture(regionalFilm:recording)
        let width=dimensions.width,height=dimensions.height
        let spec=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:Renderer.format,width:width,height:height,mipmapped:false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let device=MTLCreateSystemDefaultDevice(),let target=device.makeTexture(descriptor:spec) else { throw ParkContentError.invalid("Regional target") }
        let utah=sampleFilm || flags.contains("--utah")
        let assets=try DriveAssets.load(driver:0,rivals:false,exploreCode:utah ? "VOGS":CommandLine.arguments.contains("--east") ? "SKUL":"JOTR")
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
        guard let stream=view.territory,let atlas=dashboard.parkAtlas else { throw ParkContentError.invalid("No regional content in app") }
        stream.attach(s,atlas:atlas)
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
            if !ok { throw ParkContentError.invalid(what+" • "+(stream.lastError ?? s.mapError)) }
        }
        func draw(_ camera:Chase,_ frames:Int=4,shot:String?=nil) throws {
            for sample in 0..<frames {
                try autoreleasepool {
                    guard let command=try view.render(pose:d.pose,camera:camera,ground:g,descriptor:pass,explore:s) else {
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
        if utah {
            try check(atlas.stops.count==10 && atlas.guides.count==10 && dashboard.arrivals.count==10,"Incomplete Cedar Mesa atlas")
            view.conditions.code="VOGS"
            // Use the same surveyed camera positions as the desktop reference set.
            struct Views: Decodable { let stops:[[Double]] }
            let survey=CommandLine.arguments.firstIndex(of:"--viewpoints").flatMap { i in
                CommandLine.arguments.indices.contains(i+1) ? URL(fileURLWithPath:CommandLine.arguments[i+1]):nil
            }
            let views=try survey.map { try JSONDecoder().decode(Views.self,from:Data(contentsOf:$0)).stops }
            let selected = sampleFilm ? [8,0,3] : film ? [8,0,7,1,3,4,5,6,9,2] : flags.contains("--quick") ? [0,2,3,7]:Array(atlas.stops.indices)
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
                    dashboard.arrivalByPark["VOGS"]=i
                    try check(dashboard.selectedRegionStop?.i == i,"Arrival menu")
                    try stream.travel(stop.point)
                    try stream.prepareCapture()
                    try check(stream.draws.towerCount==15 && stream.draws.towerError==nil,"Missing skyline or rock mesh")
                    try check(s.visitStop(i) && g.ready(s.position) && simd_distance(s.position,stop.point)<6,"Drive start "+stop.name)
                    let initial=d.pose
                    var camera=Chase()
                    camera.orbit=0
                    camera.keepOrbit=true
                    camera.yaw=Float(initial.heading)
                    dashboard.trail=[s.position]
                    view.resetSampling(phase:0)
                    try draw(camera,6)
                    if !sampleFilm { try capture(slug+"-Drive") }
                    if !sampleFilm && [0,2,3,7].contains(i) {
                        try capture(slug+"-HUD",menu:true)
                        s.openAtlas()
                        dashboard.screen(.map)
                        try capture(slug+"-Atlas",menu:true)
                        dashboard.screen(.destinations,ExploreStop.all.count-1)
                        try capture(slug+"-Menu",menu:true)
                        dashboard.screen(.driving)
                    }
                    var input=PBInput()
                    input.throttle=1
                    for _ in 0..<60 { d.step(1/60,input) }
                    let moved=simd_distance(initial.position,d.pose.position)
                    try check(moved>1 && d.pose.floorY.isFinite && g.ready(s.position),"No movement "+stop.name)
                    if i==4 {
                        try check(s.visitStop(i),"Roll approach")
                        var received=false, banked=false
                        view.resetSampling(phase:0)
                        for frame in 0..<300 {
                            var action=PBInput()
                            action.throttle=frame<211 ? 1:0
                            action.jump=(72..<126).contains(frame) ? 1:0
                            if (134...145).contains(frame) { action.steer=0.59 }
                            if frame==141 { action.jumpPressed=1 }
                            let pose=d.step(1/60,action)
                            if d.freestyle.hud.noticeID=="rooster" {
                                received=true
                                if !banked && d.freestyle.hud.noticeLeft < Freestyle.stampDuration-0.32 { banked=d.bank() }
                            }
                            let hud=d.freestyle.hud
                            dashboard.outings.score=hud
                            view.freestyle=hud
                            dashboard.speed=mph(abs(pose.speed)*3.6)
                            camera.update(1/60,pose:pose)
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
                        dashboard.outings.cards=d.freestyle.cards
                        dashboard.outings.stamp=i
                        view.freestyle = .init()
                        dashboard.outings.panel = .passport
                        try capture("Cedar-Passport",menu:true)
                        dashboard.outings.panel=nil
                        dashboard.outings.score = .init()
                        dashboard.speed=0
                    }
                    try check(s.visitStop(i,guided:true) && s.touring,"No guide "+stop.name)
                    let start=s.position
                    let guideShot=[0,3,7].contains(i)
                    let frames=recording && guideShot ? 240:120
                    view.resetSampling(phase:0)
                    for tick in 0..<frames {
                        let pose=d.step(1/60,PBInput())
                        if guideShot && (recording || profiling) {
                            if tick==0 { camera.yaw=Float(pose.heading) }
                            camera.update(1/60,pose:pose)
                            try draw(camera,tick==0 ? 5:1,shot:stop.name+" • guide")
                            if sampleFilm && tick == 120 { try capture(slug+"-Chase") }
                            try clip?.append(target)
                        }
                    }
                    try check(simd_distance(start,s.position)>1,"Guide stationary "+stop.name)
                    d.step(1/60,input)
                    try check(!s.touring && d.pose.y.isFinite,"Manual handoff "+stop.name)
                    print(String(format:"%@ • %@ • %d instances, %.2f m driven, guide and handoff OK",slug,stop.name,stream.draws.instanceCount,moved))
                    if let a=viewpoint(i) {
                        let p=SIMD2(a[0],a[1])
                        try stream.travel(p)
                        try stream.prepareCapture()
                        let eye=V3(Float(a[0]),Float(g.elevation(p)+a[4]),Float(a[1]))
                        let dir=normalize(V3(Float(a[2]-a[0]),0,Float(a[3]-a[1])))+V3(0,Float(tan(a[5] * .pi/180)),0)
                        camera.sight=Sight(eye:eye,direction:normalize(dir),fov:Float(a[6] * .pi/180),showKart:false,shadowCenter:eye)
                        view.resetSampling(phase:0)
                        try draw(camera,8)
                        if !sampleFilm { try capture(slug+"-View") }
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
            try finish()
            print("PASS • \(selected.count) Utah starts • acceleration, guided drive and live takeover • \(stream.generation) terrain publications")
            return
        }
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
