import Foundation
import simd

@main private enum RegionContactTests {
    typealias Point = SIMD2<Double>
    struct Site: Decodable {
        let i: Int
        let x, z, heading: Double
        let name: String
        let points: [Reference]
    }
    struct Reference: Decodable {
        let x, z, y, water, supportBelowStep, supportFromAbove, cx, cz: Double
        let surface: UInt8
    }
    final class World {
        let ground: SkullRockGround
        init(_ ground: SkullRockGround) { self.ground = ground }
    }
    static func check(_ value: Bool, _ why: @autoclosure () -> String) throws {
        if !value { throw ParkContentError.invalid(why()) }
    }
    static func accelerate(_ g: SkullRockGround, from p: Point, heading: Double, name: String) throws -> Point {
        let context = World(g)
        let raw = Unmanaged.passUnretained(context).toOpaque()
        guard let engine = PBExploreCreate({ address,x,z,_,cap in
            guard let address else { return .nan }
            return Unmanaged<World>.fromOpaque(address).takeUnretainedValue().ground.wheelFloor(x:x,z:z,cap:cap)
        },raw) else { throw ParkContentError.invalid("No vehicle") }
        defer { PBExploreDestroy(engine); withExtendedLifetime(context) {} }
        PBExploreSetSurfaceQuery(engine) { address,x,z,h in
            guard let address else { return 0 }
            return Int32(Unmanaged<World>.fromOpaque(address).takeUnretainedValue().ground.surface(x:x,z:z,floorY:h))
        }
        try check(PBExploreReset(engine,p.x+10320,p.y+1800,heading)==1,name+" kart placement")
        let original = PBExplorePose(engine)
        try check(PBExploreReset(engine,800000,800000,0)==0 && PBExplorePose(engine).y==original.y,"Failed travel replaced the last stable pose")
        var input = PBInput()
        input.throttle = 1
        var pose = original
        for _ in 0..<60 { pose = PBExploreStep(engine,1.0/60,input) }
        try check(pose.distance>0.1 && pose.y.isFinite && abs(pose.pitch)<1.25,name+" kart stalled at "+String(describing:p))
        return Point(pose.x-10320,pose.z-1800)
    }
    static func drive(_ g: SkullRockGround, point: Point, site: Site) throws {
        guard let p = g.safeSpot(point,walking:false) else { throw ParkContentError.invalid(site.name+" has no safe kart position") }
        _ = try accelerate(g,from:p,heading:site.heading,name:site.name)
        var walker = Walker(ground:g)
        guard let q = g.safeSpot(point,walking:true) else { throw ParkContentError.invalid(site.name+" has no safe walking position") }
        try check(walker.place(q,heading:site.heading),site.name+" on foot")
        let walk = walker.step(0.1,travel:[0,1],fast:false,stop:false,yaw:site.heading)
        try check(walk.y.isFinite && walk.distance>0,site.name+" first walking step")
    }
    static func site(_ p: Point) -> Int {
        if p.x >= -480 && p.x<1152 && p.y >= -864 && p.y<768 { return 1 }
        if p.x>=9264 && p.x<=10608 && p.y>=1480 && p.y<=2696 { return 2 }
        return 0
    }
    static func crossings(_ g: SkullRockGround, _ worker: RegionWorker, atlas: ParkAtlas) throws {
        var count = 0, maximum = 0.0
        for guide in atlas.guides {
            var prior = guide.point(0)
            for q in guide.samples {
                let p = Point(q.x,q.y)
                defer { prior = p }
                if site(p)==site(prior) { continue }
                g.install(try worker.prepareSync(x:p.x,z:p.y).contact())
                var a = prior, b = p
                for _ in 0..<20 {
                    let mid = (a+b)*0.5
                    if site(mid)==site(a) { a = mid } else { b = mid }
                }
                let delta = abs(g.elevation(a)-g.elevation(b))
                let dir = normalize(p-prior)
                for i in -60...60 {
                    let t = a+dir*(Double(i)*0.1)
                    let h = g.wheelFloor(x:t.x+10320,z:t.y+1800,cap:.infinity)
                    try check(g.ready(t) && h.isFinite,guide.title+" missing contact at "+String(describing:t))
                }
                let start = a-dir*2.3
                let heading = atan2(dir.x,-dir.y)
                let driven = try accelerate(g,from:start,heading:heading,name:guide.title)
                try check(simd_dot(driven-a,dir)>1,guide.title+" kart stopped at "+String(describing:driven))
                var walker = Walker(ground:g)
                try check(walker.place(start,heading:heading),"Missing pedestrian approach")
                for _ in 0..<125 {
                    walker.step(1.0/60,travel:[0,1],fast:false,stop:false,yaw:heading)
                }
                let walked = Point(walker.pose.x-10320,walker.pose.z-1800)
                try check(simd_dot(walked-a,dir)>1 && walker.pose.y.isFinite,
                          guide.title+" walker stopped at "+String(describing:walked)+" "+walker.blocking)
                let eye = V3(Float(start.x),Float(g.elevation(start)+7),Float(start.y))
                let direction = V3(Float(dir.x),0,Float(dir.y))
                var camera = Overlook(ground:g,parked:start,walking:false,eye:eye,direction:direction)
                for _ in 0..<50 { camera.step(1.0/60,stick:[0,1],vertical:0,fast:true) }
                try check(simd_dot(camera.point-a,dir)>12 && camera.level.isFinite,guide.title+" flight stopped at seam")
                print(guide.title, "seam",a,"height difference",delta)
                try check(delta<0.144,guide.title+" tire could not cross the seam")
                maximum = max(maximum,delta)
                count += 1
            }
        }
        try check(count==3,"Expected 3 authored-to-streamed route crossings")
        print("PASS • Three guide crossings by kart, on foot and in flight, maximum seam height",maximum,"m")
    }
    static func traverse(_ g: SkullRockGround, _ worker: RegionWorker, atlas: ParkAtlas) throws {
        guard let guide = atlas.guide(11) else { throw ParkContentError.invalid("Missing Hidden Valley drive") }
        let count = Int(ceil(guide.span / 80)), step = guide.span/Double(count)
        var sample = 0, swaps = 0, maximum = 0.0, regional = 0.0
        var previous = 0.0, lastY = Double.nan
        for i in 0...count {
            let d = Double(i)*step, focus = guide.point(d)
            let overlap = (-2...2).map { guide.point(d-step/2+Double($0)*2) }
            let old = i==0 ? [] : overlap.map { g.elevation($0) }
            let tile = try worker.prepareSync(x:focus.x,z:focus.y).contact()
            g.install(tile)
            if i>0 {
                for (j,y) in old.enumerated() {
                    let shift = abs(g.elevation(overlap[j])-y)
                    try check(shift<0.01,"Rolling sheet mismatch at "+String(describing:overlap[j])+" Δ "+String(shift))
                    maximum = max(maximum,shift)
                    swaps += 1
                }
            }
            let until = i == count ? Double.infinity : d+step/2
            while sample<guide.samples.count && guide.samples[sample].z<=until {
                let v = guide.samples[sample], p = Point(v.x,v.y)
                let y = g.elevation(p)
                try check(g.ready(p,margin:4) && y.isFinite && tile.distance(p)<110,
                          "Unloaded guide sample "+String(sample)+" "+String(describing:p))
                if lastY.isFinite {
                    try check(abs(y-lastY)<0.3,"Abrupt guide step at sample "+String(sample)+" Δ "+String(y-lastY))
                    if site(p)==0 { regional += v.z-previous }
                }
                lastY = y
                previous = v.z
                sample += 1
            }
        }
        try check(sample==guide.samples.count && regional>12000,"Guide ended before Skull Rock")
        print("PASS •",guide.title,guide.span,"m,",sample,"samples,",regional,"m between resident sites,",swaps,"overlaps, max shift",maximum,"m")
    }
    static func flight(_ g: SkullRockGround, _ worker: RegionWorker) throws {
        let start = Point(22501.5,9716.5)
        let first = try worker.prepareSync(x:start.x,z:start.y).contact()
        g.install(first)
        g.parkContact()
        let h = g.elevation(start)
        var camera = Overlook(ground:g,parked:start,walking:false,
                              eye:V3(Float(start.x),Float(h+6),Float(start.y)),direction:[1,0,0])
        for _ in 0..<240 { camera.step(1.0/60,stick:[0,1],vertical:1,fast:true) }
        let hold = camera.point
        try check(hold.x-start.x>70 && first.distance(hold)<121 && g.ready(hold,margin:1),
                  "Flight crossed a missing page or stopped when the reticle left it")
        try check(camera.landing == nil && camera.level.isFinite,"Flight offered an unsurveyed landing")
        let next = try worker.prepareSync(x:hold.x,z:hold.y).contact()
        let previous = g.elevation(hold)
        g.install(next)
        try check(abs(g.elevation(hold)-previous)<0.001,"Sheet change moved the ground")
        for _ in 0..<60 { camera.step(1.0/60,stick:[0,1],vertical:0,fast:true) }
        try check(camera.point.x>hold.x+40 && camera.level.isFinite,"Flight did not resume")
        g.restoreContact()
        try check(g.elevation(start)==h && !g.ready(camera.point),"Flight did not restore the original sheet")
        print("PASS • Flight waits at a missing sheet, resumes, then returns to the parked kart")
    }
    static func run() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        let content = ParkContent(root:root)
        let url = URL(fileURLWithPath:CommandLine.arguments[2])
        let stations = try JSONDecoder().decode([Site].self,from:Data(contentsOf:url))
        let regions = try ["JOTR","SKUL"].map { try SkullRockGround(content:content,code:$0) }
        let worker = RegionWorker(content:content,script:root.appendingPathComponent("region-worker.js"))
        var count = 0, moved = 0, maxError = 0.0
        let ground = regions[0]
        try check(ground.regional && ground.companion?.code=="SKUL" && regions[1].trailSurvey != nil,"Both resident sites required")
        try check(!ground.ready([33335.1,29717.1]) && ground.safeSpot([33335.1,29717.1],walking:false)==nil,"Unloaded landing accepted")
        for site in stations {
            let h = try worker.prepareSync(x:site.x,z:site.z).contact()
            for g in regions {
                g.install(h)
                let origin = g.regionOrigin.y-46
                if site.i<25 {
                    let p = g.fromRegion(Point(site.x,site.z))
                    try check(g.ready(p),site.name+" unavailable")
                    try drive(g,point:p,site:site)
                    moved += 1
                }
                for q in site.points {
                    let p = g.fromRegion(Point(q.x,q.z))
                    let x = p.x+10320, z = p.y+1800
                    let y = g.altitude(x:x,z:z)+origin
                    let low = g.support(x:x,z:z,altitude:q.y-origin,cap:q.y+0.22-origin)+origin
                    let top = g.support(x:x,z:z,altitude:q.y-origin,cap:.infinity)+origin
                    let v = g.contact(x:x,z:z,radius:0.42,limit:q.y+0.12-origin,chip:0.05)
                    let shove = g.toRegion(Point(v.x-10320,v.z-1800))
                    let d = max(abs(y-q.y),abs(g.waterLevel(p)-q.water),abs(low-q.supportBelowStep),abs(top-q.supportFromAbove),
                                abs(shove.x-q.cx),abs(shove.y-q.cz))
                    try check(y.isFinite && d<0.00001 && g.surface(x:x,z:z)==q.surface,
                              "Contact mismatch at "+site.name+" "+String(describing:p)+" delta "+String(d))
                    maxError = max(maxError,d)
                    count += 1
                }
            }
            if site.i==2 { ground.parkContact() }
            if site.i==3 {
                let parked = Point(stations[2].x,stations[2].z)
                try check(ground.ready(parked),"Flight lost the parked kart")
                ground.restoreContact()
                try check(ground.ready(parked) && !ground.ready(Point(site.x,site.z)),"Flight return failed")
            }
        }
        try check(count>15000 && moved==50,"Not enough regional comparisons")
        print("PASS • All 25 starts on foot and by kart in both coordinate frames,",count,"reference samples, max error",maxError,"m")
        let atlas = try ParkAtlas(content:content)
        try crossings(ground,worker,atlas:atlas)
        try flight(ground,worker)
        try traverse(ground,worker,atlas:atlas)
    }
    static func main() {
        do { try run() } catch { FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8)); exit(1) }
    }
}
