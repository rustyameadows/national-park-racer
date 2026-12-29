import Foundation
import Observation
import SwiftUI

enum RoadAction: Equatable {
    case close, explore(String), race(String)
}

struct RoadCatalog: Decodable, Sendable {
    // The local book draws the same 754 × 486 sheets. Keep the two
    // caption lines and the hit rectangle with each stop's stable ID.
    struct Caption: Decodable, Sendable {
        let place, compact, title:String
        let x, y, width:Double
        var box:CGRect { CGRect(x:x,y:y,width:width,height:48) }
        // If the stop already spells out the park, give the second
        // line to the local landmark instead of repeating the park.
        func detail(for stop:String,short:Bool) -> String {
            let label=short ? compact : place
            guard let park=place.components(separatedBy:" · ").first,
                  stop==park || stop.hasPrefix(park+","),
                  let state=label.components(separatedBy:" · ").last else { return label }
            return title+" · "+state
        }
    }
    struct Stop: Decodable, Sendable {
        let id, name: String
        let race, explore: String?
        let caption:Caption
    }
    struct Trip: Decodable, Sendable {
        let id, name: String
        let stops: [Stop]
        var isComplete:Bool { stops.count==4 && stops.allSatisfy { $0.race != nil && $0.explore != nil } }
        // Course keys are four letters. Namespace the four-race clock and
        // include the lineup so that a changed itinerary gets its own best.
        func recordKey(split:Bool) -> String {
            let route=stops.compactMap(\.race).joined(separator:"-")
            return "trip/"+id+"/"+route+(split ? "/split":"/solo")
        }
    }
    struct Area: Decodable, Sendable {
        let id, name, stage: String
        let explore: String?
    }
    let version: Int
    let trips: [Trip]
    let areas: [Area]

    func tripName(explore code:String) -> String? {
        trips.first { trip in trip.stops.contains { $0.explore == code } }?.name
    }
}

// WGS84 anchors for the small-scale illustrations. These locate the named
// places, not the kart spawns. Only the game catalog can authorize a launch.
// Routes between numbered stops are itinerary lines, not navigable roads.
struct RoadLocation: Sendable {
    let lon, lat: Double
    init(_ lon: Double, _ lat: Double) { self.lon = lon; self.lat = lat }
}
struct RoadRegion: Sendable {
    let id, place, note: String
    let stops: [RoadLocation]
    init(_ id: String, _ place: String, _ note: String, _ points: [RoadLocation]) {
        self.id=id; self.place=place; self.note=note; self.stops=points
    }
    static let all: [RoadRegion] = [
        .init("mojave-madness","Mojave Desert · California",
              "From the granite of Hidden Valley to a volcanic cone, singing dunes and the painted hills of Death Valley.",
              [.init(-116.17,34.01),.init(-115.79,34.55),.init(-115.71,34.89),.init(-116.80,36.36)]),
        .init("california-dreamin","California coast",
              "Follow the Pacific south from the redwoods, past Point Sur’s lighthouse and on to the beaches of Malibu.",
              [.init(-124.02,41.30),.init(-123.81,39.31),.init(-121.90,36.31),.init(-118.93,34.045)]),
        .init("canyon-country","Southeastern Utah",
              "Look up at Cedar Mesa from the valley floor, then climb the switchbacks for a view of the road below.",
              [.init(-109.92693,37.17443),.init(-109.85091,37.31562),.init(-109.93749,37.27371),.init(-110.01382,37.58523)]),
        .init("grand-staircase","Southern Utah",
              "Cross the narrow ridge of the Hogback, slip between sandstone walls and descend the Waterpocket Fold.",
              [.init(-112.1661,37.6227),.init(-111.4153,37.8317),.init(-111.2758,37.8807),.init(-111.0255,37.8505)]),
        .init("pacific-passage","Washington",
              "Trace the saltwater passages of Whidbey Island. The ferry to Port Townsend comes before the Olympic rainforest.",
              [.init(-121.12,48.71),.init(-122.65,48.405),.init(-122.70,48.196),.init(-123.934,47.86)]),
        .init("blue-ridge-run","Virginia · North Carolina · Tennessee",
              "A fall drive above the morning fog, through the bends of Linn Cove and down into the Smokies.",
              [.init(-78.47,38.557),.init(-79.60,37.446),.init(-81.81,36.089),.init(-83.54,35.686)]),
        .init("island-time","Hawaiʻi Island",
              "Start in the spray of a rainforest waterfall. Climb from Hilo Bay to the volcano and follow the lava to the sea.",
              [.init(-155.153,19.85),.init(-155.08,19.735),.init(-155.26,19.421),.init(-155.09,19.296)]),
        .init("high-sierra","Sierra Nevada · California",
              "Trade the shade of the giant sequoias for the granite walls of Yosemite and the open sky at Tioga Pass.",
              [.init(-118.75,36.56),.init(-118.674,36.795),.init(-119.59,37.745),.init(-119.258,37.91)]),
        .init("grand-canyon-country","Northern Arizona",
              "Black lava, open grasslands and a final bend in the pines. Save the first glimpse of the canyon for the finish.",
              [.init(-111.51,35.172),.init(-111.5194,35.3626),.init(-111.3701,35.5202),.init(-111.9876,35.9976)]),
        .init("far-west-texas","Big Bend National Park · Texas",
              "Climb from the Rio Grande to the Chisos Basin, then follow the desert road toward Santa Elena at dusk.",
              [.init(-102.91,29.191),.init(-103.30,29.27),.init(-103.46,29.212),.init(-103.61,29.165)])
    ]
    static let courses: [String:RoadLocation] = [
        "SEQU":all[7].stops[0], "KICA":all[7].stops[1], "TIOG":all[7].stops[3],
        "DIAB":all[4].stops[0], "DECP":all[4].stops[1], "EBEY":all[4].stops[2],
        "JOTR":all[0].stops[0], "OLYM":all[4].stops[3], "YOSE":all[7].stops[2],
        "BRCA":all[3].stops[0], "GRSM":all[5].stops[3], "REDW":all[1].stops[0],
        "GOOS":all[2].stops[0], "VALL":all[2].stops[1], "MOKI":all[2].stops[2], "NABR":all[2].stops[3],
        "HOGB":all[3].stops[1], "LCYN":all[3].stops[2], "BURR":all[3].stops[3],
        "MEND":all[1].stops[1], "PSUR":all[1].stops[2], "LEOC":all[1].stops[3],
        "SUCR":all[8].stops[1], "YELL":.init(-110.435,44.625), "ROMO":.init(-105.648,40.312),
        "ACAD":.init(-68.18,44.334), "MORA":.init(-121.736,46.786), "WHSA":.init(-106.24,32.788),
        "LAVO":.init(-121.56,40.54),
        "SHEN":all[5].stops[0], "ABBT":all[5].stops[1], "LINN":all[5].stops[2],
        "AKAK":all[6].stops[0], "HILO":all[6].stops[1], "HAVO":all[6].stops[2], "COCR":all[6].stops[3],
        "WACA":all[8].stops[0], "WUPA":all[8].stops[2], "GRCA":all[8].stops[3],
        "BOQU":all[9].stops[0], "CHIS":all[9].stops[1], "ROSS":all[9].stops[2], "ELEN":all[9].stops[3],
        "AMBO":all[0].stops[1], "KELS":all[0].stops[2], "ARTD":all[0].stops[3]
    ]
    struct Area: Sendable {
        let location: RoadLocation
        let route: Int?
        let detail: String
    }
    static let areas: [String:Area] = [
        "joshua-tree":Area(location:all[0].stops[0],route:0,detail:"Drive the park roads, step out at Hidden Valley or fly above Skull Rock."),
        "southern-utah":Area(location:all[2].stops[2],route:2,detail:"Take the switchbacks down from Cedar Mesa or follow the red road around Castle Butte. Ten drives are open."),
        "yosemite":Area(location:all[7].stops[2],route:7,detail:"Walk Cook’s Meadow beneath Yosemite Valley’s granite walls."),
        "olympic":Area(location:all[4].stops[3],route:4,detail:"Wander the Hall of Mosses in the Hoh Rain Forest."),
        "yellowstone":Area(location:RoadLocation(-110.53,44.61),route:nil,detail:"A proposed geothermal tour. The Mud Volcano Trail race is open now."),
        "hawaii-volcanoes":Area(location:all[6].stops[2],route:6,detail:"Cross Kīlauea Iki on foot or take the road from the summit to the Pacific."),
        "big-bend":Area(location:all[9].stops[1],route:9,detail:"Take Panther Pass into the basin or follow the park roads from one canyon to the other.")
    ]
}

@MainActor @Observable final class RoadTrips {
    enum Section: Int, CaseIterable {
        case trips, races, explore
        var title: String { ["Road trips","Quick Race","Explore"][rawValue] }
    }
    struct Pin {
        let name, detail: String
        let point: RoadLocation
        let race, explore: String?
        let route: Int?
        var caption: RoadCatalog.Caption? = nil
        var playable: Bool { race != nil || explore != nil }
    }
    let catalog: RoadCatalog?
    private let surveyURL:URL?
    private(set) var survey:RoadSurvey?
    private(set) var surveyUnavailable=false
    func study(at i:Int) -> RoadStudy? {
        guard let route, let catalog, catalog.trips[route].stops.indices.contains(i), surveyURL != nil else { return nil }
        let stop=catalog.trips[route].stops[i]
        return RoadStudy(rawValue:stop.id)
    }
    private let pages: [[Pin]]
    private(set) var section = Section.trips
    private(set) var route: Int?
    private(set) var stop = 0
    var showingSources = false
    private var selections = [0,0,0]
    @ObservationIgnored var onAction: (RoadAction)->Void = { _ in }

    init(url: URL? = Bundle.main.url(forResource:"catalog",withExtension:"json"),
         surveyURL:URL? = Bundle.main.url(forResource:"MojaveSurveys",withExtension:"bin")) {
        self.surveyURL=surveyURL
        let courses = Course.all.compactMap { c -> Pin? in
            guard let point=RoadRegion.courses[c.code] else { return nil }
            return Pin(name:c.title,detail:c.trail,point:point,race:c.code,
                       explore:DesertDistrict.districts.first(where: { $0.courseCode==c.code })?.code
                          ?? (ExploreStop.all.contains(where: { $0.code==c.code }) ? c.code:nil),route:nil)
        }
        let decoded = url.flatMap { try? Data(contentsOf:$0) }.flatMap { try? JSONDecoder().decode(RoadCatalog.self,from:$0) }
        let known = Set(courses.compactMap(\.race))
        let playable = Set(courses.compactMap(\.explore)).union(["VOGS"])
        guard let data=decoded, data.version==1, data.trips.map(\.id)==RoadRegion.all.map(\.id),
              Set(data.areas.map(\.id)) == Set(RoadRegion.areas.keys), data.areas.count==7,
              Set(data.trips.flatMap(\.stops).map(\.id)).count==40, courses.count==Course.all.count,
              data.trips.allSatisfy({ $0.stops.count==4 }),
              data.trips.flatMap(\.stops).allSatisfy({ p in
                  (p.race.map(known.contains) ?? true) && (p.explore.map(playable.contains) ?? true)
              }), data.areas.allSatisfy({ $0.explore.map(playable.contains) ?? true })
        else { catalog=nil; pages=[[],courses,[]]; section = .races; return }
        catalog = data
        let trips = data.trips.enumerated().map { i,t in
            let points = RoadRegion.all[i].stops
            let center = RoadLocation(points.map(\.lon).reduce(0,+)/4,points.map(\.lat).reduce(0,+)/4)
            return Pin(name:t.name,detail:RoadRegion.all[i].place,point:center,race:nil,explore:nil,route:i)
        }
        let areas = data.areas.map { a -> Pin in
            let place = RoadRegion.areas[a.id]!
            let status = ["park":"Full park","zone":"Playable zone","development":"In development",
                          "proposal":"Proposed","contender":"Contender"][a.stage] ?? "Proposed"
            return Pin(name:a.name,detail:a.explore=="CHIS" ? "Chisos Basin  ·  Texas":status,point:place.location,race:a.id=="yellowstone" ? "YELL":(a.explore=="HAVO" || a.explore=="CHIS" ? a.explore:nil),
                       explore:a.explore,route:place.route)
        }
        let deserts=DesertDistrict.all.compactMap { d -> Pin? in
            guard d.hasStage,let point=RoadRegion.courses[d.code] else { return nil }
            return Pin(name:d.name,detail:d.park,point:point,race:d.code,explore:d.code,route:0)
        }
        let mountains=DesertDistrict.blueRidge.enumerated().map { i,d in
            Pin(name:d.name,detail:d.park,point:RoadRegion.all[5].stops[i],
                race:d.courseCode,explore:d.code,route:5)
        }
        // Keep previously saved Explore indices. The existing volcanoes area opens at the summit.
        let islands=DesertDistrict.islandTime.enumerated().compactMap { i,d -> Pin? in
            guard !areas.contains(where:{ $0.explore == d.code }) else { return nil }
            return Pin(name:d.name,detail:d.park,point:RoadRegion.all[6].stops[i],
                race:d.code,explore:d.code,route:6)
        }
        let texas=DesertDistrict.bigBend.enumerated().compactMap { i,d -> Pin? in
            guard !areas.contains(where:{ $0.explore==d.code }) else { return nil }
            return Pin(name:d.name,detail:d.park,point:RoadRegion.all[9].stops[i],
                race:d.code,explore:d.code,route:9)
        }
        let arizona=DesertDistrict.grandCanyon.enumerated().map { i,d in
            Pin(name:d.name,detail:d.park+"  ·  Arizona",point:RoadRegion.all[8].stops[i],
                race:d.courseCode,explore:d.code,route:8)
        }
        let pacific=DesertDistrict.california.enumerated().map { i,d in
            Pin(name:d.name,detail:d.park+"  ·  California",point:RoadRegion.all[1].stops[i],
                race:d.courseCode,explore:d.code,route:1)
        }
        let staircase=DesertDistrict.staircase.enumerated().map { i,d in
            Pin(name:d.name,detail:d.park+"  ·  Utah",point:RoadRegion.all[3].stops[i],
                race:d.courseCode,explore:d.code,route:3)
        }
        let country=DesertDistrict.canyonCountry.enumerated().map { i,d in
            Pin(name:d.name,detail:d.park+"  ·  Utah",point:RoadRegion.all[2].stops[i],
                race:d.courseCode,explore:d.code,route:2)
        }
        let washington=DesertDistrict.passage.enumerated().map { i,d in
            Pin(name:d.name,detail:d.park+"  ·  Washington",point:RoadRegion.all[4].stops[i],
                race:d.courseCode,explore:d.code,route:4)
        }
        let sierra=DesertDistrict.highSierra.enumerated().map { i,d in
            Pin(name:d.name,detail:d.park+"  ·  California",point:RoadRegion.all[7].stops[i<2 ? i:3],
                race:d.courseCode,explore:d.code,route:7)
        }
        let inland=areas+deserts+mountains+islands
        pages=[trips,courses,inland+texas+arizona+pacific+staircase+country+washington+sierra]
    }
    /// A new start and timing grid at each destination. The catalog owns
    /// the sequence and the link between existing laps and separate Explore districts.
    func series(race:String?=nil,explore:String?=nil) -> RoadCatalog.Trip? {
        catalog?.trips.first { trip in
            trip.isComplete &&
            trip.stops.contains { (race != nil && $0.race==race) || (explore != nil && $0.explore==explore) }
        }
    }
    func tripFinish(_ code:String) -> (next:Int?, explore:String?) {
        guard let stops=series(race:code)?.stops,
              let i=stops.firstIndex(where:{ $0.race==code }) else { return (nil,nil) }
        let next=stops.dropFirst(i+1).first?.race.flatMap { id in Course.all.firstIndex { $0.code==id } }
        return (next,stops[i].explore)
    }

    var index: Int { route == nil ? selections[section.rawValue]:stop }
    var pins: [Pin] {
        guard let route, let catalog else { return pages[section.rawValue] }
        return catalog.trips[route].stops.enumerated().map { i,s in
            let race=s.race, explore=s.explore
            let detail = race.flatMap { c in Course.all.first { $0.code==c }?.trail } ?? (s.explore == "VOGS" ? "Cedar Mesa  ·  Explore":"Proposed stop")
            return Pin(name:s.name,detail:detail,point:RoadRegion.all[route].stops[i],race:race,explore:explore,route:nil,caption:s.caption)
        }
    }
    var selected: Pin { pins[index] }
    var tripTitle: String? { route.flatMap { catalog?.trips[$0].name } }
    // Budget the column below the header in logical points. Preserve row
    // size as new parks arrive, keeping the selected map pin on screen.
    var directoryRange:Range<Int> {
        let limit = route != nil ? 4:section == .explore ? 14:section == .races ? 19:10
        let length=min(limit,pins.count)
        let start=max(0,min(index-length/2,pins.count-length))
        return start..<(start+length)
    }
    var utahStart: Int {
        guard let route, let catalog, catalog.trips[route].stops[stop].explore == "VOGS",
              catalog.trips[route].stops[stop].id == "valley-of-the-gods" else { return 0 }
        return 1
    }
    var primary: String {
        if route != nil {
            if study(at:stop) != nil { return "Terrain map" }
            if selected.race != nil { return "Quick Race" }
            if selected.explore != nil { return "Explore" }
            return stop==3 ? "Back to map":"Next stop"
        }
        if section == .trips { return "See itinerary" }
        if section == .explore, selected.explore != nil { return "Explore" }
        if selected.race != nil { return "Quick Race" }
        return "Preview route"
    }
    func reset() { survey=nil; surveyUnavailable=false; showingSources=false; section = catalog == nil ? .races:.trips; selections=[0,0,0]; route=nil; stop=0 }
    func open(_ page:Section) {
        guard !pages[page.rawValue].isEmpty else { return }
        survey=nil
        surveyUnavailable=false
        section=page; route=nil; stop=0
    }
    func select(_ i:Int) {
        guard pins.indices.contains(i) else { return }
        surveyUnavailable=false
        if route != nil { stop=i } else { selections[section.rawValue]=i }
    }
    func scroll(_ delta:Double) {
        guard !showingSources, delta != 0 else { return }
        if let survey { survey.seek(survey.fraction + (delta>0 ? -0.01:0.01)) }
        else { step(delta>0 ? -1:1) }
    }
    func step(_ d:Int) {
        let n=pins.count
        guard n>0 else { return }
        select((index+d%n+n)%n)
    }
    func openTrip(_ i:Int) {
        guard let catalog, catalog.trips.indices.contains(i) else { return }
        survey=nil
        surveyUnavailable=false
        route=i; stop=0
        if section == .trips { selections[0]=i }
    }
    func back() {
        if survey != nil { survey=nil; return }
        surveyUnavailable=false
        if route != nil { route=nil; stop=0 }
        else { onAction(.close) }
    }
    func activate() {
        let p = selected
        if route != nil {
            if let study = study(at:stop) {
                do { survey=RoadSurvey(try RoadTerrain(study,url:surveyURL)) }
                catch { surveyUnavailable=true }
            } else if let code=p.race { onAction(.race(code)) }
            else if let code=p.explore { onAction(.explore(code)) }
            else if stop==3 { back() }
            else { step(1) }
        } else if section == .explore, let code=p.explore { onAction(.explore(code)) }
        else if let i=p.route { openTrip(i) }
        else if let code=p.race { onAction(.race(code)) }
    }
    func pick(_ i:Int) {
        guard pins.indices.contains(i) else { return }
        if i == index { activate() } else { select(i) }
    }
    func input(_ key:PadKey) {
        if showingSources {
            if [.accept,.menu,.map,.back,.rt,.lt].contains(key) { showingSources=false }
            return
        }
        if let survey {
            switch key {
            case .map,.back,.menu: back()
            case .rt,.lt: showingSources=true
            default: survey.input(key)
            }
            return
        }
        switch key {
        case .rt,.lt: showingSources=true
        case .map,.back: back()
        case .menu,.accept: activate()
        case .up,.down: step(key == .up ? -1:1)
        case .left,.right:
            let d = key == .left ? -1:1
            if let route { openTrip((route+10+d)%10) }
            else { open(Section(rawValue:(section.rawValue+3+d)%3)!) }
        case .lb,.rb: open(Section(rawValue:(section.rawValue+(key == .lb ? 2:1))%3)!)
        case .west: if let c=selected.race { onAction(.race(c)) }
        case .north: if let c=selected.explore { onAction(.explore(c)) }
        case .r3: reset()
        default: break
        }
    }
}

let rtInk = Color(red:0.024,green:0.147,blue:0.14)
let rtPine = Color(red:0.047,green:0.229,blue:0.201)
let rtNight = Color(red:0.018,green:0.111,blue:0.108)
let rtCream = Color(red:1,green:0.975,blue:0.873)
let rtGold = Color(red:1,green:0.77,blue:0.191)
let rtMint = Color(red:0.57,green:0.88,blue:0.73)
func rtFace(_ n:Double)->Font { .custom("Lato-Black",fixedSize:n) }
func rtTitle(_ n:Double)->Font { .custom("Lato-HeavyItalic",fixedSize:n) }

struct RoadTripsView: View {
    let state:Dashboard
    let trips:RoadTrips
    let thumbnail:@MainActor (String)->Image
    private var route:Int? { trips.route }
    private var pins:[RoadTrips.Pin] { trips.pins }
    private var current:RoadTrips.Pin { trips.selected }
    private var art:Int {
        if let i=route ?? current.route { return i }
        let code=current.race ?? current.explore ?? ""
        return ["SEQU":7,"KICA":7,"TIOG":7,"DIAB":4,"DECP":4,"EBEY":4,"GOOS":2,"VALL":2,"MOKI":2,"NABR":2,"VOGS":2,"JOTR":0,"OLYM":4,"YOSE":7,"BRCA":3,"AMPH":3,"HOGB":3,"LCYN":3,"BURR":3,"GRSM":5,"SHEN":5,"ABBT":5,"LINN":5,"MORA":4,
                "AKAK":6,"HILO":6,"HAVO":6,"COCR":6,"BOQU":9,"CHIS":9,"ROSS":9,"ELEN":9,
                "WACA":8,"BONI":8,"WUPA":8,"GRCA":8,"REDW":1,"BALD":1,"MEND":1,"PSUR":1,"LEOC":1,"ACAD":4,"WHSA":9,"SUCR":8,"ROMO":7,"LAVO":7,"YELL":7][code] ?? 0
    }
    private var heading:String {
        if let route { return trips.catalog!.trips[route].name }
        return ["Road trips","Quick Race","Explore"][trips.section.rawValue]
    }
    private var field:String {
        if let route { return "ROUTE "+String(format:"%02d",route+1)+"    /    "+RoadRegion.all[route].place.uppercased() }
        return "PARKBOUND    /    UNITED STATES"
    }
    private var count:String {
        if route != nil { return "Four stops in order" }
        switch trips.section {
        case .trips: return "\(pins.count) road trips"
        case .races:
            let stages=Course.all.filter(\.isStage).count
            return "\(Course.all.count-stages) circuits · \(stages) stages"
        case .explore: return "Explore areas"
        }
    }
    private var subtitle:String {
        if trips.surveyUnavailable { return "Terrain map unavailable" }
        if route != nil { return current.playable ? current.detail:"Proposed stop  ·  Preview only" }
        switch trips.section {
        case .trips:
            let stops=trips.catalog!.trips[trips.index].stops
            let n=stops.filter { $0.race != nil }.count
            return current.detail+"  ·  "+(n==0 ? "Preview only":n==1 ? "1 race available":"\(n) races available")
        case .races: return current.detail
        case .explore: return current.detail+(current.race=="YELL" ? "   ·   Race available":"")
        }
    }
    var body: some View {
        GeometryReader { geo in
            let factor=min(geo.size.width/1220,geo.size.height/786)
            ZStack {
                LinearGradient(colors:[rtInk,rtNight],startPoint:.topLeading,endPoint:.bottomTrailing)
                if let survey=trips.survey {
                    RoadSurveyView(survey:survey,state:state,tripName:trips.tripTitle ?? current.name,back:trips.back).id(ObjectIdentifier(survey))
                } else if !pins.isEmpty {
                    VStack(spacing:17) {
                        header.frame(height:74)
                        HStack(alignment:.top,spacing:20) {
                            VStack(spacing:12) {
                                RoadMap(trips:trips)
                                selection
                            }.frame(width:754)
                            directory.frame(width:378,height:614)
                        }
                        foot.frame(height:30)
                    }.frame(width:1152,height:752).scaleEffect(factor)
                } else {
                    Button("Return to desk") { trips.onAction(.close) }
                }
                if trips.showingSources {
                    Color.black.opacity(0.68).onTapGesture { trips.showingSources=false }
                    mapSources.scaleEffect(factor)
                }
            }.frame(width:geo.size.width,height:geo.size.height)
        }.foregroundStyle(rtCream).buttonStyle(.plain)
    }
    private var header:some View {
        HStack(spacing:16) {
            VStack(alignment:.leading,spacing:1) {
                Text(field).font(rtFace(14)).tracking(1.45).foregroundStyle(rtGold).lineLimit(1).minimumScaleFactor(0.65)
                Text(heading).font(rtTitle(45)).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength:5)
            HStack(spacing:4) {
                ForEach(RoadTrips.Section.allCases,id:\.rawValue) { page in
                    let active=trips.section == page
                    Button { trips.open(page) } label: {
                        Text(page.title).font(rtFace(18)).frame(minWidth:105,minHeight:43).padding(.horizontal,11)
                            .foregroundStyle(active ? rtNight:rtCream)
                            .background(active ? rtGold:.clear,in:Capsule())
                    }.disabled(trips.catalog == nil && page != .races)
                }
            }.padding(5).background(rtPine,in:Capsule())
            Button { trips.back() } label: {
                Image(systemName:route == nil ? "xmark":"arrow.uturn.backward")
                    .font(.system(size:20,weight:.black)).frame(width:49,height:49).background(rtPine,in:Circle())
            }.accessibilityLabel(route == nil ? "Close map":"National map")
        }
    }
    private var directory: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(count).font(rtTitle(25)).lineLimit(1)
                Spacer()
                if route != nil {
                    Button { trips.back() } label: { Label(trips.section == .explore ? "All areas":"All trips",systemImage:"map.fill").font(rtFace(14)).foregroundStyle(rtMint) }
                } else {
                    Text(String(format:"%02d / %02d",trips.index+1,pins.count)).font(rtFace(14)).monospacedDigit().foregroundStyle(rtMint)
                }
            }.padding(.bottom,2)
            if let route {
                Text(RoadRegion.all[route].note).font(rtFace(16)).lineSpacing(3).foregroundStyle(rtCream.opacity(0.9))
                    .fixedSize(horizontal:false,vertical:true).padding(.bottom,5)
            }
            let rows = pins
            VStack(spacing:route != nil ? 8:trips.section == .races ? 2:trips.section == .explore ? 3:6) {
                ForEach(trips.directoryRange,id:\.self) { i in
                    row(rows[i],i)
                }
            }
            if route != nil || trips.section != .races { Spacer(minLength:0) }
            if route != nil { regionalNote }
            else if trips.section == .explore {
                let area = trips.catalog?.areas.dropFirst(trips.index).first
                Text(area.flatMap { RoadRegion.areas[$0.id]?.detail } ?? ExploreStop.all.first { $0.code == current.explore }?.note ?? current.detail).font(rtFace(16)).foregroundStyle(rtCream.opacity(0.91))
                    .lineSpacing(3).lineLimit(3).minimumScaleFactor(0.84)
            } else if trips.section == .trips {
                HStack(spacing:7) {
                    Image(systemName:"flag.checkered")
                    Text("Includes a playable race").font(rtFace(15))
                }.foregroundStyle(rtMint).padding(.leading,3)
            }
        }.padding(17).frame(width:378,height:614,alignment:.topLeading)
            .background(rtPine.opacity(0.91),in:RoundedRectangle(cornerRadius:19))
    }
    private func storedTime(_ trip:RoadCatalog.Trip,split:Bool) -> Double? {
        guard trip.isComplete,let t=state.trip.best[trip.recordKey(split:split)],
              t.isFinite,t>0,t<86400 else { return nil }
        return t
    }
    @ViewBuilder private var regionalNote: some View {
        let journey=route.flatMap { trips.catalog?.trips[$0] }
        let solo=journey.flatMap { storedTime($0,split:false) }
        let split=journey.flatMap { storedTime($0,split:true) }
        VStack(alignment:.leading,spacing:7) {
            if solo != nil || split != nil {
                Label("Full trip bests",systemImage:"stopwatch.fill")
                    .font(rtTitle(21)).foregroundStyle(rtGold)
                HStack(spacing:16) {
                    if let solo { bestTime("Solo",solo) }
                    if let split { bestTime("Split screen",split) }
                }
            } else {
                let n=pins.filter(\.playable).count
                Text(n==0 ? "Route preview":"\(n) of 4 stops playable").font(rtTitle(21)).foregroundStyle(rtGold)
                Text(trips.study(at:1)?.ridge == true ? "Four local races. Travel between stops is untimed. Rotate each terrain map or choose Explore to start on a trail." :
                     trips.study(at:1) != nil ? "Start at Hidden Valley. Choose Next at each finish to carry your time to Death Valley." :
                    n==0 ? "All four stops are proposals. Browse the itinerary or find a course in Quick Race.":
                    "Play an available stop on its own. The full four-race cup is still a proposal.")
                    .font(rtFace(15)).foregroundStyle(rtCream.opacity(0.89)).fixedSize(horizontal:false,vertical:true)
            }
        }.padding(13).frame(maxWidth:.infinity,alignment:.leading).background(rtNight.opacity(0.62),in:RoundedRectangle(cornerRadius:13))
    }
    private func bestTime(_ label:String,_ time:Double) -> some View {
        VStack(alignment:.leading,spacing:2) {
            Text(label).font(rtFace(14)).foregroundStyle(rtMint)
            Text(raceTime(time)).font(rtTitle(23)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.77)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func row(_ p:RoadTrips.Pin,_ i:Int)->some View {
        let active=trips.index==i
        let compact=route == nil && trips.section == .races
        let area=route == nil && trips.section == .explore
        let height:Double = route != nil ? 72:area ? 31:compact ? 26:44
        let flag = route == nil && trips.section == .trips && trips.catalog?.trips[i].stops.contains(where:{$0.race != nil})==true
        return Button { trips.select(i) } label: {
            HStack(spacing:10) {
                Text(String(format:"%02d",i+1)).font(rtFace(14)).monospacedDigit().frame(width:32,height:25)
                    .foregroundStyle(active ? rtGold:rtMint).background(rtInk,in:Capsule())
                VStack(alignment:.leading,spacing:3) {
                    Text(p.name).font(rtFace(compact ? 16:17)).lineLimit(route != nil ? 2:1)
                        .minimumScaleFactor(0.79).multilineTextAlignment(.leading)
                    if route != nil {
                        if let caption=p.caption, p.race != nil && p.explore != nil {
                            ViewThatFits(in:.horizontal) {
                                Text(caption.detail(for:p.name,short:false)).fixedSize()
                                Text(caption.detail(for:p.name,short:true)).lineLimit(1).minimumScaleFactor(0.85)
                            }.font(rtFace(13)).foregroundStyle(active ? rtInk:rtMint)
                        } else {
                            Text(p.playable ? (p.race == nil ? "Explore":p.explore == nil ? "Quick Race":"Quick Race   ·   Explore"):trips.study(at:i) != nil ? "Terrain preview":"Proposed")
                                .font(rtFace(13)).foregroundStyle(active ? rtInk:p.playable ? rtMint:rtCream.opacity(0.74)).lineLimit(1)
                        }
                    }
                }
                Spacer(minLength:1)
                if area && p.explore == nil {
                    Text(p.detail).font(rtFace(13)).lineLimit(1)
                        .foregroundStyle(active ? rtInk:rtCream.opacity(0.78))
                }
                if flag || (route != nil && p.race != nil) {
                    Image(systemName:"flag.checkered").font(.system(size:15,weight:.bold))
                } else if (area || compact || route != nil) && p.explore != nil {
                    Image(systemName:"figure.hiking").font(.system(size:16,weight:.bold))
                } else if trips.study(at:i) != nil {
                    Image(systemName:"mountain.2.fill").foregroundStyle(active ? rtInk:rtMint)
                } else if active { Image(systemName:"chevron.right").font(.system(size:13,weight:.heavy)) }
            }.padding(.horizontal,10).frame(height:height).frame(maxWidth:.infinity)
                .foregroundStyle(active ? rtNight:rtCream)
                .background(active ? rtGold:rtNight.opacity(0.49),in:RoundedRectangle(cornerRadius:10)).contentShape(Rectangle())
        }.accessibilityLabel(p.name+(p.caption.map { ", "+$0.place } ?? "")+(p.playable ? ", playable":""))
    }
    private var selection: some View {
        HStack(spacing:16) {
            Group {
                if let code=current.explore ?? current.race,DesertDistrict.find(code)?.usesSparseRelief==true {
                    thumbnail(code+".webp").resizable().scaledToFill()
                } else {
                    RoadPrint(region:art)
                }
            }.frame(width:190,height:116).clipped()
            VStack(alignment:.leading,spacing:6) {
                Text(current.name).font(rtTitle(25)).lineLimit(2).minimumScaleFactor(0.78)
                Text(subtitle).font(rtFace(15)).foregroundStyle(rtMint).lineLimit(2).minimumScaleFactor(0.78)
            }.frame(maxWidth:.infinity,alignment:.leading)
            VStack(spacing:6) {
                Button { trips.activate() } label: {
                    HStack(spacing:7) {
                        Text(state.ok).font(rtFace(13))
                        Text(trips.primary).font(rtFace(16))
                    }.lineLimit(1).minimumScaleFactor(0.78).frame(width:170,height:39)
                        .foregroundStyle(rtNight).background(rtGold,in:Capsule())
                }
                if trips.study(at:trips.index) != nil {
                    Button { trips.input(.west) } label: {
                        Text((state.pad ? state.padKind.west:"X")+"   Quick Race").font(rtFace(15)).frame(width:170,height:27)
                            .background(rtPine,in:Capsule())
                    }
                }
                if current.explore != nil && (trips.section != .explore || route != nil) {
                    Button { trips.input(.north) } label: {
                        Text((state.pad ? state.padKind.north:"Y")+"   Explore").font(rtFace(15)).frame(width:170,height:27)
                            .background(rtPine,in:Capsule())
                    }
                }
            }.padding(.trailing,15)
        }.frame(width:754,height:116).background(rtInk).clipShape(RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(rtCream.opacity(0.11),lineWidth:1))
    }
    private var mapSources:some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Map sources").font(rtTitle(34)).foregroundStyle(rtGold)
                Spacer()
                Button { trips.showingSources=false } label: {
                    Text(state.back+"    Done").font(rtFace(17)).padding(.horizontal,18).padding(.vertical,10)
                        .foregroundStyle(rtNight).background(rtGold,in:Capsule())
                }
            }
            Text("Itineraries show stop order. Pin locations are approximate and lines do not follow actual roads.").font(rtFace(18))
            Text("Local park maps  ·  USGS 3DEP and NHD, NPS, NOAA, USDA NAIP, FHWA, UGRC SGID (data modified, CC BY 4.0), Caltrans, California State Parks, State of Hawaiʻi and Parkbound field studies. Contains modified Copernicus Sentinel data (2025, 2026). Exaggerated relief for play only.").font(rtFace(16)).fixedSize(horizontal:false,vertical:true)
            Text("Regional relief  ·  Mapzen Terrain Tiles").font(rtFace(19)).foregroundStyle(rtMint)
            Text("United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey. Global ETOPO1 terrain data from the U.S. National Oceanic and Atmospheric Administration. Canada terrain data contains information licensed under the Open Government Licence – Canada. Mexico terrain data source: INEGI, Continental relief, 2016. Parkbound sampled and shaded the elevation data.")
                .font(.system(size:16)).fixedSize(horizontal:false,vertical:true)
            Text("State boundaries  ·  U.S. Census Bureau, 2017  /  us-atlas 3.0.1").font(rtFace(19)).foregroundStyle(rtMint)
            Text("""
            Copyright 2013-2019 Michael Bostock

            Permission to use, copy, modify, and/or distribute this software for any purpose
            with or without fee is hereby granted, provided that the above copyright notice
            and this permission notice appear in all copies.

            THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES WITH
            REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND
            FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT,
            INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS
            OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER
            TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF
            THIS SOFTWARE.
            """).font(.system(size:14)).fixedSize(horizontal:false,vertical:true)
        }.padding(32).frame(width:780,alignment:.leading).background(rtPine,in:RoundedRectangle(cornerRadius:19))
    }
    private var foot:some View {
        HStack(spacing:27) {
            Text("↑ ↓   Select")
            Text("← →   "+(route == nil ? "Pages":"Trips"))
            Text((state.pad ? state.padKind.leftShoulder+" / "+state.padKind.shoulder:"Q / E")+"   Pages")
            if current.race != nil { Text((state.pad ? state.padKind.west:"X")+"   Quick Race") }
            Spacer()
            Button { trips.showingSources=true } label: {
                Label("Map sources",systemImage:"info.circle").foregroundStyle(rtMint)
            }
            Button { trips.back() } label: {
                Text(state.back+"   "+(route == nil ? "Back":"National map")).foregroundStyle(rtMint)
            }
        }.font(rtFace(16))
    }
}
