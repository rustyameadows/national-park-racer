import Foundation
import simd

/// Native counterpart to web/gpu/tests/cedar.mjs. The same released atlas,
/// ten Field.build starts, wheel solver and collision queries used in play.
@main enum UtahTests {
    typealias Point = SIMD2<Double>
    static func check(_ ok: Bool,_ message: @autoclosure () -> String) throws {
        if !ok { throw ParkContentError.invalid(message()) }
    }
    private final class Terrain {
        let ground: SkullRockGround
        init(_ ground: SkullRockGround) { self.ground = ground }
    }
    static func depart(_ ground: SkullRockGround,_ stop: ParkAtlas.Stop, ticks: Int) throws {
        let terrain = Terrain(ground)
        let context = Unmanaged.passUnretained(terrain).toOpaque()
        guard let engine = PBExploreCreate({ ptr,x,z,_,cap in
            guard let ptr else { return .nan }
            return Unmanaged<Terrain>.fromOpaque(ptr).takeUnretainedValue().ground.wheelFloor(x:x,z:z,cap:cap)
        },context) else { throw ParkContentError.invalid("Kart creation") }
        defer { PBExploreDestroy(engine); withExtendedLifetime(terrain) {} }
        PBExploreSetSurfaceQuery(engine) { ptr,x,z,h in
            guard let ptr else { return 0 }
            return Int32(Unmanaged<Terrain>.fromOpaque(ptr).takeUnretainedValue().ground.surface(x:x,z:z,floorY:h))
        }
        try check(PBExploreReset(engine,stop.x+10320,stop.z+1800,stop.heading) == 1,"Spawn at "+stop.name)
        var actions = PBInput()
        actions.throttle = 1
        for _ in 0..<ticks { _ = PBExploreStep(engine,1.0/60,actions) }
        let pose = PBExplorePose(engine)
        try check(pose.y.isFinite && pose.distance>0 && (ticks<60 || pose.distance>2),
                  "No forward travel at "+stop.name)
    }
    @MainActor static func run(_ url: URL) throws {
        let store = ParkContent(root:url)
        let atlas = try ParkAtlas(content:store,code:"VOGS")
        let ground = try SkullRockGround(content:store,code:"VOGS")
        let initial = SkullRockGround.utahStart
        let startHeight = ground.elevation(initial)
        try check(ground.regional && ground.regionOrigin == .zero && ground.companion == nil &&
                  atlas.stops[0].point == initial && atlas.stops[0].heading == SkullRockGround.utahHeading &&
                  atlas.camps.isEmpty && atlas.landmarks.count == 5,"Utah chart and spawn")
        try check(ground.ready(initial) && !ground.ready(initial+Point(15,0)) &&
                  !ground.ready([10320,1800]) && !ground.elevation([10320,1800]).isFinite,
                  "Unloaded terrain was available for travel")
        try depart(ground,atlas.stops[0],ticks:10)
        let worker = RegionWorker(content:store,script:url.appendingPathComponent("region-worker.js"),code:"VOGS")
        #if UTAH_DRIVES
        let kart = try Drive(ground:ground,defaults:nil)
        try checkCameraPrecision(atlas)
        try guideResumes(atlas)
        try check(kart.freestyle.enabled && kart.freestyle.cards.count == atlas.stops.count+1,"Utah scoring default")
        #endif
        var metres = 0.0, samples = 0
        var firstPage: RegionContact?, lastPage: RegionContact?
        for stop in atlas.stops {
            guard let guide = atlas.guide(stop.i) else { throw ParkContentError.invalid("No guide for "+stop.name) }
            let start = guide.point(0)
            try check(atlas.canGuide(stop.i) && simd_distance(start,stop.point)<4 &&
                      cos(guide.heading-stop.heading)>0.98,"Guide origin "+stop.name)
            let bounds = CGRect(x:stop.x-120,y:stop.z-120,width:240,height:240)
            let tiles = atlas.visibleTiles(bounds,scale:0.10)
            try check(tiles.contains { atlas.tileRect($0).contains(CGPoint(x:stop.x,y:stop.z)) && atlas.tile($0) != nil },
                      "Missing detail at "+stop.name)
            for i in stride(from:0,to:guide.samples.count,by:60) {
                let q = guide.samples[i]
                try check(atlas.contains([q.x,q.y]) && simd_distance(guide.point(q.z),Point(q.x,q.y))<0.005,
                          "Guide sample outside chart "+stop.name)
            }
            samples += guide.samples.count
            metres += guide.span
            let patch = try worker.prepareSync(x:stop.x,z:stop.z)
            let contact = try patch.contact()
            ground.install(contact)
            lastPage = contact
            let y = ground.elevation(stop.point)
            if stop.i == 0 {
                try check(abs(y-startHeight)<0.001,"First patch changed spawn elevation")
                firstPage = contact
            }
            try check(ground.ready(stop.point) && (1050...2150).contains(y+atlas.utm.z) &&
                      ground.safe(stop.point,walking:true) && ground.safe(stop.point,walking:false),"Unsafe "+stop.name)
            let axis = Point(sin(stop.heading),-cos(stop.heading))
            for j in 0...40 {
                let p = stop.point + axis*(Double(j)*0.5)
                let x = p.x+10320, z = p.y+1800
                let road = ground.surface(x:x,z:z)
                let h = ground.elevation(p)
                let pushed = ground.contact(x:x,z:z,radius:0.75,limit:h+46,chip:0)
                try check([5,6].contains(road) && !ground.deep(p) && ground.waterLevel(p) == 0 &&
                          h.isFinite && hypot(pushed.x-x,pushed.z-z)<0.001,"Departure lane "+stop.name)
            }
            try depart(ground,stop,ticks:60)
            #if UTAH_DRIVES
            try stamp(kart,stop)
            #endif
            print("PASS",stop.name,Int((y+atlas.utm.z).rounded()),"m ASL •",Int(guide.span.rounded()),"m guide")
        }
        // Begin the flight after driving. A real travel command deliberately
        // discards the previous return point when it relocates the kart.
        guard let firstPage, let lastPage else { throw ParkContentError.invalid("Missing flight pages") }
        ground.install(firstPage)
        ground.parkContact()
        ground.install(lastPage)
        ground.restoreContact()
        try check(ground.ready(initial) && abs(ground.elevation(initial)-startHeight)<0.001 &&
                  !ground.ready(atlas.stops[9].point),"Flight did not restore the original contact sheet")
        print("PASS •",samples,"guide samples •",Int(metres.rounded()),"m • 10 starts, 20 m lanes, kart and walker")
        try checkRoots(worker)
        #if UTAH_DRIVES
        try check(kart.freestyle.hud.discovered == 10,"Ten Utah stamps")
        if !CommandLine.arguments.contains("--stamps-only") { try drives(ground,atlas,worker) }
        #endif
    }
    // Keep the same camera with both patches. Inspect the 1 m → 4 m
    // transition and the 4 m → 8 m transition independently.
    static func checkRoots(_ worker:RegionWorker) throws {
        func placed(_ at:Point,_ center:SIMD2<Float>) throws -> [SIMD3<Float>:Float] {
            let patch=try worker.prepareSync(x:at.x,z:at.y)
            var result=[SIMD3<Float>:Float]()
            try check(patch.mesaRoots.count==patch.actors.count/40,"No Utah render roots")
            patch.actors.withUnsafeBytes { raw in
                let a=raw.bindMemory(to:Float.self)
                for (i,root) in patch.mesaRoots.enumerated() {
                    let n=i*10, p=SIMD2(a[n+1],a[n+3])
                    let d=simd_distance(p,center)
                    let eye=simd_abs(p-center), reach=max(eye.x,eye.y)
                    guard d<506, root.y==0 || d<root.y else { continue }
                    let mesh=patch.meshNames[Int(a[n])]
                    guard mesh.hasPrefix("cedar") || mesh.hasPrefix("scrub") || mesh.hasPrefix("ledge") else { continue }
                    let delta=simd_abs(p-SIMD2(Float(at.x),Float(at.y)))
                    let r=max(delta.x,delta.y)
                    func blend(_ start:Float,_ end:Float) -> Float {
                        let t=max(0,min(1,(reach-start)/(end-start)))
                        return t*t*(3-2*t)
                    }
                    let y=a[n+2]+(r<128 ? root.x*blend(58,86):root.x)
                    let soil=y+(r<300 ? root.z*blend(172,212):root.z+root.w*blend(358,444))
                    result[SIMD3(p,a[n])]=soil
                }
            }
            return result
        }
        for (label,a,b,eye) in [
            ("Moki Ascent",Point(256,-128),Point(192,-128),SIMD2<Float>(222,-152)),
            ("Dugway shoulder",Point(192,704),Point(192,768),SIMD2<Float>(215,738)),
            ("Castle Butte",Point(7296,-4032),Point(7296,-4096),SIMD2<Float>(7308,-4066)),
            ("Rooster Butte",Point(11840,0),Point(11840,64),SIMD2<Float>(11871,34)),
            ("Southern Loop",Point(1472,2432),Point(1472,2368),SIMD2<Float>(1443,2398)),
            ("Muley Point",Point(-4288,3904),Point(-4224,3904),SIMD2<Float>(-4254,3883))
        ] {
            let old=try placed(a,eye), new=try placed(b,eye)
            var near=0,shoulder=0,far=0,worst:Float=0
            for (id,y) in old {
                guard let next=new[id] else { continue }
                let r=simd_abs(SIMD2(id.x,id.y)-eye)
                let reach=max(r.x,r.y)
                if reach<=150 { near+=1 }
                else if reach<304 { shoulder+=1 }
                else { far+=1 }
                worst=max(worst,abs(next-y))
            }
            try check(near>1000 && shoulder>500 && far>10 && worst<0.01,"Unstable plants at \(label) • \(near)/\(far) • \(worst) m")
            print("PASS •",label,near,"near,",shoulder,"shoulder and",far,"distant plants and rocks • greatest movement",worst,"m")
        }
        try checkLight()
    }
    static func checkLight() throws {
        let side=1536
        func channel(_ x:Int,_ y:Int)->Int { (y*side+x)*4+3 }
        var old=Data(repeating:0,count:side*side*4), new=old
        for (base,step) in [(0,8),(512,32)] {
            let i=channel(255+512/step,base+257-512/step)
            let j=channel(255,base+257)
            old[i]=152
            new[j]=78
            new[j-2]=70
            old[i+4]=42
            new[j+4]=99
            new[j+3]=123
        }
        let next=SurveyLight.carry(new,from:old,east:512,south:-512)
        var expected=new
        expected[channel(255,257)]=152
        expected[channel(255,769)]=152
        try check(next==expected,"Sunlight reprojection changed a road, another cell or fresh terrain")
        try check(SurveyLight.carry(new,from:old,east:2048,south:0)==new,"Prior sunlight followed a map jump")
        print("PASS • 8 and 32 m sunlight grids retain visibility, roads and new relief")
    }
    #if UTAH_DRIVES
    /// Project the optical axis at every arrival and through a full pan.
    /// Translation must have no effect on where a direction lands in UHD.
    static func checkCameraPrecision(_ atlas:ParkAtlas) throws {
        let lens:Float = 22 * .pi / 180
        let projection = perspective(aspect:16.0/9.0,fov:lens)
        var worst:Float = 0
        for stop in atlas.stops {
            let eye = V3(Float(stop.x),172,Float(stop.z))
            for i in 0..<360 {
                let angle = Float(i) * .pi / 180
                let ray = normalize(V3(sin(angle),-0.19,-cos(angle)))
                let camera = Sight(eye:eye,direction:ray,fov:lens,showKart:false)
                let clip = projection * (camera.view.1 * V4(ray,0))
                let error = hypot(1920*clip.x,1080*clip.y)/clip.w
                try check(error.isFinite && error>=0 && error<0.01,"Optical axis moved at "+stop.name)
                worst = max(worst,error)
            }
        }
        print("PASS • 4K camera bearings • maximum center error",worst,"pixels")
        try checkHistory(atlas)
    }

    /// A straight drive should keep the rider still in the chase view.
    /// A road point at the same depth shifts by the measured travel.
    /// Check the two reprojections separately at the actual map offsets.
    static func checkHistory(_ atlas:ParkAtlas) throws {
        let projection=perspective(aspect:16/9,fov:0.88)
        let local=V4(0.46,0.23,0.53,1)
        var worst:Float=0
        func pixel(_ p:V4)->SIMD2<Float> { SIMD2(1920*p.x,1080*p.y)/p.w }
        for stop in atlas.stops {
            for i in 0..<72 {
                let yaw=Float(i)*Float.pi/36
                let move=V3(sin(yaw),0,-cos(yaw))*0.4
                let p=V3(Float(stop.x)*1.62,172,Float(stop.z)*1.62)
                func space(_ point:V3)->CameraSpace {
                    let model=translation(point)*rotation(-yaw,V3(0,1,0))
                    let kart=RaceKart(driver:0,position:point,model:model,pose:PBPose(),heading:yaw,
                                      station:0,lane:0,speed:24,visible:true,path:0)
                    let (eye,view,offset)=Chase.racing(kart).raceView(kart)
                    return CameraSpace(clip:projection*view,eye:V4(eye,1),remainder:V4(offset-(eye-point),1),
                                       model:model,relative:V4(-offset,1))
                }
                let prior=space(p),now=space(p+move)
                let clip=now.projection*(now.body*local)
                let history=now.history(from:prior)
                let kart=distance(pixel(history.kart*clip),pixel(clip))
                let road=prior.projection*(translation((p+move)-p)*prior.body*local)
                let ground=distance(pixel(history.world*clip),pixel(road))
                try check(kart<0.01 && ground<0.01,"History drift at "+stop.name)
                worst=max(worst,kart,ground)
            }
        }
        print("PASS • 4K road and rider reprojection • maximum error",worst,"pixels")
    }

    static func stamp(_ kart:Drive,_ stop:ParkAtlas.Stop) throws {
        let fs = kart.freestyle
        let card = fs.cards[stop.i]
        try check(stop.mode == card.id && card.point == stop.point && !card.unlocked,"Passport pin at "+stop.name)
        try check(kart.relocate(stop.point,heading:stop.heading),"Freestyle arrival at "+stop.name)
        for frame in 0..<420 {
            var input = PBInput()
            input.throttle = 1
            switch card.id {
            case "switchbacks":
                if frame>48 { input.jump = 1; input.steer = 0.95 }
            case "cedars": input.boost = 1
            case "highways": input.boost = frame%156<110 ? 1:0
            default:
                let part = frame%195
                input.jump = (9..<67).contains(part) ? 1:0
                if ["gods","dugway","ascent"].contains(card.id) { input.boost = 1 }
                if ["muley","rooster","dugway"].contains(card.id) && part==80 { input.jumpPressed = 1 }
                if card.id=="rooster" && (72...91).contains(part) { input.steer = 0.8 }
            }
            kart.step(1/60,input)
            if fs.hud.noticeID == card.id {
                try check(fs.cards[stop.i].best>0 && fs.hud.discovered==stop.i+1,"Stamp score at "+stop.name)
                print("STAMP",card.id,fs.cards[stop.i].best,"points at frame",frame)
                return
            }
        }
        throw ParkContentError.invalid("Unreached stamp "+card.id)
    }
    @MainActor static func drives(_ ground: SkullRockGround,_ atlas: ParkAtlas,_ worker: RegionWorker) throws {
        let driver = try Drive(ground:ground,defaults:nil)
        let s = driver.explore
        s.installAtlas(atlas)
        var pages = 0
        s.prepareTravel = { p in
            do {
                ground.install(try worker.prepareSync(x:p.x,z:p.y).contact())
                pages += 1
                return true
            } catch { print("PATCH",p,error); return false }
        }
        for i in [0,7,8,2,3,4,6,5,9,1] {
            let stop = atlas.stops[i]
            guard let route = atlas.guide(i) else { throw ParkContentError.invalid(stop.name) }
            s.walking = true
            try check(s.visitStop(i) && s.walking,"Walk at "+stop.name)
            let from = s.absolute
            for _ in 0..<60 { _ = driver.stride(1/60,travel:[0,1],fast:false,stop:false,yaw:stop.heading) }
            try check(simd_distance(s.absolute,from)>1.6 && driver.pose.y.isFinite,"Walk blocked at "+stop.name)
            s.walking = false
            try check(s.visitStop(i,guided:true) && s.regionalGuide?.stop == i,"Guide at "+stop.name)
            let first = pages, level = driver.pose.y
            var frames = 0, previous = s.absolute, low = level, high = level
            while !s.completed && frames<60_000 {
                guard let p = s.tourStep(0.1,input:PBInput()), p.y.isFinite,
                      s.running || s.completed, simd_distance(s.absolute,previous)<5 else {
                    throw ParkContentError.invalid("Interrupted "+stop.name+" at "+String(s.tourMetres)+" m • "+s.notice)
                }
                low = min(low,p.y); high = max(high,p.y)
                frames += 1; previous = s.absolute
            }
            let rise = driver.pose.y-level
            try check(s.completed && !s.touring && !s.walking && simd_distance(s.absolute,route.point(route.span))<5,
                      "Guide did not hand back the kart at "+stop.name)
            try check(pages>first+3 && driver.pose.speed>0,"Streaming or final speed at "+stop.name)
            if i==7 { try check(rise < -200,"Expected descent on the Dugway") }
            if i==8 { try check(rise > 200,"Expected ascent on the Dugway") }
            print("PASS",stop.name,"• walk + full drive •",pages-first,"page changes • net",Int(rise),"m • relief",Int(high-low),"m")
        }
        print("PASS • 10 walks and complete guided drives •",pages,"terrain patches")
    }
    #endif
    @MainActor static func main() {
        do {
            let root = URL(fileURLWithPath:CommandLine.arguments[1])
            #if UTAH_DRIVES
            if CommandLine.arguments.contains("--mojave") {
                try mojave(root)
                return
            }
            #endif
            try run(root)
        }
        catch { print("FAIL",error); exit(1) }
    }
}
