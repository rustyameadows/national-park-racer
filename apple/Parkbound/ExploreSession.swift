import Foundation
import Observation
import Synchronization
import simd

struct ExploreStop: Sendable {
    let code, title, park, note: String
    static let all: [Self] = [
        .init(code:"SKUL",title:"Skull Rock",park:"Joshua Tree",note:"Park Boulevard and the granite formations"),
        .init(code:"JUMB",title:"Jumbo Rocks",park:"Joshua Tree",note:"Campground loops and Skull Rock Road"),
        .init(code:"JOTR",title:"Hidden Valley",park:"Joshua Tree",note:"Lost & Found · 1.37 km nature trail"),
        .init(code:"OLYM",title:"Hall of Mosses",park:"Olympic",note:"Lost & Found · 1.11 km rainforest trail"),
        .init(code:"YOSE",title:"Cook’s Meadow",park:"Yosemite",note:"Lost & Found · 1.23 km valley trail")
    ]
}

/// Version and field names follow explore/field_book.gd. One bounded journal
/// per park preserves resting locations as well as unreturned belongings.
struct FieldJournal: Codable, Equatable {
    var version = 2, returned = 0, bonuses = 0, best = 0
    var quiet = false
    var pockets = [Int](repeating:0,count:12), recent = [Int](), shelf = [Int]()
    var awards = [0,0,0], turns: [Int]
    var bag: Int { pockets.reduce(0,+) }
    var stamps: Int { returned+bonuses }
    var next: Int { stamps == 0 ? 1 : 5-stamps%5 }
    init(count: Int) { turns = Array(repeating:0,count:count) }
    func valid(_ count: Int) -> Bool {
        version == 2 && pockets.count == 12 && turns.count == count && awards.count == 3 &&
        recent.count <= 3 && shelf.count <= 3 && (recent+shelf).allSatisfy { (0..<12).contains($0) } &&
        (pockets+awards+[returned,bonuses,best]).allSatisfy { (0...999_999_999_999).contains($0) } &&
        turns.allSatisfy { (-12...12).contains($0) }
    }
    mutating func stow(_ kind: Int, site: Int) {
        pockets[kind] += 1
        recent = Array((recent+[kind]).suffix(3))
        turns[site] = -(turns[site]%12+1)
    }
    mutating func deliver(request: Int) -> Int? {
        guard bag > 0 else { return nil }
        let old = stamps
        if pockets[request] > 0 { bonuses += 1 }
        returned += bag
        best = max(best,bag)
        shelf = Array((shelf+recent).suffix(3))
        recent.removeAll()
        pockets = Array(repeating:0,count:12)
        var earned = stamps/5-old/5+(old == 0 ? 1:0), last: Int?
        if earned > 3 {
            let rounds = (earned-1)/3
            for k in awards.indices { awards[k] += rounds }
            earned -= 3*rounds
        }
        for _ in 0..<earned {
            let badge = awards.indices.min { awards[$0] < awards[$1] } ?? 0
            awards[badge] += 1
            last = badge
        }
        return last
    }
}

/// World coordinates are metres east and south of the current park origin.
/// Changes of map position never count as travel or as a physical pickup.
@Observable final class ExploreSession {
    typealias Point = SIMD2<Double>
    static let names = ["Sun hat","Blue canteen","Red camera","Binoculars","Rain pack","Camp mug",
                        "Brass compass","Sketchbook","Camp lantern","Knit cap","Lunch tin","Teddy bear"]
    static let desk = -1
    // Match the scene tree’s per-park memory. Postcard stops survive a
    // return to the desk without turning into permanent journal progress.
    private static let viewsThisRun = Mutex<[String:Set<Int>]>([:])
    let ground: SkullRockGround
    let stop: ExploreStop
    let first: [Int], patches: [String]
    let post, outward: Point
    let window: Point
    let start: Point, heading: Double
    private let hashOffset: Int
    private let defaults: UserDefaults?
    private let saveKey: String
    private(set) var book: FieldJournal
    private(set) var relocation = 0
    private(set) var notice = ""
    private(set) var recovered = false
    private(set) var position = Point.zero
    private(set) var nearby = [Int]()
    private(set) var target: Int?
    private(set) var pin: Point?
    private(set) var guide = false
    private(set) var guideIndex = 0
    private(set) var guideProgress = 0.0
    private(set) var eventAge = 100.0
    private(set) var lastFind: Int?
    private(set) var eventPoint = Point.zero
    var menuIndex = 0
    var menuTab = 0
    var walking = false
    private(set) var tourPose: PBPose?
    private(set) var lookoutIndex = -1
    private(set) var visited = Set<Int>()
    private(set) var running = false
    private(set) var completed = false
    private(set) var tourMetres = 0.0
    private(set) var introductory = false
    private(set) var selectedCamp: Int?
    private(set) var hold = 0.0
    private(set) var radioSerial = 0
    private(set) var trailHistory = [Point]()
    private(set) var mapCenter = Point.zero
    private(set) var mapLevel = 1.0
    private(set) var cursor: Point?
    private(set) var mapError = ""
    private(set) var mapRows = [Int]()
    private(set) var previous: Bookmark?
    @ObservationIgnored var dismissMap: @MainActor () -> Void = {}
    @ObservationIgnored private var station = 0.0
    @ObservationIgnored private var tourOrigin = 0.0
    @ObservationIgnored private var pace = 0.0
    @ObservationIgnored private var wheelTravel = 0.0
    @ObservationIgnored private var simulatedTicks = 0.0
    @ObservationIgnored private var lastTip = -1
    @ObservationIgnored private var nextTip = 11.0
    @ObservationIgnored private var showHome = true
    @ObservationIgnored private var priorAirborne = false
    @ObservationIgnored weak var driver: Drive?
    @ObservationIgnored private var travel = 0.0
    @ObservationIgnored private var resting = [Int:Double]()
    @ObservationIgnored private var lastScan = Point(repeating:.infinity)
    @ObservationIgnored private var guideDistance = 0.0
    @ObservationIgnored private(set) var clock = 0.0
    let trail: [Point]
    var sites: [VisitSurvey.Site] { ground.walk?.sites ?? [] }
    var isWalk: Bool { ground.walk != nil }
    var request: Int { (first[0]+book.bonuses*5)%12 }
    var requested: Bool { book.pockets[request] > 0 }
    var edgeDistance: Double {
        let b = ground.bounds
        return min(position.x-b.x,position.y-b.y,b.x+b.z-position.x,b.y+b.w-position.y)
    }

    init(ground: SkullRockGround, defaults: UserDefaults? = .standard) {
        self.ground = ground
        let code = ground.code
        stop = ExploreStop.all.first { $0.code == code } ?? ExploreStop.all[0]
        var hash: UInt32 = 5381
        for c in code.utf8 { hash = hash &* 33 &+ UInt32(c) }
        hashOffset = Int(hash%11)
        switch code {
        case "YOSE":
            first = [2,0,3]; patches = ["Half Dome","Meadow bloom","Merced River"]
        case "OLYM":
            first = [4,3,1]; patches = ["Sword fern","Old growth","Raindrop"]
        default:
            first = [0,1,2]; patches = ["Desert sun","Rock garden","Joshua tree"]
        }
        post = ground.walk?.post ?? .zero
        outward = ground.walk?.outward ?? Point(0,-1)
        window = (ground.walk?.post ?? .zero) + (ground.walk?.outward ?? Point(0,-1))*3.35
        if let walk = ground.walk {
            let line = walk.line, n = line.count
            let j = code == "OLYM" ? Int((0.19-15/walk.length)*Double(n)) : 0
            let f = line[(j+11)%n]-line[j]
            start = line[j]
            heading = atan2(f.x,-f.y)
            trail = stride(from:0,to:n,by:24).map { line[$0] }
        } else {
            start = code == "JUMB" ? Point(-521,627.3) : Point(3.76,-16.29)
            heading = code == "JUMB" ? -1.658 : 2.157
            // The continuous authored loop passes within a metre of both
            // entrances. The other routes on this chart are open spurs.
            trail = (ground.routes?.loop ?? []).dropLast().map { Point($0[0],$0[1]) }
        }
        let key = "Parkbound.LostFound.v2."+code
        self.defaults = defaults
        saveKey = key
        let count = ground.walk?.sites.count ?? 0
        func read(_ key: String) -> FieldJournal? {
            guard let data = defaults?.data(forKey:key), data.count <= 65536,
                  let value = try? JSONDecoder().decode(FieldJournal.self,from:data), value.valid(count)
            else { return nil }
            return value
        }
        let main = read(key), backup = main == nil ? read(key+".backup") : nil
        book = main ?? backup ?? FieldJournal(count:count)
        recovered = backup != nil
        for i in book.turns.indices where book.turns[i]<0 { resting[i] = 0 }
        if defaults != nil { visited = Self.viewsThisRun.withLock { $0[code] ?? [] } }
        arrive(start)
        resetMap()
    }
    private func save() {
        guard let defaults, let data = try? JSONEncoder().encode(book) else { return }
        defaults.set(data,forKey:saveKey)
        defaults.set(data,forKey:saveKey+".backup")
    }
    func kind(_ i: Int) -> Int {
        let initial = i < 3 ? first[i] : (i*7+hashOffset+i/12)%12
        return (initial+abs(book.turns[i])*5)%12
    }
    func point(_ i: Int) -> Point { i == Self.desk ? window : sites[i].points[2*(abs(book.turns[i])&1)] }
    func approach(_ i: Int) -> Point { i == Self.desk ? window+outward*7.6 : sites[i].points[2*(abs(book.turns[i])&1)+1] }
    func title(_ i: Int) -> String { i == Self.desk ? "Ranger station" : Self.names[kind(i)] }
    func height(_ p: Point) -> Double {
        // Props use the surveyed ground even when the desk itself is solid.
        ground.walk?.height(p.x,p.y) ?? (ground.floor(x:p.x+10320,z:p.y+1800)-46)
    }
    func suggestions() -> [Int] {
        guard isWalk else { return [] }
        let available = sites.indices.filter { book.turns[$0]>=0 }.sorted {
            simd_distance_squared(point($0),position) < simd_distance_squared(point($1),position)
        }
        var ids = [Int]()
        if !requested, let bonus = available.first(where:{ kind($0)==request }) { ids.append(bonus) }
        if let target, target >= 0, !ids.contains(target) { ids.append(target) }
        for i in available where ids.count < 3 && !ids.contains(i) { ids.append(i) }
        return ids+[Self.desk]
    }
    var destination: Point? {
        if let pin { return pin }
        if guide && !trail.isEmpty { return trail[guideIndex] }
        if let target { return point(target) }
        if book.bag > 0 && showHome { return window }
        return nil
    }
    var destinationTitle: String {
        if let pin { return camp(at:pin).map { "Jumbo Rocks · Site \($0.number)" } ?? "Map pin" }
        if guide { return "Trail · \(Int(guideProgress*100))%" }
        return title(target ?? Self.desk)
    }
    func choose(_ id: Int?) {
        if let id, id != Self.desk && (!sites.indices.contains(id) || book.turns[id]<0) { return }
        if id == Self.desk { showHome = true }
        pin = nil; guide = false; target = id
    }
    func mark(_ p: Point) {
        choose(nil); pin = p
    }
    func toggleGuide() {
        if guide { guide = false; return }
        guard trail.count > 2 else { return }
        choose(nil)
        guide = true; guideProgress = 0; guideDistance = 0
        guideIndex = trail.indices.min { simd_distance_squared(trail[$0],position)<simd_distance_squared(trail[$1],position) } ?? 0
    }
    @discardableResult func visit(_ id: Int) -> Bool {
        guard isWalk, id == Self.desk || (sites.indices.contains(id) && book.turns[id] >= 0) else { return false }
        let p = approach(id), d = point(id)-p
        guard travel(to:p,heading:atan2(d.x,-d.y)) else { return false }
        choose(id)
        return true
    }
    func arrive(_ p: Point) {
        tourPose = nil; lookoutIndex = -1; running = false; completed = false; introductory = false
        priorAirborne = false
        trailHistory = [p]
        position = p; relocation += 1; eventAge = 100; notice = ""
        choose(nil)
        scan(p)
    }
    private func scan(_ p: Point) {
        lastScan = p
        var updated = false
        for (i,start) in resting where travel-start >= 28 {
            guard simd_distance(sites[i].points[0],p) >= 78, simd_distance(sites[i].points[2],p) >= 78 else { continue }
            book.turns[i] = -book.turns[i]
            resting.removeValue(forKey:i)
            updated = true
        }
        if updated { save() }
        let close = sites.indices.filter { book.turns[$0]>=0 && simd_distance_squared(point($0),p)<62*62 }
        nearby = Array(close.sorted { simd_distance_squared(point($0),p)<simd_distance_squared(point($1),p) }.prefix(10))
    }
    func advance(_ dt: Double, pose: PBPose) {
        let previous = position, now = Point(pose.x-10320,pose.z-1800)
        position = now
        clock += dt
        let airborne = pose.airborne != 0
        let landed = !airborne && !priorAirborne
        priorAirborne = airborne
        if eventAge < 6 { eventAge += dt }
        let delta = now-previous, step = simd_length(delta)
        guard step > 0.0001, step < 12 else { return }
        travel += step
        if landed { record(now) }
        if let pin, simd_distance(pin,now) < 3 { self.pin = nil; notice = "Reached your pin"; eventAge = 0; lastFind = nil }
        if guide {
            for _ in 0..<min(trail.count,24) {
                guard simd_distance(trail[guideIndex],now)<6 else { break }
                guideIndex = (guideIndex+1)%trail.count
                guideDistance += 1
            }
            guideProgress = min(1,guideDistance/Double(trail.count))
            if guideProgress == 1 { guide = false; notice = "Trail complete"; eventAge = 0; lastFind = nil }
        }
        guard isWalk else { return }
        if simd_distance_squared(lastScan,now) >= 25 { scan(now) }
        guard landed, !ground.deep(now) else { return }
        if !book.quiet, clock>=nextTip, travel>=45, target==nil, pin==nil, !requested, lastTip != book.bonuses,
           eventAge>5.7, nearby.contains(where:{ kind($0)==request && (12...44).contains(simd_distance(point($0),now)) }) {
            lastTip = book.bonuses
            signal("Ranger radio  ·  "+Self.names[request]+" nearby")
            radioSerial += 1
        }
        func crosses(_ p: Point, _ radius: Double) -> Bool {
            let near = previous+delta*min(1,max(0,simd_dot(p-previous,delta)/(step*step)))
            return simd_distance_squared(near,p) <= radius*radius && abs(height(near)-height(p))<=1.18
        }
        if (book.bag>0 || target == Self.desk) && crosses(window,2.08) {
            if target == Self.desk { choose(nil) }
            guard book.bag > 0 else { return }
            let old = book.stamps, count = book.bag
            let patch = book.deliver(request:request)
            notice = "Returned \(count)  ·  +\(book.stamps-old) stamps"
            if let patch { notice += "  ·  \(patches[patch]) patch" }
            eventPoint = window; lastFind = nil; eventAge = 0; showHome = true; nextTip = clock+11
            save()
            return
        }
        for i in nearby where crosses(point(i),1.62) {
            let k = kind(i), bonus = !requested && request == k
            eventPoint = point(i); lastFind = k; eventAge = 0; nextTip = clock+11
            if target == i || (bonus && target.map { $0 >= 0 && kind($0)==k } == true) { choose(nil) }
            book.stow(k,site:i)
            resting[i] = travel
            notice = "Found \(Self.names[k].lowercased())" + (bonus ? "  ·  Request filled" : "")
            save(); scan(now)
            break
        }
    }
}

extension ExploreSession {
    struct Bookmark {
        let point: Point
        let bearing: Double
        let walking: Bool
        let path: [Point]
    }
    struct Start: Sendable {
        let name: String
        let point: Point
        let heading: Double
        init(_ name: String,_ x: Double,_ z: Double,_ degrees: Double) {
            self.name = name; point = Point(x,z); heading = degrees * .pi/180
        }
    }
    /// Named positions and bearings, in the same order as the original desk.
    static func places(_ code: String) -> [Start] {
        switch code {
        case "JOTR": return [
            Start("Park Boulevard",324.733,-344.554,155), Start("Intersection Rock access",681.947,-101.412,210),
            Start("Hidden Valley Campground",806.566,-439.590,159), Start("Barker Dam approach",1014,-163.4,209),
            Start("Hidden Valley approach",285.16,245.75,104), Start("Minerva-Hoyt",103.25,552.70,237)]
        case "OLYM": return [
            Start("Hoh Road",-497.14,295.43,78), Start("Hoh Campground",-29.891,762.026,217),
            Start("Hoh River Trail",296.70,20.38,240), Start("Spruce Nature Trail",411.16,513.17,77),
            Start("Taft Creek",-129.82,159.76,208), Start("Hoh Mini-Loop",-146.91,284.67,135)]
        case "YOSE": return [
            Start("Sentinel Bridge",143.1,217.85,7), Start("Northside Drive",-429.248,-47.867,107),
            Start("Southside Drive",534.404,365.621,292), Start("Lower Yosemite Fall Trail",-260.14,-577.44,9),
            Start("Valley Loop Trail",-468.26,-258.16,17), Start("Bike Path",514.89,-150.63,342),
            Start("Valley Loop east",377.96,334.66,95)]
        default: return []
        }
    }
    static func starts(_ code: String) -> [String] {
        let entrance = ExploreStop.all.first { $0.code == code }?.title ?? "Loop entrance"
        return [entrance]+places(code).map(\.name)
    }
    var places: [Start] {
        if isWalk { return Self.places(stop.code) }
        return [Start("Skull Rock",3.76,-16.29,2.157*180 / .pi),Start("Jumbo Rocks",-521,627.3,-1.658*180 / .pi)]
    }
    var lookouts: [VisitSurvey.Lookout] { ground.walk?.nav.lookouts ?? [] }
    var touring: Bool { tourPose != nil }
    var atLookout: Bool { lookoutIndex >= 0 }
    var routeLength: Double {
        if let walk = ground.walk { return walk.length }
        return length(of:ground.itinerary)
    }
    private func length(of guide:[SIMD4<Double>]) -> Double {
        if let a = guide.first, let b = guide.last { return b.z+hypot(a.x-b.x,a.y-b.y) }
        return Double(trail.count)*2
    }
    var tourView: (eye: SIMD3<Float>, direction: SIMD3<Float>, fov: Float)? {
        guard let pose = tourPose else { return nil }
        if atLookout, let walk = ground.walk {
            let view = lookouts[lookoutIndex]
            return (view.eye/walk.scale,normalize(view.target-view.eye),view.fov * .pi/180)
        }
        guard walking else { return nil }
        let h = Float(pose.heading)
        let eye = SIMD3(Float(position.x),Float(pose.y-46)+1.62,Float(position.y))
        let slope = max(-0.26,min(0.25,Float(pose.pitch)*0.64))-0.094
        return (eye,normalize(SIMD3(sin(h),slope,-cos(h))),62 * .pi/180)
    }

    func viewpoint(_ index: Int) -> Point {
        guard let walk = ground.walk, lookouts.indices.contains(index) else { return start }
        let p = lookouts[index].eye/walk.scale
        return Point(Double(p.x),Double(p.z))
    }
    private func record(_ p: Point) {
        if let last = trailHistory.last, simd_distance_squared(last,p)<6.25 { return }
        if trailHistory.count>=640 { trailHistory.removeFirst(64) }
        trailHistory.append(p)
    }
    func signal(_ text: String) {
        notice = text; lastFind = nil; eventAge = 0
    }
    private func snapshot() -> Bookmark? {
        guard !touring, let driver else { return nil }
        let pose = driver.pose
        let p = pose.airborne != 0 ? (trailHistory.last ?? position):position
        return Bookmark(point:p,bearing:pose.heading,walking:walking,path:trailHistory)
    }
    private func move(_ p: Point, _ h: Double, remember: Bool) -> Bool {
        let old = remember ? snapshot():nil
        guard let driver, driver.relocate(p,heading:h) else { return false }
        if let old { previous = old }
        return true
    }
    @discardableResult func startAt(_ index: Int) -> Bool {
        let options = Self.places(stop.code)
        guard (0...options.count).contains(index) else { return false }
        let ok: Bool
        if index == 0 { ok = move(start,heading,remember:false) }
        else {
            let named = options[index-1]
            ok = travel(to:named.point,heading:named.heading)
        }
        if ok { previous = nil; notice = ""; eventAge = 100 }
        return ok
    }
    @discardableResult func travel(to p: Point, heading facing: Double? = nil) -> Bool {
        guard ground.edge(p)>=0, !ground.deep(p) else {
            mapError = "Choose dry ground inside the map."; return false
        }
        guard let landing = ground.safeSpot(p,walking:walking) else {
            mapError = "Too steep or crowded. Pick a more open spot."; return false
        }
        let name = places.first { simd_distance_squared($0.point,p)<0.01 }
        let keep = pin
        var h = facing ?? name?.heading ?? driver?.pose.heading ?? heading
        if facing == nil, let keep, simd_distance(keep,landing)>3 {
            let d = keep-landing; h = atan2(d.x,-d.y)
        }
        guard move(landing,h,remember:true) else { mapError = "Choose another landing spot."; return false }
        if let keep, simd_distance(keep,landing)>2.8 { pin = keep }
        let nearby = simd_distance(landing,p)>0.1
        if let name { signal((nearby ? "Near ":"")+name.name) }
        else if nearby { signal("Placed on nearby open ground") }
        mapError = ""
        return true
    }
    @discardableResult func undo() -> Bool {
        guard let old = previous else { mapError = "No previous spot yet."; return false }
        let here = snapshot(), current = walking
        walking = old.walking
        guard move(old.point,old.bearing,remember:false) else {
            walking = current; mapError = "That location is no longer available."; return false
        }
        previous = here; trailHistory = old.path
        signal("Back at your previous spot")
        return true
    }

    private func wrap(_ d: Double) -> Double {
        let l = routeLength
        guard l>0 else { return 0 }
        let r = d.truncatingRemainder(dividingBy:l)
        return r < 0 ? r+l:r
    }
    func routePoint(_ d: Double) -> Point {
        let u = wrap(d)
        if let walk = ground.walk {
            let line = walk.line
            let at = u*Double(line.count)/walk.length
            let i = min(line.count-1,Int(at))
            return line[i]+(line[(i+1)%line.count]-line[i])*(at-Double(i))
        }
        return linePoint(u,ground.itinerary)
    }
    private func guidedPoint(_ d:Double)->Point {
        guard introductory else { return routePoint(d) }
        let line = ground.introduction, total = length(of:line)
        let u = d.truncatingRemainder(dividingBy:total)
        return linePoint(u<0 ? u+total:u,line)
    }
    private func linePoint(_ u:Double,_ line:[SIMD4<Double>])->Point {
        guard !line.isEmpty else { return trail.isEmpty ? start:trail[Int(u/2)%trail.count] }
        let i = routeSlot(u,line), j = (i+1)%line.count
        let a = line[i], b = line[j]
        let t = min(1,max(0,(u-a.z)/max(0.001,(j==0 ? length(of:line):b.z)-a.z)))
        return Point(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t)
    }
    private func routeSlot(_ d: Double,_ line:[SIMD4<Double>]) -> Int {
        var i = 0, j = line.count
        while i+1<j {
            let m = (i+j)/2
            if line[m].z<=d { i = m } else { j = m }
        }
        return i
    }
    private func face(_ d: Double,_ span: Double = 1.4, guided:Bool = false) -> Point {
        let at = guided ? guidedPoint:routePoint
        let p = at(d), a = at(d+span)-p, b = p-at(d-span)
        let v = dot(normalize(a),normalize(b)) < -0.35 ? a:a+b
        return dot(v,v)>1e-8 ? normalize(v):Point(0,-1)
    }
    func nearestTrail(_ p: Point) -> (distance: Double,station: Double) {
        guard !trail.isEmpty else { return (.infinity,0) }
        var distance = Double.infinity, station = 0.0
        let walk = ground.walk
        for i in trail.indices {
            let a = trail[i], b = trail[(i+1)%trail.count], v = b-a
            let t = min(1,max(0,dot(p-a,v)/max(dot(v,v),1e-8)))
            let d = simd_distance_squared(p,a+v*t)
            if d < distance {
                distance = d
                if let walk {
                    let lo = 24*i, hi = min(24*(i+1),walk.line.count)
                    station = (Double(lo)+t*Double(hi-lo))*walk.length/Double(walk.line.count)
                } else { station = (Double(i)+t)*routeLength/Double(trail.count) }
            }
        }
        if walk == nil && !ground.itinerary.isEmpty {
            let points = ground.itinerary
            var best = Double.infinity
            for item in points {
                let d = simd_distance_squared(p,Point(item.x,item.y))
                if d < best { station = item.z; best = d }
            }
        }
        return (distance.squareRoot(),wrap(station))
    }
    @discardableResult func joinTrail(_ at: Double) -> Bool {
        for j in 0...64 {
            let shift = Double((j+1)/2)*0.4*(j%2==0 ? 1:-1)
            let p = routePoint(at+shift)
            if !ground.safe(p,walking:walking) { continue }
            let dir = face(at+shift,2)
            if move(p,atan2(dir.x,-dir.y),remember:true) {
                signal("On the guided trail"); return true
            }
        }
        mapError = "No safe footing on this part of the trail."
        return false
    }
    @discardableResult func returnToTrail() -> Bool {
        let joined = joinTrail(nearestTrail(position).station)
        if joined { signal("Back on the trail") }
        return joined
    }
    @discardableResult func nearbyLookout() -> Bool {
        if touring { return takeOver() }
        guard let i = lookouts.indices.min(by:{ simd_distance_squared(viewpoint($0),position)<simd_distance_squared(viewpoint($1),position) }),
              simd_distance(viewpoint(i),position)<13 else { return false }
        return lookout(i)
    }
    private func nextIndex(_ delta: Int) -> Int {
        let views = lookouts
        guard !views.isEmpty else { return 0 }
        if atLookout { return (lookoutIndex+delta+views.count)%views.count }
        let current = touring ? station:nearestTrail(position).station
        if delta>=0 { return views.firstIndex { $0.s>current+0.00001 } ?? 0 }
        return views.lastIndex { $0.s<current-0.00001 } ?? views.count-1
    }
    func nextLookout(_ delta: Int) { _ = lookout(nextIndex(delta)) }
    private func enterTour(_ at: Double) {
        if let saved = snapshot() { previous = saved }
        choose(nil); pace = 0; station = wrap(at); tourOrigin = station; introductory = false
        tourMetres = 0; wheelTravel = 0; completed = false; running = true; lookoutIndex = -1
        hold = 0; notice = ""; eventAge = 100
        simulatedTicks = Double(driver?.pose.ticks ?? 0)
        relocation += 1; trailHistory = []
    }
    private func stopAt(_ i: Int,_ automatic: Bool) {
        station = lookouts[i].s; pace = 0; lookoutIndex = i
        running = automatic; hold = 13; visited.insert(i)
        if defaults != nil {
            let code = stop.code
            Self.viewsThisRun.withLock { _ = $0[code,default:[]].insert(i) }
        }
        updateTourPose()
    }
    @discardableResult func lookout(_ index: Int) -> Bool {
        guard lookouts.indices.contains(index) else { return false }
        enterTour(lookouts[index].s); stopAt(index,false)
        return true
    }
    func beginTour() {
        guard !trail.isEmpty else { return }
        if let first = lookouts.first {
            enterTour(first.s); stopAt(0,true)
        } else { joinGuide() }
    }
    private func joinGuide() {
        // ride.py bakes a closed, low-speed approach to the overlook.
        // Run it only at the trailhead, then continue onto the main loop.
        if let first = ground.introduction.first, simd_distance(position,Point(first.x,first.y))<6 {
            enterTour(0); introductory = true
        } else { enterTour(nearestTrail(position).station) }
        updateTourPose()
    }
    func pauseAtView() { if atLookout { running = false } }
    func toggleTour() {
        guard !trail.isEmpty else { return }
        if !touring {
            joinGuide()
        } else if atLookout || completed {
            if completed { tourMetres = 0; tourOrigin = station; completed = false }
            lookoutIndex = -1; hold = 0; pace = 0; running = true; updateTourPose()
        } else { running.toggle() }
    }
    @discardableResult func takeOver() -> Bool {
        guard let pose = tourPose else { return true }
        var facing = pose.heading
        let priorPin = pin
        defer { if !touring, let priorPin { mark(priorPin) } }
        if atLookout, let view = tourView { facing = Double(atan2(view.direction.x,-view.direction.z)) }
        if let p = ground.safeSpot(position,walking:walking), move(p,facing,remember:false) { return true }
        let bookmark = previous
        let success = joinTrail(station)
        previous = bookmark
        return success
    }
    private func updateTourPose() {
        let p = atLookout ? viewpoint(lookoutIndex):guidedPoint(station)
        let d = face(station,1.8,guided:true)
        var pose = tourPose ?? driver?.pose ?? PBPose()
        let delta = (height(guidedPoint(station+1.2))-height(guidedPoint(station-1.2)))/2.4
        let h = height(p)
        guard h.isFinite else { return }
        let y = h+46
        pose.x = p.x+10320; pose.z = p.y+1800; pose.y = y; pose.floorY = y
        pose.wheelFL = y; pose.wheelFR = y; pose.wheelRL = y; pose.wheelRR = y
        pose.speed = pace; pose.heading = atan2(d.x,-d.y); pose.pitch = delta.isFinite ? atan(delta):0
        pose.roll = 0; pose.spinDistance = wheelTravel; pose.distance = wheelTravel
        pose.lift = 0; pose.steer = 0; pose.charge = 0; pose.landing = 0; pose.verticalSpeed = 0
        pose.airborne = 0; pose.boosting = 0; pose.charging = 0; pose.blocked = 0
        pose.ticks = UInt64(simulatedTicks)
        tourPose = pose; position = p
        record(p)
    }
    /// Original visit.gd speed envelope. A view may sit off the line (Maple
    /// Grove), so its camera and takeover point use the archived eye directly.
    func tourStep(_ seconds: Double, input: PBInput) -> PBPose? {
        guard touring else { return nil }
        if abs(input.steer)>0.001 || input.throttle>0.001 || input.brake>0.001 {
            if takeOver() { return nil }
        }
        let dt = max(0,min(0.1,seconds))
        clock += dt; simulatedTicks += dt*120
        if atLookout {
            if running {
                hold -= dt
                if hold<=0 { lookoutIndex = -1; hold = 0; updateTourPose() }
            }
            return tourPose
        }
        func smooth(_ low:Double,_ high:Double,_ v:Double) -> Double {
            let u = max(0,min(1,(v-low)/(high-low)))
            return u*u*(3-2*u)
        }
        let next = nextIndex(1)
        let gap = lookouts.isEmpty ? Double.infinity:wrap(lookouts[next].s-station)
        var wanted = 0.0
        if running {
            if !isWalk && !ground.itinerary.isEmpty {
                let profile = introductory ? ground.introduction:ground.itinerary
                wanted = profile[routeSlot(station,profile)].w
            }
            else {
                let alignment = dot(face(station,1.8),face(station+5.2,1.8))
                wanted = (1.8+3.65*smooth(-0.35,0.97,alignment))*smooth(0,8,gap)+0.62
            }
        }
        let rate = dt*(running ? 7:9)
        pace += max(-rate,min(rate,wanted-pace))
        let step = pace*dt
        wheelTravel += step
        if introductory {
            station += step
            let total = length(of:ground.introduction)
            if station>=total { introductory = false; station -= total; tourOrigin = 0; tourMetres = station }
        } else if running && tourMetres+step >= routeLength-0.01 {
            station = tourOrigin; tourMetres = routeLength; completed = true; running = false; pace = 0
        } else if running && !lookouts.isEmpty && step >= gap-0.0001 {
            tourMetres += gap; stopAt(next,true); return tourPose
        } else {
            if running { tourMetres += step }
            station = wrap(station+step)
            if !running && step>0 { tourOrigin = station; tourMetres = 0 }
        }
        updateTourPose()
        return tourPose
    }
}

extension ExploreSession {
    static let chartSize = Point(551,495)
    var mapScale: Double {
        let b = ground.bounds
        return min(Self.chartSize.x/b.z,Self.chartSize.y/b.w)*mapLevel
    }
    func project(_ p: Point) -> Point { (p-mapCenter)*mapScale+Self.chartSize/2 }
    func unproject(_ p: Point) -> Point { (p-Self.chartSize/2)/mapScale+mapCenter }
    var mapOptions: Int { menuTab==1 ? mapRows.count : max(lookouts.count,lookouts.isEmpty ? places.count:0) }
    var journalOpen: Bool { menuTab == 1 }
    var campsOpen: Bool { menuTab == 2 }
    var camps: [JumboAtlas.Site] { ground.campground?.sites ?? [] }
    func camp(at p: Point) -> JumboAtlas.Site? {
        camps.first { simd_distance_squared($0.table,p)<0.0001 }
    }
    var campsite: JumboAtlas.Site? {
        guard let i = selectedCamp, camps.indices.contains(i) else { return nil }
        return camps[i]
    }
    @discardableResult func visitCamp(_ index:Int) -> Bool {
        guard camps.indices.contains(index) else { return false }
        let site = camps[index]
        guard travel(to:site.arrival,heading:site.heading) else { return false }
        mark(site.table)
        signal("Jumbo Rocks  ·  Site \(site.number)  ·  Roadside arrival")
        return true
    }
    func focusCamp(_ index:Int) {
        guard camps.indices.contains(index) else { return }
        selectedCamp = index; menuTab = 2; mapError = ""; cursor = nil
        mapLevel = max(5,mapLevel)
        let site = camps[index]
        centerMap((site.table+site.arrival)/2)
    }
    func stepCamp(_ by:Int) {
        guard !camps.isEmpty else { return }
        focusCamp(((selectedCamp ?? 0)+camps.count+by)%camps.count)
    }
    func openCamps() {
        let here = pin ?? position
        if let i = camps.indices.min(by:{ simd_distance_squared(camps[$0].table,here)<simd_distance_squared(camps[$1].table,here) }) {
            focusCamp(i)
        }
    }
    var selectedHint: Int? { journalOpen && mapRows.indices.contains(menuIndex) ? mapRows[menuIndex] : nil }
    @discardableResult func selectHint(_ index: Int) -> Bool {
        guard journalOpen, mapRows.indices.contains(index) else { return false }
        menuIndex = index; cursor = nil; mapError = ""
        return true
    }
    func toggleRadio() {
        book.quiet.toggle(); save()
        if !book.quiet { radioSerial += 1 }
        mapError = ""
    }
    private func centerMap(_ p: Point) {
        let b = ground.bounds, size = Point(b.z,b.w)
        let half = simd_min(size/2,Self.chartSize/(2*mapScale))
        let start = Point(b.x,b.y)
        mapCenter = simd_clamp(p,start+half,start+size-half)
    }
    func resetMap() {
        mapLevel = 1; cursor = nil
        let b = ground.bounds
        centerMap(Point(b.x+b.z/2,b.y+b.w/2))
        mapError = ""
    }
    @MainActor func openMap(journal: Bool = false) {
        resetMap()
        menuTab = journal && isWalk ? 1:0; selectedCamp = nil
        mapRows = suggestions()
        if journalOpen {
            let route = target ?? (book.bag>0 && showHome ? Self.desk : nil)
            menuIndex = route.flatMap { mapRows.firstIndex(of:$0) } ?? 0
        } else if atLookout { menuIndex = lookoutIndex }
        else {
            menuIndex = nextIndex(1)
            if let index = lookouts.indices.first(where:{ simd_distance(viewpoint($0),position)<13 }) { menuIndex = index }
        }
    }
    @MainActor @discardableResult func closeJournal() -> Bool {
        if !journalOpen && !campsOpen { return false }
        openMap()
        return true
    }
    @MainActor func mapZoom(_ delta: Double, at focus: Point? = nil) {
        guard delta.isFinite else { return }
        let pixel = focus ?? cursor ?? Self.chartSize/2
        let p = focus == nil && cursor == nil && mapLevel == 1 ? position:unproject(pixel)
        mapLevel = max(1,min(8,mapLevel*pow(1.55,delta)))
        centerMap(p-(pixel-Self.chartSize/2)/mapScale)
    }
    func mapPan(_ delta: Point) {
        cursor = nil
        centerMap(mapCenter-delta/mapScale)
    }
    @MainActor func mapStick(_ axis: SIMD2<Float>, dt: Double) {
        let m = Double(simd_length(axis))
        guard m>0.089, m.isFinite else { return }
        let inset = Point(repeating:5)
        let start = cursor ?? simd_clamp(project(position),inset,Self.chartSize-inset)
        let next = start+Point(Double(axis.x),-Double(axis.y))*(min(dt,0.1)*422*(0.2+0.8*min(1,m)))
        let p = simd_clamp(next,inset,Self.chartSize-inset)
        cursor = p
        if next != p { centerMap(mapCenter+(next-p)/mapScale) }
    }

    struct Annotation {
        let center, anchor, half: Point
        let index: Int
        let label: String
        var camp: Int? = nil
        var isName: Bool { !label.isEmpty }
        func hit(_ point: Point) -> Bool {
            let d = simd_abs(point-center)
            return isName ? d.x<=half.x && d.y<=half.y : dot(d,d)<18*18
        }
    }
    /// Draw and hit-test the same resolved positions. Clustered stops fan out
    /// around the kart, and their leaders still terminate at the real survey.
    func annotations() -> [Annotation] {
        var items = [Annotation]()
        let size = Self.chartSize, player = project(position)
        func inside(_ p: Point, _ border: Point) -> Bool {
            p.x>=border.x && p.y>=border.y && p.x<=size.x-border.x && p.y<=size.y-border.y
        }
        func room(_ p: Point,_ half: Point) -> Bool {
            guard inside(p,half+3), !(p.x>size.x-153-half.x && p.y>size.y-52-half.y) else { return false }
            let a = simd_abs(p-player)
            if a.x<half.x+17 && a.y<half.y+17 { return false }
            for other in items {
                let d = simd_abs(p-other.center)
                if d.x<half.x+other.half.x+3 && d.y<half.y+other.half.y+3 { return false }
            }
            return true
        }
        let count = journalOpen ? mapRows.count:lookouts.count
        for i in 0..<count {
            let p = project(journalOpen ? point(mapRows[i]):viewpoint(i))
            guard inside(p,.zero) else { continue }
            let half = Point(repeating:15)
            var best = p
            let start = atan2(p.y-player.y,p.x-player.x)
            outer: for r in [0.0,20,35,48,63,78,95] {
                for j in 0..<16 {
                    let a = start+Double((j+1)/2)*(j%2==0 ? 1.0:-1.0)*Double.pi/8
                    let q = p+Point(cos(a),sin(a))*r
                    if room(q,half) { best = q; break outer }
                }
            }
            items.append(Annotation(center:best,anchor:p,half:half,index:i,label:""))
        }
        if journalOpen { return items }
        if mapLevel>=2.5 && !camps.isEmpty {
            var order = Array(camps.indices)
            if let selectedCamp { order.swapAt(0,selectedCamp) }
            for i in order {
                let p = project(camps[i].table)
                guard inside(p,Point(repeating:3)) else { continue }
                let half = Point(camps[i].number>99 ? 15:12,10)
                let label = String(camps[i].number)
                outer: for r in [0.0,15,23,30,45] {
                    for j in 0..<8 {
                        let a = Double(j)*Double.pi/4
                        let q = p+Point(cos(a),sin(a))*r
                        if room(q,half) {
                            items.append(Annotation(center:q,anchor:p,half:half,index:i,label:label,camp:i))
                            break outer
                        }
                    }
                }
            }
        }
        for (i,place) in places.enumerated() {
            let p = project(place.point)
            guard inside(p,Point(repeating:6)) else { continue }
            let half = Point(8+3.6*Double(place.name.count),12)
            let side = p.x<size.x/2 ? 1.0:-1.0
            outer: for h in [0.0,27,-27,49,-49,72,-72,94,-94] {
                for x in [side*(half.x+11),-side*(half.x+11),0] {
                    let q = simd_clamp(p+Point(x,h),half+5,size-half-5)
                    if room(q,half) {
                        items.append(Annotation(center:q,anchor:p,half:half,index:i,label:place.name))
                        break outer
                    }
                }
            }
        }
        return items
    }

    @MainActor func selectMap(_ pixel: Point, travel shouldTravel: Bool) {
        mapError = ""
        let hit = annotations().first { $0.hit(pixel) }
        if journalOpen {
            if let hit {
                menuIndex = hit.index; cursor = nil
                if shouldTravel { trackHint(nearby:true) }
            }
            return
        }
        if let i = hit?.camp {
            if shouldTravel { if visitCamp(i) { dismissMap() } }
            else {
                selectedCamp = i; cursor = nil; menuTab = 2
                if pin==camps[i].table { pin = nil } else { mark(camps[i].table) }
            }
            return
        }
        if let hit, !hit.isName, !shouldTravel {
            if lookout(hit.index) { dismissMap() }
            return
        }
        let place = hit.flatMap { $0.isName ? places[$0.index]:nil }
        let p = place?.point ?? unproject(pixel)
        guard ground.edge(p)>=0 else { mapError = "Choose a point inside the map."; return }
        if shouldTravel {
            if let site = camp(at:p) { if visitCamp(site.number-1) { dismissMap() } }
            else if travel(to:p,heading:place?.heading) { dismissMap() }
            return
        }
        if place == nil {
            let route = nearestTrail(p)
            if route.distance*mapScale<6 {
                if joinTrail(route.station) { dismissMap() }
                return
            }
        }
        if let pin, simd_distance(pin,p)*mapScale<=12 { self.pin = nil; return }
        if ground.deep(p) { mapError = "Choose a spot on land."; return }
        mark(p)
    }
    @MainActor func trackHint(nearby: Bool) {
        guard let id = selectedHint else { return }
        if nearby {
            guard visit(id) else { return }
        } else {
            if touring && !takeOver() { return }
            if target == id || (id == Self.desk && book.bag>0 && showHome && target==nil) {
                choose(nil)
                if id == Self.desk { showHome = false }
            } else { choose(id) }
        }
        dismissMap()
    }
    @MainActor func mapKey(_ key: PadKey) {
        // RT only acts on the cursor. Never activate a highlighted stop,
        // saved pin or clue when the player has not aimed on the map.
        if key == .rt && cursor == nil { return }
        mapError = ""
        if key == .right {
            if !closeJournal() {
                if isWalk { openMap(journal:true) }
                else if !camps.isEmpty { openCamps() }
                else { mapError = "Ranger stations are on the three nature trails." }
            }
            return
        }
        if campsOpen && (key == .lb || key == .rb) { stepCamp(key == .lb ? -1:1); return }
        if key == .lb || key == .rb || (journalOpen && key == .left) {
            let n = mapOptions
            if n>0 { menuIndex = (menuIndex+n+(key == .rb ? 1:-1))%n }
            cursor = nil
            return
        }
        if journalOpen {
            switch key {
            case .west: trackHint(nearby:true)
            case .accept:
                if let cursor, let marker = annotations().first(where:{ $0.hit(cursor) }) {
                    menuIndex = marker.index; self.cursor = nil
                } else { trackHint(nearby:false) }
            case .north: toggleRadio()
            case .rt: if let cursor { selectMap(cursor,travel:true) }
            case .up: mapZoom(1)
            case .down: mapZoom(-1)
            case .r3: resetMap()
            case .l3: if undo() { dismissMap() }
            default: break
            }
            return
        }
        switch key {
        case .up: mapZoom(1)
        case .down: mapZoom(-1)
        case .left: if returnToTrail() { dismissMap() }
        case .r3: resetMap()
        case .l3: if undo() { dismissMap() }
        case .west: pin = nil; choose(nil)
        case .north: toggleTour(); dismissMap()
        case .accept,.rt:
            if let cursor { selectMap(cursor,travel:key == .rt) }
            else if campsOpen, let i = selectedCamp { if visitCamp(i) { dismissMap() } }
            else if lookouts.indices.contains(menuIndex) {
                if lookout(menuIndex) { dismissMap() }
            } else if places.indices.contains(menuIndex) {
                let stop = places[menuIndex]
                if travel(to:stop.point,heading:stop.heading) { dismissMap() }
            }
        default: break
        }
    }
}
