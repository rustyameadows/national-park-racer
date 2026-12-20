import Foundation
import Observation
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
    var action = 0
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
        arrive(start)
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
        if book.bag > 0 { return window }
        return nil
    }
    var destinationTitle: String {
        if pin != nil { return "Map pin" }
        if guide { return "Trail · \(Int(guideProgress*100))%" }
        return title(target ?? Self.desk)
    }
    func choose(_ id: Int?) {
        if let id, id != Self.desk && (!sites.indices.contains(id) || book.turns[id]<0) { return }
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
        guard driver?.relocate(p,heading:atan2(d.x,-d.y)) == true else { return false }
        choose(id)
        return true
    }
    func mapKey(_ key: PadKey) {
        switch key {
        case .lb,.rb: menuTab = (menuTab+(key == .lb ? 2:1))%3; menuIndex = 0
        case .down,.right,.up,.left:
            let n = menuTab == 2 ? ExploreStop.all.count : menuTab == 1 ? (isWalk ? 1:3) : suggestions().count + (isWalk ? 2:3)
            menuIndex = (menuIndex+n+([.down,.right].contains(key) ? 1:-1))%n
        case .accept: action += 1
        case .west: action -= 1
        default: break
        }
    }
    func arrive(_ p: Point) {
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
        if eventAge < 6 { eventAge += dt }
        let delta = now-previous, step = simd_length(delta)
        guard step > 0.0001, step < 12 else { return }
        travel += step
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
        guard pose.airborne == 0 else { return }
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
            eventPoint = window; lastFind = nil; eventAge = 0
            save()
            return
        }
        for i in nearby where crosses(point(i),1.62) {
            let k = kind(i), bonus = !requested && request == k
            eventPoint = point(i); lastFind = k; eventAge = 0
            if target == i || (bonus && target.map { $0 >= 0 && kind($0)==k } == true) { choose(nil) }
            book.stow(k,site:i)
            resting[i] = travel
            notice = "Found \(Self.names[k].lowercased())" + (bonus ? "  ·  Request filled" : "")
            save(); scan(now)
            break
        }
    }
}
