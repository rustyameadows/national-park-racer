import Foundation

/// One raw input snapshot, after resolving the controller's face labels and
/// selecting this seat's devices. Both sticks use GameController's +Y up.
/// Movement is WASD, arrows are camera input, triggers are (left, right).
struct KartSample: Sendable {
    var left = SIMD2<Float>.zero, right = SIMD2<Float>.zero, triggers = SIMD2<Float>.zero
    var movement = SIMD2<Float>.zero, arrows = SIMD2<Float>.zero
    var gas = false, brake = false, fast = false, slide = false, action = false, rear = false
    var lb = false, rb = false, dpadLeft = false, dpadRight = false
    var rise = false, descend = false
}

/// The polling and press-state rules from kart_controls.gd. No platform
/// callbacks or clocks here. Use a separate value per local seat.
struct KartControls {
    enum Action { case slide, action, fast, jump }
    private struct Buttons: OptionSet {
        let rawValue: UInt16
        static let gas = Self(rawValue: 1), stop = Self(rawValue: 2)
        static let slide = Self(rawValue: 4), fast = Self(rawValue: 8)
        static let action = Self(rawValue: 16), rear = Self(rawValue: 32)
        static let turn = Self(rawValue: 64), walk = Self(rawValue: 256)
        static let rt = Self(rawValue: 512), lt = Self(rawValue: 1024)
        static let jump = Self(rawValue: 2048)
        static let boosts: Self = [.fast, .lt, .rt]
    }

    private var blocked: Buttons = [], previous: Buttons = [], pressed: Buttons = []
    private var rearm = false, grid = false
    private var heldStick = SIMD2<Float>.zero, heldArrows = SIMD2<Float>.zero
    private var arrows = SIMD2<Float>.zero
    private(set) var left = SIMD2<Float>.zero, right = SIMD2<Float>.zero
    private(set) var lt: Float = 0, rt: Float = 0, lift: Float = 0
    private(set) var travel = SIMD2<Float>.zero, look = SIMD2<Float>.zero
    private(set) var rear = false, boost = false, drift = false, use = false, jumpHeld = false
    private(set) var brakeOnly = false

    static func channel(_ v: Float, dead: Float) -> Float {
        guard v.isFinite, abs(v) > dead else { return 0 }
        return (v < 0 ? -1 : 1) * min(1, (abs(v) - dead) / (1 - dead))
    }

    private static func length(_ v: SIMD2<Float>) -> Float { (v.x*v.x + v.y*v.y).squareRoot() }
    private static func unitLimit(_ v: SIMD2<Float>) -> SIMD2<Float> { v / max(1, length(v)) }

    static func cameraStick(_ v: SIMD2<Float>) -> SIMD2<Float> {
        let n = length(v)
        guard n.isFinite, n > 0.16 else { return .zero }
        let a = min(1, (n - 0.16) / 0.84)
        return (v / n) * (a * (0.48 + 0.52 * a))
    }

    private static func sameHold(_ v: SIMD2<Float>, _ held: SIMD2<Float>) -> Bool {
        let n = length(v), h = length(held)
        return n > 0.00001 && h > 0.00001 && v.x*held.x + v.y*held.y > 0.94*n*h && n < h + 0.13
    }

    mutating func resetLook() {
        look = .zero
        rear = false
        blocked.insert(.rear)
        heldStick = right
        heldArrows = arrows
    }

    /// Snapshot immediately if possible. If a device was just rebound, the
    /// first physical sample provides the snapshot instead.
    mutating func release(_ held: KartSample? = nil) {
        rearm = true
        grid = false
        previous = []
        pressed = []
        look = .zero
        travel = .zero
        rear = false
        boost = false
        drift = false
        use = false
        jumpHeld = false
        brakeOnly = false
        lift = 0
        if let held { _ = poll(held, dt: 0, exploring: false) }
    }

    mutating func armGrid() {
        blocked.remove(.gas)
        grid = rearm
    }

    /// An event that begins and ends between polls still produces one edge.
    /// Multiple observations of the same press are idempotent.
    mutating func queue(_ action: Action) {
        guard !rearm else { return }
        let bit: Buttons
        switch action {
        case .slide: bit = .slide
        case .action: bit = .action
        case .fast: bit = .fast
        case .jump: bit = .jump
        }
        guard !blocked.contains(bit) else { return }
        pressed.insert(bit)
        if action == .slide && !blocked.contains(.jump) && !previous.contains(.jump) {
            pressed.insert(.jump)
        }
    }

    mutating func poll(_ s: KartSample, dt: Double, exploring: Bool, autoGas: Bool = false) -> PBInput {
        left = SIMD2(Self.channel(s.left.x, dead: 0.15), Self.channel(s.left.y, dead: 0.15))
        right = Self.cameraStick(s.right)
        lt = Self.channel(max(0, s.triggers.x), dead: 0.055)
        rt = Self.channel(max(0, s.triggers.y), dead: 0.055)
        var side = s.movement.x + left.x + (s.dpadRight ? 1 : 0) - (s.dpadLeft ? 1 : 0)
        var walk = s.movement.y + left.y
        arrows = Self.unitLimit(s.arrows)
        if rearm { heldStick = right; heldArrows = arrows }
        if !Self.sameHold(right, heldStick) { heldStick = .zero }
        if !Self.sameHold(arrows, heldArrows) { heldArrows = .zero }
        var target = heldStick == .zero ? right * 3.25 : .zero
        if heldArrows == .zero { target += arrows * 2.18 }

        var held: Buttons = []
        if s.gas { held.insert(.gas) }
        if s.brake { held.insert(.stop) }
        if s.slide || s.rb { held.insert(.slide) }
        if s.action || s.lb { held.insert(.action) }
        if s.fast { held.insert(.fast) }
        if s.rear { held.insert(.rear) }
        if s.slide || s.lb || s.rb { held.insert(.jump) }
        let old = previous.union(blocked)
        if rt > (old.contains(.rt) ? 0.22 : 0.53) { held.insert(.rt) }
        if lt > (old.contains(.lt) ? 0.22 : 0.53) { held.insert(.lt) }
        if abs(side) > 0.001 { held.insert(.turn) }
        if abs(walk) > 0.001 { held.insert(.walk) }
        if rearm {
            blocked = held
            if grid { blocked.remove(.gas) }
            rearm = false
            grid = false
        }
        blocked.formIntersection(held)
        if blocked.contains(.lt) { lt = 0 }
        if blocked.contains(.rt) { rt = 0 }
        if blocked.contains(.turn) { side = 0 }
        if blocked.contains(.walk) { walk = 0 }
        held.subtract(blocked)
        let rising = held.subtracting(previous)
        pressed.formUnion(rising.intersection([.action, .slide, .jump]))
        if !rising.isDisjoint(with: .boosts) { pressed.insert(.fast) }
        previous = held
        defer { pressed = [] }

        side = max(-1, min(1, side))
        travel = Self.unitLimit(SIMD2(side, max(-1, min(1, walk))))
        drift = held.contains(.slide)
        use = held.contains(.action)
        jumpHeld = held.contains(.jump)
        boost = !held.isDisjoint(with: .boosts)
        rear = held.contains(.rear)
        lift = (drift && s.rb || use && s.rise ? 1 : 0) - (use && s.lb || s.descend ? 1 : 0)
        if rear { target = .zero }
        let elapsed = dt.isFinite ? max(0, dt) : 0
        let gain = Float(1 - exp(-elapsed * (target == .zero ? 48 : 29)))
        look += (target - look) * gain
        if look.x*look.x + look.y*look.y < 0.0001 { look = .zero }

        let stop = held.contains(.stop), gas = held.contains(.gas)
        brakeOnly = stop && (gas || (exploring && boost))
        var input = PBInput()
        input.throttle = !stop && (gas || (exploring ? boost : autoGas)) ? 1 : 0
        input.brake = stop ? 1 : 0
        input.brakeOnly = brakeOnly ? 1 : 0
        input.steer = Double(side)
        input.jump = (exploring ? jumpHeld : drift) ? 1 : 0
        input.jumpPressed = pressed.contains(exploring ? .jump : .slide) ? 1 : 0
        input.boost = boost ? 1 : 0
        input.boostPressed = pressed.contains(.fast) ? 1 : 0
        input.itemPressed = !exploring && pressed.contains(.action) ? 1 : 0
        return input
    }
}
