import Foundation
import simd

/// Native counterpart to web/gpu/tests/cedar.mjs. The same released atlas,
/// ten Field.build starts, wheel solver and collision queries used in play.
@main private enum UtahTests {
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
        PBExploreSetSurfaceQuery(engine) { ptr,x,z in
            guard let ptr else { return 0 }
            return Int32(Unmanaged<Terrain>.fromOpaque(ptr).takeUnretainedValue().ground.surface(x:x,z:z))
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
        try check(kart.freestyle.enabled && kart.freestyle.cards.count == atlas.stops.count,"Utah scoring default")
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
        #if UTAH_DRIVES
        try check(kart.freestyle.hud.discovered == 10,"Ten Utah stamps")
        if !CommandLine.arguments.contains("--stamps-only") { try drives(ground,atlas,worker) }
        #endif
    }
    #if UTAH_DRIVES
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
        do { try run(URL(fileURLWithPath:CommandLine.arguments[1])) }
        catch { print("FAIL",error); exit(1) }
    }
}
