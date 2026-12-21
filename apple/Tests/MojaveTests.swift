#if UTAH_DRIVES
import Foundation
import simd

/// App-side test against actual released content. Exercise the same movement,
/// map destinations, free camera return and streaming handoff as a live visit.
extension UtahTests {
    static func guideResumes(_ atlas: ParkAtlas) throws {
        var probes=0
        for guide in atlas.guides {
            let p=guide.samples
            for i in stride(from:0,to:p.count-6,by:49) where p[i].z<guide.span-9 {
                let heading=atan2(p[i+5].x-p[i].x,p[i].y-p[i+5].y)
                let point=Point(p[i].x,p[i].y)+Point(cos(heading),sin(heading))*1.15
                let pick=atlas.roadGuide(at:point,heading:heading,resuming:guide.stop)
                try check(pick?.route.stop==guide.stop,guide.title+" lost on a shared section")
                probes+=1
            }
            let pick=atlas.roadGuide(at:guide.point(guide.span),heading:guide.bearing(guide.span),resuming:guide.stop)
            try check(pick?.route.stop != guide.stop,guide.title+" resumed at finish")
        }
        print("PASS",atlas.code,probes,"resume checks 1.15 m off the chosen guide")
    }

    static func earnStamp(_ driver:Drive,_ stop:ParkAtlas.Stop) throws {
        let game=driver.freestyle
        let goals=Freestyle.goals(for:game.park)
        guard game.cards.indices.contains(stop.i), let move=goals[stop.i].move,
              game.cards[stop.i].point==stop.point, !game.cards[stop.i].unlocked else {
            throw ParkContentError.invalid("Missing or mistargeted stamp at "+stop.name)
        }
        let card=game.cards[stop.i]
        try check(driver.relocate(stop.point,heading:stop.heading),"Freestyle start "+stop.name)
        for i in 0..<405 {
            let input=StampVerification.input(move,frame:i)
            driver.step(1/60,input)
            if game.hud.noticeID==card.id {
                try check(game.hud.discovered==stop.i+1 && game.cards[stop.i].best>0 && driver.bank(),
                          "Bank at "+stop.name)
                let score=game.hud,parked=driver.explore.position
                try check(driver.beginReplay(),"Missing recording "+card.id)
                driver.scrub(to:0)
                try check(!driver.bank() && game.cards[stop.i].unlocked,"Rewound score "+card.id)
                driver.cancelReplay()
                try check(game.hud==score && driver.explore.position==parked,"Lost score or kart after replay "+card.id)
                print("STAMP",card.id,game.cards[stop.i].best,"points at frame",i)
                return
            }
        }
        throw ParkContentError.invalid("Unreached stamp "+card.id+" at "+String(describing:driver.explore.absolute))
    }

    @MainActor static func mojave(_ url: URL) throws {
        let store = ParkContent(root:url)
        let script = url.appendingPathComponent("region-worker.js")
        var requests = Set(CommandLine.arguments.dropFirst(3))
        let stampsOnly = requests.remove("--stamps") != nil
        let suite="Parkbound.StampTest."+UUID().uuidString
        guard let defaults=UserDefaults(suiteName:suite) else { throw ParkContentError.invalid("Test profile") }
        defer { defaults.removePersistentDomain(forName:suite) }
        var metres = 0.0, samples = 0, walks = 0, guides = 0, stamps = 0
        for district in DesertDistrict.all where district.hasStage && (requests.isEmpty || requests.contains(district.code)) {
            let code = district.code
            let atlas = try ParkAtlas(content:store,code:code)
            let ground = try SkullRockGround(content:store,code:code)
            let worker = RegionWorker(content:store,script:script,code:code)
            let startHeight = ground.elevation(district.arrival)
            try check(ground.regional && ground.ready(district.arrival) && startHeight.isFinite &&
                      !ground.ready([10320,1800]) && !ground.elevation([10320,1800]).isFinite,
                      code+" regional origin")
            try guideResumes(atlas)
            try checkCameraPrecision(atlas)
            let driver = try Drive(ground:ground,defaults:defaults)
            try check(driver.freestyle.hud.discovered==0 && driver.freestyle.enabled,"Passport shared across districts")
            let session = driver.explore
            session.installAtlas(atlas)
            var pages = 0
            session.prepareTravel = { p in
                do {
                    ground.install(try worker.prepareSync(x:p.x,z:p.y).contact())
                    pages += 1
                    return true
                } catch { print("PATCH",p,error); return false }
            }
            for stop in atlas.stops {
                let p = stop.point
                let patch = try worker.prepareSync(x:p.x,z:p.y)
                ground.install(try patch.contact())
                let start = ground.elevation(p)
                try check(start.isFinite && atlas.contains(p) && ground.ready(p,margin:2) &&
                          !ground.deep(p) && ground.waterLevel(p) == 0,"Ground at "+stop.name)
                if stop.mode == nil {
                    try check(stop.elevation==Int((start+atlas.utm.z).rounded()),"Map height at "+stop.name)
                }
                if stop.i == 0 {
                    try check(abs(startHeight-start)<0.001,"Landing pad at "+stop.name)
                }
                let tiles = atlas.visibleTiles(CGRect(x:p.x-120,y:p.y-120,width:240,height:240),scale:0.10)
                try check(tiles.contains { atlas.tileRect($0).contains(CGPoint(x:p.x,y:p.y)) && atlas.tile($0) != nil },
                          "Terrain map at "+stop.name)
                try earnStamp(driver,stop)
                if stampsOnly { continue }
                try check(session.visitStop(stop.i) && session.stop.code == code && simd_distance(session.absolute,p)<0.01,"Visit "+stop.name)
                try depart(ground,stop,ticks:60)
                session.walking = true
                try check(session.visitStop(stop.i) && session.walking,"Walking "+stop.name)
                let from = session.absolute
                for _ in 0..<60 { _ = driver.stride(1/60,travel:[0,1],fast:false,stop:false,yaw:stop.heading) }
                try check(simd_distance(session.absolute,from) > 0.75 && driver.pose.y.isFinite,"Blocked at "+stop.name)
                session.walking = false
                walks += 1
                print("PASS",code,stop.name,Int((start+atlas.utm.z).rounded()),"m ASL • kart and walk")
                guard let guide = atlas.guide(stop.i) else {
                    try check(!session.visitStop(stop.i,guided:true) && !atlas.canGuide(stop.i),
                              "Unexpected guide at "+stop.name)
                    continue
                }
                for q in guide.samples {
                    try check(simd_distance(guide.point(q.z),Point(q.x,q.y))<0.005,"Guide station "+stop.name)
                }
                try check(session.visitStop(stop.i,guided:true) && session.regionalGuide?.stop == stop.i,
                          "Start drive at "+stop.name)
                let first = pages
                var tick = 0, previous = session.absolute
                while !session.completed && tick < 360_000 {
                    guard let pose = session.tourStep(1.0/60,input:PBInput()), pose.y.isFinite,
                          session.running || session.completed, simd_distance(session.absolute,previous)<1.5 else {
                        throw ParkContentError.invalid("Interrupted "+stop.name+" at "+String(session.tourMetres)+" m • "+session.notice)
                    }
                    tick += 1; previous = session.absolute
                }
                try check(session.completed && !session.touring && !session.walking &&
                          simd_distance(session.absolute,guide.point(guide.span))<5 && driver.pose.speed>0,
                          "Guide finish "+stop.name)
                var throttle = PBInput()
                throttle.throttle = 1
                for _ in 0..<30 { driver.step(1/60,throttle) }
                try check(driver.pose.y.isFinite && simd_distance(session.absolute,previous)>0.5,
                          "No driver control at "+stop.name)
                metres += guide.span; guides += 1; samples += guide.samples.count
                print("PASS",guide.title,Int(guide.span),"m •",pages-first,"terrain changes •",tick,"ticks • rolling handoff")
            }
            try check(driver.freestyle.hud.discovered==district.stops && driver.freestyle.hud.best>0,
                      "Incomplete passport in "+code)
            driver.freestyle.enabled=false
            let quiet=Freestyle(park:code,defaults:defaults)
            try check(!quiet.enabled && !quiet.hud.showingFeedback && quiet.cards==driver.freestyle.cards &&
                      quiet.hud.best==driver.freestyle.hud.best,"Records in quiet mode "+code)
            quiet.enabled=true
            let reloaded=Freestyle(park:code,defaults:defaults)
            try check(reloaded.enabled && reloaded.cards==quiet.cards && reloaded.hud.discovered==district.stops,
                      "Lost stamps after reload "+code)
            stamps+=district.stops
            if stampsOnly { continue }
            let first = atlas.stops[0].point, other = atlas.stops[1].point
            try check(session.prepareTravel(first),code+" return point")
            ground.parkContact()
            try check(session.prepareTravel(other),code+" flight")
            ground.restoreContact()
            try check(abs(ground.elevation(first)-startHeight)<0.001,code+" flight return")
            if code == "AMBO" {
                for stage in [false,true] {
                    let test = RegionWorker(content:store,script:script,code:code,stage:stage)
                    for p:Point in [[1656.45,-1896.745],[1037.49,-2087.93]] {
                        let patch = try test.prepareSync(x:p.x,z:p.y)
                        let surface = try patch.contact()
                        guard let b = patch.spans.first(where:{ abs($0[0]-p.x)<0.01 }) else {
                            throw ParkContentError.invalid("Missing bridge")
                        }
                        if b[7]<10 { try check(abs(b[9]-(stage ? 5.0822883:3.9962883))<0.001,"Bridge width") }
                        for i in -10...10 {
                            for j in -10...10 {
                                let v = Double(j)/10*b[9], u = Double(i)/10*b[7]+b[8]*v
                                let q = p+Point(b[2],b[3])*u+Point(-b[3],b[2])*v
                                try check(surface.surface(q)==5 && abs(surface.altitude(q)-b[4]-b[5]*u-b[6]*v)<0.00001,
                                          "Bridge deck contact")
                            }
                        }
                    }
                }
                print("PASS • both Amboy bridges • 1,764 deck, width and surface checks")
            }
        }
        try check(stamps>0 && (!requests.isEmpty || stamps==33),"Incomplete stamp review")
        print("PASS •",stamps,"location stamps earned in the live simulation")
        if stampsOnly { return }
        if requests.isEmpty { try check(walks==33 && guides==15 && samples==81_365,"Incomplete desert coverage") }
        try check(walks>0 && guides>0,"No districts tested")
        print("PASS •",walks,"starts •",guides,"guided drives •",samples,"samples •",Int(metres),"m")
    }
}
#endif
