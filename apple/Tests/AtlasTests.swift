import Foundation
import simd
/// Runs the shipping map, arrival and guided-drive code with real terrain.
/// The session uses neither the user's saved journal nor an interactive window.
@main enum AtlasTests {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1]), store = ParkContent(root:root)
        let atlas = try ParkAtlas(content:store)
        let quick = CommandLine.arguments.contains("--quick")
        let drivesOnly = CommandLine.arguments.contains("--drives")
        let counts = ["black":99,"belle":18,"hidden":44,"white":15,"ryan":32,"cotton":65,"indian":114,"jumbo":124,"sheep":6]
        for (id,n) in counts where atlas.sites(id).count != n {
            throw ParkContentError.invalid("Incorrect site count for "+id)
        }
        guard atlas.visibleTiles(CGRect(x:0,y:0,width:256,height:256),scale:2).contains(555),
              atlas.tile(555) != nil else { throw ParkContentError.invalid("Missing DEM detail") }
        let records = atlas.camps.filter { $0.camp=="jumbo" && $0.id=="14" }
        guard let fourteen = records.first, records.count==1,
              simd_distance(fourteen.point,[9853.828088265027,2436.911678778959])<0.002,
              simd_distance(fourteen.label,[9841.75,2511.48])<0.002,
              abs(fourteen.heading+2.981013795066604)<0.00001 else {
            throw ParkContentError.invalid("Jumbo Rocks Site 14 must face the table from the road")
        }
        let worker = RegionWorker(content:store,script:root.appendingPathComponent("region-worker.js"))
        var failures = 0, builds = 0
        func check(_ ok: Bool, _ issue: String) {
            if !ok { print("FAILED",issue); failures+=1 }
        }
        for code in ["JOTR","SKUL"] where !drivesOnly || code=="JOTR" {
            let ground = try SkullRockGround(content:store,code:code)
            guard ground.regional else { throw ParkContentError.invalid("Missing staged worker or kit") }
            let driver = try Drive(ground:ground,defaults:nil)
            let s = driver.explore
            s.prepareTravel = { target in
                do {
                    let route = try worker.prepareSync(x:target.x,z:target.y)
                    ground.install(try route.contact())
                    builds+=1; return true
                } catch { print("PATCH FAILED",target,error); return false }
            }
            s.installAtlas(atlas); s.openMap()
            check(s.atlas != nil && !s.atlasOpen,"entry local chart")
            s.mapKey(.lt)
            check(s.atlasOpen && s.atlasMarkers().count>19,"atlas switch and marker layout")
            s.mapKey(.rt); check(s.position==s.start,"uncommanded travel")
            s.selectMap([2,2],travel:true); s.mapKey(.accept); s.mapKey(.west)
            check(!s.mapError.isEmpty && s.position==s.start && s.pin==nil,"out-of-bounds fallback")
            s.resetMap()
            let anchor = s.atlasProject(atlas.stops[3].point)
            s.mapZoom(5,at:anchor)
            check(simd_distance(s.atlasPixel(anchor),atlas.stops[3].point)<0.01,"regional zoom anchor")
            s.mapKey(.r3)
            s.focusStop(20); s.browseSites()
            check(s.currentSite?.camp=="jumbo" && s.atlasSites.count==124,"open Jumbo Rocks browser")
            let selected = s.atlasCamp
            s.mapKey(.down); s.mapKey(.up)
            check(selected==s.atlasCamp,"site previous and next")
            s.mapKey(.west)
            check(s.pin != nil,"selected site pin")
            let pinned = s.pin
            let before = s.position
            s.mapKey(.north)
            check(s.atlasCanGuide && !s.touring && s.position==before,"site guide command moved the driver")
            s.findMe()
            s.atlasPan([1,0])
            check(s.cursor == ExploreSession.chartSize/2,"fixed crosshair")
            s.mapKey(.accept)
            check(s.pin == pinned && s.position==before,"selection moves the driver or existing pin")
            s.openAtlas(); s.mapKey(.accept)
            check(!s.findingMe && s.position==before,"show before travel")
            var reading = PadReading()
            s.atlasPad(reading,events:[],now:0,dt:0.016)
            reading.left.x = 0.8
            let old = s.mapCenter
            s.atlasPad(reading,events:[],now:0.05,dt:0.05)
            check(s.mapCenter.x>old.x && s.cursor==ExploreSession.chartSize/2,"controller pan")
            reading.left = .zero; reading.triggers.y = 1
            s.atlasPad(reading,events:[.rt],now:0.1,dt:0.05)
            check(s.mapLevel>1 && s.position==before,"controller trigger zoom")
            reading.triggers = .zero
            s.atlasPad(reading,events:[.l3],now:0.15,dt:0.05)
            check(s.findingMe && s.mapCenter==s.position,"controller Find me")
            s.atlasPad(reading,events:[.r3],now:0.2,dt:0.05)
            check(s.mapLevel==1,"controller Whole park")
            s.atlasPad(reading,events:[.menu],now:0.3,dt:0.05)
            check(!s.atlasOpen && s.position==before,"controller trail guide")
            s.openAtlas()
            print("Atlas from",code,"stop markers",s.atlasMarkers().count,"starts",atlas.stops.count)
            // Reach an actual numbered site with the pad alone. Travel requires
            // a separate A press after accepting the point under the crosshair.
            s.atlasPad(PadReading(),events:[],now:1,dt:0.016)
            for j in 0...25 where s.atlasStop != 20 {
                reading.keys = [.down]
                s.atlasPad(reading,events:[.down],now:1+Double(j)*0.4,dt:0.016)
            }
            check(s.atlasStop == 20,"D-pad Jumbo Rocks selection")
            reading.keys = []; reading.triggers.y = 1
            for j in 0..<80 where s.mapScale<1.45 {
                s.atlasPad(reading,events:[],now:12+Double(j)*0.05,dt:0.05)
            }
            reading.triggers = .zero
            guard let number = atlas.camps.firstIndex(where:{ $0.key=="jumbo/14" }) else {
                throw ParkContentError.invalid("Missing site number 14")
            }
            for j in 0..<24 {
                guard let marker = s.atlasMarkers().first(where:{ $0.camp==number }) else { break }
                let delta = marker.center-ExploreSession.chartSize/2, length = simd_length(delta)
                if length<3 { break }
                reading.left = SIMD2(Float(delta.x/length),Float(-delta.y/length))
                s.atlasPad(reading,events:[],now:20+Double(j)*0.05,dt:min(0.05,length/455.4))
            }
            reading.left = .zero
            s.atlasPad(reading,events:[.accept],now:22,dt:0.016)
            check(s.position==before && s.atlasCamp==number,"controller did not select site 14")
            s.atlasPad(reading,events:[.accept],now:23,dt:0.016)
            check(simd_distance(s.absolute,fourteen.point)<0.05,"controller did not reach site 14")
            check(s.undo() && simd_distance(before,s.position)<0.05,"controller campsite undo")
            s.openAtlas()
            for walking in [false,true] where !drivesOnly {
                s.walking = walking
                if code=="JOTR" {
                    check(s.visitStop(0),"Return to Hidden Valley for the local arrival list")
                    for (i,name) in ExploreSession.starts(code).enumerated() {
                        check(s.startAt(i) && ground.ready(s.position) && driver.pose.floorY.isFinite,
                              "streamed start "+name+" "+s.mapError)
                    }
                }
                for i in atlas.stops.indices where !quick || [0,1,10,11,14,20].contains(i) {
                    let t = atlas.stops[i]
                    s.focusStop(i)
                    let arrived = s.visitStop(i)
                    check(arrived,"\(code) \(walking) \(t.name) \(s.mapError)")
                    if !arrived { continue }
                    check(simd_distance(s.absolute,t.point)<4.5 && driver.pose.y.isFinite,"start delta \(t.name) \(s.absolute)")
                    s.openMap()
                    if [0,1,20].contains(i) { check(!s.atlasOpen,"missing stop local page \(t.name)") }
                    s.openAtlas()
                }
                print("stops",code,walking,failures,"patches",builds)
                if code=="JOTR" {
                    for i in atlas.camps.indices where !quick || atlas.camps[i].key=="jumbo/14" {
                        let site = atlas.camps[i]
                        s.focusSite(i)
                        check(s.atlasMarkers().contains(where:{$0.camp==i}),"hidden \(site.key)")
                        let ok = s.visitRegionalCamp(i)
                        check(ok,"Site \(site.key) \(walking) \(s.mapError)")
                        if ok {
                            check(simd_distance(s.absolute,site.point)<4.5 && driver.pose.y.isFinite,"arrival \(site.key)")
                            check(s.pin.map { simd_distance(ground.toRegion($0),site.label)<0.001 } == true,"pin \(site.key)")
                        }
                    }
                    print("camps",walking,failures,"patches",builds)
                }
            }
            s.walking = false
            _ = s.visitStop(1)
            check(s.visitStop(0) && s.isWalk && s.lookouts.count==5,"Hidden Valley from Skull Rock")
            s.openMap(journal:true)
            check(s.journalOpen && s.mapRows.count==4 && s.visit(ExploreSession.desk),"journal")
            check(s.undo() && s.isWalk,"journal undo")
            check(s.visitStop(20) && s.camps.count==124 && s.visitCamp(13),"Jumbo re-entry")
            check(s.undo(),"camp undo")
            if code=="JOTR" {
                for i in [0,1]+atlas.guides.map(\.stop) where !quick || [1,4].contains(i) {
                    guard s.visitStop(i,guided:true) else { check(false,"tour \(i) start \(s.mapError)"); continue }
                    let name = s.stop.title, expected = s.routeLength
                    if i == 4 || i == 2 {
                        for _ in 0..<45 { _ = s.tourStep(0.1,input:PBInput()) }
                        let origin = s.absolute
                        check(s.toggleTour() && !s.touring && simd_distance(origin,s.absolute)<4.5,"G handoff")
                        check(s.toggleTour() && s.touring && s.regionalGuide?.stop == i,"G rejoin")
                    }
                    var n = 0
                    while !s.completed && n<50000 {
                        let pose = s.tourStep(0.1,input:PBInput())
                        if pose?.y.isFinite != true || (!s.running && !s.completed) { break }
                        n += 1
                    }
                    print("tour",name,s.tourMetres,expected,n,"patches",builds)
                    check(s.completed,"guide \(i) \(s.absolute) \(s.notice)")
                    if let route = atlas.guide(i) {
                        check(!s.touring && !s.running && !s.walking,"guide \(i) did not release its kart")
                        check(simd_distance(s.absolute,route.point(route.span))<5,"guide \(i) end position")
                    } else if i==1 { check(!s.touring,"Skull Rock kart handoff") }
                    check(s.takeOver(),"takeover \(i)")
                }
            }
        }
        print("RESULT",failures,"errors",builds,"terrain patches")
        if failures>0 { exit(1) }
    }
}
