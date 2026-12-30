import Foundation
import simd

// The dashboard doesn't open the studio during an outing.
enum DriverActing { static let cueNames = ["Idle"] }

/// Paved or gravel starts, in absolute east/south metres and degrees.
/// Each heads across the shoulder into ordinary unmarked ground. Keep
/// these independent of passport pins, which can already start on dirt.
@main @MainActor struct FreeRoamTests {
    typealias Point=SIMD2<Double>
    static let roads:[String:SIMD3<Double>]=[
        "SKUL":[10317.4734,1775.6218,345],
        "JUMB":[9819.325,2435.719,-168.75],
        "JOTR":[299.476,-405.53,56.25],
        "OLYM":[-497.14,295.43,45],
        "YOSE":[323.479,61.845,-157.5],
        "VOGS":[7655.1,-3509.6,-135],
        "AMBO":[1965.5,-1800.7,146.25],
        "KELS":[6425.2,1090.8,33.75],
        "ARTD":[1355.9,3192.8,-67.5],
        "SHEN":[243.249,-2410.064,0],
        "ABBT":[-47.308,-276.78,-151.875],
        "LINN":[2797.278,-273.806,0],
        "SMKY":[5624.023,1002.208,45],
        "AKAK":[-559.316,165.038,-129.375],
        "HILO":[780.546,119.234,95.625],
        "HAVO":[-5596.516,-6185.353,30],
        "COCR":[-1971.174,-1783.325,30],
        "BOQU":[30927.736,6369.483,22.5],
        "CHIS":[633.247,-7118.658,-56.25],
        "ROSS":[-10294.061,1868.78,129.375],
        "ELEN":[-24159.425,11936.989,-135],
        "WACA":[-1048.91,-2075.458,-56.25],
        "BONI":[-7903.988,11441.698,157.5],
        "WUPA":[9679.057,-3806.731,-16.875],
        "GRCA":[-8230.399,1428.802,151.875],
        "BALD":[-225.574,-955.291,-78.75],
        "MEND":[-281.519,-674.421,50.625],
        "PSUR":[-442.578,-1198.053,50.625],
        "LEOC":[-550.31,1798.807,-90],
        "AMPH":[-144.952,-169.694,157.5],
        "HOGB":[-16942.949,10908.152,135],
        "LCYN":[-6441.194,1165.485,-101.25],
        "BURR":[15899.429,-644.288,-157.5],
        "GOOS":[1251.936,11235.575,39.375],
        "VALL":[11528.956,900.917,140.625],
        "MOKI":[565.642,1190.623,163.125],
        "NABR":[-6922.939,-34248.062,-151.875],
        "DIAB":[1111.023,1777.74,112.5],
        "DECP":[-1256.217,-1901.855,-174.375],
        "EBEY":[321.117,842.866,90],
        "SEQU":[-521.82,-446.384,16.875],
        "KICA":[3321.323,-8.83,129.375],
        "TIOG":[-4197.494,1436.41,-11.25]
    ]

    static func require(_ ok:Bool, _ message:String) throws {
        if !ok { throw ParkContentError.invalid(message) }
    }

    static func crossing(_ drive:Drive, at road:SIMD3<Double>) throws {
        let s=drive.explore, g=s.ground, dt=1.0/60
        let start=g.fromRegion([road.x,road.y])
        func surface(_ q:Point)->UInt8 { g.surface(x:q.x+10320,z:q.y+1800) }
        func paved(_ q:Point)->Bool { [5,6].contains(surface(q)) }
        if !g.ready(start,margin:2) { try require(s.prepareTravel(g.toRegion(start)),"Road pages") }
        let heading=road.z*Double.pi/180
        try require(paved(start) && drive.relocate(start,heading:heading),"Road start")
        let state=Dashboard(trip:Trip())
        state.exploreCode=g.code; state.explore=s; state.saveTrip={_ in}
        let visit=VisitCamera(drive,state:state)
        var controls=KartControls()
        @discardableResult func tick(_ sample:KartSample) throws -> PBPose {
            let input=controls.poll(sample,dt:dt,exploring:true)
            let pose=visit.step(dt,input:input,controls:controls)
            try require(pose.blocked==0,"Blocked at \(s.absolute)")
            return pose
        }
        for _ in 0..<240 {
            if try tick(KartSample(gas:true)).distance>=21 {break}
        }
        for _ in 0..<60 {try tick(KartSample(gas:true,brake:true))}
        let dirt=s.position
        try require(simd_distance(dirt,start)>20 && surface(dirt)==0 && g.safe(dirt,walking:true),"Drive off road")
        try require(visit.sight.attached,"Chase view")
        var back=false
        for _ in 0..<480 {
            try tick(KartSample(brake:true))
            if simd_distance(s.position,start)<1 && paved(s.position) {back=true; break}
        }
        try require(back,"Reverse across shoulder")
        let parked=s.position
        let frame=Sight(eye:V3(Float(dirt.x),Float(g.elevation(dirt)+8),Float(dirt.y)),
                        direction:[0,-1,0],fov:1,showKart:true)
        try require(visit.returnToShot(visit.postmark(sight:frame)) && !visit.sight.attached,"Photo recall")
        try require(visit.land() && simd_distance(s.position,dirt)<0.1,"Land on dirt")
        try require(s.undo() && simd_distance(s.position,parked)<0.05,"Return from flight")
        try require(s.travel(to:dirt,heading:heading) && simd_distance(s.position,dirt)<0.1,"Map to dirt")
        visit.sync()
        visit.vehicle()
        try require(s.walking,"Dismount")
        for _ in 0..<60 {try tick(KartSample(movement:[0,1]))}
        let foot=s.position
        try require(simd_distance(foot,dirt)>1.85 && surface(foot)==0,"Walk past the shoulder")
        visit.vehicle()
        try require(!s.walking && simd_distance(s.position,foot)<0.05,"Remount in place")
        try require(!s.travel(to:[.nan,0]) && s.position==foot,"Bad location moved the player")
        if g.code=="MEND" {
            let sea=Point(-1500,0)
            try require(g.deep(sea) && !s.travel(to:sea) && s.position==foot,"Ocean map travel")
            try require(g.wheelFloor(x:sea.x+10320,z:sea.y+1800,cap:.infinity).isNaN,"Ocean supports tires")
            try require(!g.safe(sea,walking:true) && g.safeSpot(sea,walking:false,aerial:true)==nil,"Ocean landing")
        }
        let menu=state.outings
        menu.panel = .activities
        var rejoined=false,undone=false
        menu.act={action in
            if action == .rejoin { rejoined=s.returnToTrail() }
            if action == .undo { undone=s.undo() }
        }
        menu.input(.l3)
        try require(rejoined && simd_distance(s.position,foot)>1,"Rejoin from dirt "+s.mapError)
        menu.input(.r3)
        try require(undone && simd_distance(s.position,foot)<0.05,"Undo rejoin")
        menu.act={_ in}
    }

    static func attempt(_ drive:Drive, _ goal:Freestyle.Goal, _ gap:Freestyle.TerrainGap,
                        hz:Int, release:Int) throws {
        try RoamVerification.start(goal,in:drive)
        let ids=drive.freestyle.cards.filter{$0.unlocked}
        try require(ids.isEmpty,"Fast travel awarded a stamp")
        var controls=KartControls()
        for tick in 0..<(hz*4) {
            let sample=RoamVerification.sample(goal,gap:gap,tick:tick,hz:hz,release:release)
            let dt=1.0/Double(hz)
            drive.step(dt,controls.poll(sample,dt:dt,exploring:true))
            if drive.freestyle.hud.noticeID==goal.id &&
                drive.freestyle.cards.contains(where:{$0.id==goal.id && $0.unlocked}) {
                if goal.move == .salute || (goal.id==gap.id && gap.finish == .salute) {
                    try require(drive.freestyle.hud.label.hasPrefix("Salute"),"Salute timing "+goal.id)
                }
                return
            }
        }
        throw ParkContentError.invalid("Missed \(goal.id) at \(hz) Hz, release \(release)")
    }

    // Drive a line out onto the sand using only the boost and shoulder.
    // The record, multiplier and jump state must survive replay and reset on bank.
    static func linkedJumps(_ d:Drive, _ gap:Freestyle.TerrainGap) throws {
        try RoamVerification.start(gap.goal,in:d)
        var controls=KartControls(),links=0
        let dt=1.0/60
        for tick in 0..<900 {
            let sample=KartSample(fast:true,rb:(6..<66).contains(tick%166))
            d.step(dt,controls.poll(sample,dt:dt,exploring:true))
            let run=d.freestyle.run
            if run.dirtJumps<=links {continue}
            links+=1
            try require(d.freestyle.hud.offRoadBonus==(links-1)*250,"Off-road bonus on jump \(links)")
            if links==4 {break}
        }
        let points=d.freestyle.hud.score
        try require(links==4 && points>0 && d.beginReplay(),"Sand combo")
        d.scrub(to:0)
        try require(d.freestyle.run.dirtJumps==0,"Replay started with bonus")
        d.cancelReplay()
        try require(d.freestyle.run.dirtJumps==4 && d.freestyle.hud.score==points,"Replay changed award")
        try require(d.bank() && d.freestyle.run.dirtJumps==0 && d.freestyle.hud.banked==points,"Bank sand combo")
        try require(d.freestyle.hud.offRoadBonus==0 && !d.bank(),"Bonus or points carried past bank")
    }

    // Derive test lines from the actual lane geometry, independently of
    // the named starts and challenge pins. Do not use the kart's collision
    // result to choose a crossing. A hidden wall must fail the test.
    static func shoulders(_ content:ParkContent, _ drive:Drive) throws -> Int {
        let s=drive.explore, ground=s.ground
        guard let ridge=ground.ridge else { return 0 }
        drive.freestyle.enabled=false
        var input=PBInput()
        input.throttle=1
        var total=0
        for sheet in ridge.manifest.areas {
            let rows=try content.load(sheet.road).withUnsafeBytes { Array($0.bindMemory(to:Float.self)) }
            let n=rows.count/8-1
            for i in stride(from:0,to:n,by:max(1,n/70)) {
                let j=i*8
                guard rows[j+7]>0, rows[j+6]==0, [3,5,6].contains(rows[j+5]) else { continue }
                let start=Point(Double(rows[j]),Double(rows[j+2]))
                let tangent=Point(Double(rows[j+8]),Double(rows[j+10]))-start
                guard simd_length(tangent)>0.001,ground.safe(start,walking:false) else { continue }
                let width=Double(rows[j+4])
                for sign in [-1.0,1.0] {
                    let axis=normalize(Point(-tangent.y,tangent.x))*sign
                    let end=start+axis*(width+14)
                    guard ground.edge(end)>4, ridge.sample(end).kind==0 else { continue }
                    let clear=(0...28).allSatisfy { step in
                        let p=start+axis*(width+0.5*Double(step))
                        let hit=ridge.sample(p)
                        if hit.deep || (step>0 && step%2==0 && ground.normal(p).y<0.80) {return false}
                        let pushed=ridge.push(p,radius:0.59,limit:hit.h+0.16)
                        return simd_distance_squared(p,pushed)<=1e-8
                    }
                    guard clear else { continue }
                    let line="\(ground.code) from \(start) to \(end)"
                    let heading=atan2(axis.x,-axis.y)
                    // Use the live placement search. The last half metre by
                    // a shoreline can leave a tire over water with a dry centre.
                    try require(s.travel(to:end,heading:heading) && simd_distance(end,s.position)<0.73 &&
                                ground.safe(s.position,walking:false),"Map landing "+line+" "+s.mapError)
                    if simd_distance(end,s.position)>0.01 {
                        print("Nearby dry landing",line,"at",s.position)
                    }
                    try require(drive.relocate(start,heading:heading),"Start "+line)
                    func progress() -> Double { simd_dot(s.position-start,axis)-width }
                    for _ in 0..<50 where progress()<13 {drive.step(0.125,input)}
                    try require(progress()>=13,"Outward crossing "+line)
                    try require(drive.relocate(s.position,heading:heading + .pi),"Turnaround "+line)
                    for _ in 0..<50 where progress() >= -0.5 {drive.step(0.1,input)}
                    try require(progress() < -0.5,"Inward crossing "+line)
                    var walker=Walker(ground:ground)
                    try require(walker.place(start,heading:heading),"Walking start "+line)
                    var walked=false
                    for _ in 0..<36 {
                        let pose=walker.step(0.125,travel:[0,1],fast:true,stop:false,yaw:heading)
                        if simd_dot(Point(pose.x-10320,pose.z-1800)-start,axis)>width+13 {
                            walked=true
                            break
                        }
                    }
                    try require(walked,"Walk "+line)
                    total+=1
                }
            }
        }
        try require(total>0,"No valid shoulder samples for "+ground.code)
        return total
    }

    // Spread landings around the arrival, well beyond the shoulders and
    // authored jumps. Only test clear, loaded ground. Rejoining can load
    // another survey tile, so undo must also restore the starting tile.
    static func recoveries(_ d:Drive) throws -> Int {
        let s=d.explore, g=s.ground, origin=s.position
        let streamed=g.regional && g.ridge==nil
        if streamed { try require(s.prepareTravel(s.absolute),"Recovery start "+g.code) }
        var count=0
        let goldenAngle=Double.pi*(3-sqrt(5.0))
        for distance in [100.0,300,750,1250,1700] {
            var samples=0
            for i in 0..<20 {
                let a=Double(i)*goldenAngle+distance*0.0027
                let p=origin+Point(cos(a),sin(a))*distance
                guard g.ready(p,margin:9), g.safe(p,walking:false), g.safe(p,walking:true),
                      g.surface(x:p.x+10320,z:p.y+1800)==0 else {continue}
                let onFoot=i%2==1
                s.walking=onFoot
                try require(s.travel(to:p,heading:a),"\(g.code) open ground \(p) • \(s.mapError)")
                let spot=s.position, before=d.pose, label=s.rejoinLabel
                try require(s.returnToTrail(),"\(g.code) \(label) from \(p) • \(s.mapError)")
                try require(s.undo() && s.walking==onFoot && simd_distance(s.position,spot)<0.02
                            && abs(d.pose.floorY-before.floorY)<0.02 && cos(d.pose.heading-before.heading)>0.99999,
                            "\(g.code) undo \(label) from \(spot) returned to \(s.position)")
                count+=1; samples+=1
                if samples>=(streamed ? 2:8) {break}
            }
        }
        try require(count>0,"No clear recovery locations for "+g.code)
        return count
    }

    static func check(_ content:ParkContent, _ code:String) throws -> Int {
        let g=try SkullRockGround(content:content,code:code)
        let atlas=g.regional ? try ParkAtlas(content:content,code:g.regionCode):nil
        let worker=RegionWorker(content:content,script:content.root.appendingPathComponent("region-worker.js"),code:g.regionCode)
        func fresh() throws -> Drive {
            if let district=g.district,g.ridge==nil,!g.ready(district.arrival) {
                let p=district.arrival
                g.install(try worker.prepareSync(x:p.x,z:p.y).contact())
            }
            let d=try Drive(ground:g,defaults:nil)
            try require(d.freestyle.enabled,"Missing passport")
            try require(d.freestyle.cards.filter{$0.heading != nil}.allSatisfy{RangerStamp.hasArtwork($0.id)},"Missing stamp art")
            if let atlas {d.explore.installAtlas(atlas)}
            if g.regional && g.ridge==nil {
                d.explore.prepareTravel={p in
                    do {g.install(try worker.prepareSync(x:p.x,z:p.y).contact());return true}
                    catch {print(code,error);return false}
                }
            }
            return d
        }
        guard let road=roads[code] else {throw ParkContentError.invalid("Missing drive")}
        do {
            let d=try fresh(), state=Dashboard(trip:Trip())
            let s=d.explore
            if code=="OLYM" || code=="YOSE" {
                let board=state.outings
                board.panel = .passport
                board.cards=d.freestyle.cards
                try require(board.cards.count==6 && board.stampColumns==3,"Local passport layout")
                board.input(.up)
                try require(board.stamp==3,"Passport wrap")
                board.input(.down)
                try require(board.stamp==0,"Passport return")
            }
            state.saveTrip={_ in}; state.explore=s; state.exploreCode=code
            if g.district != nil && g.ridge==nil { try require(s.prepareTravel(s.absolute),"Initial terrain") }
            let visit=VisitCamera(d,state:state)
            var previous:Sight?
            // At 60 Hz a landing or a collision must not slam the chase
            // camera into the cockpit, whip the view or snap its zoom.
            let span=try RoamVerification.depart(d,visit:visit) { tick,_,_ in
                let next=visit.sight
                if let previous {
                    let step=simd_distance(next.eye,previous.eye)
                    let facing=simd_dot(next.direction,previous.direction)
                    try require(next.showKart && step<0.60 && facing>cos(Float.pi/36)
                                && abs(next.fov-previous.fov)<Float.pi/120,
                                "Camera snap \(code) at frame \(tick)")
                }
                previous=next
            }
            print("From arrival",code,Int(span),"m off road with a clean jump")
        }
        print("Remote returns",code,try recoveries(fresh()),"on foot or by kart")
        try crossing(fresh(),at:road)
        if g.ridge != nil {
            let count=try shoulders(content,fresh())
            print("Clear shoulders",code,count,"out, back and on foot")
        }
        if code=="SMKY", let ridge=g.ridge {
            // The western and eastern roads do not connect to Sugarlands.
            // The shortcut there must rejoin the local trail, in either mode.
            let d=try fresh(), s=d.explore
            for p:Point in [[490.054,41.956],[5624.023,1002.208],[-27583.014,10436.398]] {
                let area=ridge.area(p)
                for walking in [false,true] {
                    s.walking=walking
                    try require(s.travel(to:p) && s.rejoinLabel==(walking || !area.hasRoad ? "Back to trail":"Back to road"),"Route label")
                    try require(s.returnToTrail() && area.gap(s.position)>0,"Rejoined in a different valley")
                }
            }
        }
        if ["SKUL","JUMB","JOTR"].contains(code) {return 0}
        guard let gap=Freestyle.terrainGaps[code] else {throw ParkContentError.invalid("Missing jump")}
        if code=="LEOC" {try linkedJumps(fresh(),gap)}
        var count=0
        for goal in Freestyle.goals(for:code) where goal.heading != nil {
            for (hz,release) in [(60,66),(30,66),(120,66),(60,57),(60,76)] {
                try attempt(fresh(),goal,gap,hz:hz,release:release)
                count+=1
            }
        }
        return count
    }

    static func main() {
        do { try run() }
        catch { print(error); exit(1) }
    }
    static func run() throws {
        let args=CommandLine.arguments
        let c=ParkContent(root:URL(fileURLWithPath:args[1]))
        let all=ExploreStop.all.map(\.code)
        try require(Set(all)==Set(roads.keys),"Add road crossings for every Explore entry")
        var runs=0, failures=0
        let codes=args.count>2 ? Array(args.dropFirst(2)):all
        for code in codes {
            do {
                let n=try check(c,code)
                print("PASS",code,"drive, reverse, camera, map, walk, remount •",n,"jump and sprint attempts")
                runs+=n
            } catch {
                print("FAIL",code,error)
                failures+=1
            }
        }
        try require(failures==0,"\(failures) failed")
        if codes==all {try require(runs==(Freestyle.terrainGaps.count+Freestyle.olymGoals.count+Freestyle.yoseGoals.count)*5,"Missing attempts")}
        print("PASS •",codes.count,"crossings •",runs,"passport attempts")
    }
}
