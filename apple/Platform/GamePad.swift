import Foundation
import GameController
import CoreHaptics
import Synchronization

enum PadKind: String, CaseIterable {
    case xbox, ps4, ps5, nintendo = "switch", generic
    init(_ name: String) {
        let n = name.lowercased()
        if n.contains("dualsense") || n.contains("playstation 5") { self = .ps5 }
        else if n.contains("dualshock") || n.contains("playstation") { self = .ps4 }
        else if n.contains("switch") || n.contains("nintendo") || n.contains("joy-con") { self = .nintendo }
        else if n.contains("xbox") { self = .xbox }
        else { self = .generic }
    }
    var isPS: Bool { self == .ps4 || self == .ps5 }
    var start: String { isPS ? "Options" : self == .nintendo ? "+" : "Menu" }
    var view: String { isPS ? "Create" : self == .nintendo ? "−" : "View" }
    var leftShoulder: String { isPS ? "L1" : self == .nintendo ? "L" : "LB" }
    var shoulder: String { isPS ? "R1" : self == .nintendo ? "R" : "RB" }
    var triggers: String { isPS ? "L2 / R2" : self == .nintendo ? "ZL / ZR" : "LT / RT" }
    var north: String { isPS ? "△" : "Y" }
    var west: String { isPS ? "□" : "X" }
    func confirm(swapped: Bool) -> String {
        isPS ? (swapped ? "○" : "×") : (swapped ? "B" : "A")
    }
    func cancel(swapped: Bool) -> String { confirm(swapped: !swapped) }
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
    var edges = PadEdges()
    var name: String? { controller.map { $0.vendorName ?? $0.productCategory } }
    var canVibrate: Bool { controller?.haptics != nil }

    @discardableResult func discover() -> Bool {
        let all = GCController.controllers().filter { $0.extendedGamepad != nil }
        if all.contains(where: { $0 === controller }) { return false }
        return attach(all.first,index:0)
    }
    @discardableResult func attach(_ new: GCController?, index: Int) -> Bool {
        if new === controller { return false }
        let lost = controller != nil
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
        controller = new
        kind = .generic
        if let new {
            kind = PadKind(new.productCategory+" "+(new.vendorName ?? ""))
            new.playerIndex = index == 0 ? .index1 : .index2
            if let pad = new.extendedGamepad {
                presses.observe(pad.leftShoulder, as:.lb)
                presses.observe(pad.rightShoulder, as:.rb)
                presses.observe(kind == .nintendo ? pad.buttonX : pad.buttonY, as:.north)
            }
        }
        edges.release()
        return lost
    }
    func takeTaps(_ current: Set<PadKey>) -> Set<PadKey> {
        // A callback for a press already visible at either end of the frame
        // is redundant. This also handles callbacks delivered after polling.
        defer { polled = current }
        return presses.take().subtracting(current).subtracting(polled)
    }
    func read(swap: Bool, zone: Float) -> PadReading {
        guard let pad = controller?.extendedGamepad else { return PadReading() }
        return PadReading(pad,swap:(kind == .nintendo) != swap,zone:zone,swapXY:kind == .nintendo)
    }
    func pulse(_ intensity: Float, duration: Double = 0.11) {
        guard let haptics = controller?.haptics else { return }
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
