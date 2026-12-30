import Foundation
import GameController
import CoreHaptics
import Synchronization
import IOKit
import CryptoKit

/// Appearance and printed legends are separate from GameController's signals.
/// A right-hand A does not imply that macOS reports it as B.
enum PadKind: String, CaseIterable {
    case xbox, ps4, ps5, nintendo = "switch", switch2, pro3, bitdo, generic, compact, zero2

    init(_ name: String) {
        let model = name.lowercased().filter { $0.isLetter || $0.isNumber }
        if model.contains("8bitdozero2") || model.contains("8bitzero2") { self = .zero2 }
        else if model.contains("8bitdopro3") { self = .pro3 }
        else if model.contains("sn30pro") { self = .bitdo }
        else if model.contains("dualsense") || model.contains("playstation5") { self = .ps5 }
        else if model.contains("dualshock") || model.contains("playstation") { self = .ps4 }
        else if model.contains("switch2") { self = .switch2 }
        else if model.contains("switch") || model.contains("nintendo") || model.contains("joycon") || model == "procontroller" { self = .nintendo }
        else if model.contains("xbox") { self = .xbox }
        else { self = .generic }
    }

    var title: String {
        switch self {
        case .xbox: "Xbox Wireless"
        case .ps4: "DualShock 4"
        case .ps5: "DualSense"
        case .nintendo: "Switch Pro"
        case .switch2: "Switch 2 Pro"
        case .pro3: "8BitDo Pro 3"
        case .bitdo: "8BitDo SN30 Pro"
        case .generic: "Other full-size"
        case .compact: "D-pad · ABXY"
        case .zero2: "8BitDo Zero 2"
        }
    }

    var isCompact: Bool { self == .zero2 || self == .compact }
    var isSwitch: Bool { self == .nintendo || self == .switch2 }
    var isBitDo: Bool { self == .pro3 || self == .bitdo }
    var eastA: Bool { isSwitch || isBitDo || self == .zero2 }
    var isPS: Bool { self == .ps4 || self == .ps5 }
    var start: String { isCompact || isBitDo ? "Start" : isPS ? "Options" : isSwitch ? "+" : "Menu" }
    var view: String { isCompact || isBitDo ? "Select" : self == .ps4 ? "Share" : self == .ps5 ? "Create" : isSwitch ? "−" : "View" }
    var leftShoulder: String { isPS || isBitDo ? "L1" : isSwitch || isCompact ? "L" : "LB" }
    var shoulder: String { isPS || isBitDo ? "R1" : isSwitch || isCompact ? "R" : "RB" }
    var leftTrigger: String { isCompact ? "Select + L" : isPS || isBitDo ? "L2" : isSwitch ? "ZL" : "LT" }
    var rightTrigger: String { isCompact ? "Select + R" : isPS || isBitDo ? "R2" : isSwitch ? "ZR" : "RT" }
    var triggers: String { isCompact ? "Select + L / R" : leftTrigger+" / "+rightTrigger }
    var north: String { isPS ? "△" : "Y" }
    var west: String { isPS ? "□" : "X" }
    func confirm(swapped: Bool) -> String {
        isPS ? (swapped ? "○" : "×") : (swapped ? "B" : "A")
    }
    func cancel(swapped: Bool) -> String { confirm(swapped: !swapped) }

    // The Pro 3 in Switch mode sends A B X Y for its printed A B X Y.
    // The Zero 2 in Mac mode sends B A Y X through an emulated DS4.
    func defaultButtons(reportedAs device: PadKind) -> FaceMap {
        if self == .zero2 { return .swapped }
        if (isBitDo || isSwitch) && (device == .xbox || device.isPS) { return .swapped }
        return .direct
    }
}

enum PadLayout: String, CaseIterable {
    // Order matches the two rows of illustrations. Preserve saved compact IDs.
    case automatic, xbox, ps5, ps4, nintendo, switch2, pro3, bitdo, zero2, generic, dpad
    static let columns = 5
    var model: PadKind? {
        switch self {
        case .automatic: nil
        case .xbox: .xbox
        case .ps5: .ps5
        case .ps4: .ps4
        case .nintendo: .nintendo
        case .switch2: .switch2
        case .pro3: .pro3
        case .bitdo: .bitdo
        case .zero2: .zero2
        case .generic: .generic
        case .dpad: .compact
        }
    }

    var title: String { model?.title ?? "Automatic" }

    func moved(_ key: PadKey) -> PadLayout {
        let list = Self.allCases, columns = Self.columns
        guard let i = list.firstIndex(of:self) else { return .automatic }
        switch key {
        case .left: return list[(i+list.count-1)%list.count]
        case .right: return list[(i+1)%list.count]
        case .up: return i == 0 ? list[1+columns] : i <= columns ? .automatic : list[i-columns]
        case .down: return i == 0 ? list[1] : i <= columns ? list[i+columns] : .automatic
        default: return self
        }
    }


    // Read the registry only on connection. GameController has no public
    // unique ID. If several identical profiles are present we can't pair them
    // reliably with HID records, so keep ambiguous choices session-only.
    private static func wirelessID(vendor: Int, product: Int) -> String? {
        var devices: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOHIDDevice"), &devices) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(devices) }
        var matches = [String]()
        while true {
            let device = IOIteratorNext(devices)
            guard device != 0 else { break }
            defer { IOObjectRelease(device) }
            func value(_ key:String) -> Any? {
                IORegistryEntryCreateCFProperty(device,key as CFString,kCFAllocatorDefault,0)?.takeRetainedValue()
            }
            guard value("PrimaryUsagePage") as? Int == 1, value("PrimaryUsage") as? Int == 5,
                  value("VendorID") as? Int == vendor, value("ProductID") as? Int == product,
                  value("Transport") as? String == "Bluetooth",
                  let serial = value("SerialNumber") as? String, !serial.isEmpty else { continue }
            matches.append(serial)
        }
        return matches.count == 1 ? matches[0] : nil
    }

    @MainActor static func preferenceKey(for controller: GCController) -> String? {
        guard !controller.isSnapshot else { return nil }
        let category = controller.productCategory
        let vendor = controller.vendorName ?? ""
        let visible = GCController.controllers()
        let identity: String
        let detected = PadKind(category+" "+vendor)
        if detected == .ps4 || detected == .nintendo {
            // Many third-party pads share a Switch Pro or DS4 identity.
            guard visible.filter({ PadKind($0.productCategory+" "+($0.vendorName ?? "")) == detected }).count == 1 else { return nil }
            if detected == .ps4 {
                guard let serial = wirelessID(vendor:0x054c,product:0x05c4) else { return nil }
                identity = "DS4/" + serial
            } else {
                guard let serial = wirelessID(vendor:0x057e,product:0x2009) else { return nil }
                identity = "Switch/" + serial
            }
        } else {
            guard visible.filter({ $0.productCategory == category && ($0.vendorName ?? "") == vendor }).count == 1 else { return nil }
            identity = category + "/" + vendor
        }
        // Only an opaque local preference key is saved, never a serial in
        // the player's trip, shared files, or diagnostics.
        let digest = SHA256.hash(data:Data(("Parkbound.layout/"+identity).utf8))
        return "ControllerLayout." + digest.prefix(16).map { String(format:"%02x",$0) }.joined()
    }
}

enum PadKey: String, CaseIterable, Hashable {
    case up, down, left, right, accept, back, menu, map, west, north, lb, rb, lt, rt, l3, r3
}
/// Each value is an input as reported by macOS, after any system remap.
enum FaceButton: String, CaseIterable {
    case a = "A", b = "B", x = "X", y = "Y"
    func button(on pad: GCExtendedGamepad) -> GCControllerButtonInput {
        switch self {
        case .a: pad.buttonA
        case .b: pad.buttonB
        case .x: pad.buttonX
        case .y: pad.buttonY
        }
    }
}

/// Four unique inputs in printed A/B/X/Y (or cross/circle/square/triangle) order.
struct FaceMap: Equatable {
    let accept, back, west, north: FaceButton
    static let direct = FaceMap(.a,.b,.x,.y)
    static let swapped = FaceMap(.b,.a,.y,.x)
    static let keys: [PadKey] = [.accept,.back,.west,.north]
    var code: String { [accept,back,west,north].map(\.rawValue).joined() }
    private init(_ a:FaceButton,_ b:FaceButton,_ x:FaceButton,_ y:FaceButton) {
        (accept,back,west,north) = (a,b,x,y)
    }
    init?(_ code: String) {
        let order = code.compactMap { FaceButton(rawValue:String($0)) }
        guard code.count == 4, Set(order).count == 4 else { return nil }
        self.init(order[0],order[1],order[2],order[3])
    }
    func signal(for key:PadKey) -> FaceButton? {
        switch key {
        case .accept: accept
        case .back: back
        case .west: west
        case .north: north
        default: nil
        }
    }
}

/// Use edges from the selected controller alone. Translate through its old
/// mapping so repeating the calibration is idempotent. Commit only a full set.
struct ButtonMatch: Equatable {
    private(set) var inputs = [FaceButton]()
    private(set) var warning = ""
    mutating func take(_ keys:Set<PadKey>, using map:FaceMap) -> FaceMap? {
        let down = keys.compactMap { map.signal(for:$0) }
        guard !down.isEmpty else { return nil }
        guard down.count == 1 else { warning = "Press one button at a time."; return nil }
        guard !inputs.contains(down[0]) else { warning = "Already matched. Try another button."; return nil }
        inputs.append(down[0])
        warning = ""
        return inputs.count == 4 ? FaceMap(inputs.map(\.rawValue).joined()) : nil
    }
}

enum PadSetup: Equatable {
    case test, choose(PadLayout), match(ButtonMatch)
}


struct PadPreference: Equatable {
    var layout: PadLayout = .automatic
    var match: FaceMap?

    static func load(_ key:String, from defaults:UserDefaults = .standard) -> Self {
        let layout = defaults.string(forKey:key).flatMap(PadLayout.init(rawValue:)) ?? .automatic
        return Self(layout:layout, match:defaults.string(forKey:key+".buttons").flatMap(FaceMap.init))
    }

    func save(_ key:String, to defaults:UserDefaults = .standard) {
        defaults.set(layout == .automatic ? nil : layout.rawValue,forKey:key)
        defaults.set(match?.code,forKey:key+".buttons")
    }
}

struct PadReading: Equatable {
    var keys = Set<PadKey>()
    var left = SIMD2<Float>.zero, right = SIMD2<Float>.zero
    var triggers = SIMD2<Float>.zero
    var active: Bool { !keys.isEmpty || left != .zero || right != .zero }
    static func axis(_ v: Float, zone: Float) -> Float {
        guard v.isFinite, abs(v) > zone else { return 0 }
        return (v < 0 ? -1 : 1) * min(1, (abs(v) - zone) / (1 - zone))
    }
    init() {}
    init(_ pad: GCExtendedGamepad, swap: Bool, zone: Float, faces: FaceMap = .direct) {
        func stick(_ d: GCControllerDirectionPad) -> SIMD2<Float> {
            SIMD2(Self.axis(d.xAxis.value,zone:zone),Self.axis(d.yAxis.value,zone:zone))
        }
        left = stick(pad.leftThumbstick)
        right = stick(pad.rightThumbstick)
        triggers = SIMD2(pad.leftTrigger.value,pad.rightTrigger.value)
        let buttons: [(PadKey, GCControllerButtonInput?)] = [
            (.up,pad.dpad.up), (.down,pad.dpad.down), (.left,pad.dpad.left), (.right,pad.dpad.right),
            (.accept,(swap ? faces.back : faces.accept).button(on:pad)),
            (.back,(swap ? faces.accept : faces.back).button(on:pad)),
            (.menu,pad.buttonMenu),(.map,pad.buttonOptions),
            (.west,faces.west.button(on:pad)),(.north,faces.north.button(on:pad)),
            (.lb,pad.leftShoulder),(.rb,pad.rightShoulder),(.l3,pad.leftThumbstickButton),(.r3,pad.rightThumbstickButton)
        ]
        for (key, button) in buttons where button?.isPressed == true { keys.insert(key) }
        if triggers.x > 0.24 { keys.insert(.lt) }
        if triggers.y > 0.24 { keys.insert(.rt) }
    }
}

extension PadReading {
    // Use the same stick threshold to block held directions on pause
    // and to deliver new presses to a menu.
    var menuKeys: Set<PadKey> {
        var result = keys
        if abs(left.x) > abs(left.y) {
            if abs(left.x) > 0.53 { result.insert(left.x > 0 ? .right : .left) }
        } else if abs(left.y) > 0.53 { result.insert(left.y > 0 ? .up : .down) }
        return result
    }

    // The same four switches can be reported as a hat or as either stick.
    // Collapse them before edge detection so a direction is only used once.
    mutating func combineDirections() {
        for v in [left,right] {
            if v.x < -0.5 { keys.insert(.left) }
            if v.x >  0.5 { keys.insert(.right) }
            if v.y < -0.5 { keys.insert(.down) }
            if v.y >  0.5 { keys.insert(.up) }
        }
        if keys.contains(.left) && keys.contains(.right) { keys.subtract([.left,.right]) }
        if keys.contains(.up) && keys.contains(.down) { keys.subtract([.up,.down]) }
        left = .zero
        right = .zero
    }
}

/// One per physical pad. A bare Select opens the map on release. With a
/// face button or shoulder it supplies one of the missing controls. Keep
/// sustained directions independent of Select (also a firmware shortcut).
struct CompactInput {
    enum Context { case buttons, drive, walk, tour, flight, map, panel, studio, replay, freeReplay }
    private var context: Context?
    private var selectHeld = false
    private var selectTap = false, westTap = false
    private var panning = false
    private var previous = Set<PadKey>()
    private var consumed = Set<PadKey>()
    private var gated = Set<PadKey>()
    private static let arrows: Set<PadKey> = [.up,.down,.left,.right]
    private static let chords: [(PadKey,PadKey)] = [
        (.accept,.l3),(.back,.r3),(.west,.up),(.north,.down),(.lb,.lt),(.rb,.rt)
    ]

    mutating func cancel(holding keys:Set<PadKey>) {
        selectHeld = false
        selectTap = false
        westTap = false
        panning = false
        consumed.removeAll()
        previous = keys
        gated = keys
    }

    mutating func route(_ physical:PadReading, in next:Context) -> PadReading {
        defer { previous = physical.keys }
        if next != context {
            selectTap = false
            westTap = false
            panning = false
            context = next
        }
        var r = physical
        gated.formIntersection(r.keys)
        r.keys.subtract(gated)
        consumed.formIntersection(r.keys)
        if !r.keys.contains(.map) { r.keys.subtract(consumed) }
        guard next != .buttons else {
            selectHeld = r.keys.contains(.map)
            return r
        }

        let direction = SIMD2<Float>((r.keys.contains(.right) ? 1:0) - (r.keys.contains(.left) ? 1:0),
                                     (r.keys.contains(.up) ? 1:0) - (r.keys.contains(.down) ? 1:0))
        let moving = next == .drive || next == .walk || next == .flight || next == .freeReplay
        let look = next == .walk || next == .flight || next == .tour || next == .studio || next == .replay || next == .freeReplay
        let pan = next == .map
        if moving { r.keys.subtract(Self.arrows); r.left = direction }

        if r.keys.remove(.map) != nil {
            if !selectHeld { selectTap = true }
            selectHeld = true
            westTap = false
            for (button,action) in Self.chords where r.keys.contains(button) {
                // The player may already be holding gas or boost when
                // asking for the map. Only start shortcuts after Select.
                guard !previous.contains(button) || consumed.contains(button) else { continue }
                r.keys.remove(button)
                selectTap = false
                consumed.insert(button)
                if action == .lt { r.triggers.x = 1 }
                if action == .rt { r.triggers.y = 1 }
                r.keys.insert(action)
            }
        } else {
            selectHeld = false
            if selectTap {
                selectTap = false
                r.keys.insert(.map)
            }
        }

        // Both shoulders have opposing vertical inputs. Together they
        // allow fast flight without holding Select during a long move.
        if next == .flight && r.keys.isSuperset(of:[.lb,.rb]) { r.triggers.y = 1 }
        if look || pan {
            if r.keys.remove(.west) != nil {
                if direction != .zero {
                    panning = true
                    westTap = false
                    r.keys.subtract(Self.arrows)
                    r.left = pan ? direction : .zero
                    if look { r.right = direction }
                } else if !panning { westTap = true }
            } else {
                // Releasing X before the D-pad must not step to a different
                // map stop, select a studio angle, or scrub a replay.
                if panning && !moving {
                    gated.formUnion(r.keys.intersection(Self.arrows))
                    r.keys.subtract(Self.arrows)
                }
                panning = false
                if westTap {
                    westTap = false
                    r.keys.insert(.west)
                }
            }
        }
        return r
    }
}

/// Direction repeat belongs to menu navigation only. A held pedal or Menu
/// press must never confirm the next screen, including after a disconnect.
struct PadEdges {
    private var previous = Set<PadKey>()
    private var repeatAt = 0.0
    private(set) var waiting = true
    mutating func release() { waiting = true; previous.removeAll() }
    // A transition during a held turn blocks the old press alone. New
    // buttons and a change of direction must not require a centered stick.
    mutating func blockCurrent(_ keys:Set<PadKey>) {
        waiting = false
        previous = keys
        repeatAt = .infinity
    }
    mutating func sample(_ state: PadReading, at time: Double, menu: Bool, verticalRepeatOnly: Bool = false) -> Set<PadKey> {
        if waiting {
            waiting = state.active
            return []
        }
        let keys = menu ? state.menuKeys : state.keys
        var events = keys.subtracting(previous)
        let arrows: Set<PadKey> = verticalRepeatOnly ? [.up,.down] : [.up,.down,.left,.right]
        if !events.isDisjoint(with:arrows) { repeatAt = time + 0.36 }
        else if menu && time >= repeatAt {
            events.formUnion(keys.intersection(arrows))
            repeatAt = time + 0.125
        }
        previous = keys
        return events
    }
}

/// Hardware can report both ends of a press between two Metal frames. Keep
/// those presses separate from the polled state, which owns all held inputs.
private final class PadPressBuffer: Sendable {
    private let presses = Mutex(Set<PadKey>())
    func observe(_ button: GCControllerButtonInput, as key: PadKey) {
        button.pressedChangedHandler = { [weak self] _, _, down in
            guard down, let self else { return }
            self.presses.withLock { _ = $0.insert(key) }
        }
    }
    func take() -> Set<PadKey> {
        presses.withLock { pending in
            defer { pending.removeAll(keepingCapacity:true) }
            return pending
        }
    }
}

@MainActor
final class GamePad {
    private(set) var controller: GCController?
    private var engine: CHHapticEngine?
    private var presses = PadPressBuffer()
    private var polled = Set<PadKey>()
    private(set) var kind: PadKind = .generic
    private(set) var detected: PadKind = .generic
    private(set) var preference = PadPreference()
    var layout: PadLayout { preference.layout }
    private(set) var faces = FaceMap.direct
    private var preferenceKey: String?
    var savesLayout: Bool { preferenceKey != nil }
    var edges = PadEdges()
    var compact = CompactInput()
    var reportedName: String? { controller?.vendorName ?? controller?.productCategory }
    var name: String? {
        guard let reportedName else { return nil }
        return layout.model?.title ?? (kind == .zero2 ? kind.title : reportedName)
    }
    var canVibrate: Bool { !kind.isCompact && controller?.haptics != nil }

    @discardableResult func discover() -> Bool {
        let all = GCController.controllers().filter { $0.extendedGamepad != nil }
        if all.contains(where: { $0 === controller }) { return false }
        return attach(all.first,index:0)
    }
    @discardableResult func attach(_ new: GCController?, index: Int) -> Bool {
        if new === controller { return false }
        let lost = controller != nil
        unbind()
        controller = new
        new?.playerIndex = index == 0 ? .index1 : .index2
        preferenceKey = new.flatMap { PadLayout.preferenceKey(for:$0) }
        bind(preferenceKey.map { PadPreference.load($0) } ?? PadPreference())
        return lost
    }

    func choose(_ preset:PadLayout, match:FaceMap? = nil) {
        let new = PadPreference(layout:preset,match:match)
        guard controller != nil, new != preference else { return }
        unbind()
        bind(new)
        if let preferenceKey { preference.save(preferenceKey) }
    }

    private func unbind() {
        if let pad = controller?.extendedGamepad {
            pad.leftShoulder.pressedChangedHandler = nil
            pad.rightShoulder.pressedChangedHandler = nil
            faces.north.button(on:pad).pressedChangedHandler = nil
        }
        presses = PadPressBuffer()
        polled.removeAll()
        engine?.stop()
        engine = nil
    }

    private func bind(_ preset:PadPreference) {
        preference = preset
        detected = .generic
        kind = .generic
        faces = .direct
        compact = CompactInput()
        edges.release()
        guard let controller, let pad = controller.extendedGamepad else { return }
        detected = PadKind(controller.productCategory+" "+(controller.vendorName ?? ""))
        kind = layout.model ?? detected
        faces = preset.match ?? kind.defaultButtons(reportedAs:detected)
        presses.observe(pad.leftShoulder, as:.lb)
        presses.observe(pad.rightShoulder, as:.rb)
        presses.observe(faces.north.button(on:pad), as:.north)
    }
    func takeTaps(_ current: Set<PadKey>) -> Set<PadKey> {
        // A callback for a press already visible at either end of the frame
        // is redundant. This also handles callbacks delivered after polling.
        defer { polled = current }
        return presses.take().subtracting(current).subtracting(polled)
    }
    func read(swap: Bool, zone: Float) -> PadReading {
        guard let pad = controller?.extendedGamepad else { return PadReading() }
        var reading = PadReading(pad,swap:swap,zone:zone,faces:faces)
        if kind.isCompact { reading.combineDirections() }
        return reading
    }
    func pulse(_ intensity: Float, duration: Double = 0.11) {
        guard canVibrate, let haptics = controller?.haptics else { return }
        if engine == nil { engine = haptics.createEngine(withLocality:.default) }
        guard let engine else { return }
        do {
            try engine.start()
            let hit = CHHapticEvent(eventType:.hapticContinuous, parameters:[
                CHHapticEventParameter(parameterID:.hapticIntensity,value:intensity),
                CHHapticEventParameter(parameterID:.hapticSharpness,value:0.42)
            ],relativeTime:0,duration:duration)
            let pattern = try CHHapticPattern(events:[hit],parameters:[])
            try engine.makePlayer(with:pattern).start(atTime:CHHapticTimeImmediate)
        } catch { self.engine = nil }
    }
}

/// Stable physical slots survive a reordered GCController.controllers() array.
/// Never promote a connected player into the other player's missing slot.
@MainActor final class ControllerPair {
    private(set) var pads = [GamePad(),GamePad()]
    var names: [String] { pads.map { $0.name ?? "" } }
    func release() { for pad in pads { pad.edges.release() } }
    func refresh(_ controllers: [GCController], reversed: Bool, paired: Bool) -> Set<Int> {
        let available = controllers.filter { $0.extendedGamepad != nil }
        var lost = Set<Int>()
        for (i,pad) in pads.enumerated() {
            if let controller = pad.controller, !available.contains(where: { $0 === controller }) {
                pad.attach(nil,index:i)
                lost.insert(reversed ? 1-i : i)
            }
        }
        // Outside split screen the remaining pad becomes the primary one.
        // Keep its callbacks and session-only layout intact during the move.
        if !paired && pads[0].controller == nil && pads[1].controller != nil {
            pads.swapAt(0,1)
            pads[0].controller?.playerIndex = .index1
            pads[0].edges.release()
        }
        for (i,pad) in pads.enumerated() where pad.controller == nil {
            if let new = available.first(where: { candidate in !pads.contains { $0.controller === candidate } }) {
                pad.attach(new,index:reversed ? 1-i : i)
            }
        }
        return lost
    }
    func assign(reversed: Bool) {
        for (i,pad) in pads.enumerated() {
            pad.controller?.playerIndex = (i == 0) != reversed ? .index1 : .index2
        }
    }
}
