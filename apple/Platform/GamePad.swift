import Foundation
import GameController
import CoreHaptics
import Synchronization
import IOKit
import CryptoKit

enum PadKind: String, CaseIterable {
    case xbox, ps4, ps5, nintendo = "switch", generic, compact, zero2
    init(_ name: String) {
        let n = name.lowercased()
        let model = n.filter { $0.isLetter || $0.isNumber }
        if model.contains("8bitdozero2") || model.contains("8bitzero2") { self = .zero2 }
        else if n.contains("dualsense") || n.contains("playstation 5") { self = .ps5 }
        else if n.contains("dualshock") || n.contains("playstation") { self = .ps4 }
        else if n.contains("switch") || n.contains("nintendo") || n.contains("joy-con") { self = .nintendo }
        else if n.contains("xbox") { self = .xbox }
        else { self = .generic }
    }
    var isCompact: Bool { self == .zero2 || self == .compact }
    var reversedFaces: Bool { self == .nintendo || self == .zero2 }
    var isPS: Bool { self == .ps4 || self == .ps5 }
    var start: String { isCompact ? "Start" : isPS ? "Options" : self == .nintendo ? "+" : "Menu" }
    var view: String { isCompact ? "Select" : isPS ? "Create" : self == .nintendo ? "−" : "View" }
    var leftShoulder: String { isPS ? "L1" : self == .nintendo || isCompact ? "L" : "LB" }
    var shoulder: String { isPS ? "R1" : self == .nintendo || isCompact ? "R" : "RB" }
    var triggers: String { isCompact ? "Select + L / R" : isPS ? "L2 / R2" : self == .nintendo ? "ZL / ZR" : "LT / RT" }
    var north: String { isPS ? "△" : "Y" }
    var west: String { isPS ? "□" : "X" }
    func confirm(swapped: Bool) -> String {
        isPS ? (swapped ? "○" : "×") : (swapped ? "B" : "A")
    }
    func cancel(swapped: Bool) -> String { confirm(swapped: !swapped) }
}

/// Mac mode on the Zero 2 presents as a DualShock 4, including its sticks and
/// haptics. Never select it solely from a Sony product category. The two
/// compact presets differ in the order of the printed face buttons.
enum PadLayout: String, CaseIterable {
    case automatic, zero2, dpad
    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .zero2: "8BitDo Zero 2"
        case .dpad: "D-pad · ABXY"
        }
    }

    func kind(for name:String) -> PadKind {
        switch self {
        case .automatic: PadKind(name)
        case .zero2: .zero2
        case .dpad: .compact
        }
    }

    // Read the registry only on connection. GameController has no public
    // unique ID. If several DS4 profiles are present we can't pair them
    // reliably with HID records, so keep ambiguous choices session-only.
    private static func wirelessID() -> String? {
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
                  value("VendorID") as? Int == 0x054c, value("ProductID") as? Int == 0x05c4,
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
        if PadKind(category+" "+vendor) == .ps4 {
            guard visible.filter({ PadKind($0.productCategory+" "+($0.vendorName ?? "")) == .ps4 }).count == 1,
                  let unique = wirelessID() else { return nil }
            identity = "DS4/" + unique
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
    init(_ pad: GCExtendedGamepad, swap: Bool, zone: Float, swapXY: Bool = false) {
        func stick(_ d: GCControllerDirectionPad) -> SIMD2<Float> {
            SIMD2(Self.axis(d.xAxis.value,zone:zone),Self.axis(d.yAxis.value,zone:zone))
        }
        left = stick(pad.leftThumbstick)
        right = stick(pad.rightThumbstick)
        triggers = SIMD2(pad.leftTrigger.value,pad.rightTrigger.value)
        let buttons: [(PadKey, GCControllerButtonInput?)] = [
            (.up,pad.dpad.up), (.down,pad.dpad.down), (.left,pad.dpad.left), (.right,pad.dpad.right),
            (.accept,swap ? pad.buttonB : pad.buttonA), (.back,swap ? pad.buttonA : pad.buttonB),
            (.menu,pad.buttonMenu),(.map,pad.buttonOptions),(.west,swapXY ? pad.buttonY:pad.buttonX),(.north,swapXY ? pad.buttonX:pad.buttonY),
            (.lb,pad.leftShoulder),(.rb,pad.rightShoulder),(.l3,pad.leftThumbstickButton),(.r3,pad.rightThumbstickButton)
        ]
        for (key, button) in buttons where button?.isPressed == true { keys.insert(key) }
        if triggers.x > 0.24 { keys.insert(.lt) }
        if triggers.y > 0.24 { keys.insert(.rt) }
    }
}

extension PadReading {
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
    mutating func sample(_ state: PadReading, at time: Double, menu: Bool) -> Set<PadKey> {
        if waiting {
            waiting = state.active
            return []
        }
        var keys = state.keys
        if menu {
            if abs(state.left.x) > abs(state.left.y) {
                if abs(state.left.x) > 0.53 { keys.insert(state.left.x > 0 ? .right : .left) }
            } else if abs(state.left.y) > 0.53 { keys.insert(state.left.y > 0 ? .up : .down) }
        }
        var events = keys.subtracting(previous)
        let arrows: Set<PadKey> = [.up,.down,.left,.right]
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
    private(set) var layout: PadLayout = .automatic
    private var preferenceKey: String?
    var savesLayout: Bool { preferenceKey != nil }
    var edges = PadEdges()
    var compact = CompactInput()
    var name: String? {
        guard let controller else { return nil }
        if kind == .zero2 { return "8BitDo Zero 2" }
        return controller.vendorName ?? controller.productCategory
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
        let saved = preferenceKey.flatMap { UserDefaults.standard.string(forKey:$0) }
        bind(saved.flatMap(PadLayout.init(rawValue:)) ?? .automatic)
        return lost
    }

    func choose(_ preset:PadLayout) {
        guard controller != nil, preset != layout else { return }
        unbind()
        bind(preset)
        if let preferenceKey {
            if preset == .automatic { UserDefaults.standard.removeObject(forKey:preferenceKey) }
            else { UserDefaults.standard.set(preset.rawValue,forKey:preferenceKey) }
        }
    }

    private func unbind() {
        if let pad = controller?.extendedGamepad {
            pad.leftShoulder.pressedChangedHandler = nil
            pad.rightShoulder.pressedChangedHandler = nil
            pad.buttonX.pressedChangedHandler = nil
            pad.buttonY.pressedChangedHandler = nil
        }
        presses = PadPressBuffer()
        polled.removeAll()
        engine?.stop()
        engine = nil
    }

    private func bind(_ preset:PadLayout) {
        layout = preset
        kind = .generic
        compact = CompactInput()
        edges.release()
        guard let controller, let pad = controller.extendedGamepad else { return }
        kind = preset.kind(for:controller.productCategory+" "+(controller.vendorName ?? ""))
        presses.observe(pad.leftShoulder, as:.lb)
        presses.observe(pad.rightShoulder, as:.rb)
        presses.observe(kind.reversedFaces ? pad.buttonX : pad.buttonY, as:.north)
    }
    func takeTaps(_ current: Set<PadKey>) -> Set<PadKey> {
        // A callback for a press already visible at either end of the frame
        // is redundant. This also handles callbacks delivered after polling.
        defer { polled = current }
        return presses.take().subtracting(current).subtracting(polled)
    }
    func read(swap: Bool, zone: Float) -> PadReading {
        guard let pad = controller?.extendedGamepad else { return PadReading() }
        var reading = PadReading(pad,swap:kind.reversedFaces != swap,zone:zone,swapXY:kind.reversedFaces)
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
    let pads = [GamePad(),GamePad()]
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
        if !paired && pads[0].controller == nil { pads[1].attach(nil,index:1) }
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
