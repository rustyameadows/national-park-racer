import SwiftUI
import Observation

struct Course: Sendable {
    let code, title, region, trail: String
    init(_ code: String, _ title: String, _ region: String, _ trail: String) {
        self.code = code; self.title = title; self.region = region; self.trail = trail
    }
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
        Course("SUCR","Sunset Crater Volcano","Arizona","Lava Flow Trail")
    ]
}
struct Trip: Codable, Equatable {
    var driver = 0, course = 0, level = 1, format = 0, rules = 0
    var lastRow = false, autoGas = false, muted = false, hints = true, rumble = true
    var swap = false, invert = false, deadzone = 1, quality = 1, cameraSpeed = 1
    var best: [String:Double] = [:]
    var valid: Bool {
        (0..<12).contains(driver) && Course.all.indices.contains(course) &&
        [level,format,rules,deadzone,quality,cameraSpeed].allSatisfy { (0...2).contains($0) }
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
enum GameAction {
    case launchRace, explore, resume, replay, desk, toggleMap, center, changeView, takeover, quit, pulse, studio
}
enum Screen: Equatable {
    case loading, desk, setup, courses, drivers, controls, guide, tester, settings, driving, paused, map, finish, studio, failed(String)
    var live: Bool { self == .driving || self == .studio }
}
@MainActor @Observable final class Dashboard {
    var mode: Screen = .desk
    var trip: Trip
    var focus = 0
    var stack: [(Screen,Int)] = []
    var loading = ""
    var disconnected = false
    var padName: String?
    var padKind = PadKind.generic
    var wantsPad = false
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
    var cameraIndex = 0
    var studioIndex = 0
    @ObservationIgnored var saveTrip: (Trip) -> Void = { $0.save() }
    @ObservationIgnored private var pointer = NSEvent.mouseLocation
    func hover(_ index:Int) {
        let current = NSEvent.mouseLocation
        guard current != pointer, index < count else { return }
        pointer = current
        focus = index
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
        case .lt: padKind.isPS ? "L2" : padKind == .nintendo ? "ZL":"LT"
        case .rt: padKind.isPS ? "R2" : padKind == .nintendo ? "ZR":"RT"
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
    let menu = ["Race","Explore","Driver","Settings","Controls"]
    let icons = ["flag.checkered.2.crossed","mountain.2.fill","person.crop.circle.fill","gearshape.fill","gamecontroller.fill"]
    var pauseRows: [String] { ["Resume","Restart",race == nil ? "Trail map" : "Course map","Settings","Controls","Return to desk"] }
    var rulesName: String { ["Full race","Boosts only","Driving only"][trip.rules] }
    var settings: [(String,String)] {
        [("Auto gas in races",trip.autoGas ? "On" : "Off"),
         ("Sound",trip.muted ? "Off" : "On"),("Control hints",trip.hints ? "On" : "Off"),
         ("Rendering",["Performance","Balanced","High detail"][trip.quality]),
         ("Right stick",["Slow","Normal","Fast"][trip.cameraSpeed]),
         ("Invert camera Y",trip.invert ? "On" : "Off"),
         ("Stick dead zone",["8%","14%","23%"][trip.deadzone]),
         ("Confirm & brake",trip.swap ? "Swapped" : "Default"),
         ("Controller vibration",trip.rumble ? "On" : "Off")]
    }
    var setup: [(String,String)] {
        var rows = [("Course",course.title),("Driver",name),("Mode",formats[trip.format])]
        if trip.format != 2 { rows += [("Rivals",levels[trip.level]),("Starting grid",trip.lastRow ? "12th" : "5th"),("Rules",rulesName)] }
        return rows
    }
    var count: Int {
        switch mode {
        case .desk: menu.count
        case .setup: setup.count + 1
        case .drivers: 12
        case .courses: Course.all.count
        case .paused: pauseRows.count
        case .finish: 3
        case .settings: settings.count
        case .controls: 3
        default: 1
        }
    }
    init(trip: Trip = .load()) { self.trip = trip }
    func screen(_ new: Screen, _ index: Int = 0) { pointer = NSEvent.mouseLocation; mode = new; focus = index }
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
        input(key)
    }
    func adjust(_ sign: Int) {
        func next(_ value: Int, _ count: Int = 3) -> Int { (value + count + sign) % count }
        switch mode {
        case .setup:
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
            switch focus {
            case 0: trip.autoGas.toggle()
            case 1: trip.muted.toggle()
            case 2: trip.hints.toggle()
            case 3: trip.quality = next(trip.quality)
            case 4: trip.cameraSpeed = next(trip.cameraSpeed)
            case 5: trip.invert.toggle()
            case 6: trip.deadzone = next(trip.deadzone)
            case 7: trip.swap.toggle()
            default: trip.rumble.toggle(); if trip.rumble { command(.pulse) }
            }
        default: break
        }
    }
    func input(_ key: PadKey) {
        guard mode != .loading else { return }
        let prior = trip
        defer { if prior != trip { saveTrip(trip) } }
        if mode == .driving { return }
        if mode == .studio {
            switch key {
            case .back,.menu: command(.desk)
            case .left,.lb: studioIndex = (studioIndex+7)%8; command(.changeView)
            case .right,.rb,.accept: studioIndex = (studioIndex+1)%8; command(.changeView)
            default: break
            }
            return
        }
        if mode == .map { if [.accept,.back,.map,.menu].contains(key) { command(.resume) }; return }
        if mode == .tester {
            if key == .menu { goBack() }
            if key == .accept { command(.pulse) }
            return
        }
        if case .failed = mode { if [.back,.accept,.menu].contains(key) { command(.desk) }; return }
        if key == .back {
            cue("tick")
            if mode == .paused { command(.resume) }
            else if mode != .desk { goBack() }
            return
        }
        if mode == .paused {
            if key == .menu { command(.resume); return }
            if key == .north { command(.replay); return }
        }
        if mode == .setup && key == .menu { command(.launchRace); return }
        if mode == .drivers && key == .north { trip.driver = focus; command(.studio); return }
        if key == .left || key == .right || key == .down || key == .up || key == .lb || key == .rb {
            let horizontal = key == .left || key == .right || key == .lb || key == .rb
            let delta = (key == .left || key == .up || key == .lb) ? -1 : 1
            if horizontal && (mode == .setup || mode == .settings) { adjust(delta) }
            else {
                let cols = mode == .drivers ? 4 : mode == .courses ? 5 : 1
                var next = focus + delta * (horizontal ? 1 : cols)
                if cols > 1 && !horizontal {
                    if next >= count { next = focus % cols }
                    else if next < 0 { next = focus + (count-1-focus)/cols*cols }
                }
                focus = (next + count) % count
            }
            cue("tick")
            return
        }
        guard key == .accept || key == .menu else { return }
        cue("tick")
        switch mode {
        case .desk:
            switch focus {
            case 0: open(.setup)
            case 1: command(.explore)
            case 2: open(.drivers,trip.driver)
            case 3: open(.settings)
            default: open(.controls)
            }
        case .setup:
            switch focus {
            case 0: command(.launchRace)
            case 1: open(.courses,trip.course)
            case 2: open(.drivers,trip.driver)
            default: adjust(1)
            }
        case .courses: trip.course = focus; goBack()
        case .drivers: trip.driver = focus; goBack()
        case .settings: adjust(1)
        case .controls:
            if focus == 0 { open(.tester) }
            else if focus == 1 { open(.guide) }
            else { goBack() }
        case .guide: goBack()
        case .paused:
            switch focus {
            case 0: command(.resume)
            case 1: command(.replay)
            case 2: command(.toggleMap)
            case 3: open(.settings)
            case 4: open(.controls)
            default: command(.desk)
            }
        case .finish:
            if focus == 0 { command(.replay) }
            else if focus == 1 { command(.desk); open(.setup,1) }
            else { command(.desk) }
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
