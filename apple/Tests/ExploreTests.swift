import Foundation
import simd

/// Unconnected to the user's preferences, even if the test is interrupted.
private final class MemoryDefaults: UserDefaults {
    private var memory = [String:Data]()
    override func data(forKey key: String) -> Data? { memory[key] }
    override func set(_ value: Any?, forKey key: String) { memory[key] = value as? Data }
}

@main enum ExploreTests {
    @MainActor static func main() throws {
        let content = ParkContent(root:URL(fileURLWithPath:CommandLine.arguments[1]))
        let defaults = MemoryDefaults()
        func check(_ pass: Bool, _ message: String) throws {
            if !pass { throw ParkContentError.invalid(message) }
        }
        // Every Explore entry must use either a local trail here or a
        // district atlas in each regional package. Check both sets.
        let local=ExploreStop.all.filter { DesertDistrict.find($0.code)==nil }
        let regions=ExploreStop.all.filter { DesertDistrict.find($0.code) != nil }
        try check(Set(local.map(\.code))==["SKUL","JUMB","JOTR","YOSE","OLYM"],"Uncovered local park")
        try check(Set(regions.map(\.code))==["VOGS","AMBO","KELS","ARTD",
                                           "SHEN","ABBT","LINN","SMKY",
                                           "AKAK","HILO","HAVO","COCR",
                                           "BOQU","CHIS","ROSS","ELEN",
                                           "WACA","BONI","WUPA","GRCA",
                                           "BALD","MEND","PSUR","LEOC",
                                           "AMPH","HOGB","LCYN","BURR",
                                           "GOOS","VALL","MOKI","NABR",
                                           "DIAB","DECP","EBEY","SEQU","KICA","TIOG"],"Uncovered streamed district")
        for site in local {
            let visitRoot = CommandLine.arguments.count > 2 ? ParkContent(root:URL(fileURLWithPath:CommandLine.arguments[2])) : content
            // This fixture deliberately rejects travel beyond the local chart.
            // AtlasTests covers the same arrivals with streamed terrain attached.
            let ground = try SkullRockGround(content:["SKUL","JUMB"].contains(site.code) ? content:visitRoot,code:site.code,allowRegion:false)
            let driver = try Drive(ground:ground,defaults:defaults)
            let s = driver.explore
            try check(s.edgeDistance>0 && driver.pose.floorY.isFinite,"Invalid start "+site.code)
            try check(!driver.relocate(SIMD2(5000,5000),heading:0),"Left the mapped field")
            try check(simd_distance(s.position,s.start)<0.001,"Rejected relocation changed arrival")
            try check(!s.trail.isEmpty,"Missing guide for "+site.code)
            for byFoot in [false,true] {
                s.walking = byFoot
                for i in ExploreSession.starts(site.code).indices {
                    let name = ExploreSession.starts(site.code)[i]
                    try check(s.startAt(i),"Unreachable arrival "+name)
                    try check(ground.edge(s.position)>0 && !ground.deep(s.position) && driver.pose.floorY.isFinite,"Unsafe arrival "+name)
                    if i>0 {
                        try check(ground.safeSpot(s.position,walking:byFoot,radius:0)==s.position,"Obstructed arrival "+name)
                        try check(simd_distance(s.position,s.places[i-1].point)<4.33,"Arrival too far from "+name)
                    }
                }
            }
            s.walking = false
            try check(s.startAt(0),"Could not return to start")
            s.openMap()
            let center = s.project(s.position)
            s.mapZoom(2,at:center)
            try check(s.mapLevel>2 && simd_distance(s.unproject(s.project(s.start)),s.start)<1e-5,"Map projection")
            s.mapStick(SIMD2(0.4,0.2),dt:0.05)
            try check(s.cursor != nil,"Controller cursor")
            s.mapKey(.r3)
            try check(s.mapLevel==1 && s.cursor==nil,"Map reset")
            var uncommanded = false
            s.dismissMap = { uncommanded = true }
            s.mapKey(.rt)
            try check(!uncommanded && s.position==s.start,"Trigger travelled without a cursor")
            s.dismissMap = {}
            try check(!s.travel(to:SIMD2(5000,5000)) && s.position==s.start,"Map boundary")
            if s.isWalk {
                try check(s.lookouts.count == 5,"Missing lookouts")
                s.mapKey(.right)
                try check(s.journalOpen && s.mapRows.count == 4,"Journal hints")
                try check(s.selectHint(3) && s.selectedHint == ExploreSession.desk,"Station selection")
                let labels = s.annotations()
                try check(labels.count==4,"Missing map marker")
                for a in labels {
                    try check(!labels.contains(where:{ $0.index != a.index && $0.hit(a.center) }),"Overlapping journal markers")
                }
                s.mapKey(.north)
                try check(s.book.quiet && ExploreSession(ground:ground,defaults:defaults).book.quiet,"Radio persistence")
                s.mapKey(.north)
                var dismissed = false
                s.dismissMap = { dismissed = true }
                s.mapKey(.west)
                try check(dismissed && s.target == ExploreSession.desk && s.book.bag==0,"Station approach")
                try check(s.undo() && simd_distance(s.position,s.start)<0.01,"Undo travel")
                try check(s.returnToTrail(),"Return to trail")
                try check(s.closeJournal(),"Close journal")
                s.dismissMap = {}
            }
            if !s.isWalk {
                try check(ground.introduction.count==553 && ground.itinerary.count==6885,"Missing tour samples")
                try check(ground.campground?.roads.count==25 && s.camps.count==124,"Missing corrected Jumbo Rocks district")
                s.mapKey(.right)
                try check(s.campsOpen && s.mapLevel>=5,"Missing campsite selector")
                for (i,camp) in s.camps.enumerated() {
                    s.focusCamp(i)
                    try check(s.annotations().contains(where:{ $0.camp==i }),"Unmarked table \(i+1)")
                    try check(ground.surface(x:10320+camp.arrival.x,z:1800+camp.arrival.y)==5,"Not on asphalt at \(i+1)")
                    try check(s.visitCamp(i) && s.pin==camp.table,"Site visit failed at \(i+1)")
                    try check(simd_distance(s.position,camp.arrival)<0.01,"Roadside approach moved at \(i+1)")
                }
                for (id,x,z) in [(14,9853.828088,2436.911679),(75,10489.16,2512.76),(118,9774.842645,2393.105),(122,9722.64209,2464.88882)] {
                    let land = s.camps[id-1].arrival
                    try check(simd_distance(land,SIMD2(x-10320,z-1800))<0.02,"Web atlas alignment \(id)")
                }
                try check(s.closeJournal() && s.startAt(0),"Reset after map")
            }
            s.beginTour()
            try check(s.introductory == (site.code=="SKUL"),"Overlook entry "+site.code)
            if s.atLookout {
                s.pauseAtView()
                let held = s.hold
                _ = s.tourStep(0.1,input:PBInput())
                try check(!s.running && s.hold==held && s.tourView != nil,"View did not pause")
                s.toggleTour()
            }
            for _ in 0..<15000 where !s.completed {
                let pose = s.tourStep(0.1,input:PBInput())
                try check(pose?.y.isFinite==true && s.edgeDistance>=0,"Guide left map")
            }
            try check(s.completed && s.visited.count==s.lookouts.count && s.book.bag==0,"Guide incomplete "+site.code)
            try check(ExploreSession(ground:ground,defaults:defaults).visited==s.visited,"Forgot views after returning to the desk")
            let waypoint = s.routePoint(41)
            s.mark(waypoint)
            try check(s.takeOver() && !s.touring && s.pin==waypoint && driver.reset(),"Guide handoff")
            for i in s.lookouts.indices {
                try check(s.lookout(i) && s.tourView != nil && s.takeOver(),"Lookout handoff "+s.lookouts[i].title)
            }
            try check(driver.reset(),"Guide restart")
            s.toggleGuide()
            try check(s.guide && simd_distance(s.position,s.destination!) < 4,"Distant guide start")
            var longest: Double = 0
            for (i,p) in s.trail.enumerated() { longest = max(longest,simd_distance(p,s.trail[(i+1)%s.trail.count])) }
            try check(longest<5,"Disconnected guide")
            var launch = PBInput(); launch.throttle = 1
            for _ in 0..<55 { driver.step(1.0/60,launch) }
            try check(simd_distance(s.start,s.position)>2.5 && s.book.bag == 0,"Start blocked")
            try check(driver.reset(),"Restart failed")
            guard let survey = ground.walk else {
                try check(driver.relocate(SIMD2(-521,627.3),heading:-1.658),"Campground unavailable")
                try check(driver.relocate(SIMD2(3.76,-16.29),heading:2.157),"Skull Rock unavailable")
                print(site.code,"valid start, 124 site landings, 25 lanes, full guided drive and cross-map return,",s.trail.count,"guide samples")
                continue
            }
            let blockedLine = survey.line.filter { survey.support($0.x,$0.y)-survey.height($0.x,$0.y)>0.2 }
            try check(blockedLine.isEmpty,"Obstacle covers the marked trail in "+site.code)
            let solid = survey.support(s.post.x,s.post.y)-survey.height(s.post.x,s.post.y)
            try check(solid>2,"No ranger station contact")
            try check(survey.line.allSatisfy { s.height($0).isFinite },"Survey line broke")
            try check(s.sites.allSatisfy { $0.points.allSatisfy { s.height($0).isFinite } },"Missing find support")
            try check(s.book.bag == 0 && s.kind(0)==s.request,"Unexpected initial journal")
            try check(s.visit(0) && s.book.bag == 0,"Map travel scored")
            var gas = PBInput(); gas.throttle = 1
            for _ in 0..<240 where s.book.bag == 0 { driver.step(1.0/60,gas) }
            try check(s.book.bag==1 && s.requested && s.book.turns[0] == -1,"Physical find failed "+site.code)
            let next = try Drive(ground:ground,defaults:defaults)
            try check(next.explore.book == s.book,"Bag did not restore")
            try check(next.explore.visit(-1) && next.explore.book.bag==1,"Desk travel scored")
            for _ in 0..<240 where next.explore.book.bag>0 { next.step(1.0/60,gas) }
            for _ in 0..<60 { next.step(1.0/60,gas) }
            try check(simd_distance(next.explore.position,next.explore.post)>1.55,"Drove through the station")
            var reverse = PBInput(); reverse.brake = 1
            let stop = next.explore.position
            for _ in 0..<110 { next.step(1.0/60,reverse) }
            try check(simd_distance(stop,next.explore.position)>1,"Could not back away from the station")
            let book = next.explore.book
            try check(book.bag==0 && book.returned==1 && book.stamps==2 && book.awards == [1,0,0],"Return failed "+site.code)
            defaults.set(Data([0xFF]),forKey:"Parkbound.LostFound.v2."+site.code)
            let backup = try Drive(ground:ground,defaults:defaults)
            try check(backup.explore.book == book && backup.explore.recovered,"Recovery failed")
            try check(backup.explore.request == (s.request+5)%12,"Request did not advance")
            print(site.code,s.sites.count,"sites,",survey.line.count,"trail samples, collection, recovery, hand-in and badge passed")
        }
    }
}
