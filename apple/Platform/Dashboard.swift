import SwiftUI
import Observation

struct Course: Sendable {
    let code, title, region, trail: String
    init(_ code: String, _ title: String, _ region: String, _ trail: String) {
        self.code = code; self.title = title; self.region = region; self.trail = trail
    }
    var isStage:Bool { DesertDistrict.find(code)?.hasStage == true }
    var photo:String { code+(DesertDistrict.find(code) != nil ? ".webp":".jpg") }
    static let columns=5, rows=3
    // Append new entries to preserve the saved index of every circuit.
    static let all = [
        Course("JOTR","Joshua Tree","California","Hidden Valley"),
        Course("OLYM","Olympic","Washington","Hall of Mosses"),
        Course("YOSE","Yosemite","California","Cook’s Meadow Loop"),
        Course("BRCA","Bryce Canyon","Utah","Navajo Loop"),
        Course("ROMO","Rocky Mountain","Colorado","Bear Lake Loop"),
        Course("WHSA","White Sands","New Mexico","Dune Life Nature Trail"),
        Course("GRSM","Great Smoky Mountains","Tennessee","Fighting Creek Nature Trail"),
        Course("YELL","Yellowstone","Wyoming","Mud Volcano Trail"),
        Course("ACAD","Acadia","Maine","Great Head Trail"),
        Course("REDW","Redwood","California","Lady Bird Johnson Grove"),
        Course("MORA","Mount Rainier","Washington","Nisqually Vista"),
        Course("LAVO","Lassen Volcanic","California","Lily Pond & Reflection Lake"),
        Course("SUCR","Sunset Crater Volcano","Arizona","Lava Flow Trail"),
        Course("AMBO","The Crater","California","Amboy Crater  ·  2.69 mi"),
        Course("KELS","The Dunes","California","Kelso Dunes  ·  2.02 mi"),
        Course("ARTD","Artists Drive","California","Death Valley  ·  8.75 mi"),
        Course("SHEN","Skyline Drive","Virginia","Marys Rock Tunnel  ·  4.21 mi"),
        Course("ABBT","Peaks of Otter","Virginia","Abbott Lake  ·  0.91 mi per lap"),
        Course("LINN","Linn Cove","North Carolina","Linn Cove Viaduct  ·  2.33 mi"),
        Course("AKAK","ʻAkaka Falls","Hawaiʻi","Rainforest loop  ·  0.44 mi per lap"),
        Course("HILO","Hilo Bay","Hawaiʻi","Liliʻuokalani Gardens  ·  0.65 mi per lap"),
        Course("HAVO","Hawaiʻi Volcanoes","Hawaiʻi","Crater Rim Drive  ·  5.42 mi"),
        Course("COCR","Chain of Craters Road","Hawaiʻi","Hōlei Pali  ·  9.08 mi"),
        Course("BOQU","Boquillas Canyon","Texas","Big Bend  ·  Canyon road  ·  3.42 mi"),
        Course("CHIS","Chisos Basin","Texas","Big Bend  ·  Panther Pass  ·  3.90 mi"),
        Course("ROSS","Ross Maxwell Scenic Drive","Texas","Big Bend  ·  Sotol descent  ·  4.86 mi"),
        Course("ELEN","Santa Elena Canyon","Texas","Big Bend  ·  River bends  ·  4.94 mi"),
        Course("WACA","Walnut Canyon","Arizona","Pines to the rim  ·  2.77 mi"),
        Course("WUPA","Wupatki","Arizona","Doney climb  ·  5.41 mi"),
        Course("GRCA","Grand Canyon South Rim","Arizona","Grandview Point  ·  4.86 mi"),
        Course("MEND","Mendocino Headlands","California","Heeser Drive  ·  1.75 mi"),
        Course("PSUR","Point Sur, Big Sur","California","Highway 1  ·  6.46 mi"),
        Course("LEOC","Leo Carrillo","California","Mulholland to North Beach  ·  5.12 mi"),
        Course("HOGB","The Hogback","Utah","Scenic Byway 12  ·  6.21 mi"),
        Course("LCYN","Long Canyon","Utah","Burr Trail  ·  6.70 mi"),
        Course("BURR","Capitol Reef","Utah","Burr Trail Switchbacks  ·  3.87 mi"),
        Course("GOOS","Goosenecks","Utah","San Juan Rim  ·  2.64 mi"),
        Course("VALL","Valley of the Gods","Utah","Castle Butte to Cedar Mesa  ·  9.19 mi"),
        Course("MOKI","Moki Dugway","Utah","Utah 261  ·  3.19 mi"),
        Course("NABR","Natural Bridges","Utah","Bridge View Drive  ·  5.65 mi"),
        Course("DIAB","Diablo Lake","Washington","North Cascades Highway  ·  4.44 mi"),
        Course("DECP","Deception Pass","Washington","West Beach  ·  3.96 mi"),
        Course("EBEY","Ebey’s Landing","Washington","Prairie loop  ·  4.28 mi"),
        Course("SEQU","Sequoia","California","Giant Forest  ·  5.14 mi"),
        Course("KICA","Kings Canyon","California","Road’s End to Lewis Creek  ·  7.31 mi"),
        Course("TIOG","Tioga Pass","California","Tuolumne Meadows to the crest  ·  9.84 mi")
    ]
}
/// The limit applies to the full drawable. Split screen divides it between seats.
enum RenderQuality: Int, CaseIterable {
    case performance, balanced, high, native4K

    var title: String {
        switch self {
        case .performance: "Performance"
        case .balanced: "Balanced"
        case .high: "High detail"
        case .native4K: "Native up to 4K"
        }
    }

    func drawable(backing: CGSize, racing: Bool, split: Bool) -> CGSize {
        guard backing.width > 0, backing.height > 0 else { return .zero }
        let width: CGFloat
        switch self {
        case .performance: width = racing ? 1120 : 1440
        case .balanced: width = racing ? 1440 : 2048
        case .high: width = split ? 1920 : (racing ? 2304 : 2880)
        case .native4K: width = 3840
        }
        let height = self == .native4K ? 2160 : width * 0.67
        let factor = min(1, width / backing.width, height / backing.height)
        return CGSize(width: max(1, (backing.width * factor).rounded()),
                      height: max(1, (backing.height * factor).rounded()))
    }
}

struct Trip: Codable, Equatable {
    var driver = 0, course = 0, level = 1, format = 0, rules = 0
    var lastRow = false, autoGas = false, muted = false, hints = true, rumble = true
    var swap = false, invert = false, deadzone = 1, cameraSpeed = 1
    // Older builds reject the entire trip if the saved quality exceeds 2.
    private var quality = 1
    private var native4K: Bool?
    var rendering: RenderQuality {
        get { native4K == true ? .native4K : (RenderQuality(rawValue: quality) ?? .balanced) }
        set {
            native4K = newValue == .native4K ? true : nil
            quality = min(newValue.rawValue, RenderQuality.high.rawValue)
        }
    }
    var best: [String:Double] = [:]
    // Optional stored fields preserve pre-0.4 records and controller settings.
    private var phase: Int?
    private var sky: Int?
    private var guestAuto: Bool?
    var secondGas: Bool { get { guestAuto ?? false } set { guestAuto = newValue } }
    private var partner: Int?
    var time: Int { get { phase ?? 0 } set { phase = newValue } }
    var weather: Int { get { sky ?? 0 } set { sky = newValue } }
    var secondDriver: Int {
        get { (partner ?? 6) == driver ? (driver+1)%12 : (partner ?? 6) }
        set { partner = newValue }
    }
    init() {}
    var valid: Bool {
        (0..<12).contains(driver) && Course.all.indices.contains(course) &&
        (0..<4).contains(weather) && (0..<12).contains(secondDriver) &&
        [level,format,rules,deadzone,quality,cameraSpeed,time].allSatisfy { (0...2).contains($0) }
    }
    static let key = "Parkbound.Trip.v1"
    static func load() -> Trip {
        guard let data = UserDefaults.standard.data(forKey:key),
              let result = try? JSONDecoder().decode(Trip.self,from:data), result.valid else { return Trip() }
        return result
    }
    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data,forKey:Self.key) }
    }
}
enum GameAction: Equatable {
    case layout(PadPreference)
    case switchInputs, launchRace, explore, resume, replay, desk, toggleMap, center, changeView, takeover, quit, pulse, studio
}
enum Screen: Equatable {
    case lobby, destinations, loading, desk, setup, courses, drivers, controls, guide, tester, settings, driving, paused, map, finish, crossing, studio, failed(String)
    var live: Bool { self == .driving || self == .studio || self == .crossing }
}
@MainActor @Observable final class Dashboard {
    let outings = Outings()
    var fieldbook: Fieldbook?
    var mode: Screen = .desk
    var exploringStop: ExploreStop { ExploreStop.all.first { $0.code == exploreCode } ?? ExploreStop.all[0] }
    var exploreCode = "JOTR" {
        didSet { if let i=ExploreStop.all.firstIndex(where:{ $0.code==exploreCode }) { destinations.reveal(i) } }
    }
    static let joshuaTree: ParkAtlas? = {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("bundles") else { return nil }
        return try? ParkAtlas(content:ParkContent(root:folder))
    }()
    private static func loadAtlas(_ code:String) -> ParkAtlas? {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("bundles") else { return nil }
        return try? ParkAtlas(content:ParkContent(root:folder),code:code)
    }
    static let cedarMesa = loadAtlas("VOGS")
    static let amboy = loadAtlas("AMBO")
    static let kelso = loadAtlas("KELS")
    static let artists = loadAtlas("ARTD")
    // A guide can cover more than 100 km. Decode only the selected district.
    private static var regionalAtlases=[String:ParkAtlas]()
    private static func districtAtlas(_ code:String) -> ParkAtlas? {
        if let current=regionalAtlases[code] { return current }
        let fresh=loadAtlas(code)
        regionalAtlases[code]=fresh
        return fresh
    }
    var parkAtlas:ParkAtlas? {
        switch exploreCode {
        case "VOGS": Self.cedarMesa
        case "AMBO": Self.amboy
        case "KELS": Self.kelso
        case "ARTD": Self.artists
        case let code where DesertDistrict.find(code)?.isRidge == true: Self.districtAtlas(code)
        default: Self.joshuaTree
        }
    }
    var district:DesertDistrict? { DesertDistrict.find(exploreCode) }
    var exploreArt:String {
        if district != nil { return exploreCode+"-\(selectedRegionStop?.i ?? 0).webp" }
        return (["OLYM","YOSE"].contains(exploreCode) ? exploreCode:"JOTR")+".jpg"
    }
    var regionalEntries:[ParkAtlas.Stop] {
        if district != nil,let atlas=parkAtlas {
            return atlas.stops.filter { visitMode != 2 || atlas.canGuide($0.i) }
        }
        guard exploreCode == "JOTR", let atlas=parkAtlas else { return [] }
        return atlas.stops.filter { stop in
            ![0,1,20].contains(stop.i) && (visitMode != 2 || atlas.canGuide(stop.i))
        }
    }
    var selectedRegionStop:ParkAtlas.Stop? {
        let i=arrivalIndex-localArrivals.count
        let entries=regionalEntries
        return entries.indices.contains(i) ? entries[i]:nil
    }
    private var arrivalKey:String { visitMode == 2 ? exploreCode+"-guided":exploreCode }
    private var localArrivals:[String] { district != nil ? [] : visitMode == 2 ? ["First view"]:ExploreSession.starts(exploreCode) }
    var visitMode = 0
    var arrivalByPark = [String:Int]()
    var startOnMap = false
    var cameraInfo: FlightReadout?
    var message = ""
    var mouseLook = false
    enum ControlPage:Int,CaseIterable {
        case driving, explore, travel, replay, players
        var title:String {
            switch self {
            case .driving: "Driving"
            case .explore: "Explore"
            case .travel: "Travel"
            case .replay: "Replay"
            case .players: "Split screen"
            }
        }
    }
    var controlsPage = ControlPage.driving
    func stepControls(_ delta:Int) {
        let pages=ControlPage.allCases
        controlsPage=pages[(controlsPage.rawValue+pages.count+delta)%pages.count]
    }
    var arrivalIndex: Int { arrivalByPark[arrivalKey] ?? 0 }
    var visitModes: [String] { ["Free drive","On foot","Guided visit"] }
    var arrivals: [String] { localArrivals+regionalEntries.map(\.name) }
    func selectArrival(_ delta:Int) {
        guard !arrivals.isEmpty else { return }
        arrivalByPark[arrivalKey] = (arrivalIndex+arrivals.count+delta)%arrivals.count
    }
    private(set) var destinations=SelectionPage(count:ExploreStop.all.count,capacity:10)
    private(set) var mapParks=SelectionPage(count:ExploreStop.all.count,capacity:Dashboard.mapRows)
    var destinationRange:Range<Int> { destinations.range }
    func turnDestinations(_ delta:Int) {
        let index=ExploreStop.all.firstIndex { $0.code == exploreCode } ?? 0
        focus=destinations.turn(delta,from:index)
        exploreCode=ExploreStop.all[focus].code
    }
    // Moving through this list must not overwrite the current drive's code,
    // starting point, weather or guide. Only commit on a different park.
    var mapParkIndex:Int? { didSet { if let i=mapParkIndex { mapParks.reveal(i) } } }
    static let mapRows=8
    func showParks() {
        guard mode == .map, let session=explore else { return }
        mapParkIndex=ExploreStop.all.firstIndex { $0.code == session.stop.code }
    }
    func browseParks(_ key:PadKey) {
        let all=ExploreStop.all
        guard let i=mapParkIndex, all.indices.contains(i) else { return }
        switch key {
        case .left,.lb,.right,.rb:
            let previous=key == .left || key == .lb
            mapParkIndex=mapParks.turn(previous ? -1:1,from:i)
        case .up,.down:
            mapParkIndex=(i+(key == .up ? -1:1)+all.count)%all.count
        case .accept:
            mapParkIndex=nil
            guard all[i].code != explore?.stop.code else { return }
            exploreCode=all[i].code
            depart()
        case .back,.menu,.map: mapParkIndex=nil
        default: break
        }
    }
    func selectPark(_ delta:Int) {
        let all = ExploreStop.all
        let index = all.firstIndex { $0.code == exploreCode } ?? 0
        focus = (index+delta+all.count)%all.count
        exploreCode = all[focus].code
    }
    func selectVisit(_ delta:Int) { visitMode = (visitMode+delta+3)%3 }
    func depart(map:Bool = false) {
        guard !map || visitMode != 2 else { return }
        startOnMap = map
        command(.explore)
    }
    var explore: ExploreSession?
    var splitSetup = false
    var secondary: Dashboard?
    var seat = 0
    var devices = [String]()
    var layouts = [PadKind]()
    var ready = [false,false]
    var reversed = false
    var missing = Set<Int>()
    var pair: [Int] { [trip.driver,trip.secondDriver] }
    func padIndex(_ seat: Int) -> Int { reversed ? 1-seat : seat }
    /// With one pad, the other player gets the full keyboard and mouse.
    /// Reserve arrows for driving only when two players share one keyboard.
    var keyboardSeat: Int? {
        (0...1).first { seat in
            let i = padIndex(seat)
            return !devices.indices.contains(i) || devices[i].isEmpty
        }
    }
    func usesArrows(_ seat: Int) -> Bool { seat == 1 && devices.allSatisfy(\.isEmpty) }
    func deviceLabel(_ seat: Int) -> String {
        let i = padIndex(seat)
        guard devices.indices.contains(i), !devices[i].isEmpty else { return usesArrows(seat) ? "Keyboard · Arrows" : "Keyboard · WASD" }
        let name = devices[i].replacingOccurrences(of:" Wireless Controller",with:"")
            .replacingOccurrences(of:" Controller",with:"")
        return "Pad \(i+1) · "+(name.isEmpty ? devices[i] : name)
    }
    func join(_ seat: Int, _ key: PadKey) {
        guard mode == .lobby else { return }
        switch key {
        case .back:
            if ready[seat] { ready[seat] = false } else { goBack() }
        case .menu:
            if ready.allSatisfy({$0}) { command(.launchRace) }
        case .accept:
            if ready.allSatisfy({$0}) { command(.launchRace) }
            else { ready[seat].toggle() }
        case .left,.right,.lb,.rb:
            let delta = key == .left || key == .lb ? -1 : 1
            var id = (pair[seat]+delta+12)%12
            let other = pair[1-seat]
            if id == other { id = (id+delta+12)%12 }
            if seat == 0 { trip.driver = id; trip.secondDriver = other }
            else { trip.secondDriver = id }
            saveTrip(trip)
            ready[seat] = false
        case .north: swapSeats()
        case .west:
            if seat == 0 { trip.autoGas.toggle() } else { trip.secondGas.toggle() }
            saveTrip(trip)
        default: return
        }
        cue("tick")
    }
    func swapSeats() {
        reversed.toggle()
        ready = [false,false]
        command(.switchInputs)
    }
    func startRace() {
        if splitSetup { ready = [false,false]; open(.lobby) }
        else { command(.launchRace) }
    }
    var conditions: Conditions {
        let park = mode == .destinations || (race == nil && explore != nil) ? exploreCode : course.code
        return Conditions(time:trip.time,weather:trip.weather,code:park)
    }
    var conditionsRows: [(String,String)] { [("Time of day",Conditions.times[trip.time]),("Weather",conditions.title)] }
    var trip: Trip
    var focus = 0 { didSet { if mode == .courses { courses.reveal(focus) } } }
    private(set) var courses = SelectionPage(count:Course.all.count,capacity:Course.columns*Course.rows)
    func turnCourses(_ delta:Int) {
        focus=courses.turn(delta,from:focus)
    }
    var stack: [(Screen,Int)] = []
    var loading = ""
    private(set) var opening:GameAction = .studio

    // Keep the trip clock out of local lap records and the saved course indices.
    // Only Next carries a result. Retrying the current race replaces that leg.
    struct TripLeg {
        let trip:RoadCatalog.Trip, index:Int, course:Course
        var label:String { "Stop \(index+1) of \(trip.stops.count)" }
    }
    struct TripTimes {
        let tripID:String, index:Int, races:Int, first:Double, second:Double?
        let firstWatched, secondWatched:Bool
        var watched:Bool { firstWatched || secondWatched }
    }
    private var previousTrip:TripTimes?

    func tripLeg(_ kind:GameAction) -> TripLeg? {
        guard kind == .launchRace || kind == .explore,
              let run=outings.trips.series(race:kind == .launchRace ? course.code:nil,
                                            explore:kind == .explore ? exploreCode:nil),
              let index=run.stops.firstIndex(where:{
                  kind == .explore ? $0.explore==exploreCode : $0.race==course.code
              }), let event=Course.all.first(where:{ $0.code==run.stops[index].race }) else { return nil }
        return TripLeg(trip:run,index:index,course:event)
    }

    func beginOpening(_ action:GameAction) {
        opening=action
        loading = action == .launchRace ? course.title : (action == .studio ? name:(selectedRegionStop?.name ?? exploringStop.title))
        if let prior=previousTrip, action != .launchRace || tripLeg(action)?.trip.id != prior.tripID ||
            tripLeg(action)?.index != prior.index+1 {
            previousTrip=nil
        }
        screen(.loading)
    }

    var tripTimes:TripTimes? {
        guard let leg=tripLeg(.launchRace), let race, race.finished,
              !splitSetup || secondary?.race?.finished==true else { return nil }
        let other=splitSetup ? secondary?.race:nil
        let prior=previousTrip.flatMap {
            $0.tripID==leg.trip.id && $0.index+1==leg.index && ($0.second != nil)==(other != nil) ? $0:nil
        }
        return TripTimes(tripID:leg.trip.id,index:leg.index,races:(prior?.races ?? 0)+1,
                          first:(prior?.first ?? 0)+race.elapsed,
                          second:other.map { (prior?.second ?? 0)+$0.elapsed },
                          firstWatched:prior?.firstWatched==true || race.usedAutomatic || race.watching,
                          secondWatched:prior?.secondWatched==true || other?.usedAutomatic==true || other?.watching==true)
    }
    // One time per person for the whole route. Only compare the two
    // complete runs, never a sum of the faster driver on each leg.
    private(set) var tripBestSeat:Int?
    func recordFinish(scored:Bool) {
        tripBestSeat=nil
        guard scored,let race,race.finished,!splitSetup || secondary?.race?.finished==true else { return }
        var changed=false
        if let lap=[race.bestLap,secondary?.race?.bestLap].compactMap({$0}).min(),
           lap < (trip.best[course.code] ?? .infinity) {
            trip.best[course.code]=lap
            best=true
            changed=true
        }
        if let total=tripTimes, let leg=tripLeg(.launchRace),leg.trip.isComplete,
           total.index==leg.trip.stops.count-1, total.races==leg.trip.stops.count {
            let key=leg.trip.recordKey(split:splitSetup)
            for (seat,time) in [total.first,total.second].enumerated() {
                guard let time, time.isFinite, time>0, time<86400, time < (trip.best[key] ?? .infinity),
                      !(seat==0 ? total.firstWatched:total.secondWatched) else { continue }
                trip.best[key]=time
                tripBestSeat=seat
                changed=true
            }
        }
        if changed { saveTrip(trip) }
    }
    var disconnected = false
    var padName: String?
    var padKind = PadKind.generic
    var wantsPad = false
    var testingSeat = 0
    var padLayout = PadLayout.automatic
    var savesLayout = false
    var compactPad: Bool { pad && padKind.isCompact }
    var padSetup = PadSetup.test
    var padDetected = PadKind.generic
    var padReportedName: String?
    var padMatch: FaceMap?

    func showPad(_ pad:GamePad) {
        padName = pad.name
        padKind = pad.kind
        padDetected = pad.detected
        padReportedName = pad.reportedName
        padLayout = pad.layout
        padMatch = pad.preference.match
        savesLayout = pad.savesLayout
        vibrating = pad.canVibrate
        wantsPad = padName != nil
    }
    func chooseController() {
        guard mode == .tester else { return }
        pointer = NSEvent.mouseLocation
        padSetup = padSetup == .test ? .choose(padLayout) : .test
    }
    func hoverLayout(_ layout:PadLayout) {
        let current = NSEvent.mouseLocation
        guard case .choose = padSetup, current != pointer else { return }
        pointer = current
        wantsPad = false
        padSetup = .choose(layout)
    }
    func applyLayout(_ layout:PadLayout) {
        guard mode == .tester, padName != nil else { return }
        // Re-selecting the current model keeps its match. Automatic resets both.
        let match = layout == padLayout && layout != .automatic ? padMatch : nil
        padSetup = .test
        command(.layout(PadPreference(layout:layout,match:match)))
    }
    func matchButtons(_ events:Set<PadKey>, using faces:FaceMap) {
        guard case .match(var progress) = padSetup else { return }
        if events.contains(.menu) { padSetup = .test; return }
        if events.contains(.map) { resetButtons(); return }
        let pressed = events.intersection(FaceMap.keys)
        guard !pressed.isEmpty else { return }
        if let match = progress.take(pressed.union(reading.keys.intersection(FaceMap.keys)),using:faces) {
            padSetup = .test
            command(.layout(PadPreference(layout:padLayout,match:match)))
        } else { padSetup = .match(progress) }
    }
    func resetButtons() {
        guard case .match = padSetup else { return }
        padSetup = .test
        command(.layout(PadPreference(layout:padLayout)))
    }
    private func testerInput(_ key:PadKey) {
        switch padSetup {
        case .test:
            if key == .menu { goBack() }
            if key == .accept && vibrating { command(.pulse) }
            if key == .map && padName != nil { padSetup = .match(ButtonMatch()) }
        case .choose(let focus):
            switch key {
            case .back: padSetup = .test
            case .menu,.accept: applyLayout(focus)
            default: padSetup = .choose(focus.moved(key))
            }
        case .match:
            // Only physical face buttons on the selected pad advance the match.
            if key == .menu || key == .back { padSetup = .test }
        }
    }
    var vibrating = false
    var reading = PadReading()
    var speed = 0
    var charge = 0.0
    var position = SIMD2<Double>.zero
    var heading = 0.0
    var nearEdge = false
    var boosted = false
    var hideHUD = false
    var image: CGImage?
    var trail: [SIMD2<Double>] = []
    var race: RaceHUD?
    var circuit: [SIMD2<Float>] = []
    var racers: [SIMD2<Float>] = []
    var order: [Int] = []
    var best = false
    var victory = false
    var cameraIndex = 0
    var studioIndex = 0
    var studioDetail = 0
    var studioCue: Int?
    func cycleCue(_ delta: Int) {
        let n = DriverActing.cueNames.count
        studioCue = ((studioCue ?? (delta > 0 ? -1:0))+delta+n)%n
    }
    @ObservationIgnored var saveTrip: (Trip) -> Void = { $0.save() }
    @ObservationIgnored private var pointer = NSEvent.mouseLocation
    func hover(_ index:Int) {
        let current = NSEvent.mouseLocation
        guard current != pointer, index < count else { return }
        pointer = current
        focus = index
        if mode == .destinations && index < ExploreStop.all.count { exploreCode = ExploreStop.all[index].code }
        wantsPad = false
    }
    var cue: (String) -> Void = { _ in }
    var command: (GameAction) -> Void = { _ in }
    var mouse: () -> Void = {}
    var pad: Bool { wantsPad && padName != nil }
    var ok: String { pad ? padKind.confirm(swapped:trip.swap) : "Enter" }
    var back: String { pad ? padKind.cancel(swapped:trip.swap) : "Esc" }
    func buttonLabel(_ key:PadKey) -> String {
        switch key {
        case .accept: padKind.confirm(swapped:trip.swap)
        case .back: padKind.cancel(swapped:trip.swap)
        case .west: padKind.west
        case .north: padKind.north
        case .rb: padKind.shoulder
        case .lb: padKind.leftShoulder
        case .l3: padKind.isCompact ? "Select + A" : "L3"
        case .r3: padKind.isCompact ? "Select + B" : "R3"
        case .lt: padKind.leftTrigger
        case .rt: padKind.rightTrigger
        case .menu: padKind.start
        case .map: padKind.view
        default: key.rawValue.uppercased()
        }
    }
    var course: Course { Course.all[trip.course] }
    var name: String { ParkGeometry.driverNames[trip.driver] }
    static let species = ["Black bear","Jackrabbit","Bison","River otter","Raven","Pronghorn",
                          "Red fox","Raccoon","Desert tortoise","Mountain goat","Bobcat","Roadrunner"]
    let formats = ["Race","Watch","Time trial"]
    let levels = ["Friendly","Rally","Expert"]
    let menu = ["Race","Explore","Settings"]
    let icons = ["flag.checkered.2.crossed","mountain.2.fill","gearshape.fill"]
    var tripsRow:Int { setup.count+1 }
    var playersRow:Int { setup.count+2 }

    func chooseRace(split:Bool) {
        splitSetup = split
        open(.setup)
    }

    func togglePlayers() {
        splitSetup.toggle()
        focus = playersRow
        ready = [false,false]
    }
    enum PauseRow: CaseIterable {
        case activities, resume, restart, map, settings, controls, light, weather, parks, desk

        var icon: String {
            switch self {
            case .activities: "figure.outdoor.cycle"
            case .resume: "play.fill"
            case .restart: "arrow.clockwise"
            case .map: "map.fill"
            case .settings: "gearshape.fill"
            case .controls: "gamecontroller.fill"
            case .light: "sun.max.fill"
            case .weather: "cloud.sun.fill"
            case .parks: "mountain.2.fill"
            case .desk: "house.fill"
            }
        }
    }
    var pauseSeat = 0
    var pauseRows: [PauseRow] {
        PauseRow.allCases.filter { row in
            switch row {
            case .activities: race == nil
            case .parks: race == nil && explore != nil
            default: true
            }
        }
    }
    var pauseRow: PauseRow? {
        guard mode == .paused else { return nil }
        let rows = pauseRows
        return rows.indices.contains(focus) ? rows[focus] : nil
    }
    func pauseTitle(_ row: PauseRow) -> String {
        switch row {
        case .activities: "Explore activities"
        case .resume: missing.isEmpty ? "Resume" : "Use keyboard & resume"
        case .restart: "Restart"
        case .map: race == nil ? "Map & Lost and Found" : "Course map"
        case .settings: "Settings"
        case .controls: "Controls"
        case .light: "Light · "+Conditions.times[trip.time]
        case .weather: "Weather · "+conditions.title
        case .parks: "Change park"
        case .desk: "Return to desk"
        }
    }
    var rulesName: String { ["Full race","Boosts only","Driving only"][trip.rules] }
    var backingPixels: CGSize = .zero
    var renderingHint: String {
        let mode = trip.rendering
        let raceSize = mode.drawable(backing:backingPixels,racing:true,split:secondary != nil || splitSetup)
        let parkSize = mode.drawable(backing:backingPixels,racing:false,split:false)
        func size(_ value: CGSize) -> String { "\(Int(value.width)) × \(Int(value.height))" }
        let detail = mode == .native4K ? "For a smoother drive, try High detail or a smaller window." : "The interface stays at display resolution."
        guard backingPixels != .zero else { return detail }
        let pixels = raceSize == parkSize ? "This window  \(size(parkSize))" : "Explore  \(size(parkSize))\nRace  \(size(raceSize))"
        return pixels + "\n" + detail
    }
    var settings: [(String,String)] {
        [(secondary == nil ? "Auto gas in races" : "P1 auto gas",trip.autoGas ? "On" : "Off"),
         ("Sound",trip.muted ? "Off" : "On"),("Control hints",trip.hints ? "On" : "Off"),
         ("Rendering",trip.rendering.title),
         ("Controller vibration",trip.rumble ? "On" : "Off")] + (secondary == nil ? []:[("P2 auto gas",trip.secondGas ? "On":"Off")])
    }
    var setup: [(String,String)] {
        if splitSetup {
            return [("Course",course.title),("Rivals",levels[trip.level]),("Starting grid",trip.lastRow ? "Back row":"Midfield"),("Rules",rulesName)] + conditionsRows
        }
        var rows = [("Course",course.title),("Driver",name),("Mode",formats[trip.format])]
        if trip.format != 2 { rows += [("Rivals",levels[trip.level]),("Starting grid",trip.lastRow ? "12th" : "5th"),("Rules",rulesName)] }
        return rows + conditionsRows
    }
    var passage:FerryPath?
    private(set) var ferry:FerryRide?
    @ObservationIgnored private var onDeck=0.0

    func isCrossing(to index:Int) -> Bool {
        course.code=="EBEY" && Course.all.indices.contains(index) && Course.all[index].code=="OLYM" && passage != nil
    }
    private func nextRace(_ index:Int) {
        previousTrip=tripTimes
        ferry=nil
        trip.course=index
        command(.launchRace)
    }
    func advanceFerry(_ seconds:Double,scale:Float,two:Bool) -> FerryView? {
        guard mode == .crossing, var ride=ferry else { return nil }
        onDeck+=max(0,seconds)
        if onDeck>=FerryRide.duration {
            nextRace(ride.next)
            saveTrip(trip)
            return nil
        }
        ride.elapsed=onDeck
        return ride.view(scale:scale,two:two)
    }
    private func deckInput(_ key:PadKey) {
        guard let ride=ferry else { return }
        switch key {
        case .accept,.menu: nextRace(ride.next)
        case .left,.lb: ferry?.change(-1)
        case .right,.rb: ferry?.change(1)
        case .up,.down,.north: ferry?.clean.toggle()
        case .back: ferry=nil; mode = .finish
        default: break
        }
    }

    enum FinishAction: Equatable {
        case replay, setup, desk, advance(Int), explore(String)
    }
    var finishActions: [FinishAction] {
        var choices:[FinishAction] = [.replay,.setup,.desk]
        let stop=outings.trips.tripFinish(course.code)
        if let next=stop.next { choices.append(.advance(next)) }
        if let site=stop.explore, secondary == nil && !splitSetup { choices.append(.explore(site)) }
        return choices
    }

    var count: Int {
        switch mode {
        case .destinations: ExploreStop.all.count
        case .desk: menu.count
        case .setup: playersRow + 1
        case .drivers: 12
        case .courses: Course.all.count
        case .paused: pauseRows.count
        case .finish: finishActions.count
        case .settings: settings.count + 1
        case .controls: 3
        default: 1
        }
    }
    init(trip: Trip = .load()) {
        self.trip = trip
        // The legacy Mac face swap was a positional remap. Read old saves,
        // but use the Linux button labels for all stock controllers.
        self.trip.swap = false
    }
    func screen(_ new: Screen, _ index: Int? = nil) {
        if new == .tester || mode == .tester { padSetup = .test }
        if new == .desk { previousTrip=nil }
        mapParkIndex=nil
        if new != .finish { tripBestSeat=nil }
        pointer = NSEvent.mouseLocation; mode = new
        // Pause opens on Resume. Coming back from another page restores its row.
        focus = index ?? (new == .paused ? pauseRows.firstIndex(of:.resume) ?? 0 : 0)
    }
    func open(_ new: Screen, _ index: Int = 0) {
        stack.append((mode,focus))
        screen(new,index)
    }
    func goBack() {
        if let (screen,index) = stack.popLast() { self.screen(screen,index) }
        else { command(.desk) }
    }
    func click(_ index: Int, _ key: PadKey = .accept) {
        mouse()
        wantsPad = false
        focus = index
        if mode == .destinations && key == .accept && ExploreStop.all.indices.contains(index) {
            exploreCode = ExploreStop.all[index].code
            return
        }
        input(key)
    }
    func adjust(_ sign: Int) {
        func next(_ value: Int, _ count: Int = 3) -> Int { (value + count + sign) % count }
        if let i = conditionIndex {
            if i == 0 { trip.time = next(trip.time) } else { trip.weather = next(trip.weather,4) }
            return
        }
        switch mode {
        case .setup:
            if focus == playersRow || focus == tripsRow {
                focus = sign < 0 ? tripsRow:playersRow
                return
            }
            if splitSetup {
                switch focus {
                case 2: trip.level = next(trip.level)
                case 3: trip.lastRow.toggle()
                case 4: trip.rules = next(trip.rules)
                default: trip.course = next(trip.course,Course.all.count)
                }
                return
            }
            switch focus {
            case 1: trip.course = next(trip.course,Course.all.count)
            case 2: trip.driver = next(trip.driver,12)
            case 3: trip.format = next(trip.format)
            case 4: trip.level = next(trip.level)
            case 5: trip.lastRow.toggle()
            case 6: trip.rules = next(trip.rules)
            default: trip.course = next(trip.course,Course.all.count)
            }
        case .settings:
            guard focus < settings.count else { return }
            switch focus {
            case 0: trip.autoGas.toggle()
            case 1: trip.muted.toggle()
            case 2: trip.hints.toggle()
            case 3: trip.rendering = RenderQuality.allCases[next(trip.rendering.rawValue,RenderQuality.allCases.count)]
            case 5: trip.secondGas.toggle()
            default: trip.rumble.toggle(); if trip.rumble { command(.pulse) }
            }
        default: break
        }
    }
    var conditionIndex: Int? {
        switch mode {
        case .setup where focus == setup.count-1 || focus == setup.count: focus-(setup.count-1)
        case .paused:
            switch pauseRow {
            case .light: 0
            case .weather: 1
            default: nil
            }
        default: nil
        }
    }
    func input(_ key: PadKey) {
        guard mode != .loading else { return }
        let prior = trip
        defer { if prior != trip { saveTrip(trip) } }
        if mode == .driving { return }
        if mode == .crossing { deckInput(key); return }
        if mode == .finish && victory { victory = false; return }
        if mode == .studio {
            switch key {
            case .back,.menu: command(.desk)
            case .north: cycleCue(1)
            case .left,.lb: studioIndex = (studioIndex+7)%8; command(.changeView)
            case .right,.rb,.accept: studioIndex = (studioIndex+1)%8; command(.changeView)
            default: break
            }
            return
        }
        if mode == .lobby { join(0,key); return }
        if mode == .controls && [.lb,.rb].contains(key) { stepControls(key == .lb ? -1:1); return }
        if mode == .destinations {
            switch key {
            case .left,.right: selectPark(key == .left ? -1:1)
            case .up,.down,.north: selectVisit(key == .up ? -1:1)
            case .lb,.rb: selectArrival(key == .lb ? -1:1)
            case .map: outings.act(.roads)
            case .west: depart(map:true)
            case .back,.rt: goBack()
            case .accept,.menu: depart()
            default: break
            }
            return
        }
        if mode == .map {
            if mapParkIndex != nil { browseParks(key); return }
            if key == .back && explore?.closeJournal() == true { return }
            if [.back,.map,.menu].contains(key) || (race != nil && key == .accept) { command(.resume) }
            else { explore?.mapKey(key) }
            return
        }
        if mode == .tester { testerInput(key); return }
        if case .failed = mode { if [.back,.accept,.menu].contains(key) { command(.desk) }; return }
        if key == .back {
            cue("tick")
            if mode == .paused { command(.resume) }
            else if mode != .desk { goBack() }
            return
        }
        if mode == .paused {
            if key == .menu { command(.resume); return }
            if key == .north {
                if race == nil { outings.act(.activities) } else { command(.replay) }
                return
            }
        }
        if mode == .setup && key == .menu { startRace(); return }
        if mode == .drivers && key == .north { trip.driver = focus; command(.studio); return }
        if key == .left || key == .right || key == .down || key == .up || key == .lb || key == .rb {
            let horizontal = key == .left || key == .right || key == .lb || key == .rb
            let delta = (key == .left || key == .up || key == .lb) ? -1 : 1
            if horizontal && (mode == .setup || mode == .settings || conditionIndex != nil) { adjust(delta) }
            else {
                let cols = mode == .drivers ? 4 : mode == .courses ? Course.columns : 1
                var next = focus + delta * (horizontal ? 1 : cols)
                if cols > 1 && !horizontal {
                    if next >= count { next = focus % cols }
                    else if next < 0 { next = focus + (count-1-focus)/cols*cols }
                }
                focus = (next + count) % count
            }
            if mode == .destinations && focus < ExploreStop.all.count { exploreCode = ExploreStop.all[focus].code }
            cue("tick")
            return
        }
        guard key == .accept || key == .menu else { return }
        cue("tick")
        if conditionIndex != nil { adjust(1); return }
        switch mode {
        case .desk:
            switch focus {
            case 0: chooseRace(split:false)
            case 1: open(.destinations,ExploreStop.all.firstIndex(where:{ $0.code == exploreCode }) ?? 0)
            default: open(.settings)
            }
        case .destinations: depart()
        case .setup:
            switch focus {
            case 0: startRace()
            case 1: open(.courses,trip.course)
            case 2 where !splitSetup: open(.drivers,trip.driver)
            case tripsRow: outings.act(.roads)
            case playersRow: togglePlayers()
            default: adjust(1)
            }
        case .courses: trip.course = focus; goBack()
        case .drivers: trip.driver = focus; goBack()
        case .settings:
            if focus == settings.count { open(.controls) } else { adjust(1) }
        case .controls:
            if focus == 0 { open(.tester) }
            else if focus == 1 { open(.guide) }
            else { goBack() }
        case .guide: goBack()
        case .paused:
            guard let row = pauseRow else { return }
            switch row {
            case .activities: outings.act(.activities)
            case .resume: command(.resume)
            case .restart: command(.replay)
            case .map: command(.toggleMap)
            case .parks: command(.toggleMap); showParks()
            case .settings: open(.settings)
            case .controls: open(.controls)
            case .light,.weather: break // Handled by conditionIndex above.
            case .desk: command(.desk)
            }
        case .finish:
            let actions=finishActions
            guard actions.indices.contains(focus) else { return }
            switch actions[focus] {
            case .replay: command(.replay)
            case .setup: command(.desk); open(.setup,1)
            case .desk: command(.desk)
            case .advance(let next):
                if isCrossing(to:next),let passage {
                    ferry=FerryRide(path:passage,next:next)
                    onDeck=0
                    mode = .crossing
                } else { nextRace(next) }
            case .explore(let site):
                exploreCode=site
                visitMode=0
                arrivalByPark[site]=0
                depart()
            }
        default: break
        }
    }
}

func raceTime(_ value: Double) -> String {
    guard value.isFinite, value >= 0, value < 86400 else { return "–:––.––" }
    let cs = Int(value*100)
    return String(format:"%d:%02d.%02d",cs/6000,(cs/100)%60,cs%100)
}

func ordinal(_ n: Int) -> String {
    "\(n)" + ([1:"st",2:"nd",3:"rd"][n] ?? "th")
}
