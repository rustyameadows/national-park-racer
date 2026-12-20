import Foundation
import simd

@main struct ControlTests {
    static let dt = 1.0 / 60
    static func main() throws {
        let routes = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        sticks()
        edges()
        explore()
        try race(routes)
        try scenic(routes)
    }

    static func sticks() {
        var c = KartControls()
        for i in 0..<64 {
            let a = Float(i) * Float.pi / 32
            let aim = SIMD2(cos(a), sin(a))
            for stick: SIMD2<Float> in [.zero, SIMD2(0, 1), SIMD2(0, -1), SIMD2(-0.58, 0.94), SIMD2(0.72, -0.5)] {
                for b in 0..<4 {
                    let gas = (b & 1) != 0, stop = (b & 2) != 0
                    let s = KartSample(left: stick, right: aim, gas: gas, brake: stop)
                    let p = c.poll(s, dt: dt, exploring: false)
                    precondition(abs(p.steer - Double(KartControls.channel(stick.x, dead: 0.15))) < 1e-6)
                    precondition(p.throttle == (gas && !stop ? 1 : 0) && p.brake == (stop ? 1 : 0))
                    precondition(p.brakeOnly == (gas && stop ? 1 : 0))
                    precondition(simd_dot(c.right, aim) > 0.999 && !c.boost && !c.drift && !c.use)
                }
            }
        }
        var s = KartSample(left: SIMD2(0.12, 0.98), right: SIMD2(0.10, -0.1), triggers: SIMD2(0.03, 0.05))
        let p = c.poll(s, dt: dt, exploring: true)
        precondition(p.throttle == 0 && p.steer == 0 && c.right == .zero && c.travel.y > 0.95)
        s.gas = true
        s.right = SIMD2(0.58, 0.1)
        _ = c.poll(s, dt: dt, exploring: true)
        c.resetLook()
        precondition(c.poll(s, dt: dt, exploring: true).throttle == 1 && c.look == .zero)
        s.arrows = SIMD2(-1, 0)
        _ = c.poll(s, dt: dt, exploring: true)
        precondition(c.look.x < -0.1)
        c.resetLook()
        s.right = SIMD2(0, 1)
        _ = c.poll(s, dt: dt, exploring: true)
        precondition(c.look.x == 0 && c.look.y > 0.1)
        precondition(abs(c.look.y - 3.25 * Float(1 - exp(-29 * dt))) < 1e-6)
        s = KartSample(movement: SIMD2(1, 1), slide: true, action: true, rise: true)
        _ = c.poll(s, dt: dt, exploring: true)
        precondition(c.lift == 1 && abs(simd_length(c.travel) - 1) < 0.00001)
        s = KartSample(slide: true)
        _ = c.poll(s, dt: dt, exploring: true)
        precondition(c.lift == 0)
        print("PASS • 1,280 stick and pedal combinations, independent look, recenter and flight controls")
    }

    static func edges() {
        var c = KartControls()
        func poll(_ s: KartSample) -> PBInput { c.poll(s, dt: dt, exploring: false) }
        for axis: SIMD2<Float> in [SIMD2(1, 0), SIMD2(0, 1), SIMD2(1, 1)] {
            _ = poll(KartSample())
            var s = KartSample(triggers: axis * 0.53, gas: true)
            precondition(poll(s).boostPressed == 0)
            s.lb = true
            s.rb = true
            s.triggers = axis
            let p = poll(s)
            precondition(p.boostPressed == 1 && p.itemPressed == 1 && p.jumpPressed == 1 && p.throttle == 1)
            for i in 0..<90 {
                s.triggers = axis * (i.isMultiple(of: 2) ? 1 : 0.32)
                let p = poll(s)
                precondition(p.boost == 1 && p.boostPressed == 0 && p.itemPressed == 0 && p.jumpPressed == 0)
            }
            precondition(poll(KartSample(triggers: axis * 0.15)).boost == 0)
        }
        var s = KartSample(triggers: SIMD2(1, 0), gas: true, lb: true, rb: true)
        c.release(s)
        c.armGrid()
        let grid = poll(s)
        precondition(grid.throttle == 1 && grid.boost == 0 && grid.itemPressed == 0 && grid.jump == 0)
        s.triggers.y = 1
        precondition(poll(s).boostPressed == 1)
        s.fast = true
        precondition(poll(s).boostPressed == 1)
        s.triggers.x = 0
        precondition(poll(s).boostPressed == 0)
        s.triggers.x = 1
        precondition(poll(s).boostPressed == 1)
        c.release()
        precondition(poll(s).throttle == 0)
        s.right = SIMD2(1, 0)
        precondition(poll(s).boost == 0 && c.look.x > 0)
        _ = poll(KartSample())
        c.queue(.action)
        c.queue(.fast)
        c.queue(.slide)
        let edge = poll(KartSample())
        precondition(edge.jumpPressed == 1 && edge.itemPressed == 1 && edge.boostPressed == 1)
        let next = poll(KartSample())
        precondition(next.jumpPressed == 0 && next.itemPressed == 0 && next.boostPressed == 0)
        print("PASS • trigger hysteresis, overlapping shoulder and boost edges, rearm and sub-frame taps")
    }

    static func explore() {
        guard let core = PBExploreCreate({ _, _, _, _, _ in 0 }, nil) else { preconditionFailure() }
        defer { PBExploreDestroy(core) }
        var controls = KartControls()
        func reset() {
            controls = KartControls()
            precondition(PBExploreReset(core, 0, 0, 0) == 1)
        }
        func step(_ s: KartSample) -> PBPose {
            PBExploreStep(core, dt, controls.poll(s, dt: dt, exploring: true))
        }
        reset()
        let rest = KartSample()
        for _ in 0..<60 { _ = step(KartSample(brake: true, fast: true)) }
        precondition(PBExplorePose(core).speed == 0 && PBExplorePose(core).boosting == 0)
        for _ in 0..<13 { precondition(step(KartSample(brake: true)).speed == 0) }
        precondition(step(KartSample(brake: true)).speed < 0)
        reset()
        for i in 0..<72 {
            let p = step(KartSample(lb: i < 31, rb: i >= 20))
            precondition(p.airborne == 0 && p.charging != 0)
        }
        let launch = step(rest)
        precondition(launch.jumpPower == 1 && launch.airborne == 1 && launch.launchNumber == 1)
        var trick = false, bounce = false
        var trace = [Double]()
        for i in 0..<160 {
            let p = step(KartSample(slide: i >= 8))
            precondition(p.launchNumber == 1 && p.charging == 0)
            if p.trick > 0.97 { trick = true }
            if p.rebounding != 0 { bounce = true; precondition(p.trick == 0) }
            trace.append(p.y)
        }
        precondition(trick && bounce && step(rest).airborne == 0)
        reset()
        for _ in 0..<72 { _ = step(KartSample(slide: true)) }
        _ = step(rest)
        for y in trace { precondition(step(rest).y == y, "A trick must not add any thrust") }
        reset()
        for i in 0..<150 {
            let p = step(KartSample(triggers: SIMD2(1, 0), gas: true, brake: i >= 60))
            if i == 59 { precondition(p.boosting == 1 && p.velocityZ < -10) }
            if i >= 60 { precondition(p.boosting == 0) }
        }
        precondition(abs(PBExplorePose(core).speed) < 0.1)
        reset()
        for _ in 0..<20 { _ = step(KartSample(gas: true)) }
        let moving = PBExplorePose(core)
        PBExploreHalt(core)
        let parked = PBExplorePose(core)
        precondition(moving.speed > 0 && moving.z == parked.z && moving.heading == parked.heading)
        precondition(parked.ticks == moving.ticks && parked.velocityZ == 0 && parked.speed == 0)
        print("PASS • Explore brake detent, shared shoulder charge, one airborne salute, identical no-thrust replay")
    }

    static func race(_ routes: URL) throws {
        let r = try RaceSession(code: "JOTR", mode: .timeTrial, routes: routes, itemSeed: 32, rules: .full)
        var c = KartControls()
        func step(_ s: KartSample) { r.step(dt, c.poll(s, dt: dt, exploring: false)) }
        let stop = KartSample(brake: true), gas = KartSample(gas: true)
        for _ in 0..<171 { step(KartSample()) }
        let start = r.karts[0].station
        for _ in 0..<13 { step(stop); precondition(r.karts[0].station == start) }
        for _ in 0..<80 { step(stop) }
        precondition(r.hud.speed == -4.9 && r.karts[0].station < start - 4)
        for _ in 0..<45 { step(KartSample(gas: true, brake: true)) }
        precondition(r.hud.speed == 0)
        for _ in 0..<1400 where r.hud.item == nil { step(gas) }
        precondition(r.hud.item != nil && r.hud.pickups == 1)
        step(KartSample(gas: true, lb: true))
        precondition(r.hud.uses == 1)
        let station = r.karts[0].station, elapsed = r.raceTime, bank = r.hud.bank
        r.toggleItems()
        precondition(r.rules == .boosts && r.pickups.isEmpty && r.effects.isEmpty)
        r.toggleItems()
        precondition(r.rules == .full && !r.pickups.isEmpty && r.hud.bank == bank && r.raceTime == elapsed)
        precondition(r.karts[0].station == station && r.hud.uses == 1)
        // A reverse crossing followed by a forward crossing must not
        // manufacture another lap or award the same supply row twice.
        let gate = r.pickups[0].station
        for _ in 0..<480 where r.karts[0].station >= gate - 3 { step(stop) }
        precondition(r.karts[0].station < gate)
        for _ in 0..<200 where r.karts[0].station < gate + 2 { step(gas) }
        precondition(r.karts[0].station > gate && r.hud.pickups == 1 && r.hud.laps.isEmpty)
        let split = try RaceSession(code: "YOSE", routes: routes, secondDriver: 1)
        split.toggleAutomatic(seat: 1)
        for _ in 0..<320 { split.step(dt) }
        precondition(!split.hud.watching && split.secondHUD?.watching == true && split.karts[1].speed > 8)
        let p = split.karts[1].position
        split.toggleAutomatic(seat: 1)
        precondition(split.karts[1].position == p && split.secondHUD?.watching == false)
        split.reset(watching:true)
        precondition(!split.hud.watching && split.secondHUD?.watching == false && split.hud.total == 12)
        r.reset(watching:false)
        precondition(r.mode == .timeTrial && r.hud.total == 1)
        let plain = try RaceSession(code: "JOTR", routes: routes, rules: .driving)
        plain.toggleItems()
        precondition(plain.rules == .driving)
        print("PASS • race reverse, two-pedal parking, badge edge, paused item rules and independent automatic seats")
    }

    static func scenic(_ routes: URL) throws {
        var total = 0
        for code in RaceRoute.codes {
            let route = try RaceRoute(code: code, routes: routes)
            var inShot = false, count = 0
            for d in stride(from: 0.0, to: route.length, by: 2) {
                let shot = RaceScenic.shot(route, d, path: 2, anchor: route.point(d))
                if let shot {
                    if !inShot { count += 1 }
                    precondition(simd_distance(shot.eye, shot.target) > 0.5 && (26...70).contains(shot.fov))
                }
                inShot = shot != nil
            }
            precondition(count >= 2)
            total += count
        }
        // Start at the back so an AI driver cannot push the stationary kart
        // out of the grid during the manual replay below.
        let watch = try RaceSession(code: "JOTR", mode: .watch, backRow:true, routes: routes)
        for _ in 0..<2600 where watch.scenic == nil { watch.step(dt) }
        precondition(watch.scenic?.fov == 45)
        watch.touring = false
        precondition(watch.scenic == nil)
        watch.touring = true
        watch.toggleAutomatic()
        precondition(!watch.hud.watching && watch.scenic == nil)
        watch.toggleItems()
        watch.reset(watching:true)
        precondition(watch.touring && watch.hud.watching && watch.mode == .watch)
        watch.reset()
        precondition(watch.hud.watching)
        watch.reset(watching:false)
        precondition(!watch.hud.watching && watch.mode == .race && watch.rules == .full)
        for _ in 0..<240 { watch.step(dt) }
        precondition(watch.hud.speed == 0)
        print("PASS • \(total) authored camera intervals across \(RaceRoute.codes.count) circuits, manual override and takeover")
    }
}
