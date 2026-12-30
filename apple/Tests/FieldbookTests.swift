import Foundation
import SwiftUI
import simd

// The session and camera are real. No Metal pipeline or other activity is
// constructed when the isolated test dashboard is initialized.
@MainActor final class Outings {
    let trips = RoadTrips()
    enum Action { case roads, activities }
    func act(_ action:Action) {}
}
enum DriverActing { static let cueNames = ["Idle"] }

private final class FieldMemory: UserDefaults {
    private var storage = [String:Data]()
    override func data(forKey key:String) -> Data? { storage[key] }
    override func set(_ value:Any?, forKey key:String) { storage[key] = value as? Data }
}

@main @MainActor private enum FieldbookTests {
    static func check(_ passed:Bool, _ message:String) throws {
        if !passed { throw ParkContentError.invalid(message) }
    }
    static func main() async {
        do { try await run() }
        catch { FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8)); exit(1) }
    }
    static func run() async throws {
        let content = ParkContent(root:URL(fileURLWithPath:CommandLine.arguments[1]))
        try ridgePhotos(content)
        if CommandLine.arguments.contains("--ridge-only") { return }
        let g = try SkullRockGround(content:content,code:"JOTR")
        let memory = FieldMemory()
        let key = "Parkbound.LostFound.v2.JOTR"
        let legacy = FieldJournal(count:g.trailSurvey!.sites.count)
        memory.set(try JSONEncoder().encode(legacy),forKey:key)
        var drive = try Drive(ground:g,defaults:memory)
        try check(drive.explore.hasRangerCases && drive.explore.book == legacy,"Legacy journal")
        var throttle = PBInput()
        throttle.throttle = 1
        for (i,entry) in ExploreSession.rangerCases.enumerated() {
            let s = drive.explore
            let byFoot = i%2 == 0
            s.walking = byFoot
            s.revealClue(i)
            s.revealClue(i)
            s.revealClue(i)
            try check(s.caseFile.clues[i]==2 && s.caseFile.solved.count==i,"Clue persistence")
            let before = s.book.stamps
            try check(s.followCase(i,travelToSearch:true) && s.book.bag==0 && s.target==entry.site,"Search approach "+entry.title)
            try check(s.kind(entry.site)==entry.kind,"Wrong physical object "+entry.title)
            for _ in 0..<300 where s.book.bag == 0 {
                if byFoot { _ = drive.stride(1/60,travel:[0,1],fast:false,stop:false,yaw:drive.pose.heading) }
                else { _ = drive.step(1/60,throttle) }
            }
            try check(s.caseFile.carried == [i] && s.book.bag==1 && s.target == ExploreSession.desk,
                      "No physical pickup "+entry.title+" "+String(describing:s.position))
            drive = try Drive(ground:g,defaults:memory)
            let next = drive.explore
            try check(next.book == s.book && next.followCase(i,travelToSearch:true) && next.book.bag==1,"Ranger approach")
            for _ in 0..<240 where next.book.bag>0 { _ = drive.step(1/60,throttle) }
            try check(next.caseFile.solved.count==i+1 && next.caseFile.carried.isEmpty && next.book.stamps>=before+2,
                      "No hand-in "+entry.title)
            try check(!next.followCase(i,travelToSearch:true),"Duplicate patch")
            print("PASS •",entry.title,byFoot ? "on foot":"by kart",next.book.stamps,"stamps")
        }
        memory.set(Data([0xff]),forKey:key)
        let recovered = try Drive(ground:g,defaults:memory)
        try check(recovered.explore.recovered && recovered.explore.caseFile.solved.count==5,"Ranger case backup")
        try await photos(content,recovered)
        try districtPhotos(content)
    }

    static func ridgePhotos(_ content:ParkContent) throws {
        let series=DesertDistrict.trips.flatMap { $0 }
        for district in series {
            let code=district.code
            let g=try SkullRockGround(content:content,code:code)
            let atlas=try ParkAtlas(content:content,code:code)
            let driver=try Drive(ground:g,defaults:nil)
            let s=driver.explore
            s.installAtlas(atlas)
            let state=Dashboard(trip:Trip())
            state.saveTrip={ _ in }
            state.exploreCode=code
            state.explore=s
            let visit=VisitCamera(driver,state:state)
            if district.isIsland {
                let expected=["AKAK":"ʻAkaka Falls   /   Hāmākua Coast","HILO":"Hilo Bay   /   Waiākea Peninsula",
                              "HAVO":"Hawaiʻi Volcanoes National Park","COCR":"Chain of Craters Road   /   Hawaiʻi Island"]
                let label=Fieldbook(visit:visit).locationTitle
                try check(label==expected[code],"Wrong Fieldbook heading "+label)
            }
            if district.isBend {
                let label=Fieldbook(visit:visit).locationTitle
                try check(label==district.name+"   /   Big Bend National Park","Wrong Texas Fieldbook heading "+label)
            }
            if district.isCalifornia || district.isUtahPlateau {
                let label=Fieldbook(visit:visit).locationTitle
                try check(label==district.name+"   /   "+district.park,"Wrong regional Fieldbook heading "+label)
            }
            var shots=[Postmark]()
            for stop in atlas.stops {
                try check(s.visitStop(stop.i),"Regional start "+stop.name)
                visit.sync()
                let overlook = ["AKAK":[1,3],"HAVO":[0,1,2],"COCR":[0,1,9]]
                if overlook[code]?.contains(stop.i)==true {
                    // Let the actual sight settle, orbit while stopped,
                    // then visit again and drive. A release must be smooth
                    // and must not wind back up on braking.
                    for manual in [true,false] {
                        try check(s.visitStop(stop.i),"Revisit "+stop.name)
                        visit.sync()
                        let before=visit.sight.eye
                        let start=visit.rig.arm
                        try check(start>3.4 && visit.sight.showKart,"Missing arrival view "+stop.name)
                        for _ in 0..<18 { _=visit.step(1/60,input:PBInput(),controls:KartControls()) }
                        try check(simd_distance(before,visit.sight.eye)<0.21,"Moving arrival "+stop.name)
                        var last=visit.sight.eye
                        for t in 0..<92 {
                            // Apply a 90°/s pan over eight frames. A single
                            // 13° mouse event can legitimately move a long
                            // orbit arm much farther than one frame of driving.
                            if manual && t<8 { visit.look(.pi/120,-.pi/240,0) }
                            var input=PBInput()
                            if !manual {
                                input.throttle=t<50 ? 1:0
                                input.brake=t<50 ? 0:1
                            }
                            _=visit.step(1/60,input:input,controls:KartControls())
                            let step=simd_distance(last,visit.sight.eye)
                            try check(step<0.63,"Arrival jump at "+stop.name+" frame "+String(t)+" by "+String(step))
                            last=visit.sight.eye
                        }
                        if !manual && code=="COCR" && stop.i==0 {
                            // Braking partway along the platform must not
                            // lower the eye into the wooden end rail. Check
                            // the full approach, a stop and backing away.
                            try check(visit.rig.arm>4.5 && visit.sight.showKart,
                                      "Lost the horizon while stopping on the deck")
                            var throttle=PBInput()
                            throttle.throttle=1
                            for _ in 0..<180 {
                                _=visit.step(1/60,input:throttle,controls:KartControls())
                                try check(simd_distance(last,visit.sight.eye)<0.63,"Jump on the Kealakomo deck")
                                last=visit.sight.eye
                            }
                            let run=simd_distance(s.absolute,stop.point)
                            try check(run>14 && run<18.5 && visit.rig.arm>6 && visit.sight.direction.y < -0.32,
                                      "Kealakomo travel \(run), camera arm \(visit.rig.arm), angle \(visit.sight.direction.y)")
                            var back=PBInput()
                            back.brake=1
                            let heading=SIMD2(sin(driver.pose.heading),-cos(driver.pose.heading))
                            var departed=false
                            for _ in 0..<330 {
                                _=visit.step(1/60,input:back,controls:KartControls())
                                try check(simd_distance(last,visit.sight.eye)<0.63,"Jump on deck departure")
                                last=visit.sight.eye
                                if simd_dot(s.absolute-stop.point,heading) < -1 {
                                    departed=true
                                    break
                                }
                            }
                            try check(departed,"Could not back off the deck")
                            for _ in 0..<50 { _=visit.step(1/60,input:PBInput(),controls:KartControls()) }
                        }
                        try check(visit.rig.arm<3.3 && visit.sight.showKart,"Arrival stayed raised "+stop.name)
                    }
                    try check(s.visitStop(stop.i),"Arrival after driving "+stop.name)
                    visit.sync()
                }
                let p=stop.point
                let lens=Sight(eye:V3(Float(p.x),Float(g.elevation(p)+6),Float(p.y)),
                               direction:normalize(V3(0,-1.3,-1)),fov:1,showKart:false)
                let mark=visit.postmark(sight:lens)
                try check(mark.valid && mark.park==code && mark.place==stop.name &&
                          simd_distance(mark.point,p)<0.002,"Regional postcard "+stop.name)
                shots.append(mark)
                if district.isCalifornia || district.isUtahPlateau, let walk=stop.walk {
                    let q=walk.point
                    let eye=V3(Float(q.x),Float(g.elevation(q)+5),Float(q.y))
                    let onFoot=visit.postmark(sight:Sight(eye:eye,direction:lens.direction,
                                                          fov:lens.fov,showKart:false))
                    try check(onFoot.place==stop.name,"Walk postcard "+stop.name+" became "+onFoot.place)
                }
            }
            // In SMKY these are three disconnected valleys. The parked
            // contact must remain in Cades Cove during Sugarlands recall.
            let parked=s.position
            for shot in shots {
                try check(visit.returnToShot(shot),"Camera recall "+shot.place)
                let copy=visit.postmark()
                try check(simd_distance(copy.eye,shot.eye)<0.001 && copy.fov==shot.fov &&
                          copy.direction==shot.direction && s.position==parked,"Camera drift "+shot.place)
            }
            visit.returnFromFlight()
            try check(s.position==parked && visit.flight==nil,"Return from flight "+code)
            let windows:[SIMD2<Double>]
            switch code {
            case "MEND": windows=[[-555,231]]
            case "LEOC": windows=[[-589.68,2291],[-589.68,2286.57]]
            case "NABR": windows=[[-6757,-37674],[-8472,-35899],[-6954,-33932]]
            default: windows=[]
            }
            for p in windows {
                let level=(code=="NABR" ? g.elevation(p):0)+2.21
                let eye=V3(Float(p.x),Float(level),Float(p.y))
                let lens=Sight(eye:eye,direction:normalize(V3(1,0,0)),fov:0.93,showKart:false)
                let mark=visit.postmark(sight:lens)
                try check(visit.returnToShot(mark) && visit.sight.eye==eye && s.position==parked,
                          "Arch recall "+code)
                guard var camera=visit.flight else { throw ParkContentError.invalid(code+" arch opening") }
                for _ in 0..<(code=="NABR" ? 380:90) { camera.step(1/60,stick:.zero,vertical:1,fast:false) }
                guard let terrain=g.ridge else { throw ParkContentError.invalid(code+" ground") }
                let room=terrain.flightSpace(p,eye:level)
                try check(room.roof.isFinite && abs(camera.level-room.roof)<0.001 && camera.level>room.base,
                          "Free camera escaped through the rock "+code)
                visit.returnFromFlight()
                try check(s.position==parked && visit.flight==nil,"Parked return after arch "+code)
            }
            let bridges:[String:SIMD2<Double>]=["LINN":[-257.028,452.297],"ABBT":[-59.785,-228.864],
                                              "ELEN":[-27400.33,9348.80],"BALD":[-257.709,-978.996],
                                              "LEOC":[-567.054,2137.505]]
            if let q=bridges[code] {
                let deck=g.elevation(q)
                guard let ridge=g.ridge else { throw ParkContentError.invalid(code+" ground") }
                let trail=ridge.sample(q,cap:deck-1).h
                let lens=Sight(eye:V3(Float(q.x),Float(trail+1.61),Float(q.y)),
                               direction:normalize(V3(0,-1,-0.02)),fov:1,showKart:false)
                let mark=visit.postmark(sight:lens)
                try check(deck-trail>3 && visit.returnToShot(mark) && visit.sight.eye==lens.eye,
                          "Rejected lower photograph "+code)
                try check(visit.land() && abs(driver.pose.floorY-46-trail)<0.2,
                          "Flight landed on upper deck "+code)
                let below=s.position
                try check(s.undo() && simd_distance(s.position,parked)<0.002 &&
                          s.undo() && simd_distance(s.position,below)<0.002 &&
                          abs(driver.pose.floorY-46-trail)<0.2,"Undo switched levels "+code)
                try check(visit.returnToShot(mark),"Second recall "+code)
                guard var camera=visit.flight else { throw ParkContentError.invalid(code+" flight") }
                for _ in 0..<90 {camera.step(1/60,stick:.zero,vertical:1,fast:false)}
                try check(camera.level<deck-1,"Camera crossed the girder "+code)
                visit.returnFromFlight()
                if code=="BALD" {
                    try check(g.safe(q,walking:false) && g.safe(q,walking:true),"Grove bridge access")
                    visit.vehicle()
                    try check(s.walking,"Could not step out beneath the grove bridge")
                    visit.vehicle()
                    try check(!s.walking && abs(driver.pose.floorY-46-trail)<0.2,"Remount jumped to bridge")
                    visit.vehicle()
                }
                try check(s.travel(to:q) && abs(driver.pose.floorY-46-deck)<0.2,"Lost upper crossing "+code)
                if code=="BALD" {
                    visit.vehicle()
                    try check(!s.walking && abs(driver.pose.floorY-46-deck)<0.2,"Remount dropped beneath bridge")
                }
            }
            if code=="SHEN",let guide=atlas.guide(0),let ridge=g.ridge {
                let q=guide.point(1025)
                let road=g.elevation(q)
                let low=ridge.flightSpace(q,eye:road+1.6), high=ridge.flightSpace(q,eye:road+120)
                try check(low.land && low.roof<road+7.2 && !high.land && high.base>low.roof,
                          "Marys Rock free camera crossed the roof")
            }
            print("PASS •",code,shots.count,"postcard locations, exact lens, parked return and level")
        }
    }

    static func districtPhotos(_ content:ParkContent) throws {
        let script=content.root.appendingPathComponent("region-worker.js")
        var count=0
        for district in DesertDistrict.all {
            let code=district.code
            let ground=try SkullRockGround(content:content,code:code)
            let atlas=try ParkAtlas(content:content,code:code)
            let worker=RegionWorker(content:content,script:script,code:code)
            let driver=try Drive(ground:ground,defaults:nil)
            let session=driver.explore
            session.installAtlas(atlas)
            session.prepareTravel={ p in
                do {
                    ground.install(try worker.prepareSync(x:p.x,z:p.y).contact())
                    return true
                } catch { return false }
            }
            let state=Dashboard(trip:Trip())
            state.saveTrip={ _ in }
            state.exploreCode=code
            state.explore=session
            let visit=VisitCamera(driver,state:state)
            var plates=[FieldPhoto]()
            for stop in atlas.stops {
                let p=ground.fromRegion(stop.point)
                try check(session.visitStop(stop.i),"Visit for photograph "+stop.name)
                let h=ground.elevation(p)
                let eye=V3(Float(p.x),Float(h+5),Float(p.y))
                for (time,y) in [(1,0.0),(0,0.0),(0,-1.3),(2,0.5)] {
                    state.trip.time=time
                    state.trip.weather=1
                    let shot=Sight(eye:eye,direction:normalize(V3(0,Float(y),-1)),fov:1,showKart:false)
                    let stamp=visit.postmark(sight:shot)
                    try check(stamp.valid && stamp.park==code && simd_distance(stamp.point,stop.point)<0.002 &&
                              stamp.elevation==Int((Double(eye.y)+ground.regionOrigin.y+atlas.utm.z).rounded()),
                              "Wrong photograph location at "+stop.name)
                    plates.append(FieldPhoto(url:content.root,stamp:stamp))
                }
            }
            let jobs=PhotoAssignment.evaluate(plates,atlas:atlas)
            try check(jobs.count==6 && jobs.allSatisfy { !$0.matches.isEmpty },"Photo assignments "+code)
            for job in jobs {
                if let i=job.stop {
                    try check(job.matches.allSatisfy { simd_distance(plates[$0].stamp.point,atlas.stops[i].point)<350 },
                              "Photo pin "+job.id)
                }
            }
            if code=="ARTD" { try check(plates.contains { $0.stamp.elevation<0 },"Missing below sea level postcard") }
            // Keep the kart at the last location while recalling cameras on
            // distant pages. Exercising consecutive recalls also tests that
            // an intermediate camera never replaces the parked contact.
            let parked=session.position
            for stop in atlas.stops {
                let shot=plates[4*stop.i+2].stamp
                try check(visit.returnToShot(shot),"Camera recall "+stop.name)
                let copy=visit.postmark()
                try check(simd_distance(copy.eye,shot.eye)<0.001 && copy.fov==shot.fov &&
                          copy.direction==shot.direction && session.position==parked,"Recalled lens "+stop.name)
                if stop.i%2==1 || stop.i==atlas.stops.count-1 {
                    visit.returnFromFlight()
                    try check(ground.ready(parked,margin:2) && ground.elevation(parked).isFinite &&
                              session.position==parked && visit.flight==nil,"Parked contact after "+stop.name)
                }
                count+=1
            }
            guard let card=driver.freestyle.cards.first,let point=card.point else { throw ParkContentError.invalid("Missing challenge "+code) }
            session.pinChallenge(point,title:card.title)
            try check(session.atlasOpen && session.atlasTarget==card.point && session.pinTitle==card.title,
                      "Freestyle pin "+code)
            print("PASS •",code,atlas.stops.count,"camera returns, six photo assignments and passport pin")
        }
        try check(count==43,"Incomplete camera review")
    }

    static func photos(_ content: ParkContent, _ drive: Drive) async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Fieldbook-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        let state = Dashboard(trip:Trip())
        state.saveTrip = { _ in }
        state.explore = drive.explore
        state.trip.time = 2
        state.trip.weather = 3
        let atlas = try ParkAtlas(content:content)
        drive.explore.installAtlas(atlas)
        let visit = VisitCamera(drive,state:state)
        let origin = drive.explore.position
        let shot = Sight(eye:V3(10323.75,93,1783.75),direction:normalize(V3(0.3,-0.68,0.42)),fov:0.362,showKart:true)
        let stamp = visit.postmark(sight:shot)
        try check(stamp.valid && stamp.place.contains("Skull Rock") && stamp.elevation==1363,"Photo location")
        let painter = CGContext(data:nil,width:96,height:64,bitsPerComponent:8,bytesPerRow:0,
                                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        painter.setFillColor(red:0.8,green:0.5,blue:0.1,alpha:1)
        painter.fill(CGRect(x:0,y:0,width:96,height:64))
        let png = try Postcard.save(painter.makeImage()!,code:"JOTR",to:folder)
        try stamp.save(beside:png)
        try Data([0xff]).write(to:folder.appendingPathComponent("bad.png.json"))
        try stamp.save(beside:folder.appendingPathComponent("missing.png"))
        let book = Fieldbook(visit:visit,folder:folder)
        await book.load()
        try check(book.photos.count==1 && book.selected?.thumbnail(size:80)?.width == 80,"Photo index and downsampling")
        try check(book.jobs.count == 6 && book.jobs[3].matches == [0],"Skull Rock aerial")
        let anchor = atlas.stops[4].point
        func plate(_ point:SIMD2<Double>, _ direction:V3, _ time:Int, _ weather:Int=1) -> FieldPhoto {
            FieldPhoto(url:png,stamp:Postmark(version:1,park:"JOTR",place:"Study",date:.now,
                eye:SIMD3(point.x,72,point.y),direction:direction,fov:1,showKart:false,
                time:time,weather:weather,favorite:false))
        }
        let a=plate(anchor,V3(0,0,-1),1), b=plate(anchor,V3(0,0,-1),0)
        let c=plate(atlas.stops[20].point,normalize(V3(0,0.46,-1)),2)
        let jobs=PhotoAssignment.evaluate([a,b,c],atlas:atlas)
        try check(jobs[1].matches == [0] && jobs[2].matches == [0] && jobs[4].matches == [2] &&
                  jobs[5].matches == [0,1],"Local weather, garden, night and paired light")
        let miss=PhotoAssignment.evaluate([a,a,c],atlas:atlas)
        try check(miss[5].matches.isEmpty && miss[3].matches.isEmpty,"No false pair or aerial")
        book.show(.assignments); book.chooseAssignment(2)
        var pinned = false
        book.onPin = { p,name in pinned = p==anchor && name==atlas.stops[4].name }
        book.input(.accept)
        try check(pinned,"Unfinished photo assignment pins the correct map position")
        book.chooseAssignment(3); book.input(.accept)
        try check(book.page == .album,"Open completed assignment")
        book.input(.north)
        book.input(.right)
        try check(book.page == .map && book.selected?.stamp.favorite == true,"Map selection")
        let saved = try FieldPhoto.album(in:folder,park:"JOTR")
        let foreign = try FieldPhoto.album(in:folder,park:"OLYM")
        try check(saved.first?.stamp.favorite == true && foreign.isEmpty,"Favorite or park filtering")
        var applied = false, closed = false
        book.onConditions = { applied = $0==2 && $1==3 }
        book.onClose = { closed = true }
        book.input(.accept)
        _ = visit.step(1/60,input:PBInput(),controls:KartControls())
        try check(applied && closed && visit.flight != nil && visit.sight.eye == shot.eye &&
                  visit.sight.direction == shot.direction && visit.sight.fov == shot.fov,"Exact camera recall")
        visit.returnFromFlight()
        try check(visit.flight == nil && drive.explore.position == origin,"Parked return")
        let east = try Drive(ground:SkullRockGround(content:content,code:"SKUL"),defaults:nil)
        east.explore.installAtlas(atlas)
        let other = VisitCamera(east,state:state)
        try check(other.returnToShot(stamp) && other.sight.eye == V3(3.75,47,-16.25),"Rebase to Skull Rock")
        other.returnFromFlight()
        let pin = atlas.stops[14].point
        east.explore.pinChallenge(pin,title:"Test stamp")
        let s = east.explore
        try check(s.pin == s.ground.fromRegion(pin) && s.pinTitle == "Test stamp" && s.atlasOpen &&
                  s.atlasTarget == pin && s.mapCenter == s.pin,"Passport to atlas")
        print("PASS • PNG index, thumbnail, favorite, bad sidecars, map, saved sky and exact airborne lens across both origins, parked return and challenge pin")
    }
}
