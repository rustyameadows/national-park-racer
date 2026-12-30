import Foundation
import CoreGraphics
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
        .init(code:"YOSE",title:"Cook’s Meadow",park:"Yosemite",note:"Lost & Found · 1.23 km valley trail"),
        .init(code:"VOGS",title:"Cedar Mesa",park:"Southern Utah",note:"Moki Dugway and Valley of the Gods · 10 scenic drives"),
        .init(code:"AMBO",title:"Amboy Crater",park:"Route 66",note:"Black lava, crater rim and Route 66 · 4 guided drives"),
        .init(code:"KELS",title:"Kelso Dunes",park:"Mojave National Preserve",note:"Dune crests and open sand · 3 guided drives"),
        .init(code:"ARTD",title:"Artists Drive",park:"Death Valley",note:"Artists Palette and the Badwater junctions · 8 guided drives"),
        .init(code:"SHEN",title:"Skyline Drive",park:"Shenandoah",note:"Marys Rock Tunnel and Thorofare Mountain"),
        .init(code:"ABBT",title:"Peaks of Otter",park:"Blue Ridge Parkway",note:"The lake loop and Fallingwater descent"),
        .init(code:"LINN",title:"Linn Cove",park:"Blue Ridge Parkway",note:"Above and below the viaduct on Grandfather Mountain"),
        .init(code:"SMKY",title:"Great Smoky Mountains",park:"Tennessee",note:"Sugarlands, Roaring Fork and Cades Cove"),
        .init(code:"AKAK",title:"ʻAkaka Falls",park:"Hāmākua Coast",note:"Fern gully, two stream crossings and the falls balcony"),
        .init(code:"HILO",title:"Hilo Bay",park:"Waiākea Peninsula",note:"Waihonu Pond, Mokuʻola and the shade of Banyan Drive"),
        .init(code:"HAVO",title:"Hawaiʻi Volcanoes",park:"Hawaiʻi Volcanoes National Park",note:"Crater Rim Drive and the trail across Kīlauea Iki"),
        .init(code:"COCR",title:"Chain of Craters Road",park:"Hawaiʻi Volcanoes National Park",note:"Maunaulu, Hōlei Pali and the waves at the end of the road"),
        .init(code:"BOQU",title:"Boquillas Canyon",park:"Big Bend National Park",note:"River bluff, village tunnel and the drive to Santa Elena"),
        .init(code:"CHIS",title:"Chisos Basin",park:"Big Bend National Park",note:"Panther Pass, Lost Mine and Window View"),
        .init(code:"ROSS",title:"Ross Maxwell Scenic Drive",park:"Big Bend National Park",note:"Sotol Vista, Mule Ears and the descent to Castolon"),
        .init(code:"ELEN",title:"Santa Elena Canyon",park:"Big Bend National Park",note:"The riverbank, canyon overlook and Old Maverick loop"),
        .init(code:"WACA",title:"Walnut Canyon",park:"Walnut Canyon National Monument",note:"Ponderosa forest and a walk along the rim"),
        .init(code:"BONI",title:"Sunset Crater Volcano",park:"Sunset Crater Volcano National Monument",note:"Bonito Lava Flow, Cinder Hills and the road to Wupatki"),
        .init(code:"WUPA",title:"Wupatki",park:"Wupatki National Monument",note:"Painted Desert views and the long climb to Doney Mountain"),
        .init(code:"GRCA",title:"Grand Canyon South Rim",park:"Grand Canyon National Park",note:"Desert View Drive, Grandview Point and the watchtower"),
        .init(code:"BALD",title:"Bald Hills and the Grove",park:"Redwood National and State Parks",note:"Bald Hills Road, the old growth and Redwood Creek"),
        .init(code:"MEND",title:"Mendocino Headlands",park:"Mendocino Headlands State Park",note:"Heeser Drive, Main Street and the sea arch"),
        .init(code:"PSUR",title:"Point Sur, Big Sur",park:"Point Sur State Historic Park",note:"Highway 1, Bixby Creek and the lightstation walk"),
        .init(code:"LEOC",title:"Leo Carrillo",park:"Leo Carrillo State Park",note:"Mulholland Highway, the sycamores and both beaches"),
        .init(code:"AMPH",title:"Bryce Amphitheater",park:"Bryce Canyon National Park",note:"Rim Trail, Navajo Loop and the Wall of Windows"),
        .init(code:"HOGB",title:"The Hogback",park:"Grand Staircase–Escalante National Monument",note:"Scenic Byway 12, Escalante River and Calf Creek Falls"),
        .init(code:"LCYN",title:"Long Canyon",park:"Grand Staircase–Escalante National Monument",note:"The Gulch, Singing Canyon and a camp on the bench"),
        .init(code:"BURR",title:"Burr Trail Switchbacks",park:"Capitol Reef National Park",note:"Waterpocket Fold, Strike Valley and The Post"),
        .init(code:"GOOS",title:"San Juan Rim",park:"Goosenecks State Park",note:"San Juan overlook, the east rim and the road to camp"),
        .init(code:"VALL",title:"Valley of the Gods",park:"Bears Ears National Monument",note:"Seven Sailors, Castle Butte and the view up to Moki Dugway"),
        .init(code:"MOKI",title:"Moki Dugway",park:"Cedar Mesa · Utah 261",note:"The switchbacks, Muley Point and the view back to the valley"),
        .init(code:"NABR",title:"Bridge View Drive",park:"Natural Bridges National Monument",note:"Sipapu, Kachina and the walk under Owachomo Bridge"),
        .init(code:"DIAB",title:"Diablo Lake",park:"Ross Lake National Recreation Area",note:"Thunder Arm, Colonial Creek and the overlook"),
        .init(code:"DECP",title:"Deception Pass",park:"Deception Pass State Park",note:"Two bridges, Bowman Bay and West Beach"),
        .init(code:"EBEY",title:"Ebey’s Landing",park:"Ebey’s Landing National Historical Reserve",note:"Prairie roads, bluff walks and the ferry landing"),
        .init(code:"SEQU",title:"Sequoia",park:"Sequoia National Park",note:"General Sherman, Moro Rock and the drive through Tunnel Log"),
        .init(code:"KICA",title:"Kings Canyon",park:"Kings Canyon National Park",note:"The South Fork, Roaring River Falls and Road’s End"),
        .init(code:"TIOG",title:"Tioga Pass",park:"Yosemite National Park",note:"Tuolumne Meadows, Lembert Dome and the east side of the pass")
    ]
}

/// Version and field names follow explore/field_book.gd. One bounded journal
/// per park preserves resting locations as well as unreturned belongings.
struct FieldJournal: Codable, Equatable {
    /// Optional so journals written before the ranger cases still decode.
    /// A carried object is identified by its pickup site, even when the same
    /// kind of object is already in a pocket or has respawned elsewhere.
    struct CaseFile: Codable, Equatable {
        var clues = [Int](repeating:0,count:5)
        var carried = Set<Int>(), solved = Set<Int>()
        var valid: Bool {
            clues.count == 5 && clues.allSatisfy { (0...2).contains($0) } &&
            carried.isDisjoint(with:solved) && carried.union(solved).allSatisfy { (0..<5).contains($0) }
        }
    }
    var cases: CaseFile?
    var version = 2, returned = 0, bonuses = 0, best = 0
    var quiet = false
    var pockets = [Int](repeating:0,count:12), recent = [Int](), shelf = [Int]()
    var awards = [0,0,0], turns: [Int]
    var bag: Int { pockets.reduce(0,+) }
    var stamps: Int { returned+bonuses+(cases?.solved.count ?? 0) }
    var next: Int { stamps == 0 ? 1 : 5-stamps%5 }
    init(count: Int) { turns = Array(repeating:0,count:count) }
    func valid(_ count: Int) -> Bool {
        version == 2 && pockets.count == 12 && turns.count == count && awards.count == 3 &&
        recent.count <= 3 && shelf.count <= 3 && (recent+shelf).allSatisfy { (0..<12).contains($0) } &&
        (pockets+awards+[returned,bonuses,best]).allSatisfy { (0...999_999_999_999).contains($0) } &&
        (cases?.valid ?? true) && (cases?.carried.count ?? 0) <= bag &&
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
        if var file = cases {
            file.solved.formUnion(file.carried)
            file.carried.removeAll()
            cases = file
        }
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
    let homeStop: ExploreStop
    private(set) var atlas: ParkAtlas?
    private(set) var atlasStop = 0
    private(set) var atlasCamp: Int?
    private(set) var atlasTarget: Point?
    private(set) var trailPreview = false
    private(set) var findingMe = false
    private var lastAtlasScale = 0.44
    @ObservationIgnored private var framingGuide = false
    @ObservationIgnored private var heldDirection: PadKey?
    @ObservationIgnored private var nextDirection = 0.0
    @ObservationIgnored private var atlasControlsReady = false
    private(set) var regionalGuide: ParkAtlas.Guide?
    private(set) var regionalTitle = ""
    private(set) var pinTitle = ""
    private var runUpHeading: Double?
    var localRunUp: Bool { atlas == nil && pin != nil && runUpHeading != nil && cursor == nil && menuTab==0 }
    private var atlasHeading: Double?
    private var atlasFeature = ""
    private let walkTrail, skullTrail: [Point]
    private let itinerary, introduction: [SIMD4<Double>]
    private let jumboSites: [JumboAtlas.Site]
    let jumboRoads: [[Point]]
    @ObservationIgnored private var otherChart: CGImage?
    @ObservationIgnored var prepareTravel: (Point) -> Bool = { _ in true }
    @ObservationIgnored var previewTravel: (Point) -> Void = { _ in }
    @ObservationIgnored private var lastPreview = -100.0
    @ObservationIgnored private var lastDrive: Int?
    var atlasOpen: Bool { menuTab == 3 && atlas != nil }
    var absolute: Point { ground.toRegion(position) }
    var inUtah: Bool { ground.code == "VOGS" }
    var inDesert: Bool { ground.district != nil }
    var stop: ExploreStop {
        guard let atlas else { return homeStop }
        if inDesert {
            let nearby = atlas.stops[atlas.nearestStop(absolute)]
            let title = regionalGuide?.title ?? (simd_distance(absolute,nearby.point)<1800 ? nearby.name:homeStop.title)
            return .init(code:ground.code,title:title,park:homeStop.park,note:nearby.sub)
        }
        if let drive = regionalGuide, !trailPreview {
            return .init(code:"JOTR",title:drive.title,park:"Joshua Tree",note:"Guided drive")
        }
        if isWalk { return ExploreStop.all[2] }
        if inSkull { return ExploreStop.all[absolute.y>2140 ? 1:0] }
        let nearest = atlas.stops[atlas.nearestStop(absolute)]
        let title = simd_distance(absolute,nearest.point)<1800 ? nearest.name:"Joshua Tree"
        return .init(code:"JOTR",title:title,park:"Joshua Tree",note:nearest.sub)
    }
    private var inSkull: Bool {
        if inDesert { return false }
        guard atlas != nil else { return ground.walk == nil }
        let p = absolute
        return p.x>=9264 && p.x<=10608 && p.y>=1480 && p.y<=2696
    }
    var activeWalk: VisitSurvey? {
        guard let walk = ground.trailSurvey else { return nil }
        if trailPreview { return walk }
        guard atlas != nil else { return ground.walk }
        let p = absolute, b = walk.bounds
        return p.x>=b.x && p.x<=b.x+b.z && p.y>=b.y && p.y<=b.y+b.w ? walk:nil
    }
    var shouldShowAtlas: Bool { atlas != nil && !trailPreview && (!isWalk && !inSkull || regionalGuide != nil) }
    var chartBounds: SIMD4<Double> {
        if atlasOpen, let atlas {
            let box = atlas.openingBounds
            let q = ground.fromRegion(Point(box.minX,box.minY))
            return SIMD4(q.x,q.y,box.width,box.height)
        }
        if let walk = activeWalk {
            let b = walk.bounds, q = ground.fromRegion(Point(b.x,b.y))
            return SIMD4(q.x,q.y,b.z,b.w)
        }
        let q = ground.fromRegion(Point(9264,1480))
        return SIMD4(q.x,q.y,1344,1216)
    }
    func localChart(_ primary: CGImage?) -> CGImage? {
        if isWalk == (ground.walk != nil) { return primary }
        if let otherChart { return otherChart }
        guard let other = ground.companion else { return nil }
        if let w = other.walk {
            let n = w.size/2
            guard let provider = CGDataProvider(data:w.chart as CFData),
                  let space = CGColorSpace(name:CGColorSpace.sRGB) else { return nil }
            otherChart = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:24,bytesPerRow:n*3,space:space,
                          bitmapInfo:CGBitmapInfo(rawValue:0),provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
        } else { otherChart = SkullRockMap.image(ground:other) }
        return otherChart
    }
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
    @ObservationIgnored private var lastGrounded: (point:Point,heading:Double,level:Double)?
    @ObservationIgnored weak var driver: Drive?
    @ObservationIgnored private var travel = 0.0
    @ObservationIgnored private var resting = [Int:Double]()
    @ObservationIgnored private var lastScan = Point(repeating:.infinity)
    @ObservationIgnored private var guideDistance = 0.0
    @ObservationIgnored private(set) var clock = 0.0
    var trail: [Point] { isWalk ? walkTrail : (inSkull ? skullTrail:[]) }
    let sites: [VisitSurvey.Site]
    var localFinds: Bool { isWalk || ground.ridge != nil }
    var stationName: String {
        switch ground.code {
        case "SHEN": "Buck Hollow"
        case "ABBT": "West meadow"
        case "LINN": "South approach"
        case "SMKY": "Sugarlands"
        case "AKAK": "Park entrance"
        case "HILO": "Garden"
        case "HAVO","COCR": "Devastation Trail"
        case "BOQU": "Boquillas trailhead"
        case "CHIS": "Chisos Basin"
        case "ROSS": "Sotol Vista"
        case "ELEN": "Santa Elena trailhead"
        case "SEQU": "Giant Forest Museum"
        case "KICA": "Cedar Grove"
        case "TIOG": "Tuolumne Meadows"
        case "DIAB": "Thunder Knob"
        case "DECP": "Cranberry Lake road"
        case "EBEY": "Coupeville"
        case "GOOS": "Rim entrance"
        case "VALL": "East entrance"
        case "MOKI": "The foot"
        case "NABR": "Visitor center"
        case "AMPH": "Sunset Point"
        case "HOGB": "Calf Creek"
        case "LCYN": "Wolverine Loop"
        case "BURR": "Notom Road"
        case "BALD": "Creek parking"
        case "MEND": "Headlands turn"
        case "PSUR": "Hurricane Point"
        case "LEOC": "Day lot"
        case "WACA": "Visitor loop"
        case "BONI": "Lava Flow turn"
        case "WUPA": "High return"
        case "GRCA": "Desert View"
        default: "Hidden Valley"
        }
    }
    var letters: [RangerCase] {
        if let files=Self.mountainLetters[ground.code] { return files }
        return ["JOTR","JUMB","SKUL"].contains(ground.code) ? Self.rangerCases:[]
    }
    var isWalk: Bool { activeWalk != nil }
    var request: Int { (first[0]+book.bonuses*5)%12 }
    var requested: Bool { book.pockets[request] > 0 }
    var edgeDistance: Double {
        let b = ground.bounds
        return min(position.x-b.x,position.y-b.y,b.x+b.z-position.x,b.y+b.w-position.y)
    }

    init(ground: SkullRockGround, defaults: UserDefaults? = .standard, arrival: ParkAtlas.Stop? = nil) {
        self.ground = ground
        let code = ground.code
        homeStop = ExploreStop.all.first { $0.code == code } ?? ExploreStop.all[0]
        var hash: UInt32 = 5381
        let journalCode = ground.trailSurvey != nil && ["SKUL","JUMB"].contains(code) ? "JOTR":code
        for c in journalCode.utf8 { hash = hash &* 33 &+ UInt32(c) }
        hashOffset = Int(hash%11)
        switch code {
        case "SHEN": first=[3,6,7]; patches=["Skyline","Granite arch","Pinnacles"]
        case "ABBT": first=[5,9,0]; patches=["Sharp Top","Lake isle","Otter"]
        case "LINN": first=[2,7,4]; patches=["Linn Cove","Seven piers","Grandfather"]
        case "SMKY": first=[11,1,4]; patches=["Big cove","Falls","Mill wheel"]
        case "AKAK": first=[3,4,7]; patches=["Treetops","Kolekole","Red ginger"]
        case "HILO": first=[0,7,11]; patches=["Seawall","Red bridge","Mokuʻola"]
        case "HAVO": first=[2,6,9]; patches=["Crater floor","Rim trail","Steam"]
        case "COCR": first=[3,7,5]; patches=["Kealakomo","Pali","Surf"]
        case "BOQU": first=[4,1,6]; patches=["River bluff","Canyon light","Village"]
        case "CHIS": first=[0,2,8]; patches=["Casa Grande","Panther Pass","Window"]
        case "ROSS": first=[9,7,3]; patches=["Sotol","Tule Mountain","Mule Ears"]
        case "ELEN": first=[5,11,1]; patches=["Canyon shade","Creek","Cottonwood"]
        case "BALD": first=[7,2,3]; patches=["Timber","Grove light","Prairie Creek"]
        case "MEND": first=[3,0,7]; patches=["Goat Island","Coast wind","Little Lake"]
        case "PSUR": first=[2,1,9]; patches=["Bixby Creek","Sea bend","Hurricane Point"]
        case "LEOC": first=[0,4,8]; patches=["Sequit Canyon","Coast road","Camp light"]
        case "SEQU": first=[2,7,3]; patches=["Double print","Meadow ring","Switchback glass"]
        case "KICA": first=[5,3,4]; patches=["River mug","Meadow glass","Falls spray"]
        case "TIOG": first=[7,1,0]; patches=["Meadow sketch","Blue spring","Feather band"]
        case "DIAB": first=[2,0,7]; patches=["Ridge frame","Thunder Knob","Launch bell"]
        case "DECP": first=[3,6,1]; patches=["Lake blue","Bay glass","Twin spans"]
        case "EBEY": first=[0,4,2]; patches=["Field hat","Tide line","Bluff light"]
        case "GOOS": first=[7,3,1]; patches=["Double bend","Raven","Blue enamel"]
        case "VALL": first=[3,0,6]; patches=["Seven sails","Red bow","Compass rose"]
        case "MOKI": first=[5,7,3]; patches=["Rattle","Switchback","Long view"]
        case "NABR": first=[2,11,7]; patches=["Sun cell","Star bear","Open span"]
        case "AMPH": first=[7,2,0]; patches=["Capstone","First blush","Wind stitch"]
        case "HOGB": first=[1,9,6]; patches=["River blue","Cottonwood","North needle"]
        case "LCYN": first=[2,5,7]; patches=["Deer Creek","Echo","Flipping light"]
        case "BURR": first=[0,4,6]; patches=["Henry blue","Valley fold","Half turn"]
        case "WACA": first=[0,6,7]; patches=["Ponderosa","Rim Trail","Pale ledges"]
        case "BONI": first=[1,3,9]; patches=["Bonito","Cinder Hills","Lava flow"]
        case "WUPA": first=[5,6,8]; patches=["Grassland","Doney","Juniper"]
        case "GRCA": first=[2,3,5]; patches=["Grandview","Moran","Watchtower"]
        case "YOSE":
            first = [2,0,3]; patches = ["Half Dome","Meadow bloom","Merced River"]
        case "OLYM":
            first = [4,3,1]; patches = ["Sword fern","Old growth","Raindrop"]
        default:
            first = [0,1,2]; patches = ["Desert sun","Rock garden","Joshua tree"]
        }
        let survey = ground.trailSurvey
        let outpost=ground.ridge?.manifest.outpost
        sites = outpost?.sites.map(VisitSurvey.Site.init) ?? survey?.sites ?? []
        let origin = ground.fromRegion(Point(10320,1800))
        post = ground.fromRegion(outpost?.post ?? survey?.post ?? .zero)
        outward = outpost?.outward ?? survey?.outward ?? Point(0,-1)
        window = post + outward*3.35
        let path = survey?.line ?? []
        walkTrail = stride(from:0,to:path.count,by:24).map { ground.fromRegion(path[$0]) }
        let skull = ground.walk == nil ? ground : ground.companion
        skullTrail = (skull?.routes?.loop ?? []).dropLast().map { Point($0[0],$0[1])+origin }
        func translate(_ line:[SIMD4<Double>]) -> [SIMD4<Double>] {
            let delta = SIMD4(origin.x,origin.y,0,0)
            return line.map { $0+delta }
        }
        itinerary = translate(skull?.itinerary ?? [])
        introduction = translate(skull?.introduction ?? [])
        jumboSites = (skull?.campground?.sites ?? []).map {
            .init(number:$0.number,table:$0.table+origin,post:$0.post+origin,arrival:$0.arrival+origin)
        }
        jumboRoads = (skull?.campground?.roads ?? []).map { line in line.map { $0+origin } }
        if let district = ground.district {
            start = arrival?.point ?? district.arrival
            heading = arrival?.heading ?? district.bearing
        } else if let walk = ground.walk {
            let line = walk.line, n = line.count
            let j = code == "OLYM" ? Int((0.19-15/walk.length)*Double(n)) : 0
            let f = line[(j+11)%n]-line[j]
            start = line[j]
            heading = atan2(f.x,-f.y)
        } else {
            start = code == "JUMB" ? Point(-521,627.3) : Point(3.76,-16.29)
            heading = code == "JUMB" ? -1.658 : 2.157
        }
        let key = "Parkbound.LostFound.v2."+journalCode
        self.defaults = defaults
        saveKey = key
        let count = sites.count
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
        if defaults != nil { visited = Self.viewsThisRun.withLock { $0[journalCode] ?? [] } }
        arrive(start)
        resetMap()
    }
    private func save() {
        guard let defaults, let data = try? JSONEncoder().encode(book) else { return }
        defaults.set(data,forKey:saveKey)
        defaults.set(data,forKey:saveKey+".backup")
    }
    func kind(_ i: Int) -> Int {
        if let job = activeCase(at:i) { return letters[job].kind }
        let initial = i < 3 ? first[i] : (i*7+hashOffset+i/12)%12
        return (initial+abs(book.turns[i])*5)%12
    }
    func point(_ i: Int) -> Point { i == Self.desk ? window : ground.fromRegion(sites[i].points[2*(abs(book.turns[i])&1)]) }
    func approach(_ i: Int) -> Point { i == Self.desk ? (ground.ridge?.manifest.outpost.arrival ?? window+outward*7.6) : ground.fromRegion(sites[i].points[2*(abs(book.turns[i])&1)+1]) }
    func title(_ i: Int) -> String { i == Self.desk ? (ground.ridge == nil ? "Ranger station":stationName+" ranger") : Self.names[kind(i)] }
    func height(_ p: Point) -> Double {
        // Props use the surveyed ground even when the desk itself is solid.
        ground.elevation(p)
    }
    func suggestions() -> [Int] {
        guard localFinds else { return [] }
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
        if guide && trail.indices.contains(guideIndex) { return trail[guideIndex] }
        if let target { return point(target) }
        if localFinds && book.bag > 0 && showHome { return window }
        return nil
    }
    var destinationTitle: String {
        if let pin { return !pinTitle.isEmpty ? pinTitle : camp(at:pin).map { "Jumbo Rocks · Site \($0.number)" } ?? "Map pin" }
        if guide { return "Trail · \(Int(guideProgress*100))%" }
        return title(target ?? Self.desk)
    }
    func choose(_ id: Int?) {
        if let id, id != Self.desk && (!sites.indices.contains(id) || book.turns[id]<0) { return }
        if id == Self.desk { showHome = true }
        pin = nil; pinTitle = ""; runUpHeading = nil; guide = false; target = id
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
        guard localFinds, id == Self.desk || (sites.indices.contains(id) && book.turns[id] >= 0) else { return false }
        let p = approach(id), d = point(id)-p
        guard travel(to:p,heading:atan2(d.x,-d.y)) else { return false }
        choose(id)
        return true
    }
    func arrive(_ p: Point) {
        endPreview()
        regionalGuide = nil; lastDrive = nil; regionalTitle = ""
        tourPose = nil; lookoutIndex = -1; running = false; completed = false; introductory = false
        priorAirborne = false
        lastGrounded = nil
        trailHistory = [p]
        position = p; relocation += 1; eventAge = 100; notice = ""
        choose(nil)
        scan(p)
    }
    private func scan(_ p: Point) {
        lastScan = p
        var updated = false
        for (i,start) in resting where travel-start >= 28 {
            guard simd_distance(sites[i].points[0],ground.toRegion(p)) >= 78, simd_distance(sites[i].points[2],ground.toRegion(p)) >= 78 else { continue }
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
        if !airborne { lastGrounded=(now,pose.heading,pose.floorY-46) }
        let landed = !airborne && !priorAirborne
        priorAirborne = airborne
        if eventAge < 6 { eventAge += dt }
        let delta = now-previous, step = simd_length(delta)
        guard step > 0.0001, step < 12 else { return }
        travel += step
        if landed { record(now) }
        if let pin, simd_distance(pin,now) < 3 { self.pin = nil; notice = "Reached your pin"; eventAge = 0; lastFind = nil }
        if guide && !trail.indices.contains(guideIndex) { guide = false }
        if guide {
            for _ in 0..<min(trail.count,24) {
                guard simd_distance(trail[guideIndex],now)<6 else { break }
                guideIndex = (guideIndex+1)%trail.count
                guideDistance += 1
            }
            guideProgress = min(1,guideDistance/Double(trail.count))
            if guideProgress == 1 { guide = false; notice = "Trail complete"; eventAge = 0; lastFind = nil }
        }
        guard localFinds else { return }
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
            let completed = book.cases?.carried.count ?? 0
            let patch = book.deliver(request:request)
            notice = "Returned \(count)  ·  +\(book.stamps-old) stamps"
            if completed>0 { notice += completed == 1 ? "  ·  Case solved" : "  ·  \(completed) cases solved" }
            else if let patch { notice += "  ·  \(patches[patch]) patch" }
            eventPoint = window; lastFind = nil; eventAge = 0; showHome = true; nextTip = clock+11
            save()
            return
        }
        for i in nearby where crosses(point(i),1.62) {
            let k = kind(i), bonus = !requested && request == k
            let report = activeCase(at:i), tracking = target == i
            eventPoint = point(i); lastFind = k; eventAge = 0; nextTip = clock+11
            if target == i || (bonus && target.map { $0 >= 0 && kind($0)==k } == true) { choose(nil) }
            book.stow(k,site:i)
            resting[i] = travel
            notice = "Found \(Self.names[k].lowercased())" + (bonus ? "  ·  Request filled" : "")
            if let report {
                var file = book.cases ?? .init()
                file.carried.insert(report)
                book.cases = file
                if tracking { choose(Self.desk) }
                notice = "Found \(Self.names[k].lowercased())  ·  Return to the ranger"
            }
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
        let level: Double?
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
        if isWalk {
            let raw = Self.places(stop.code)
            if ground.walk != nil { return raw }
            return raw.map { item in
                let q = ground.fromRegion(item.point)
                return Start(item.name,q.x,q.y,item.heading*180 / .pi)
            }
        }
        guard inSkull else { return [] }
        let a = ground.fromRegion(Point(10323.76,1783.71)), b = ground.fromRegion(Point(9799,2427.3))
        return [Start("Skull Rock",a.x,a.y,2.157*180 / .pi),Start("Jumbo Rocks",b.x,b.y,-1.658*180 / .pi)]
    }
    var lookouts: [VisitSurvey.Lookout] { regionalGuide == nil || trailPreview ? (activeWalk?.nav.lookouts ?? []) : [] }
    var touring: Bool { tourPose != nil }
    var atLookout: Bool { lookoutIndex >= 0 }
    var routeLength: Double {
        if let regionalGuide { return regionalGuide.span }
        if let walk = activeWalk { return walk.length }
        return length(of:itinerary)
    }
    private func length(of guide:[SIMD4<Double>]) -> Double {
        if let a = guide.first, let b = guide.last { return b.z+hypot(a.x-b.x,a.y-b.y) }
        return Double(trail.count)*2
    }
    var tourView: (eye: SIMD3<Float>, direction: SIMD3<Float>, fov: Float)? {
        guard let pose = tourPose else { return nil }
        if atLookout, let walk = activeWalk, lookouts.indices.contains(lookoutIndex) {
            let view = lookouts[lookoutIndex]
            return (view.eye/walk.scale-SIMD3<Float>(ground.regionOrigin),normalize(view.target-view.eye),view.fov * .pi/180)
        }
        guard walking else { return nil }
        let h = Float(pose.heading)
        let eye = SIMD3(Float(position.x),Float(pose.y-46)+1.62,Float(position.y))
        let slope = max(-0.26,min(0.25,Float(pose.pitch)*0.64))-0.094
        return (eye,normalize(SIMD3(sin(h),slope,-cos(h))),62 * .pi/180)
    }

    func viewpoint(_ index: Int) -> Point {
        guard let walk = activeWalk, lookouts.indices.contains(index) else { return start }
        let p = lookouts[index].eye/walk.scale
        return ground.fromRegion(Point(Double(p.x),Double(p.z)))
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
        // A shoulder ripple can lift the tires for a moment. Remember
        // the ground directly under it. For a real jump restore the last
        // tire contact including its deck, not a sparse map breadcrumb.
        let low=pose.lift<0.28 && (pose.rolledOff != 0 || pose.rebounding != 0)
        if pose.airborne != 0,let prior=lastGrounded,
           !low || !ground.safe(position,walking:walking,below:pose.floorY-46+0.52) {
            return Bookmark(point:prior.point,bearing:prior.heading,walking:walking,path:trailHistory,
                            level:ground.ridge == nil ? nil:prior.level)
        }
        return Bookmark(point:position,bearing:pose.heading,walking:walking,path:trailHistory,
                        level:ground.ridge == nil ? nil:pose.floorY-46)
    }
    private func move(_ p: Point, _ h: Double, remember: Bool, carrying guide: PBPose? = nil, level:Double? = nil) -> Bool {
        let old = remember ? snapshot():nil
        guard ensure(p), let driver, driver.relocate(p,heading:h,carrying:guide,level:level) else {
            restoreGround()
            return false
        }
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
    @discardableResult func travel(to p: Point, heading facing: Double? = nil, level:Double? = nil) -> Bool {
        guard ensure(p) else { restoreGround(); mapError = "No surveyed ground at that point."; return false }
        let below=(level ?? .infinity)+0.52
        guard ground.edge(p)>=0, !ground.deep(p,below:below) else {
            restoreGround()
            mapError = "Choose dry ground inside the map."; return false
        }
        guard let landing = ground.safeSpot(p,walking:walking,below:below) else {
            restoreGround()
            mapError = "Too steep or crowded. Pick a more open spot."
            return false
        }
        let name = places.first { simd_distance_squared($0.point,p)<0.01 }
        let keep = pin, keepTitle = pinTitle
        var h = facing ?? name?.heading ?? driver?.pose.heading ?? heading
        if facing == nil, let keep, simd_distance(keep,landing)>3 {
            let d = keep-landing; h = atan2(d.x,-d.y)
        }
        guard move(landing,h,remember:true,level:level) else { mapError = "Choose another landing spot."; return false }
        if let keep, simd_distance(keep,landing)>2.8 { pin = keep; pinTitle = keepTitle }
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
        guard move(old.point,old.bearing,remember:false,level:old.level) else {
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
        if let regionalGuide { return ground.fromRegion(regionalGuide.point(d)) }
        let u = wrap(d)
        if let walk = activeWalk {
            let line = walk.line
            let at = u*Double(line.count)/walk.length
            let i = min(line.count-1,Int(at))
            return ground.fromRegion(line[i]+(line[(i+1)%line.count]-line[i])*(at-Double(i)))
        }
        return linePoint(u,itinerary)
    }
    private func guidedPoint(_ d:Double)->Point {
        guard introductory else { return routePoint(d) }
        let line = introduction, total = length(of:line)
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
        let walk = activeWalk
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
        if walk == nil && !itinerary.isEmpty {
            let points = itinerary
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
    var rejoinLabel:String {
        let road=shouldShowAtlas && !walking && ground.ridge?.area(position).hasRoad != false
        return road ? "Back to road":"Back to trail"
    }
    @discardableResult func returnToTrail() -> Bool {
        if let ridge=ground.ridge {
            guard let route=ridge.nearestRoute(to:position,walking:walking) else {
                mapError = "No nearby route. Choose a start on the park atlas."
                return false
            }
            let road=ridge.area(position).hasRoad && !walking
            guard travel(to:route.point,heading:route.heading,level:route.level) else {return false}
            signal(road ? "Back on the road":"Back on the trail")
            return true
        }
        if shouldShowAtlas, let atlas {
            guard let road = atlas.nearest(absolute,radius:12000,minimum:walking ? 1:4) else {
                mapError = "No nearby route. Choose a start on the park atlas."; return false
            }
            return travel(to:ground.fromRegion(road.point),heading:road.heading)
        }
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
        // The numbered views always refer to the original walk, even
        // after an atlas jump or a drive to another district.
        let restore = snapshot() ?? previous
        if lookouts.isEmpty, atlas != nil, ground.trailSurvey?.nav.lookouts.indices.contains(index) == true {
            guard visitStop(0) else { return false }
        }
        guard lookouts.indices.contains(index) else { return false }
        if trailPreview { regionalGuide = nil; lastDrive = nil }
        enterTour(lookouts[index].s); stopAt(index,false)
        endPreview()
        if let restore { previous = restore }
        return true
    }
    func beginTour() {
        guard !trail.isEmpty else { return }
        if trailPreview { regionalGuide = nil; lastDrive = nil }
        if let first = lookouts.first {
            enterTour(first.s); stopAt(0,true)
            endPreview()
        } else {
            if atlas != nil && inSkull { walking = false }
            joinGuide()
        }
    }
    private func joinGuide() {
        // ride.py bakes a closed, low-speed approach to the overlook.
        // Run it only at the trailhead, then continue onto the main loop.
        if let first = introduction.first, simd_distance(position,Point(first.x,first.y))<6 {
            enterTour(0); introductory = true
        } else { enterTour(nearestTrail(position).station) }
        updateTourPose()
    }
    func pauseAtView() { if atLookout { running = false } }
    /// The regional driver occupies a kart. A walking tour instead pauses
    /// at each of its authored viewpoints.
    var isRegionalDrive: Bool {
        touring && atlas != nil && (regionalGuide != nil || (inSkull && !isWalk))
    }

    private func roadGuide() -> (route:ParkAtlas.Guide, station:Double)? {
        let pose = driver?.pose
        if atlas?.code=="LEOC", let surface=ground.ridge, let pose {
            return atlas?.roadGuide(at:absolute,heading:pose.heading,resuming:lastDrive) { p,along in
                abs(surface.sample(p,drive:along).h+46-pose.floorY)<1.25
            }
        }
        return atlas?.roadGuide(at:absolute,heading:pose?.heading ?? heading,resuming:lastDrive)
    }

    /// Return false only when the caller should open Places for a new drive.
    @discardableResult func toggleTour() -> Bool {
        if trailPreview {
            regionalGuide = nil; lastDrive = nil
            joinGuide()
            endPreview()
            return true
        }
        if isRegionalDrive {
            if takeOver() { signal("Free drive") }
            return true
        }
        if !touring, atlas != nil {
            if let (route,d) = roadGuide() {
                let tangent = route.point(d+1.35)-route.point(d-0.63)
                let heading = atan2(tangent.x,-tangent.y)
                if let pose = driver?.pose, abs(remainder(pose.heading-heading,2 * .pi))>1.4 {
                    signal("Face along the drive to resume")
                } else if !startDrive(route,at:d,carrying:walking ? nil:driver?.pose) { signal(mapError) }
                return true
            }
            if !isWalk && !inSkull { return false }
            if inSkull { walking = false }
        }
        guard !trail.isEmpty else { return true }
        if !touring {
            joinGuide()
        } else if atLookout || completed {
            if completed { tourMetres = 0; tourOrigin = station; completed = false }
            lookoutIndex = -1; hold = 0; pace = 0; running = true; updateTourPose()
        } else { running.toggle() }
        return true
    }

    @discardableResult func takeOver() -> Bool {
        guard let pose = tourPose else { return true }
        let movingKart = isRegionalDrive ? pose : nil
        var facing = pose.heading
        let priorPin = pin, title = pinTitle, route = regionalGuide?.stop
        defer {
            if !touring {
                lastDrive = route
                if let priorPin { mark(priorPin); pinTitle = title }
            }
        }
        if atLookout, let view = tourView { facing = Double(atan2(view.direction.x,-view.direction.z)) }
        let cap = ground.ridge == nil ? Double.infinity:pose.floorY-46+0.52
        if let p = ground.safeSpot(position,walking:walking,below:cap), move(p,facing,remember:false,carrying:movingKart) { return true }
        let bookmark = previous
        if let g = regionalGuide {
            for shift in 1...36 {
                for sign in [-1.0,1.0] {
                    let d = station+Double(shift)*sign
                    let q = ground.fromRegion(g.point(d))
                    if ensure(q), let p = ground.safeSpot(q,walking:walking),
                       move(p,g.bearing(d),remember:false,carrying:movingKart) { return true }
                }
            }
            restoreGround(); signal("No safe stop here. Continue to open ground."); return false
        }
        let success = joinTrail(station)
        previous = bookmark
        return success
    }
    private func updateTourPose() {
        let p = atLookout ? viewpoint(lookoutIndex):guidedPoint(station)
        guard ensure(p,margin:4) else {
            running = false; pace = 0; restoreGround(); signal("Drive paused while terrain loads"); return
        }
        let d = face(station,1.8,guided:true)
        var pose = tourPose ?? driver?.pose ?? PBPose()
        func roadHeight(_ q: Point) -> Double {
            ground.ridge?.sample(q,drive:d).h ?? height(q)
        }
        let delta = (roadHeight(guidedPoint(station+1.2))-roadHeight(guidedPoint(station-1.2)))/2.4
        let h = roadHeight(p)
        guard h.isFinite else { return }
        let y = h+46
        pose.x = p.x+10320; pose.z = p.y+1800; pose.y = y; pose.floorY = y
        pose.wheelFL = y; pose.wheelFR = y; pose.wheelRL = y; pose.wheelRR = y
        pose.speed = pace; pose.heading = atan2(d.x,-d.y); pose.pitch = delta.isFinite ? atan(delta):0
        pose.velocityX = sin(pose.heading)*pace; pose.velocityZ = -cos(pose.heading)*pace
        pose.roll = 0; pose.spinDistance = wheelTravel; pose.distance = wheelTravel
        pose.lift = 0; pose.steer = 0; pose.charge = 0; pose.landing = 0; pose.verticalSpeed = 0
        pose.airborne = 0; pose.boosting = 0; pose.charging = 0; pose.blocked = 0
        pose.ticks = UInt64(simulatedTicks)
        if ground.ridge != nil, let route = regionalGuide {
            // Sample the change of tangent either side of the kart.
            // Use the same support geometry we will inherit on takeover,
            // especially across the two opposing banks at Linn Cove.
            let left = max(0,station-1.35), right = min(route.span,station+1.35)
            let a = face(left,1.8,guided:true), b = face(right,1.8,guided:true)
            let bend = atan2(a.x*b.y-a.y*b.x,dot(a,b))/max(0.01,right-left)
            guard driver?.seatGuide(&pose,curvature:bend) == true else {
                running = false; pace = 0; signal("Drive paused while terrain loads"); return
            }
        }
        tourPose = pose; position = p
        record(p)
    }
    private func finishDrive(_ title: String) -> PBPose? {
        pace = 0; running = false
        guard takeOver() else { return tourPose }
        completed = true
        if let next = roadGuide(), next.route.title != title {
            signal("Next · " + next.route.title + "    /    Choose Guide")
        } else { signal(title + " complete    /    Free drive") }
        return driver?.pose
    }

    /// Original visit.gd speed envelope. A view may sit off the line (Maple
    /// Grove), so its camera and takeover point use the archived eye directly.
    func tourStep(_ seconds: Double, input: PBInput) -> PBPose? {
        guard touring else { return nil }
        let threshold = isRegionalDrive ? 0.02 : 0.001
        let manual = isRegionalDrive && (input.jump != 0 || input.jumpPressed != 0 || input.boost != 0 || input.boostPressed != 0)
        if manual || abs(input.steer)>threshold || input.throttle>threshold || input.brake>threshold {
            if takeOver() { return nil }
        }
        let dt = max(0,min(0.1,seconds))
        clock += dt; simulatedTicks += dt*120
        if let g = regionalGuide {
            let wanted = running ? g.sample(station).w : 0
            let step = dt*(running ? 7.0:10.0)
            pace += max(-step,min(step,wanted-pace))
            let next = min(g.span,station+pace*dt)
            if next>station {
                if next-lastPreview>=32 {
                    lastPreview = next
                    previewTravel(g.point(next+80))
                }
                guard ensure(ground.fromRegion(g.point(next)),margin:4) else {
                    running = false; pace = 0; restoreGround(); signal("Drive paused while terrain loads"); return tourPose
                }
                wheelTravel += next-station; station = next; tourMetres = next
            }
            updateTourPose()
            if station>=g.span-0.1 { return finishDrive(g.title) }
            return tourPose
        }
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
            if !isWalk && !itinerary.isEmpty {
                let profile = introductory ? introduction:itinerary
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
            let total = length(of:introduction)
            if station>=total { introductory = false; station -= total; tourOrigin = 0; tourMetres = station }
        } else if running && tourMetres+step >= routeLength-0.01 {
            station = tourOrigin; tourMetres = routeLength; completed = true; running = false
            if !isRegionalDrive { pace = 0 }
        } else if running && !lookouts.isEmpty && step >= gap-0.0001 {
            tourMetres += gap; stopAt(next,true); return tourPose
        } else {
            if running { tourMetres += step }
            station = wrap(station+step)
            if !running && step>0 { tourOrigin = station; tourMetres = 0 }
        }
        updateTourPose()
        if completed && isRegionalDrive { return finishDrive("Skull Rock Trail") }
        return tourPose
    }
}

extension ExploreSession {
    static let chartSize = Point(551,495)
    var mapScale: Double {
        let b = chartBounds
        return min(Self.chartSize.x/b.z,Self.chartSize.y/b.w)*mapLevel
    }
    func project(_ p: Point) -> Point { (p-mapCenter)*mapScale+Self.chartSize/2 }
    func unproject(_ p: Point) -> Point { (p-Self.chartSize/2)/mapScale+mapCenter }
    var mapOptions: Int { menuTab==1 ? mapRows.count : max(lookouts.count,lookouts.isEmpty ? places.count:0) }
    var journalOpen: Bool { menuTab == 1 }
    var campsOpen: Bool { menuTab == 2 }
    var camps: [JumboAtlas.Site] { inSkull ? jumboSites : [] }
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
        // A manual pan, zoom, or Find me takes over the framing.
        framingGuide = false
        let b = chartBounds, size = Point(b.z,b.w)
        if atlasOpen {
            let start = Point(b.x,b.y)
            mapCenter = simd_clamp(p,start,start+size)
            return
        }
        let half = simd_min(size/2,Self.chartSize/(2*mapScale))
        let start = Point(b.x,b.y)
        mapCenter = simd_clamp(p,start+half,start+size-half)
    }
    func resetMap() {
        mapLevel = 1; cursor = nil; findingMe = false; runUpHeading = nil
        let b = chartBounds
        centerMap(Point(b.x+b.z/2,b.y+b.w/2))
        mapError = ""
    }
    @MainActor func openMap(journal: Bool = false) {
        if shouldShowAtlas && !(journal && isWalk) { openAtlas(); return }
        menuTab = journal && isWalk ? 1:0; selectedCamp = nil
        resetMap()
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
        if atlasOpen {
            if atlasCamp != nil { focusStop(atlasStop); return true }
            if !shouldShowAtlas { openMap(); return true }
            return false
        }
        if !journalOpen && !campsOpen { return false }
        openMap()
        return true
    }
    @MainActor func mapZoom(_ delta: Double, at focus: Point? = nil) {
        guard delta.isFinite else { return }
        let pixel = focus ?? cursor ?? Self.chartSize/2
        let start = focus == nil && cursor == nil && mapLevel == 1
        let aim = atlasOpen && !findingMe ? ground.fromRegion(atlasDestination) : position
        let p = start ? aim:unproject(pixel)
        mapLevel = max(1,min(atlasOpen ? 4*mapLevel/mapScale:8,mapLevel*pow(1.55,delta)))
        if atlasOpen {
            lastAtlasScale = max(0.054,mapScale)
            if mapLevel == 1 { resetMap(); return }
        }
        centerMap(p-(pixel-Self.chartSize/2)/mapScale)
    }
    func mapPan(_ delta: Point) {
        cursor = nil; findingMe = false
        centerMap(mapCenter-delta/mapScale)
    }
    @MainActor func mapStick(_ axis: SIMD2<Float>, dt: Double) {
        if atlasOpen { atlasPan(Point(Double(axis.x),-Double(axis.y)),dt:dt); return }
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
        if atlasOpen { selectAtlas(pixel,travel:shouldTravel); return }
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
        if atlasOpen { atlasKey(key); return }
        if key == .lt, atlas != nil { openAtlas(); return }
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
            runUpHeading=nil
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
            else if localRunUp, let pin {
                if travel(to:pin,heading:runUpHeading) { dismissMap() }
            }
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

// All map input, including a pointer, controller cursor and list selection,
// passes through the same arrival and undo path. Atlas data is always regional.
// The engine pose, saved breadcrumb path and map pin remain in chassis space.
extension ExploreSession {
    func installAtlas(_ atlas: ParkAtlas) {
        guard ground.regional, atlas.code == ground.regionCode else { return }
        self.atlas = atlas
        atlasStop = atlas.nearestStop(absolute)
        resetMap()
    }
    // Valley Floor is 2.86 m inside the Death Valley survey. A two-metre
    // clearance covers the entire kart. Tire and obstacle queries still run
    // individually and tour lookahead always requests its full four metres.
    private func ensure(_ p: Point, margin requested: Double? = nil) -> Bool {
        let margin = requested ?? (inDesert ? 2:3)
        guard p.x.isFinite, p.y.isFinite else { return false }
        guard ground.regional else { return true }
        if ground.ready(p,margin:margin) { return true }
        return prepareTravel(ground.toRegion(p)) && ground.ready(p,margin:margin)
    }
    private func restoreGround() {
        if ground.regional && !ground.ready(position,margin:1) { _ = prepareTravel(absolute) }
    }
    @discardableResult func visitStop(_ index: Int, guided: Bool = false) -> Bool {
        guard let atlas, atlas.stops.indices.contains(index) else { return false }
        let stop = atlas.stops[index]
        if guided, let route = atlas.guide(index) { return startDrive(route,at:0) }
        guard !guided || (atlas.code == "JOTR" && (index == 0 || index == 1)) else {
            mapError = "Choose a stop with a guided drive."; return false
        }
        let previousPlace = snapshot()
        guard travel(to:ground.fromRegion(stop.arrival(walking:walking)),heading:stop.bearing(walking:walking)) else { return false }
        atlasStop = index; atlasCamp = nil; atlasTarget = nil
        regionalTitle = stop.name
        if guided {
            beginTour()
            if let previousPlace { previous = previousPlace }
        } else if stop.walk != nil && !walking {
            mark(ground.fromRegion(stop.subject))
            pinTitle=stop.name
            signal(stop.name+"  ·  Viewpoint pinned")
        } else { signal(stop.name) }
        return !guided || touring
    }
    @discardableResult func visitRegionalCamp(_ index: Int) -> Bool {
        guard let atlas, atlas.camps.indices.contains(index) else { return false }
        let site = atlas.camps[index]
        guard let stop = atlas.stops.first(where:{ $0.camp == site.camp }),
              travel(to:ground.fromRegion(site.point),heading:site.heading) else { return false }
        atlasStop = stop.i; atlasCamp = index; atlasTarget = nil
        regionalTitle = stop.name
        mark(ground.fromRegion(site.label))
        pinTitle = stop.name+" · "+site.title
        signal(pinTitle+"  ·  Roadside arrival")
        return true
    }
    @discardableResult private func startDrive(_ route: ParkAtlas.Guide, at d: Double, carrying live: PBPose? = nil) -> Bool {
        let point = ground.fromRegion(route.point(d))
        guard ensure(point,margin:4), height(point).isFinite else {
            restoreGround(); mapError = "Couldn’t load the start of this drive."; return false
        }
        regionalGuide = route; atlasStop = route.stop; atlasCamp = nil; atlasTarget = nil
        lastPreview = d-40; lastDrive = route.stop
        enterTour(d)
        walking = false
        endPreview()
        station = d; tourMetres = d
        if let live {
            pace = max(0,live.speed)
            wheelTravel = live.spinDistance
        }
        updateTourPose()
        return touring
    }

    var atlasSites: [Int] {
        guard let atlas, let group = atlas.stops[atlasStop].camp else { return [] }
        return atlas.sites(group)
    }
    var currentSite: ParkAtlas.Camp? {
        guard let atlas, let i = atlasCamp, atlas.camps.indices.contains(i) else { return nil }
        return atlas.camps[i]
    }
    var atlasName: String {
        guard let atlas else { return "" }
        if atlasTarget != nil { return atlasFeature.isEmpty ? "Map point":atlasFeature }
        return currentSite?.title ?? atlas.stops[atlasStop].name
    }
    var atlasDestination: Point {
        atlasTarget ?? currentSite?.point ?? atlas?.stops[atlasStop].arrival(walking:walking) ?? absolute
    }
    var highlightedGuide: ParkAtlas.Guide? {
        if atlasTarget != nil || atlasCamp != nil { return nil }
        return atlas?.guide(atlasStop)
    }
    var framedGuide: ParkAtlas.Guide? { framingGuide ? highlightedGuide:nil }
    var atlasCanGuide: Bool {
        cursor == nil && atlasTarget == nil && atlasCamp == nil && atlas?.canGuide(atlasStop) == true
    }
    func atlasProject(_ global: Point) -> Point { project(ground.fromRegion(global)) }
    func atlasPixel(_ pixel: Point) -> Point { ground.toRegion(unproject(pixel)) }
    func pinChallenge(_ point: Point, title: String, heading: Double? = nil) {
        guard point.x.isFinite, point.y.isFinite else { return }
        let p = ground.fromRegion(point)
        mark(p)
        pinTitle = title
        if let atlas {
            openAtlas()
            findingMe = false
            atlasStop = atlas.nearestStop(point)
            atlasTarget = point
            atlasFeature = title
            atlasHeading = heading
            mapLevel = max(1,0.68*mapLevel/mapScale)
            previewTravel(point)
        } else if let heading {
            cursor=nil
            runUpHeading=heading
        }
        centerMap(p)
    }
    func openAtlas() {
        guard let atlas else { return }
        endPreview()
        atlasControlsReady = false; heldDirection = nil
        menuTab = 3; atlasCamp = nil; atlasTarget = nil; selectedCamp = nil
        let near = atlas.nearestStop(absolute)
        atlasStop = regionalGuide?.stop ?? (!inDesert && near == 0 ? 1:near)
        resetMap()
        findingMe = true
    }
    func endPreview() { trailPreview = false }
    @MainActor func showTrailGuide() {
        guard atlas != nil else { return }
        if inDesert { findMe(); return }
        trailPreview = !inSkull || regionalGuide != nil
        openMap()
    }
    func findMe() {
        if cursor != nil || atlasTarget != nil || atlasCamp != nil {
            atlasStop = atlas?.nearestStop(absolute) ?? 0; atlasTarget = nil; atlasCamp = nil
        }
        mapLevel = max(1,min(4,max(0.21,lastAtlasScale))*mapLevel/mapScale)
        cursor = nil; findingMe = true; mapError = ""
        centerMap(position)
    }
    func atlasPan(_ axis: Point, dt:Double = 0.048) {
        let magnitude = simd_length(axis)
        guard atlasOpen, magnitude.isFinite, magnitude>0.22, dt>0 else { return }
        let speed = pow(min(1,(magnitude-0.22)/0.78),1.64)*min(dt,0.064)*455.4
        centerMap(mapCenter+axis*(speed/(magnitude*mapScale)))
        cursor = Self.chartSize/2
        findingMe = false; mapError = ""
    }
    func cycleGuides(_ direction:Int) {
        guard let atlas else { return }
        var i = atlasTarget != nil || atlasCamp != nil ? (direction>0 ? -1:0):atlasStop
        for _ in atlas.stops.indices {
            i = (i+direction+atlas.stops.count)%atlas.stops.count
            if atlas.canGuide(i) { focusStop(i); return }
        }
    }
    @MainActor func atlasPad(_ raw: PadReading, events:Set<PadKey>, now:Double, dt:Double) {
        guard atlasOpen else { return }
        if !atlasControlsReady {
            atlasControlsReady = simd_length(raw.left)<0.21 && simd_length(raw.right)<0.21 &&
                raw.triggers.max()<0.14 && raw.keys.isDisjoint(with:[.lb,.rb])
        }
        if events.contains(.back) || events.contains(.map) { dismissMap(); return }
        for key:PadKey in [.accept,.west,.north,.menu,.l3,.r3] where events.contains(key) {
            atlasKey(key); return
        }
        // The web atlas repeats only the D-pad. Analogue sticks pan and zoom.
        if let key = [PadKey.up,.down,.left,.right].first(where:{ raw.keys.contains($0) }) {
            if events.contains(key) || (key==heldDirection && now>=nextDirection) {
                nextDirection = now+(events.contains(key) ? 0.345:0.141)
                heldDirection = key; atlasKey(key)
            }
            return
        }
        heldDirection = nil
        guard atlasControlsReady else { return }
        atlasPan(Point(Double(raw.left.x),-Double(raw.left.y)),dt:dt)
        let right = Double(raw.right.y)
        let stick = (right<0 ? -1.0:1.0)*pow(min(1,max(0,(abs(right)-0.23)/0.77)),1.34)
        let plus = raw.keys.contains(.rb) ? 1:Double(raw.triggers.y)
        let minus = raw.keys.contains(.lb) ? 1:Double(raw.triggers.x)
        let delta = min(1,max(-1,stick+(max(0,plus-0.14)-max(0,minus-0.14))/0.86))
        if abs(delta)>0.001 { mapZoom(delta*min(dt,0.064)*2.43/log(1.55)) }
    }
    @MainActor func toggleAtlas() {
        if atlasOpen { showTrailGuide() } else { openAtlas() }
    }
    func focusStop(_ index:Int, zoom:Bool = false) {
        guard let atlas, atlas.stops.indices.contains(index) else { return }
        findingMe = false; menuTab = 3; atlasStop = index; atlasCamp = nil; atlasTarget = nil
        mapError = ""; cursor = nil
        let destination = atlas.stops[index].arrival(walking:walking)
        // A short Big Bend drive can disappear beneath a single badge on
        // the park sheet. Frame the entire line on selection, including
        // both ends of a loop. Keep the actual departure as the travel
        // target. A deliberate zoom takes precedence while browsing.
        if ground.district?.usesSparseRelief == true, mapLevel == 1 || framingGuide || zoom,
           let guide = atlas.guide(index) {
            var low = destination, high = destination
            for sample in guide.samples {
                let p = Point(sample.x,sample.y)
                low = simd_min(low,p)
                high = simd_max(high,p)
            }
            let span = simd_max(high-low,Point(repeating:1))
            let fit = (Self.chartSize-Point(98,130))/span
            mapLevel = max(1,min(4,fit.x,fit.y)*mapLevel/mapScale)
            centerMap(ground.fromRegion((low+high)/2))
            framingGuide = true
            previewTravel(destination)
            return
        }
        if framingGuide && !zoom { resetMap() }
        if zoom {
            let span = atlas.guide(index).map { min(16_000,max(800,$0.span)) } ?? 1250
            mapLevel = max(1,390*mapLevel/(span*mapScale))
        }
        if mapLevel>1 { centerMap(ground.fromRegion(destination)) }
        else { resetMap() }
        previewTravel(destination)
    }
    func focusSite(_ index:Int) {
        guard let atlas, atlas.camps.indices.contains(index) else { return }
        let site = atlas.camps[index]
        guard let stop = atlas.stops.first(where:{ $0.camp == site.camp }) else { return }
        findingMe = false; menuTab = 3; atlasStop = stop.i; atlasCamp = index; atlasTarget = nil
        mapError = ""; cursor = nil
        let desired = min(3.25,330/max(1,simd_distance(site.label,site.point)))
        mapLevel = desired*mapLevel/mapScale
        centerMap(ground.fromRegion((site.point+site.label)/2))
        previewTravel(site.point)
    }
    func browseSites() {
        guard let atlas, !atlas.camps.isEmpty else { return }
        if atlasCamp != nil { focusStop(atlasStop); return }
        let here = atlasTarget ?? pin.map(ground.toRegion) ?? absolute
        if atlasSites.isEmpty || atlasTarget != nil {
            atlasStop = atlas.nearestStop(here,onlyCamp:true)
        }
        if let i = atlasSites.min(by:{
            simd_distance_squared(atlas.camps[$0].label,here)<simd_distance_squared(atlas.camps[$1].label,here)
        }) { focusSite(i) }
    }
    func stepAtlas(_ direction:Int) {
        guard let atlas else { return }
        if let current = atlasCamp, let slot = atlasSites.firstIndex(of:current) {
            let list = atlasSites
            focusSite(list[(slot+direction%list.count+list.count)%list.count])
        } else { focusStop((atlasStop+direction+atlas.stops.count)%atlas.stops.count) }
    }
    @MainActor func pinAtlas() {
        if let cursor { selectAtlas(cursor,travel:false) }
        guard mapError.isEmpty else { return }
        let p = ground.fromRegion(currentSite?.label ?? atlasDestination)
        mark(p)
        pinTitle = currentSite == nil ? atlasName : (atlas?.stops[atlasStop].name ?? "")+" · "+atlasName
        signal("Destination pinned")
        dismissMap()
    }
    @MainActor func goAtlas(guided: Bool = false) {
        if guided && !atlasCanGuide { cycleGuides(1); return }
        if !guided, let cursor { selectAtlas(cursor,travel:false); return }
        if !guided && findingMe { focusStop(atlasStop); return }
        let done: Bool
        if let p = atlasTarget {
            guard !guided else { mapError = "Choose a marked drive on the atlas."; return }
            done = travel(to:ground.fromRegion(p),heading:atlasHeading)
        } else if let index = atlasCamp { done = visitRegionalCamp(index) }
        else { done = visitStop(atlasStop,guided:guided) }
        if done { dismissMap() }
    }

    /// Resolve overlapping symbols once, in display order. Pointer and pad
    /// hit tests use the same centres and leader anchors as the renderer.
    func atlasMarkers() -> [Annotation] {
        guard let atlas else { return [] }
        var result = [Annotation]()
        let player = project(position)
        // Keep the badges off the guide. Sample in screen space once,
        // even on a line that crosses the whole park. The leader still
        // points at the real arrival, and hit testing uses the same layout.
        var route = [Point]()
        if let guide = framedGuide {
            let origin = atlasPixel(.zero), scale = mapScale
            for location in guide.display {
                let q = (location-origin)*scale
                if let a = route.last {
                    let d = simd_distance(a,q)
                    if d<3 { continue }
                    let n = Int(ceil(d/4))
                    for j in 1..<n { route.append(a+(q-a)*(Double(j)/Double(n))) }
                }
                route.append(q)
            }
        }
        // Allow for both halves of a badge and the full scale and zoom
        // controls, especially where the road doubles back near the edge.
        func clearOfTools(_ q:Point, _ half:Point) -> Bool {
            if route.isEmpty { return !(q.x<65 && q.y<49) && !(q.y>441 && (q.x<165 || q.x>402)) }
            let margin = half + Point(repeating:4)
            if q.y-margin.y<43 && (q.x-margin.x<61 || (mapLevel<1.4 && q.x-margin.x<475)) { return false }
            if q.y+margin.y>452 && q.x-margin.x<204 { return false }
            if q.y+margin.y>444 && q.x+margin.x>372 { return false }
            return true
        }
        func place(_ p:Point, _ tag:String, _ index:Int, _ camp:Int?, _ radius:Double) {
            let anchor = atlasProject(p)
            guard anchor.x>0,anchor.y>0,anchor.x<Self.chartSize.x,anchor.y<Self.chartSize.y else { return }
            let half = Point(max(10,4.2*Double(tag.count)+4),10)
            for i in 0...Int(radius/12) {
                let n = max(1,i*8)
                for angle in 0..<n {
                    let theta = Double(angle)*2*Double.pi/Double(n)
                    let q = anchor+Point(cos(theta),sin(theta))*Double(i*12)
                    guard q.x>half.x+1, q.y>half.y+1, q.x<Self.chartSize.x-half.x-1, q.y<Self.chartSize.y-half.y-1,
                          simd_distance_squared(player,q)>23*23,
                          clearOfTools(q,half),
                          !route.contains(where:{ p in
                              let d = simd_abs(q-p)
                              return d.x<half.x+7 && d.y<half.y+7
                          }),
                          !result.contains(where:{ v in
                              let d = simd_abs(q-v.center)
                              return d.x<half.x+v.half.x+2 && d.y<half.y+v.half.y+2
                          }) else { continue }
                    result.append(Annotation(center:q,anchor:anchor,half:half,index:index,label:tag,camp:camp))
                    return
                }
            }
        }
        if mapScale>0.38 || atlasCamp != nil {
            if let i = atlasCamp { let site = atlas.camps[i]; place(site.label,site.id,i,i,48) }
            if mapScale>0.38 {
                for (i,site) in atlas.camps.enumerated() where i != atlasCamp {
                    place(site.label,site.id,i,i,24)
                }
            }
        }
        var order = Array(atlas.stops.indices)
        order.swapAt(0,atlasStop)
        for index in order {
            let stop = atlas.stops[index]
            place(stop.arrival(walking:walking),String(index+1),index,nil,84)
        }
        return result
    }
    @MainActor private func selectAtlas(_ pixel:Point, travel:Bool) {
        guard let atlas else { return }
        mapError = ""; cursor = nil; findingMe = false
        if let marker = atlasMarkers().first(where: { $0.hit(pixel) }) {
            if let site = marker.camp { focusSite(site) }
            else { focusStop(marker.index) }
            if travel { goAtlas() }
            return
        }
        let p = atlasPixel(pixel)
        guard atlas.contains(p) else {
            // Keep the invalid target under the reticle. A second confirm must
            // not trigger the previously highlighted stop or replace its pin.
            cursor = pixel
            mapError = "Choose a point inside "+(ground.district?.name ?? "Joshua Tree")+"."
            return
        }
        // Keep a click on open ground where the player put it. At
        // region scale a three-pixel road snap could move it by 55 m.
        let road = atlas.nearest(p,radius:2)
        let q = road.flatMap { atlas.contains($0.point) ? $0.point:nil } ?? p
        atlasTarget = q; atlasCamp = nil; atlasHeading = road?.heading
        atlasFeature = road?.name ?? ""
        atlasStop = atlas.nearestStop(q)
        previewTravel(q)
        if travel { goAtlas() }
    }
    @MainActor private func atlasKey(_ key:PadKey) {
        switch key {
        case .lb,.rb,.lt,.rt: break // continuous zoom handled in atlasPad
        case .up,.down: stepAtlas(key == .up ? -1:1)
        case .left,.right: cycleGuides(key == .left ? -1:1)
        case .l3: findMe()
        case .r3: resetMap()
        case .menu: showTrailGuide()
        case .west: pinAtlas()
        case .north: goAtlas(guided:true)
        case .accept: goAtlas()
        default: break
        }
    }
}

// These are the existing Hidden Valley find IDs in JOTR-finds.json. The
// visitor letters are fictional. Keep the authored approach, alternate
// position, mesh kind and ranger window from the survey.
extension ExploreSession {
    struct RangerCase: Sendable {
        let site, kind: Int
        let place, icon, title, visitor, letter, clue, thanks, patch: String
    }
    static let rangerCases = [
        RangerCase(site:10,kind:11,place:"Hidden Valley",icon:"teddybear.fill",
                   title:"A seat for Pip",visitor:"Emmy, age seven",
                   letter:"I told Pip to sit and wait while I raced Dad to the first lookout. We went back for him but Dad kept looking on the wrong side.",
                   clue:"Leave the ranger station along the east side of the loop. Check the outside of the bend before the Hidden Valley lookout.",
                   thanks:"Pip rode home up front. This time he wore a seat belt.",patch:"Trail buddy"),
        RangerCase(site:12,kind:2,place:"Hidden Valley",icon:"camera.fill",
                   title:"One frame left",visitor:"Mara Sánchez",
                   letter:"My sister blinked in every picture. We stopped just past the first overlook to try one more. I remember the trail turning toward the climbing wall.",
                   clue:"Start at the Hidden Valley lookout and follow the loop west toward the Great Burrito. Check the first stretch beyond the turn.",
                   thanks:"The last frame was perfect. She took it of me looking for my camera.",patch:"Last exposure"),
        RangerCase(site:16,kind:6,place:"The Great Burrito",icon:"safari.fill",
                   title:"My grandfather’s north",visitor:"Kenji Ito",
                   letter:"Grandpa taught me to take a bearing on a crack in the rock. I set his brass compass down to trace the route up that big wall with my finger.",
                   clue:"Find the broad face called the Great Burrito. Follow the trail by the base of the wall and look on its north side.",
                   thanks:"There’s a K scratched inside the lid. I never knew he’d put my initial there.",patch:"True north"),
        RangerCase(site:19,kind:3,place:"Joshua trees",icon:"binoculars.fill",
                   title:"The red strap",visitor:"The Henderson family",
                   letter:"I lifted my daughter up so she could see a bird in the spiky crown of a Joshua tree. I put the binoculars down. She remembers the red strap in the sand.",
                   clue:"Head to the Joshua trees lookout. Walk back toward the Great Burrito and check the northwest shoulder of the trail.",
                   thanks:"She found the bird again before I even got the lenses in focus. Thank you for bringing these back.",patch:"Sharp eyes"),
        RangerCase(site:28,kind:7,place:"The Thin Wall",icon:"book.closed.fill",
                   title:"A line that grew",visitor:"Ana Flores",
                   letter:"I drew the same rock three times. First a pencil line, then a blade, then a whole wall. I left the book open when I turned around to compare them.",
                   clue:"Walk the bend south of the Thin Wall viewpoint toward the Sentinel. Look inside the curve, where the wall starts to widen.",
                   thanks:"A few grains of sand are still caught in the spine. I’m leaving them there.",patch:"Granite sketch")
    ]
    var hasRangerCases: Bool {
        !letters.isEmpty && letters.allSatisfy {
            sites.indices.contains($0.site) && sites[$0.site].title == $0.place
        }
    }
    private func activeCase(at site: Int) -> Int? {
        guard let i = letters.firstIndex(where: { $0.site==site }),
              sites.indices.contains(site),
              sites[site].title == letters[i].place, book.cases?.solved.contains(i) != true,
              book.cases?.carried.contains(i) != true else { return nil }
        return i
    }
    var caseFile: FieldJournal.CaseFile { book.cases ?? .init() }
    func revealClue(_ index: Int) {
        guard hasRangerCases, letters.indices.contains(index) else { return }
        var file = caseFile
        guard file.clues[index]<2, !file.carried.contains(index), !file.solved.contains(index) else { return }
        file.clues[index] += 1
        book.cases = file
        save()
    }
    func caseBearing(_ index: Int) -> String {
        let site = letters[index].site, p = point(site)
        let d = p-approach(site)
        let names = ["north","northeast","east","southeast","south","southwest","west","northwest"]
        let direction = names[(Int((atan2(d.x,-d.y)*4 / .pi).rounded())+8)%8]
        return "From the search stop, go \(Int(simd_length(d).rounded())) m \(direction). Look for the \(Self.names[letters[index].kind].lowercased())."
    }
    @discardableResult func followCase(_ index: Int, travelToSearch: Bool) -> Bool {
        guard hasRangerCases, letters.indices.contains(index), !caseFile.solved.contains(index) else { return false }
        let id = caseFile.carried.contains(index) ? Self.desk:letters[index].site
        if !travelToSearch, target == id { choose(nil); return true }
        // Old journals may have this site resting from a previous visit.
        // Reopen only the requested site, keeping both its turn and the bag.
        if id >= 0 && book.turns[id]<0 {
            book.turns[id] = -book.turns[id]
            resting.removeValue(forKey:id)
            scan(position)
            save()
        }
        if travelToSearch {
            let p = approach(id), d = point(id)-p
            guard travel(to:p,heading:atan2(d.x,-d.y)) else { return false }
        }
        choose(id)
        return true
    }
}

// Local stories use the same twelve physical objects and five-case save
// format as the original fieldbook. Each search is tied to a named stop.
extension ExploreSession {
    static let mountainLetters:[String:[RangerCase]] = [
        "BALD":[
            RangerCase(site:0,kind:7,place:"Lady Bird Johnson Grove",icon:"book.closed.fill",
                title:"The long way round",visitor:"Robin Bell",
                letter:"I sketched the footbridge twice, once from each side. When I sat down by the car I set the book on the bumper.",
                clue:"Check the pavement in the Lady Bird Johnson Grove lot near the start of the walk.",
                thanks:"Look at that. I even drew the car with the book on it.",patch:"Bridge study"),
            RangerCase(site:1,kind:2,place:"The timber bridge",icon:"camera.fill",
                title:"Last frame",visitor:"June Han",
                letter:"Dad said the redwoods were too tall for a picture. I lay on the ground under the wooden bridge and tried anyway.",
                clue:"Stay on Bald Hills Road. Look directly below the timber crossing.",
                thanks:"All bark and one tiny patch of sky. He was right.",patch:"One patch of sky"),
            RangerCase(site:2,kind:3,place:"Prairie Creek",icon:"binoculars.fill",
                title:"On the gravel bar",visitor:"Dale Ng",
                letter:"I saw a white bird hunting in Prairie Creek. I put down my binoculars to count the fish it caught.",
                clue:"Look along Bald Hills Road just up from Prairie Creek bridge.",
                thanks:"A second bird flew in this morning. I brought a strap this time.",patch:"Creek watcher"),
            RangerCase(site:3,kind:1,place:"Redwood Creek",icon:"drop.fill",
                title:"A cold drink",visitor:"Lou Torres",
                letter:"My blue canteen has a dent in the bottom. It rocks on a flat surface, which explains how it got away from me.",
                clue:"Turn down Redwood Creek Road and check the dry side of the bend at Redwood Creek.",
                thanks:"Still wobbles. Still cold.",patch:"Blue enamel"),
            RangerCase(site:4,kind:9,place:"Ridge forest",icon:"snowflake",
                title:"One more row",visitor:"Fran Wu",
                letter:"I finished knitting a cap on the climb. We stopped in the ridge forest so I could try it on and the whole thing vanished.",
                clue:"Check the edge of the pavement at Ridge forest, higher up Bald Hills Road.",
                thanks:"It fits. I left the last stitch loose for luck.",patch:"Redwood wool"),
        ],
        "MEND":[
            RangerCase(site:0,kind:3,place:"Goat Island",icon:"binoculars.fill",
                title:"A moving island",visitor:"Jess Costa",
                letter:"A dark patch on Goat Island got up and walked away. I lent my binoculars to a kid who wanted a better look.",
                clue:"Look along Heeser Drive at the Goat Island road stop. Stay by the car.",
                thanks:"The kid wrote down every bird we saw on the back of my map.",patch:"Goat Island"),
            RangerCase(site:1,kind:0,place:"The bluff path",icon:"sun.max.fill",
                title:"First gust",visitor:"Perry Cole",
                letter:"My wide hat made it about six steps toward the bluffs. The last time I saw it, it was rolling up the lane like a wheel.",
                clue:"Look a short way north of The bluff path parking spot, still on the spur.",
                thanks:"Found a wildflower petal tucked in the band.",patch:"Hat in flight"),
            RangerCase(site:2,kind:7,place:"Little Lake Street",icon:"book.closed.fill",
                title:"A crooked street",visitor:"Nico Liu",
                letter:"I was drawing the slant where Heeser turns toward Little Lake Street. I closed the sketchbook to help someone unfold a stroller.",
                clue:"Look on the paved turn at Little Lake Street.",
                thanks:"There’s room on the last page for the sea arch.",patch:"Street sketch"),
            RangerCase(site:3,kind:5,place:"Main Street",icon:"cup.and.saucer.fill",
                title:"The chipped cup",visitor:"Ren Davis",
                letter:"I traded coffee for a drawing of a water tower on Main Street. My mug has a chip exactly the shape of that roof.",
                clue:"Check the street outside the first row of houses at Main Street.",
                thanks:"They drew the chip into the picture, too.",patch:"Tower cup"),
            RangerCase(site:4,kind:10,place:"Lansing Street",icon:"takeoutbag.and.cup.and.straw.fill",
                title:"Lunch for two",visitor:"Alex Ortiz",
                letter:"We split an apple at the Lansing turn. The empty tin is green and has both of our names scratched into the lid.",
                clue:"Look beside the lane at the Lansing Street start.",
                thanks:"My sister left a biscuit in the bottom. Saved it for me.",patch:"Lansing picnic"),
        ],
        "PSUR":[
            RangerCase(site:0,kind:2,place:"Bixby Creek Bridge",icon:"camera.fill",
                title:"Two arches",visitor:"Ruth Park",
                letter:"I took the same picture of the bridge every five minutes. The shadow filled the arch on the last one.",
                clue:"Look on the Bixby Creek Bridge turnout where the short walk begins.",
                thanks:"Sixteen pictures and every shadow different.",patch:"Bixby in shade"),
            RangerCase(site:1,kind:1,place:"The climbing bend",icon:"drop.fill",
                title:"After the bend",visitor:"Sol Vega",
                letter:"My canteen rolled out as soon as we stopped climbing. It has a little painted whale on the lid.",
                clue:"Check the paved edge at The climbing bend south of Bixby.",
                thanks:"The whale still has both fins.",patch:"Little whale"),
            RangerCase(site:2,kind:9,place:"Hurricane Point",icon:"snowflake",
                title:"Wind from the west",visitor:"Avery Kim",
                letter:"The fog came in while we were looking back up the coast. Somehow my knit cap stayed at Hurricane Point.",
                clue:"Check Highway 1 at the Hurricane Point road stop before taking the walk.",
                thanks:"You can see the whole bridge from the bend today.",patch:"Hurricane knit"),
            RangerCase(site:3,kind:7,place:"The sand spit",icon:"book.closed.fill",
                title:"Lines in the sand",visitor:"Paz Silva",
                letter:"I drew the bend in the river, then the next wave rubbed out half the sand spit. My sketchbook has the old shape.",
                clue:"Search the turnout at The sand spit. Stay on the lane above the water.",
                thanks:"I’ll put today’s shape on the facing page.",patch:"River mouth"),
            RangerCase(site:4,kind:3,place:"Point Sur",icon:"binoculars.fill",
                title:"Which roof?",visitor:"Vic Brown",
                letter:"We were trying to tell the lighthouse from the water tower. I lowered the binoculars to ask for directions.",
                clue:"Look at the Point Sur stop along the highway. The binoculars are outside the gate.",
                thanks:"I can see the little railing around the lamp now.",patch:"Lantern glass"),
        ],
        "LEOC":[
            RangerCase(site:0,kind:0,place:"Sequit Canyon",icon:"sun.max.fill",
                title:"Down the canyon",visitor:"Indy Ramos",
                letter:"My hat came off when we leaned into the first big turn. There’s a stitched orange sun on the brim.",
                clue:"Look along Mulholland at the Sequit Canyon start.",
                thanks:"You got the dust off it and everything.",patch:"Canyon sun"),
            RangerCase(site:1,kind:4,place:"Pacific Coast Highway",icon:"backpack.fill",
                title:"Dry clothes",visitor:"Sam Patel",
                letter:"I packed for rain even though my brother said the sun would hold. I think I left the pack where we stopped by the highway.",
                clue:"Check the Pacific Coast Highway road stop west of the park turn.",
                thanks:"Two dry sweaters and just enough room for a towel.",patch:"Coast shower"),
            RangerCase(site:2,kind:8,place:"Campground",icon:"lantern.fill",
                title:"Tent light",visitor:"Mira Cole",
                letter:"Our little lantern got us through a whole night of shadow puppets. I set it down on the way to the car.",
                clue:"Stay on the campground road near the Campground stop under the sycamores.",
                thanks:"The first puppet tonight is going to be a ranger.",patch:"Camp light"),
            RangerCase(site:3,kind:2,place:"Arroyo Sequit",icon:"camera.fill",
                title:"Two levels",visitor:"Danny Rey",
                letter:"I took a picture of the highway from below and wanted another from the top. I never put the camera back in the bag.",
                clue:"Check the lower road at Arroyo Sequit just before the underpass.",
                thanks:"The two shots line up exactly.",patch:"Under the road"),
            RangerCase(site:4,kind:11,place:"North Beach",icon:"teddybear.fill",
                title:"Sand in his ears",visitor:"Ray Wu",
                letter:"My bear likes to watch the waves from the back seat. We were halfway home before I noticed how quiet he was.",
                clue:"Look along the North Beach road beside the walking start.",
                thanks:"He says he was saving my spot.",patch:"Bear on the beach"),
        ],
        "SEQU":[
            RangerCase(site:0,kind:2,place:"General Sherman",icon:"camera.fill",
                title:"Two frames left",visitor:"Tom Reyes",
                letter:"We tried to get Sherman into a single picture. My daughter had a better idea. She took one of the bottom and I took one of the sky. I left the camera where we parked.",
                clue:"At General Sherman, look beside the highway near the short path to the tree.",
                thanks:"We taped the prints end to end. Still need a bit in the middle.",patch:"Double print"),
            RangerCase(site:1,kind:7,place:"Round Meadow",icon:"book.closed.fill",
                title:"Round and round",visitor:"Jo Neal",
                letter:"I was drawing the outline of the meadow. Halfway back to the car a chipmunk ran across my shoe. The book was on the fender when we pulled out.",
                clue:"Take the Round Meadow start. Search the edge of Generals Highway by the trail.",
                thanks:"Found my last pencil mark. The chipmunk fits right there.",patch:"Meadow ring"),
            RangerCase(site:2,kind:3,place:"Amphitheater Point",icon:"binoculars.fill",
                title:"The tiny car",visitor:"Amrita Shah",
                letter:"From Amphitheater Point we could see a yellow car on the road below. I loaned out my binoculars and we passed them along the whole row.",
                clue:"Check the turnout at Amphitheater Point above the switchbacks.",
                thanks:"Now I can count the bends on the way down.",patch:"Switchback glass"),
            RangerCase(site:3,kind:0,place:"Moro Rock",icon:"sun.max.fill",
                title:"The stair count",visitor:"Izzy Collins",
                letter:"I took off my hat before we climbed Moro Rock. I was going to count every step and write the number inside it.",
                clue:"Check the Moro Rock parking loop near the bottom of the steps.",
                thanks:"I lost count at the first view. I wrote that down instead.",patch:"Stone steps"),
            RangerCase(site:4,kind:11,place:"Crescent Meadow",icon:"teddybear.fill",
                title:"A very small ranger",visitor:"Pip Moreno",
                letter:"My bear was in charge of the lunch while we walked around Crescent Meadow. Please check on him. He doesn’t know when we’re coming back.",
                clue:"Look along the parking lane at Crescent Meadow where the footpath begins.",
                thanks:"He still has a raisin in his pocket.",patch:"Lunch watch")],
        "KICA":[
            RangerCase(site:0,kind:5,place:"Muir Rock",icon:"cup.and.saucer.fill",
                title:"Cold tea",visitor:"Bill Hart",
                letter:"The tea in my mug was too hot when we stopped at Road’s End. I put it by a tire before we walked to Muir Rock.",
                clue:"At Muir Rock look along the lane back from the river.",
                thanks:"That might be the coldest cup in the whole canyon.",patch:"River mug"),
            RangerCase(site:1,kind:3,place:"Zumwalt Meadow",icon:"binoculars.fill",
                title:"Three deer",visitor:"Rae Sato",
                letter:"Two deer were out in Zumwalt Meadow and there was one in the shade. I put the binoculars on the car to draw where they stood.",
                clue:"Look along the Zumwalt Meadow pullout on the road side of the bridge.",
                thanks:"There’s a fourth in the drawing. My brother added himself.",patch:"Meadow glass"),
            RangerCase(site:2,kind:4,place:"Roaring River Falls",icon:"backpack.fill",
                title:"Dry socks",visitor:"Jules Martin",
                letter:"The roar was louder than I expected. I ran back to get the recorder. I think I dropped my rain pack when I opened the car.",
                clue:"From Roaring River Falls check both sides of the byway near the trail entrance.",
                thanks:"The socks are dry. The recording is mostly me running.",patch:"Falls spray"),
            RangerCase(site:3,kind:8,place:"Moraine",icon:"lightbulb.fill",
                title:"Last hand",visitor:"Tina Park",
                letter:"The lantern lit up our card game at Moraine. I put it out to cool by the road before we packed up camp.",
                clue:"Follow the short campground road at Moraine. Look near the first bend.",
                thanks:"We can finally finish the hand.",patch:"Card table"),
            RangerCase(site:4,kind:6,place:"North Side Road",icon:"safari.fill",
                title:"West by water",visitor:"Hari Singh",
                letter:"We sat on the north bank and used my compass to draw the bends in the river. I could have sworn it went back on the cord.",
                clue:"Start on North Side Road opposite Grand Sentinel. Check the verge near the bend.",
                thanks:"We’ve got the river on the map and the needle back on its string.",patch:"West needle")],
        "TIOG":[
            RangerCase(site:0,kind:7,place:"Tuolumne Meadows",icon:"book.closed.fill",
                title:"Three colours",visitor:"Erin Lam",
                letter:"I only brought three pencils for the meadows. I think I dropped the book when I got back to Tioga Road to fetch a fourth.",
                clue:"Search the shoulder at Tuolumne Meadows, below the curve toward Lembert Dome.",
                thanks:"All it needed was that little bit of blue.",patch:"Meadow sketch"),
            RangerCase(site:1,kind:1,place:"Soda Springs",icon:"drop.fill",
                title:"Blue on blue",visitor:"Mateo Lopez",
                letter:"My canteen rolled out when I opened the door. I thought my friend picked it up. Turns out we both have the same one.",
                clue:"At Soda Springs search the end of the access road before the walking path.",
                thanks:"Mine has a dent. Now we know.",patch:"Blue spring"),
            RangerCase(site:2,kind:0,place:"Dog Lake",icon:"sun.max.fill",
                title:"A long way up",visitor:"Dee Bell",
                letter:"I tucked a feather from my old pillow into the band of that sun hat. I remember taking it off at the Dog Lake trailhead.",
                clue:"Look around the roadside parking at Dog Lake before the climb away from the road.",
                thanks:"I’ll sew that feather on tonight.",patch:"Feather band"),
            RangerCase(site:3,kind:9,place:"Dana Meadows",icon:"snowflake",
                title:"One red stripe",visitor:"Wes Grant",
                letter:"I changed into my sun hat when we pulled off at Dana Meadows. My sister spent half the winter knitting the cap I left behind.",
                clue:"Look on the shoulder of Tioga Road at the Dana Meadows start.",
                thanks:"She just asked if I still wear it. I sent her a picture.",patch:"Red stripe"),
            RangerCase(site:4,kind:10,place:"Tioga Lake",icon:"takeoutbag.and.cup.and.straw.fill",
                title:"The last sandwich",visitor:"Nora Patel",
                letter:"We saved a sandwich for the far side of the pass. I put our lunch tin on the running board while I got the blanket.",
                clue:"Take the road east of the pass and search the lakeside loop at Tioga Lake.",
                thanks:"The sandwich is gone but the note is still there.",patch:"East picnic")],
        "DIAB":[
            RangerCase(site:0,kind:2,place:"Pyramid Peak",icon:"camera.fill",
                title:"The last square",visitor:"Mara Feld",
                letter:"There’s one picture left on the roll. I put my red camera down to see if the two peaks would fit inside my hands.",
                clue:"At Pyramid Peak, check both sides of the shelf road where it turns south.",
                thanks:"My son gets the last picture. He wants the whole mountain upside down.",patch:"Ridge frame"),
            RangerCase(site:1,kind:0,place:"Thunder Knob",icon:"sun.max.fill",
                title:"The short walk back",visitor:"Lou Chen",
                letter:"Halfway up Thunder Knob my ears got cold. The hat with my fishing flies stuck in it never made it out of the car park.",
                clue:"Go to the Thunder Knob trailhead and look along the road before the trail starts.",
                thanks:"All three flies still there. The blue one’s my lucky one.",patch:"Thunder Knob"),
            RangerCase(site:2,kind:7,place:"Colonial Creek",icon:"book.closed.fill",
                title:"Listen for the bell",visitor:"Ike Brooks",
                letter:"I was drawing the boats at Colonial Creek when my sister rang her bike bell. I ran to meet her with the pencil still in my hand.",
                clue:"Search the campsite road at Colonial Creek, before the walk down to the water.",
                thanks:"I filled in the last canoe and drew her ringing the bell.",patch:"Launch bell"),
            RangerCase(site:3,kind:5,place:"The climb",icon:"cup.and.saucer.fill",
                title:"Too hot to hold",visitor:"Nina Rao",
                letter:"We stopped between the trees on the long climb. I set my mug on the roof to cool. It never made it to the overlook.",
                clue:"Start at The climb. Check the shoulders on the uphill side of Thunder Arm.",
                thanks:"One dent right where my thumb goes. Fits better now.",patch:"Enamel rim"),
            RangerCase(site:4,kind:3,place:"Diablo Lake Overlook",icon:"binoculars.fill",
                title:"Two pairs of eyes",visitor:"Ray Meyer",
                letter:"Dad let me try his binoculars at the overlook. I could see a speck of a boat turn into two people in a canoe.",
                clue:"Check the Diablo Lake Overlook parking loop, back from the path to the rock shelf.",
                thanks:"Dad says I’m on boat watch for the rest of the trip.",patch:"Canoe watch")],
        "DECP":[
            RangerCase(site:0,kind:3,place:"Pass Lake",icon:"binoculars.fill",
                title:"One more circle",visitor:"Jo Payne",
                letter:"A bird kept making slow circles over Pass Lake. I ran back for the bird book and left my binoculars in the grass.",
                clue:"Look beside the bend in the road at Pass Lake, on Fidalgo Island.",
                thanks:"An osprey. There’s a little tick by its name now.",patch:"Lake blue"),
            RangerCase(site:1,kind:6,place:"Bowman Bay",icon:"safari.fill",
                title:"Wrong way round",visitor:"Alma Nye",
                letter:"I was teaching my niece to find north by Bowman Bay. She got it right and I lost the compass while folding the map.",
                clue:"Look along the lane at Bowman Bay before the footpath to the launch.",
                thanks:"She’s put the compass on a string for me.",patch:"Bay glass"),
            RangerCase(site:2,kind:1,place:"The long span",icon:"drop.fill",
                title:"One for each bridge",visitor:"Bo Turner",
                letter:"We take a sip at each end of a bridge. I tightened the cap on the Whidbey end and rode away without the bottle.",
                clue:"At The long span, search the Whidbey end of the crossing where the road bends inland.",
                thanks:"That’s the last time the canteen rides loose.",patch:"Twin spans"),
            RangerCase(site:3,kind:11,place:"North Beach",icon:"teddybear.fill",
                title:"Captain of the beach",visitor:"June Hall",
                letter:"Our bear wanted to see the underside of the bridge. He likes the view from North Beach so much he stayed behind.",
                clue:"Start at North Beach. Search near the road where we left the kart to walk down.",
                thanks:"He’s back in the front seat, giving directions again.",patch:"Beach captain"),
            RangerCase(site:4,kind:9,place:"West Beach",icon:"snowflake",
                title:"Wind from the west",visitor:"Eli Vega",
                letter:"We were comparing the waves on Cranberry Lake with the waves across the road. A gust lifted my wool cap right off.",
                clue:"Go to West Beach. Check the parking lane between the lake and the strait.",
                thanks:"I’ll pull it down over both ears this time.",patch:"West wind")],
        "EBEY":[
            RangerCase(site:0,kind:0,place:"Hill Road",icon:"sun.max.fill",
                title:"Rows and rows",visitor:"Louise Dale",
                letter:"I put my hat on the fence side of the kart at Hill Road. We got to counting the rows across the prairie and forgot it.",
                clue:"Follow Hill Road west. Look by the roadside before the drop toward the bluff.",
                thanks:"A straw brim makes a great shade for counting clouds too.",patch:"Field hat"),
            RangerCase(site:1,kind:4,place:"Ebey’s Landing",icon:"backpack.fill",
                title:"Dry for once",visitor:"Cal Ho",
                letter:"It stopped raining just as we got to Ebey’s Landing. I took off my pack to get the towel and left the whole thing beside the road.",
                clue:"Check the road at Ebey’s Landing where it reaches the beach, before the tight turn.",
                thanks:"The towel’s still dry. I owe you one.",patch:"Tide line"),
            RangerCase(site:2,kind:2,place:"Back to the fields",icon:"camera.fill",
                title:"Looking behind us",visitor:"Wes Bell",
                letter:"The best picture on the drive up was behind us. I stopped to look back at the bluff and left my camera on the bank.",
                clue:"Start at Back to the fields. Follow the road a few paces each way above the beach turn.",
                thanks:"The last frame has the whole beach in it.",patch:"Bluff light"),
            RangerCase(site:3,kind:10,place:"Cook Road",icon:"takeoutbag.and.cup.and.straw.fill",
                title:"Lunch in two parts",visitor:"Mae Allen",
                letter:"We split a sandwich on Cook Road and saved the other half for the ferry. Now we’re missing the tin with the second half.",
                clue:"Check the grassy edges of Cook Road where the lane looks across the fields.",
                thanks:"We got our lunch back just in time for the boat.",patch:"Picnic stop"),
            RangerCase(site:4,kind:7,place:"Admiralty Head",icon:"book.closed.fill",
                title:"Count the windows",visitor:"Sam Ng",
                letter:"I filled a whole page with little lighthouse windows. When we got back to the car park I set the book down to tie my shoe.",
                clue:"Search the road at Admiralty Head where the walk to the lighthouse begins.",
                thanks:"There’s room on the next page for the view from the ferry.",patch:"Lantern room")],
        "GOOS":[
            RangerCase(site:0,kind:7,place:"Far point",icon:"book.closed.fill",
                title:"Both sides of the river",visitor:"Tess Lin",
                letter:"I drew the San Juan twice before it clicked that I was looking at the same river. My sketchbook has two red arrows on the cover.",
                clue:"At Far point, check the gravel by the end of the rim road.",
                thanks:"I joined the arrows up on the way home.",patch:"Double bend"),
            RangerCase(site:1,kind:3,place:"High desert",icon:"binoculars.fill",
                title:"Two black dots",visitor:"Ed Reyes",
                letter:"I was trying to tell a bird from a bit of dust on my binoculars. I left them on the roof when we pulled away.",
                clue:"Look on the road at High desert, before the turn toward the rim.",
                thanks:"Both dots took off while I was cleaning the lenses.",patch:"Raven"),
            RangerCase(site:2,kind:1,place:"The elbow",icon:"drop.fill",
                title:"Cold water",visitor:"Lou Porter",
                letter:"My sister and I traded seats at the elbow. I set my blue canteen down while I moved the booster.",
                clue:"Check the inside of the bend at The elbow.",
                thanks:"She insists the ice in it is still hers.",patch:"Blue enamel"),
            RangerCase(site:3,kind:2,place:"Alhambra Rock",icon:"camera.fill",
                title:"Rock or ship",visitor:"Vida Bello",
                letter:"I took a photo of a dark shape that looks just like a ship. The camera disappeared when we packed up.",
                clue:"At Alhambra Rock, start where the road straightens.",
                thanks:"On the little screen I can see a mast.",patch:"Far sail"),
            RangerCase(site:4,kind:8,place:"Rim camp",icon:"lantern.fill",
                title:"Porch light",visitor:"Ned Hall",
                letter:"We hung our lantern outside the tent for the last car to find us. In the morning we folded up the tent and forgot the light.",
                clue:"Check the roadside at Rim camp, close to the tents.",
                thanks:"It’ll go in the front seat tonight.",patch:"Campfire glow"),
        ],
        "VALL":[
            RangerCase(site:0,kind:3,place:"Seven Sailors",icon:"binoculars.fill",
                title:"Count again",visitor:"Bea King",
                letter:"I counted six sailors. My uncle counted seven. I put down his binoculars to count on my fingers.",
                clue:"Look beside the dirt road at Seven Sailors.",
                thanks:"I got seven this time. Two were standing together.",patch:"Seven sails"),
            RangerCase(site:1,kind:0,place:"Battleship Rock",icon:"sun.max.fill",
                title:"Captain’s hat",visitor:"Aki Ito",
                letter:"I tipped my hat to the bow of the battleship. A little whirlwind took it right out of my hand.",
                clue:"Follow the shoulder of the road at Battleship Rock.",
                thanks:"You can still see the little spiral of dust on the brim.",patch:"Red bow"),
            RangerCase(site:2,kind:6,place:"The notch",icon:"safari.fill",
                title:"Pocket north",visitor:"Ian Clarke",
                letter:"I turned my map in my lap until the notch lined up with Castle Butte. The brass compass slid off.",
                clue:"Go to The notch and check the tight bend under the butte.",
                thanks:"I’ve pinned it through the map case now.",patch:"Compass rose"),
            RangerCase(site:3,kind:10,place:"Dry wash",icon:"fork.knife",
                title:"Lunch on the level",visitor:"Rae Wood",
                letter:"Our whole lunch slid to one end of the tin on the descent. We stopped at the wash to put the sandwiches back together.",
                clue:"Try the low crossing at Dry wash.",
                thanks:"One of them came out as a triple decker.",patch:"Sandwich rock"),
            RangerCase(site:4,kind:2,place:"The next climb",icon:"camera.fill",
                title:"A thin white line",visitor:"Noor Patel",
                letter:"I zoomed in on a pale line near the top of the mesa. I think it’s the road we take next. My red camera is still back there.",
                clue:"Look along The next climb where the dirt road faces Cedar Mesa.",
                thanks:"It’s a road, all right. I can count the turns.",patch:"Shelf road"),
        ],
        "MOKI":[
            RangerCase(site:0,kind:5,place:"End of the pavement",icon:"cup.and.saucer.fill",
                title:"Last smooth mile",visitor:"Gil Chen",
                letter:"My mug rattled out of its holder the instant we left the pavement. There’s a chip on the handle shaped like a tooth.",
                clue:"Start at End of the pavement and look where the surface changes.",
                thanks:"A second chip. Now it’s smiling.",patch:"Rattle"),
            RangerCase(site:1,kind:7,place:"Across the face",icon:"book.closed.fill",
                title:"One more bend",visitor:"Wes Rose",
                letter:"I’ve been drawing each turn in a single line. I put my book down halfway across the cliff to sharpen my pencil.",
                clue:"Check the road at Across the face, between the bends.",
                thanks:"It takes three pages to get to the top.",patch:"Switchback"),
            RangerCase(site:2,kind:3,place:"Red towers",icon:"binoculars.fill",
                title:"Looking back",visitor:"Ada Moss",
                letter:"I could still make out a tower from this morning’s drive. My binoculars went missing when I called everyone over.",
                clue:"Take Red towers and check the gravel on the shelf.",
                thanks:"I can see the first place we stopped.",patch:"Long view"),
            RangerCase(site:3,kind:9,place:"Cedar Mesa",icon:"snowflake",
                title:"Bigger sky",visitor:"Ellis Vega",
                letter:"I put on a knit cap for the breeze at the top. My hair came down the other side full of static and no hat.",
                clue:"Check the top of the grade at Cedar Mesa.",
                thanks:"My brother can stop calling me a tumbleweed now.",patch:"Mesa wind"),
            RangerCase(site:4,kind:4,place:"Muley Point",icon:"backpack.fill",
                title:"Dusty straps",visitor:"Mira Boone",
                letter:"I sat on my rain pack to watch the light move across the river. Two dusty stripes on the straps will tell you it’s mine.",
                clue:"Look along the turn at Muley Point, near the start of the walk.",
                thanks:"A little dust came home with us after all.",patch:"Muley blue"),
        ],
        "NABR":[
            RangerCase(site:0,kind:2,place:"Solar trail",icon:"camera.fill",
                title:"Sun catcher",visitor:"Joy Bell",
                letter:"I tried to get the sun and its reflection in the same frame. I left my little red camera beside the path.",
                clue:"Choose Solar trail. Check near the parking loop by the visitor center.",
                thanks:"The second sun came out purple.",patch:"Sun cell"),
            RangerCase(site:1,kind:11,place:"The campground",icon:"teddybear.fill",
                title:"Night watch",visitor:"Lee, age eight",
                letter:"Bear was in charge of the tent while we counted stars. I forgot to tell him his shift was over.",
                clue:"At The campground, check the loop near the tents.",
                thanks:"He’s off duty till the next trip.",patch:"Star bear"),
            RangerCase(site:2,kind:7,place:"Sipapu Bridge",icon:"book.closed.fill",
                title:"The missing line",visitor:"Sol Diaz",
                letter:"I kept drawing the top of Sipapu and erasing the part underneath. I left the book when we went for a closer look.",
                clue:"At Sipapu Bridge, check the turn on Bridge View Drive.",
                thanks:"I left the blank part alone. Now it looks right.",patch:"Open span"),
            RangerCase(site:3,kind:1,place:"Kachina Bridge",icon:"drop.fill",
                title:"A blue speck",visitor:"Ren Young",
                letter:"We traded packs at the second bridge. I remember the blue bottle rolling away as the zipper opened.",
                clue:"Try the road beside the Kachina Bridge turn.",
                thanks:"There’s still a tiny bit of ice in it.",patch:"Cold spring"),
            RangerCase(site:4,kind:0,place:"Under Owachomo",icon:"sun.max.fill",
                title:"A sliver of shade",visitor:"Kit Gray",
                letter:"I put my hat down to look straight up at the thinnest bridge. I got all the way back to the car before I missed it.",
                clue:"At Under Owachomo, check the roadside by the trail entrance.",
                thanks:"I’ve stitched a chin strap onto it.",patch:"Stone thread"),
        ],
        "AMPH":[
            RangerCase(site:0,kind:7,place:"Thor’s Hammer",icon:"book.closed.fill",
                title:"Cap and stem",visitor:"Nell Hart",
                letter:"I filled a whole page with the same hoodoo. Each time I looked up, its shadow had moved. My book stayed on the car when we left.",
                clue:"Follow the parking loop at Thor’s Hammer. Stay on the rim.",
                thanks:"That last shadow barely fit on the page.",patch:"Capstone"),
            RangerCase(site:1,kind:2,place:"Sunrise Point",icon:"camera.fill",
                title:"Pink before breakfast",visitor:"Vince Yu",
                letter:"I woke my kids before dawn to see the fins change colour. My camera came off the strap on the walk back to the car.",
                clue:"Look on Sunrise Point Road near the end.",
                thanks:"They want to get up early again tomorrow.",patch:"First blush"),
            RangerCase(site:2,kind:0,place:"Inspiration Point",icon:"sun.max.fill",
                title:"One good gust",visitor:"June Bell",
                letter:"We held hands all the way to the overlook. That left me one hand short when the wind caught my hat.",
                clue:"Try the far side of the Inspiration Point loop.",
                thanks:"There’s a new string under the brim now.",patch:"Wind stitch"),
            RangerCase(site:3,kind:3,place:"Bryce Point",icon:"binoculars.fill",
                title:"Three distant peaks",visitor:"Wes Dale",
                letter:"Two peaks were blue and the third was nearly white. I had my glasses at the car and then we all started pointing.",
                clue:"Check the small parking loop at Bryce Point.",
                thanks:"I can see the third one from the lodge.",patch:"Tableland"),
            RangerCase(site:4,kind:11,place:"Fairyland Point",icon:"teddybear.fill",
                title:"Pine needles",visitor:"Mina Ortiz",
                letter:"My bear was in the window for every stop until Fairyland. I think he wanted a turn to explore.",
                clue:"Walk around the parking loop at Fairyland Point.",
                thanks:"He smells exactly like our campsite.",patch:"Pine bear"),
        ],
        "HOGB":[
            RangerCase(site:0,kind:1,place:"Escalante River Trail",icon:"drop.fill",
                title:"River blue",visitor:"Ana Lane",
                letter:"I washed a little sand off my bottle by the river. The cap is still in my pocket.",
                clue:"Check the lane at the Escalante River Trail parking area.",
                thanks:"I knew I should have clipped them together.",patch:"River blue"),
            RangerCase(site:1,kind:9,place:"Cottonwood crossing",icon:"snowflake",
                title:"Cold ears",visitor:"Ollie Chen",
                letter:"My sister showed me how to work the cable on my first knit cap. I tucked it into my sleeve to cross the bridge.",
                clue:"Search the campground road on the east side of Cottonwood crossing.",
                thanks:"I can still find the row I got wrong.",patch:"Cottonwood"),
            RangerCase(site:2,kind:6,place:"The climb",icon:"safari.fill",
                title:"Which way is up?",visitor:"Noor Gill",
                letter:"The byway turned so many times that I took out my compass to settle a bet. We were still arguing at the next stop.",
                clue:"Look by the shoulder at The climb.",
                thanks:"It turns out we both owed Dad an ice cream.",patch:"North needle"),
            RangerCase(site:3,kind:2,place:"The last saddle",icon:"camera.fill",
                title:"Sky road",visitor:"Etta Grey",
                letter:"I stepped back to fit both edges of the ridge into one photo. The camera was on the roof when we pulled away.",
                clue:"Start at The last saddle and look on the road.",
                thanks:"You can just see the road on the next ridge.",patch:"Sky road"),
            RangerCase(site:4,kind:4,place:"Upper Calf Creek Falls",icon:"backpack.fill",
                title:"Room for two",visitor:"Tony Maia",
                letter:"My rain pack had both our jackets in it and the first drops hit at the very next bend.",
                clue:"Stay at the Upper Calf Creek Falls turnout above the trail.",
                thanks:"Even the little pocket is still dry.",patch:"Rain shell"),
        ],
        "LCYN":[
            RangerCase(site:0,kind:2,place:"Deer Creek",icon:"camera.fill",
                title:"A green stripe",visitor:"Gabe Sun",
                letter:"My camera is red. I used it to follow that thin line of green trees all the way to the creek.",
                clue:"Check the road just before Deer Creek.",
                thanks:"The last picture is all yellow leaves.",patch:"Deer Creek"),
            RangerCase(site:1,kind:5,place:"Singing Canyon",icon:"mug.fill",
                title:"Tin bell",visitor:"Ruth MacKay",
                letter:"A spoon hit the rim of my mug in the slot and it sounded like a bell. I left it on the hood back at the turnout.",
                clue:"Circle the Singing Canyon turnout by the road.",
                thanks:"The spoon was still inside.",patch:"Echo"),
            RangerCase(site:2,kind:7,place:"Exit towers",icon:"book.closed.fill",
                title:"A line of shade",visitor:"Kit Bass",
                letter:"I drew the edge of each shadow on a separate page. The book slid off my lap at the last wall.",
                clue:"Follow the road a little past Exit towers.",
                thanks:"Flip through it fast and the walls move.",patch:"Flipping light"),
            RangerCase(site:3,kind:8,place:"Slickrock camp",icon:"lantern.fill",
                title:"A small moon",visitor:"Alex Stone",
                letter:"We carried a lantern back from the tent so we could find the car. Then the moon came up and we forgot all about it.",
                clue:"Check the short dirt loop near Slickrock camp.",
                thanks:"We’ll hang it where we can see it from the tent.",patch:"Lantern glow"),
            RangerCase(site:4,kind:3,place:"Five summits",icon:"binoculars.fill",
                title:"The fifth one",visitor:"Bea Reed",
                letter:"Four summits were easy. I got my binoculars out for the smallest one and put them down to make a sketch.",
                clue:"Look near the shoulder at Five summits.",
                thanks:"There it is, right on the edge.",patch:"Five peaks"),
        ],
        "BURR":[
            RangerCase(site:0,kind:0,place:"Henry Mountains",icon:"sun.max.fill",
                title:"Lost in the blue",visitor:"Jules Amos",
                letter:"A gust took my hat while I was counting the blue ridges. There’s a bead shaped like a tiny boot on the cord.",
                clue:"Start at Henry Mountains and check the gravel.",
                thanks:"The bead is from my first trip out west.",patch:"Henry blue"),
            RangerCase(site:1,kind:4,place:"Strike Valley Overlook",icon:"backpack.fill",
                title:"The good pocket",visitor:"Robin Park",
                letter:"My rain pack was hanging from the back of my seat when we turned up the wash. The map in it goes back three generations.",
                clue:"Look near the high end of Upper Muley Road at Strike Valley Overlook.",
                thanks:"The fold in the paper runs right down the Fold.",patch:"Valley fold"),
            RangerCase(site:2,kind:6,place:"The lower turns",icon:"safari.fill",
                title:"Three turns ago",visitor:"Cleo West",
                letter:"Every time we turned, the compass swung all the way around. At the bottom my lap was empty.",
                clue:"Follow The lower turns uphill from the road stop.",
                thanks:"I sewed a loop for it inside the map bag.",patch:"Half turn"),
            RangerCase(site:3,kind:10,place:"Surprise Canyon",icon:"fork.knife",
                title:"Apricot slices",visitor:"Nico Day",
                letter:"We stopped to share the last of the dried fruit. I left a tin with a picture of the orchard on the lid.",
                clue:"Try the road at Surprise Canyon before the trail.",
                thanks:"It still has one slice stuck to the bottom.",patch:"Orchard"),
            RangerCase(site:4,kind:11,place:"The Post",icon:"teddybear.fill",
                title:"End of the road",visitor:"Finn Blake",
                letter:"I set my bear in the sun to dry the mud on his paws. He was still sitting there when the car went quiet.",
                clue:"Take The Post Road to the last little loop.",
                thanks:"He got to see the whole valley on his own.",patch:"Trail end"),
        ],
        "WACA":[
            RangerCase(site:0,kind:0,place:"North forest",icon:"sun.max.fill",
                title:"Borrowed shade",visitor:"Mae Foster",
                letter:"I stood just inside the shadow of a pine to tie my shoe. Then I walked out into the sun and wondered why I was squinting.",
                clue:"Follow the first bend south. Look along the west edge of the pavement beneath the pines.",
                thanks:"My brother says the brim is too wide. He keeps standing under it.",patch:"Wide brim"),
            RangerCase(site:1,kind:6,place:"Pine hollow",icon:"safari.fill",
                title:"One wrong turn",visitor:"Owen Lee",
                letter:"We drew the road as we went. My map bends east twice. My sister’s bends west. We left our compass where we turned the page.",
                clue:"From Pine hollow, follow the road back northwest toward North forest. Check the side of the bend.",
                thanks:"She was right about the curve. She’s signing the map now.",patch:"Magnetic north"),
            RangerCase(site:2,kind:7,place:"Open shoulder",icon:"pencil.and.outline",
                title:"Hold still",visitor:"Ruby Ortiz",
                letter:"I was drawing the spaces between the trees. A passing cloud changed all the shapes at once. I put my book down to take a picture.",
                clue:"Look just south of Open shoulder, on the left as you head toward the visitor loop.",
                thanks:"I found a whole page of little blue pieces of sky.",patch:"Sky study"),
            RangerCase(site:3,kind:4,place:"Juniper bend",icon:"backpack.fill",
                title:"A dry forecast",visitor:"Jaime Vega",
                letter:"I opened my rain pack to get an apple. The apple made it to the visitor center. My pack didn’t.",
                clue:"Stay on the road south from Juniper bend. Look near the left edge before the next curve.",
                thanks:"There’s a second apple in here. Want it?",patch:"Juniper"),
            RangerCase(site:4,kind:11,place:"Visitor loop",icon:"teddybear.fill",
                title:"A seat with a view",visitor:"Bea and Nana",
                letter:"Bear was riding on the outside of my bag. We parked and Nana took a picture of us. I can see his ears in that one.",
                clue:"Walk southeast around the visitor loop. Check the pavement before the Rim Trail.",
                thanks:"He’s riding inside now, with his head poking out.",patch:"Window seat")],
        "BONI":[
            RangerCase(site:0,kind:1,place:"Bonito Meadow",icon:"waterbottle.fill",
                title:"The cold side",visitor:"Tariq Green",
                letter:"I set my blue bottle down to switch hands with the map. We were still in the meadow then. The sun was just reaching the grass.",
                clue:"Follow Loop Road east from Bonito Meadow. Look along the left edge of the road.",
                thanks:"Still cold. I owe you a refill.",patch:"Meadow ice"),
            RangerCase(site:1,kind:3,place:"The dark flow",icon:"binoculars.fill",
                title:"Two black birds",visitor:"Ida Walsh",
                letter:"Two ravens were trading places above the black rocks. I took my binoculars off to count them one last time.",
                clue:"Follow the pavement west from The dark flow. Check the shoulder on the way back toward the meadow.",
                thanks:"There are three. One was sitting very still.",patch:"Raven pair"),
            RangerCase(site:2,kind:9,place:"Lava Flow turn",icon:"snowflake",
                title:"Cinder red",visitor:"Drew Han",
                letter:"My aunt knitted my cap to match the top of the volcano. I took it off on the way in to the trail.",
                clue:"Check the paved spur just southeast of Lava Flow turn. Stop before the walk begins.",
                thanks:"She put my initials inside so someone could send it home.",patch:"Cinder stitch"),
            RangerCase(site:3,kind:2,place:"Cinder Hills road",icon:"camera.fill",
                title:"Looking back",visitor:"Ren Silva",
                letter:"I stopped on the climb to photograph the road behind us. In the hurry to get to the top I zipped an empty case.",
                clue:"Follow the short spur southwest toward Cinder Hills. Look on the left side of the climb.",
                thanks:"The last frame is my boot and a little bit of volcano.",patch:"Turnaround"),
            RangerCase(site:4,kind:10,place:"The cones",icon:"fork.knife",
                title:"Last slice",visitor:"Max Chen",
                letter:"I promised to save a slice of pie for my dad. It’s in a metal lunch tin with a very tight lid. I last saw it when the road started downhill.",
                clue:"Look southeast of The cones on the outside edge of the road. Stay on the pavement.",
                thanks:"The lid held. We’re splitting it.",patch:"Tin plate")],
        "WUPA":[
            RangerCase(site:0,kind:5,place:"The descent",icon:"cup.and.saucer.fill",
                title:"Last warm sip",visitor:"Rose Medina",
                letter:"From up there I could see the road running off into the grass. I pointed with both hands and forgot about my cup.",
                clue:"Take the road east from The descent. Look along the right edge of the pavement.",
                thanks:"It has a tiny chip that fits my thumb.",patch:"Long view"),
            RangerCase(site:1,kind:6,place:"Painted horizon",icon:"safari.fill",
                title:"A line across the page",visitor:"Ellis Ward",
                letter:"I drew a straight line to the horizon and used the edge of my compass as a ruler. I left it behind when the wind took the page.",
                clue:"Go south along Loop Road from Painted horizon. Check the pavement before the road bends away.",
                thanks:"I found the page in the back seat. Now I have the pair.",patch:"Bearing"),
            RangerCase(site:2,kind:8,place:"Foot of the climb",icon:"lantern.fill",
                title:"An early start",visitor:"Vera Choi",
                letter:"We left before the stars were gone. At the first rise we packed away the lantern. Or I thought we did.",
                clue:"Follow Loop Road northwest from Foot of the climb. Check the right side of the pavement.",
                thanks:"The little green light still works. That’s my favorite setting.",patch:"First light"),
            RangerCase(site:3,kind:0,place:"The high return",icon:"sun.max.fill",
                title:"In the wind",visitor:"Jo Bell",
                letter:"The wind caught my hat when we stopped to look southwest. It rolled down the road on its brim like a spare wheel.",
                clue:"Look southwest of The high return. Follow the right edge of the road toward the ranger window.",
                thanks:"I tied a knot in the strap this time.",patch:"Headwind"),
            RangerCase(site:4,kind:7,place:"North entrance",icon:"pencil.and.outline",
                title:"Counting bends",visitor:"Pia Nolan",
                letter:"We filled our book with tiny drawings of every bend from the volcano. I opened it to add the last one by the north gate.",
                clue:"Start at North entrance. Follow the pavement northeast, back toward the grasslands.",
                thanks:"You found all fifty pages. I’ll draw the next one for you.",patch:"Road atlas")],
        "GRCA":[
            RangerCase(site:0,kind:2,place:"Duck on a Rock",icon:"camera.fill",
                title:"A second opinion",visitor:"Finn Patel",
                letter:"My mom sees a duck. I see a very small dog. The picture that settles it is still on my red camera.",
                clue:"Check the pullout just south of the Duck on a Rock stop. Keep to the pavement.",
                thanks:"My brother says it’s a boot. We’re getting a print made.",patch:"Rock portrait"),
            RangerCase(site:1,kind:3,place:"High country",icon:"binoculars.fill",
                title:"Above the treetops",visitor:"Ari Santos",
                letter:"I followed a hawk across the road until it vanished into the sun. My binoculars were around my neck when we stopped in the forest.",
                clue:"Go east along Desert View Drive from High country. Search the edge on your right.",
                thanks:"I can see the whole ridge through these again.",patch:"Hawk watch"),
            RangerCase(site:2,kind:5,place:"Grandview turn",icon:"cup.and.saucer.fill",
                title:"Room for two",visitor:"Sal Kim",
                letter:"We were taking turns with a thermos when we turned toward Grandview. I put my mug on the roof. You can guess the rest.",
                clue:"Follow the spur northeast from Grandview turn. Look along the left edge of the road.",
                thanks:"One little dent. I think it holds exactly the same amount.",patch:"Rim enamel"),
            RangerCase(site:3,kind:9,place:"Moran Point",icon:"snowflake",
                title:"The other glove",visitor:"Ruth Bailey",
                letter:"I stuffed a glove into my knit cap while I sketched the far rim. The other glove is still in my pocket.",
                clue:"Walk southeast from the Moran Point stop along the paved loop, back toward the entrance.",
                thanks:"Two warm hands and warm ears. Thank you.",patch:"Double knit"),
            RangerCase(site:4,kind:11,place:"Desert View",icon:"teddybear.fill",
                title:"Tower keeper",visitor:"Luca and Dad",
                letter:"My bear wanted to see the tower. I gave him a ride on my shoulder from the parking loop. His scarf was gone before we got to the path and so was he.",
                clue:"Stay on the parking loop at Desert View. Look northeast of the stop, before the walking path.",
                thanks:"Dad tied his scarf back on. This time I’ll hold his paw.",patch:"Little keeper")],
        "BOQU":[
            RangerCase(site:0,kind:3,place:"River overlook",icon:"binoculars.fill",
                title:"A moving speck",visitor:"Nora Ives",
                letter:"We thought a black speck on the pale cliff was a hole until it spread its wings. I left my binoculars where I passed them to June.",
                clue:"Follow the spur toward the river. Look on the right, a little before the bluff.",
                thanks:"June saw it again on our way back. This time I had the first look.",patch:"Black wings"),
            RangerCase(site:1,kind:1,place:"Village overlook",icon:"waterbottle.fill",
                title:"The far windows",visitor:"Luis Reyes",
                letter:"My little brother was counting bright windows across the river. We lost count twice and came home a canteen short.",
                clue:"Walk back around the village loop. The blue canteen is on the inside edge.",
                thanks:"He wanted you to know he counted twelve.",patch:"Across the bend"),
            RangerCase(site:2,kind:6,place:"Canyon trailhead",icon:"safari.fill",
                title:"North of the gap",visitor:"Zoe Chen",
                letter:"I had a brass compass in my shirt pocket when I leaned down to lace a boot. There’s a long scratch across its lid.",
                clue:"Start on the trailhead loop. Search the right side beyond the path down to the river.",
                thanks:"That scratch points north if I hold it just right.",patch:"True north"),
            RangerCase(site:3,kind:2,place:"Canyon floor",icon:"camera.fill",
                title:"The second echo",visitor:"Ed Bell",
                letter:"My daughter took a picture of me shouting hello at the wall. I went back for one more echo and left our red camera.",
                clue:"Follow the canyon path down. Look on the left where the grade flattens beside the water.",
                thanks:"All the pictures came out, even the one of her boots.",patch:"Echo wall"),
            RangerCase(site:4,kind:10,place:"Rio Grande Village",icon:"fork.knife",
                title:"Peach season",visitor:"Inez Soto",
                letter:"The lunch tin has a painted peach on it. Someone told us to listen for owls. The tin was on my lap when we heard one.",
                clue:"Circle the village campground. Look near the right verge after the first bend.",
                thanks:"The lid still makes a wonderful little drum.",patch:"Peach moon")],
        "CHIS":[
            RangerCase(site:0,kind:0,place:"Oak woodland",icon:"sun.max.fill",
                title:"The first cool spot",visitor:"Mara Vidal",
                letter:"I hung my hat up as soon as we hit shade. I kept thinking how nice the wind felt, all the way into the basin.",
                clue:"Go uphill from Oak woodland. Look along the left shoulder under the trees.",
                thanks:"The hat has a leaf tucked in the brim. I’m keeping it.",patch:"Oak leaf"),
            RangerCase(site:1,kind:7,place:"Panther Pass",icon:"pencil.and.outline",
                title:"Rock castle",visitor:"Otto Lane",
                letter:"My sketchbook has six versions of Casa Grande. I finally got the shape of the top right, then shut the book and walked away.",
                clue:"Return from the pass toward the first hairpin. Look beside the shoulder nearest the rock.",
                thanks:"You found the one drawing I’d have missed.",patch:"Casa Grande"),
            RangerCase(site:2,kind:4,place:"Lower Basin",icon:"cloud.rain.fill",
                title:"A dry afternoon",visitor:"Hazel Nash",
                letter:"I put my rain pack down beside the lower road to look back at the pass. Then the sun came out and I forgot it.",
                clue:"Take the lower road downhill. Check the right edge just beyond the Lower Basin stop.",
                thanks:"It started raining as soon as I put it back on.",patch:"Basin shower"),
            RangerCase(site:3,kind:11,place:"Basin path",icon:"teddybear.fill",
                title:"A bear in the woods",visitor:"Leo, age six",
                letter:"Bea wanted to walk the little path by herself. She is brown and her sweater is green. I think she got tired.",
                clue:"Take the path from the basin toward the loop. Look just off the left edge.",
                thanks:"She told me she could see you coming the whole time.",patch:"Bea’s trail"),
            RangerCase(site:4,kind:5,place:"Window View",icon:"cup.and.saucer.fill",
                title:"The last sip",visitor:"Alice Talley",
                letter:"I drew the outline of the Window on my camp mug. I held it up against the gap and leaned over to show Dad.",
                clue:"Follow the short loop to Window View. The mug is near the right edge of the path.",
                thanks:"Dad says the mug has the better view at breakfast.",patch:"Window light")],
        "ROSS":[
            RangerCase(site:0,kind:3,place:"Sotol Vista",icon:"binoculars.fill",
                title:"A notch in the wall",visitor:"Tess Hall",
                letter:"I found the canyon in my binoculars. Then someone asked how far away it was and I put them down to read the sign.",
                clue:"Walk back along the western part of the Sotol loop. Check the edge nearest the view.",
                thanks:"Now my friend can see the notch too.",patch:"Far wall"),
            RangerCase(site:1,kind:7,place:"Tule Mountain",icon:"pencil.and.outline",
                title:"Two profiles",visitor:"Mina Cho",
                letter:"Kit Mountain is on the front of my page and Tule Mountain is on the back. I kept turning it over and dropped the whole book.",
                clue:"Continue around the loop from the Tule Mountain view. Search the left shoulder.",
                thanks:"I’ll have to find a longer sheet of paper.",patch:"Tule blue"),
            RangerCase(site:2,kind:8,place:"Double back",icon:"flashlight.on.fill",
                title:"Amber light",visitor:"Joanne Pike",
                letter:"Our lantern slipped out when we stopped just before the big downhill bend. It still had its amber light on.",
                clue:"Go downhill toward Double back. Look to the right just above the first sharp curve.",
                thanks:"It glows like a tiny sunset inside our tent.",patch:"Amber bend"),
            RangerCase(site:3,kind:1,place:"Burro Mesa",icon:"waterbottle.fill",
                title:"A cold drink",visitor:"Cal Smith",
                letter:"I set the blue canteen down to shake out my shoes at Burro Mesa. There was enough gravel to fill a cup.",
                clue:"Turn back along the spur from the pouroff. Check the edge of the road near the Burro Mesa stop.",
                thanks:"My brother saved me the last of the ice.",patch:"Mesa spring"),
            RangerCase(site:4,kind:0,place:"Mule Ears",icon:"sun.max.fill",
                title:"Two tall ears",visitor:"Penny James",
                letter:"My sun hat has two little dents in its crown. We stood on the loop lining them up with the peaks and a gust did the rest.",
                clue:"Follow the loop beyond the Mule Ears view. Look on the right for the brim.",
                thanks:"Both dents are still there.",patch:"Twin peaks")],
        "ELEN":[
            RangerCase(site:0,kind:7,place:"Dorgan–Sublett",icon:"pencil.and.outline",
                title:"Field lines",visitor:"Amado Ortiz",
                letter:"My notebook has a sketch of the old fields above the floodplain. I put it down to get the angle of the terraces.",
                clue:"Follow the Dorgan–Sublett path a few steps past the stop. Search the side of the trail facing the river.",
                thanks:"There’s space on the last page for a map of the way back.",patch:"Field lines"),
            RangerCase(site:1,kind:10,place:"River landing",icon:"fork.knife",
                title:"River lunch",visitor:"Mary West",
                letter:"I packed two sandwiches in a blue lunch tin. After we ate, I set the tin down beside the gravel road and took a walk.",
                clue:"From River landing head back up the short spur. Check the verge before you reach the through road.",
                thanks:"Now the tin holds our postcards.",patch:"Gravel bar"),
            RangerCase(site:2,kind:2,place:"Canyon overlook",icon:"camera.fill",
                title:"Rim light",visitor:"Talia Bell",
                letter:"The last bit of sun lit the top of the cliff like a match. My red camera was sitting beside me when the shadow reached the rim.",
                clue:"At the canyon overlook, follow the loop and search the left edge near the wall.",
                thanks:"The last frame was worth the wait.",patch:"Rim light"),
            RangerCase(site:3,kind:11,place:"Canyon trailhead",icon:"teddybear.fill",
                title:"Tiny ranger",visitor:"Milo, age eight",
                letter:"My bear has a little paper badge. He wanted to help at the window so I sat him down near the trail sign.",
                clue:"Follow the Santa Elena parking loop toward the river path. Look on the right before the turn.",
                thanks:"He says his first shift went very well.",patch:"Tiny ranger"),
            RangerCase(site:4,kind:5,place:"Terlingua Creek",icon:"cup.and.saucer.fill",
                title:"A line of green",visitor:"Beth Green",
                letter:"My camp mug was on the gravel when a leaf floated past. I followed it along the bank until it slipped into the shade.",
                clue:"Walk to the end of the path by Terlingua Creek. Check the left side near the gravel bar.",
                thanks:"I’m having my tea by the window and watching the trees.",patch:"Creek shade")],
        "AKAK":[
            RangerCase(site:0,kind:3,place:"Kahūnā Falls",icon:"binoculars.fill",
                title:"Two white threads",visitor:"Lani Kato",
                letter:"My nephew found the little waterfall first. We were passing the binoculars back and forth to see if the white line split in two. Now I have a case full of air.",
                clue:"From the Kahūnā deck, turn left on the main trail. Look along the outer edge before the bend.",
                thanks:"He counted three streams this morning. I’m outvoted.",patch:"Sharp eyes"),
            RangerCase(site:1,kind:4,place:"Fern bridge",icon:"cloud.rain.fill",
                title:"Rain on the boards",visitor:"Theo Cruz",
                letter:"I pulled my jacket out of the pack when the first drops hit the boards. By the time I had my sleeves on the rain was over. I left the rest of my gear behind.",
                clue:"Cross Fern bridge toward the falls and look along the left side at the far end.",
                thanks:"The jacket’s back in the pack. It’s raining again.",patch:"Fern frond"),
            RangerCase(site:2,kind:7,place:"Ginger bend",icon:"book.closed.fill",
                title:"One last red",visitor:"Iris Hall",
                letter:"I tried to mix the red of the ginger with the three pencils I had left. I remember closing the book when a big drop landed on the paper.",
                clue:"Look on the inside of Ginger bend before the last wooden crossing.",
                thanks:"The page dried with a perfect little sun in the corner.",patch:"Ginger bloom"),
            RangerCase(site:3,kind:5,place:"Honomū",icon:"cup.and.saucer.fill",
                title:"One for the hill",visitor:"Cal Moss",
                letter:"I set my mug down to help my brother strap his bag to the kart. We made it nearly to the top before he asked how the coffee was.",
                clue:"Start in Honomū and head uphill. Search the left edge after the first stretch.",
                thanks:"Cold. Still good.",patch:"Hill coffee"),
            RangerCase(site:4,kind:2,place:"Field bends",icon:"camera.fill",
                title:"An empty frame",visitor:"Rae Kim",
                letter:"I took a photo of the gap between two fields. Everyone wanted to know what was in the picture. If you find a little red camera, play the last frame full size.",
                clue:"At Field bends, follow the climbing road and check the right shoulder after the curve.",
                thanks:"See the one white bird? That’s what I was waiting for.",patch:"Field notes")],
        "HILO":[
            RangerCase(site:0,kind:0,place:"The seawall",icon:"sun.max.fill",
                title:"A strong gust",visitor:"Tess Lee",
                letter:"My hat rolled along the top of the seawall like a wheel. We followed it until a wave sprayed the road. Then I lost sight of it entirely.",
                clue:"Follow the seawall away from the gardens entrance. Look on the garden side of the road.",
                thanks:"There’s a salt line around the brim. It stays.",patch:"Sea breeze"),
            RangerCase(site:1,kind:7,place:"Liliʻuokalani Gardens",icon:"book.closed.fill",
                title:"A crooked bridge",visitor:"Evan Mori",
                letter:"I drew the bridge from the lawn. Then I turned my book upside down to draw the reflection. Somewhere between the two drawings I lost the whole pond.",
                clue:"Take the path into Liliʻuokalani Gardens. Look to the left as it curves around the lawn.",
                thanks:"The upside-down one came out straighter.",patch:"Two bridges"),
            RangerCase(site:2,kind:11,place:"Mokuʻola",icon:"heart.fill",
                title:"The smaller passenger",visitor:"Nora Kane",
                letter:"We counted everyone before we left Mokuʻola. My daughter says we missed the passenger with two round ears. He’s wearing a permanent smile.",
                clue:"Cross to Mokuʻola. Stay on the path a few steps beyond the bridge and look on the right.",
                thanks:"He has a seat of his own for the ride home.",patch:"Island bear"),
            RangerCase(site:3,kind:10,place:"Waiākea Peninsula",icon:"takeoutbag.and.cup.and.straw.fill",
                title:"Lunch for two",visitor:"Mika Soto",
                letter:"I had to choose between catching our paper napkins and holding onto lunch. I caught all three napkins. The tin must be near the waterfront.",
                clue:"Follow the peninsula road from the gardens toward the waterfront. Just before the Waiākea Peninsula start, check the right edge.",
                thanks:"Nothing came open. Lunch is saved.",patch:"Picnic"),
            RangerCase(site:4,kind:1,place:"Ice Pond turn",icon:"drop.fill",
                title:"Blue on blue",visitor:"Ari Paul",
                letter:"I’d been looking for my blue canteen in the water. My friend says I still had it when we started heading inland from Ice Pond.",
                clue:"After Ice Pond turn, follow the return inland. Check the left edge of the road beyond the bend.",
                thanks:"My friend tied a bright yellow ribbon round the handle.",patch:"Blue tide")],
        "HAVO":[
            RangerCase(site:0,kind:2,place:"Kīlauea Iki Overlook",icon:"camera.fill",
                title:"The tiny trail",visitor:"Ani Santos",
                letter:"I was showing everyone how small the path looks down on the crater floor. I laid the camera down so I could point with both hands.",
                clue:"Check the right side of the turnout just past Kīlauea Iki Overlook.",
                thanks:"We can even see our friends on the trail if we zoom all the way in.",patch:"Wide angle"),
            RangerCase(site:1,kind:6,place:"Kīlauea Overlook",icon:"safari.fill",
                title:"Which way is home",visitor:"Ben Quinn",
                letter:"At the overlook my sister and I tried to point straight back to Hilo. We put the compass between us to settle it. I forgot to pick it up.",
                clue:"Follow Crater Rim Trail west from Kīlauea Overlook. Check the rim side of the path just past the junction.",
                thanks:"She was closer by a hair. I owe her breakfast.",patch:"Rim compass"),
            RangerCase(site:2,kind:9,place:"Steam Vents",icon:"snowflake",
                title:"A warm patch",visitor:"Nell Chan",
                letter:"It was cold at the car. By the time we reached the steam I’d stuffed my cap in a pocket that turned out to have a hole.",
                clue:"Follow the short Steam Vents turnout. Look along the left side just before the marked start.",
                thanks:"I’ve stitched up that pocket and checked the other three.",patch:"Warm wool"),
            RangerCase(site:3,kind:1,place:"Crater floor",icon:"drop.fill",
                title:"Halfway across",visitor:"Sam Park",
                letter:"We stopped on the pale trail across the old lake. I took a drink and tried to count the cracks ahead. There’s a blue bottle missing from my bag now.",
                clue:"From Crater floor, follow the pale trail toward the switchbacks. Check the right edge of the tread.",
                thanks:"Still half full. I remembered the lid at least.",patch:"Lake crossing"),
            RangerCase(site:4,kind:4,place:"Devastation Trail",icon:"cloud.rain.fill",
                title:"A change in the wind",visitor:"Joy Harper",
                letter:"My daughter took her raincoat off halfway along the cinder path. I took my pack off to put it away. We walked on wearing one coat between us.",
                clue:"Head out on Devastation Trail. Search the left side of the path just beyond halfway.",
                thanks:"All our dry clothes are here. We can stay for the evening.",patch:"Cinder trail")],
        "COCR":[
            RangerCase(site:0,kind:3,place:"Puhimau Crater",icon:"binoculars.fill",
                title:"Beyond the grass",visitor:"Mo Chen",
                letter:"I set the binoculars on their case while I adjusted the strap. I came back to the car wearing the strap and carrying just the case.",
                clue:"Enter the Puhimau Crater pullout and look to the right, a little past the first view.",
                thanks:"The strap is attached at both ends now.",patch:"Crater eye"),
            RangerCase(site:1,kind:7,place:"Upper flows",icon:"book.closed.fill",
                title:"A line through the trees",visitor:"Ren Dunn",
                letter:"I used the edge of my sketchbook to line up the dark strip of lava with the trees. I left it open at the last drawing.",
                clue:"From Upper flows, take the turnout toward its return. Search the left shoulder before the junction.",
                thanks:"There’s a leaf pressed into the page. I think I’ll leave it there.",patch:"Dark seam"),
            RangerCase(site:2,kind:5,place:"Maunaulu",icon:"cup.and.saucer.fill",
                title:"A cup of quiet",visitor:"Uma Allen",
                letter:"I brought one enamel mug to share with my dad. We stayed out by the old flows until we heard the same bird sing twice. I thought he’d packed up.",
                clue:"Take the Maunaulu side road. Check the right verge about two hundred metres beyond the start.",
                thanks:"Dad says the next cup is on him.",patch:"Enamel sky"),
            RangerCase(site:3,kind:8,place:"Low switchback",icon:"flashlight.on.fill",
                title:"One loose buckle",visitor:"Robin Bell",
                letter:"My lantern came loose on the lower bend. I could hear it knocking against the side of the kart and then everything went quiet.",
                clue:"Go downhill from Low switchback. Look beside the right shoulder as the road opens out.",
                thanks:"The light works. I can see exactly which buckle I missed.",patch:"Low light"),
            RangerCase(site:4,kind:0,place:"End of the road",icon:"sun.max.fill",
                title:"The last mile",visitor:"Jo Reyes",
                letter:"The wind caught my sun hat before we reached the turnaround. I walked back with my eyes on the waves and went right past it.",
                clue:"Start at End of the road and head back inland. Look on your right before the road bends away from the coast.",
                thanks:"There’s a little salt on it. That’s the souvenir I wanted.",patch:"Ocean rim")],
        "SHEN":[
            RangerCase(site:0,kind:3,place:"Tunnel Overlook",icon:"binoculars.fill",
                title:"The first bird",visitor:"Isaac Reed",
                letter:"We came out of the dark and saw a hawk hanging still over the valley. My son saw it without the binoculars. I handed him the case and walked away without the glasses.",
                clue:"Come out of Marys Rock Tunnel heading south. Look along the outer edge of the first pullout.",
                thanks:"A red tail, just like he said. We checked again from the same wall.",patch:"Hawk watch"),
            RangerCase(site:1,kind:6,place:"Hazel Mountain",icon:"safari.fill",
                title:"A needle on granite",visitor:"Lou Navarro",
                letter:"I was trying to work out which way the road had turned. I put my compass on a piece of granite to steady it.",
                clue:"Look beside the open side of the Hazel Mountain pullout, about halfway along.",
                thanks:"I drew a little north arrow on the map this time.",patch:"Granite north"),
            RangerCase(site:2,kind:7,place:"Pinnacles",icon:"book.closed.fill",
                title:"Three shades of blue",visitor:"Etta Hall",
                letter:"I drew the closest ridge in ink and the farthest one in pencil. I went back to the car for my blue chalk. My book stayed behind.",
                clue:"Find the stone wall at Pinnacles. Walk toward the short end of the turnout and look down.",
                thanks:"There was just enough light left to finish the middle ridge.",patch:"Blue pencil"),
            RangerCase(site:3,kind:2,place:"Thorofare",icon:"camera.fill",
                title:"Old Rag in the corner",visitor:"Nico Park",
                letter:"I was framing a portrait with Old Rag over my sister’s shoulder. A gust took her hat and we both went running after it.",
                clue:"Stand at the Thorofare pullout. Search along the valley side just past the middle of the curve.",
                thanks:"In the last picture the hat is halfway out of the frame. We’re keeping it.",patch:"Old Rag"),
            RangerCase(site:4,kind:9,place:"Skyland",icon:"snowflake",
                title:"One more layer",visitor:"Florence Martin",
                letter:"My knit cap fell out when I shook the leaves off my blanket on the way down to Skyland. It’s exactly the wrong color to find in October.",
                clue:"Follow the descent south from Skyland and check the right shoulder after the turn.",
                thanks:"I stitched a bright blue loop into the top for next time.",patch:"First frost")],
        "ABBT":[
            RangerCase(site:0,kind:5,place:"Sharp Top view",icon:"cup.and.saucer.fill",
                title:"A second summit",visitor:"June Gardner",
                letter:"I sat with my coffee until the mountain showed up in the water. When I stood up I took the thermos and left the mug.",
                clue:"Stand at the Sharp Top view. Follow the shore clockwise and look on the lake side.",
                thanks:"The little chip in the rim still points right at the peak.",patch:"Morning glass"),
            RangerCase(site:1,kind:9,place:"Lodge plaza",icon:"snowflake",
                title:"Borrowed wool",visitor:"Eli Hunt",
                letter:"Dad lent me his cap for the walk in front of the lodge. I tucked it under my arm to count the windows.",
                clue:"Walk clockwise from Lodge plaza. Check the side of the path nearest the rooms.",
                thanks:"Dad already knew. He made me count the windows all over again.",patch:"Warm welcome"),
            RangerCase(site:2,kind:0,place:"Across the dam",icon:"sun.max.fill",
                title:"Headwind",visitor:"Priya Shah",
                letter:"It was so still by the trees that I forgot to tie the cord on my sun hat. Then we reached the open part of the dam.",
                clue:"Follow the pale gravel clockwise across the dam. Look on the inside of the curve.",
                thanks:"I found a little round stone caught in the brim.",patch:"Lake breeze"),
            RangerCase(site:3,kind:10,place:"Lodge entry",icon:"takeoutbag.and.cup.and.straw.fill",
                title:"Two sandwiches",visitor:"Frank and Rosa Bell",
                letter:"We split the last apple on the lane into the lodge and forgot the tin with tomorrow’s lunch.",
                clue:"Take the short lane in from the Parkway. Check the left edge before you reach the restaurant.",
                thanks:"Still two sandwiches. Someone saved us a very early breakfast run.",patch:"Picnic"),
            RangerCase(site:4,kind:8,place:"Johnson Farm",icon:"lightbulb.fill",
                title:"Before the underpass",visitor:"Mae Kim",
                letter:"I turned back for my brother at the start of the trail. The lantern was heavy and I set it down for just a second.",
                clue:"Start at Johnson Farm. Keep to the right on the early stretch of the path toward the underpass.",
                thanks:"The first moth found us before we made it out of the yard.",patch:"Porch light")],
        "LINN":[
            RangerCase(site:0,kind:2,place:"Rough Ridge",icon:"camera.fill",
                title:"One long exposure",visitor:"Gabe Lewis",
                letter:"I wanted one red streak of taillights along the Parkway. I packed the tripod and left the camera on the ground.",
                clue:"Leave the Parkway at Rough Ridge and look to the left on the way into the pullout.",
                thanks:"The streak bends right around the mountain.",patch:"Light trail"),
            RangerCase(site:1,kind:7,place:"Looking back",icon:"book.closed.fill",
                title:"A line in the trees",visitor:"Robin Ellis",
                letter:"I drew the road as a single pencil line. I stopped on the trail to compare the curve of the page to the curve below.",
                clue:"Follow the Tanawha Trail from Looking back. Search the right edge beyond the bend.",
                thanks:"That was the last blank page. I put the date beside the line.",patch:"Contour"),
            RangerCase(site:2,kind:4,place:"South approach",icon:"backpack.fill",
                title:"A break in the rain",visitor:"Akira Woods",
                letter:"I pulled my jacket out on the lane to the visitor center. By the time I had the hood up I’d forgotten the pack.",
                clue:"From South approach, look on the left side of the access lane before the ranger counter.",
                thanks:"The map inside stayed dry. The same can’t be said for my socks.",patch:"Sun shower"),
            RangerCase(site:3,kind:6,place:"Below the deck",icon:"safari.fill",
                title:"The road overhead",visitor:"Sal Flores",
                letter:"I tried to guess which way the cars were going by sound. I checked the compass on the lower trail and never picked it back up.",
                clue:"Stay below the viaduct. Follow the trail back from the deck and check the right side.",
                thanks:"I had it backwards. Those engines were heading south.",patch:"Bearing"),
            RangerCase(site:4,kind:3,place:"Beacon Heights",icon:"binoculars.fill",
                title:"Two small circles",visitor:"Valerie Dunn",
                letter:"My niece used my binoculars the wrong way around to make the trees smaller. We were laughing when we put them down.",
                clue:"Walk into the Beacon Heights turnout. Check the left edge of the short approach.",
                thanks:"She says the right way around works pretty well too.",patch:"Far sight")],
        "SMKY":[
            RangerCase(site:0,kind:11,place:"John Ownby Cabin",icon:"teddybear.fill",
                title:"A porch for Bear",visitor:"Milo, age six",
                letter:"I was counting the logs on the cabin and Bear was watching the trail. I got to twelve and lost my place. Then I lost Bear.",
                clue:"At the John Ownby Cabin bend, retrace the nature trail a few steps and look on the edge of the path.",
                thanks:"Bear got to twelve too. We’re starting over tomorrow.",patch:"Log cabin"),
            RangerCase(site:1,kind:1,place:"Falls junction",icon:"drop.fill",
                title:"A fork in the path",visitor:"Sam Green",
                letter:"We stopped to read the signs on the Cataract branch. I took a sip, pointed out the way back, and left my blue canteen.",
                clue:"Search the signed trail just before Falls junction. There’s no need to leave the path.",
                thanks:"I clipped it to the outside of my bag where it can make some noise.",patch:"Trail fork"),
            RangerCase(site:2,kind:4,place:"Grotto Falls",icon:"backpack.fill",
                title:"Behind the curtain",visitor:"Tess Lane",
                letter:"We stopped to listen to the falls from the rock shelf. I put my rain pack down under the overhang to hear the water better.",
                clue:"Follow Trillium Gap Trail along the shelf at Grotto Falls. Stay on the path behind the water.",
                thanks:"There’s a dry patch the shape of a leaf on the top.",patch:"Cascade"),
            RangerCase(site:3,kind:0,place:"John Oliver access",icon:"sun.max.fill",
                title:"Off the loop",visitor:"Avery Day",
                letter:"I took my hat off when the shade reached the cabin path. I have a picture of the kids under the trees and another of my empty hands.",
                clue:"Turn off the Cades Cove loop toward the John Oliver cabin. Look along the first part of the lane.",
                thanks:"Now the kids want matching hats.",patch:"Cove shade"),
            RangerCase(site:4,kind:5,place:"Cable Mill",icon:"cup.and.saucer.fill",
                title:"A cup of flour",visitor:"Bill Moss",
                letter:"We were arguing about how many cups a sack would hold. I held my mug up to make a point and put it down by the millrace.",
                clue:"Follow the footpath from Cable Mill toward the waterwheel. Look near the end of the path.",
                thanks:"We tried it at home. Sixteen of my mugs, filled to the lip.",patch:"Millrace")]
    ]
}
