import Foundation
import simd

/// Pass the staged routes directory or the repository root. No renderer,
/// window, audio device or GPU is required for these replay checks.
@main
struct RaceTests {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try controls(root)
        try driftRelease(root)
        try alternatePaths(root)
        try formats(root)
        try pinTiming(root)
        try splitControls(root)
        try splitFinish(root)
        try traction(root)
        try determinism(root)
        try allCourses(root)
        try fullField(root)
    }

    private static func splitControls(_ root: URL) throws {
        let race = try RaceSession(code: "JOTR", driver: 9, routes: root, itemSeed: 31, rules: .full, secondDriver: 2)
        precondition(race.isSplit && !race.complete && race.hud.place == 5 && race.secondHUD?.place == 6)
        precondition(race.karts[0].driver == 9 && race.karts[1].driver == 2)
        precondition(race.karts[0].lane == -race.karts[1].lane && race.karts[0].station == race.karts[1].station)
        precondition(Set(race.karts.map(\.driver)).count == 12)
        let duplicate = try RaceSession(code: "JOTR", driver: 11, backRow: true, routes: root, secondDriver: 11)
        precondition(duplicate.karts[1].driver == 0 && duplicate.hud.place == 12 && duplicate.secondHUD?.place == 11)
        precondition(duplicate.karts[0].station == duplicate.karts[1].station)
        for _ in 0..<163 { race.step(1 / 60) }
        race.requestBoost()
        race.requestBoost(seat: 1)
        race.release()
        race.requestBoost(seat: -1)
        race.requestBoost(seat: 2)
        race.requestBoost(seat: 1)
        race.requestBoost(seat: 1)
        var first = PBInput(), second = PBInput()
        first.throttle = 1
        second.throttle = 1
        for _ in 0..<9 { race.step(1 / 60, first, second: second) }
        precondition(race.hud.boosts == 1 && race.hud.boost == 0)
        precondition(race.secondHUD?.boosts == 0 && (race.secondHUD?.boost ?? 0) > 0)
        for _ in 0..<55 { race.step(1 / 60, first, second: second) }
        first.jumpPressed = 1
        race.step(1 / 120, first, second: second)
        first.jumpPressed = 0
        race.step(1 / 120, first, second: second)
        precondition(race.karts[0].pose.airborne == 1 && race.karts[1].pose.airborne == 0)
        for _ in 0..<22 { race.step(1 / 60, first, second: second) }
        second.jumpPressed = 1
        race.step(1 / 60, first, second: second)
        precondition(race.karts[0].pose.airborne == 0 && race.karts[1].pose.airborne == 1)
        second.jumpPressed = 0
        for _ in 0..<1600 {
            race.step(1 / 60, first, second: second)
            if race.hud.item != nil && race.secondHUD?.item != nil && !race.hud.stunned && race.secondHUD?.stunned == false {
                break
            }
        }
        guard let firstItem = race.hud.item, race.secondHUD?.item != nil else {
            preconditionFailure("Both local seats must collect from the shared board")
        }
        precondition(race.hud.uses == 0 && race.secondHUD?.uses == 0)
        // Empty a cell first so even a spare Sunburst can be used.
        for seat in 0...1 { race.requestBoost(seat: seat) }
        race.step(1 / 60, first, second: second)
        race.useItem(seat: 1)
        race.step(1 / 120, first, second: second)
        precondition(race.secondHUD?.uses == 0)
        race.step(1 / 120, first, second: second)
        precondition(race.secondHUD?.uses == 1 && race.hud.uses == 0 && race.hud.item == firstItem)
        race.useItem()
        race.step(1 / 60, first, second: second)
        precondition(race.hud.uses == 1 && race.secondHUD?.uses == 1)
        race.reset()
        precondition(race.hud.pickups == 0 && race.secondHUD?.pickups == 0 && race.effects.isEmpty)
        precondition(race.hud.countdown == 3 && race.secondHUD?.countdown == 3)
        race.toggleAutomatic(seat:1)
        race.toggleAutomatic(seat:1)
        precondition(!race.hud.usedAutomatic && race.secondHUD?.usedAutomatic == true && race.secondHUD?.watching == false)
        race.reset()
        precondition(!race.hud.usedAutomatic && race.secondHUD?.usedAutomatic == false)
        precondition(race.karts[0].pose.ticks == 0 && race.karts[1].pose.ticks == 0)
        print("Split grid, independent trigger, hop and item queues, release and reset passed")
    }

    private static func splitFinish(_ root: URL) throws {
        let race = try RaceSession(code: "MORA", driver: 6, difficulty: 1, backRow: true,
                                   routes: root, itemSeed: 123, rules: .full, secondDriver: 4)
        func replay(leader: Int, hz: Int) -> ([Double], [Double], [Int]) {
            race.reset()
            var moving = PBInput()
            moving.throttle = 1
            var winner: RaceHUD?, winningPosition: SIMD3<Float>?
            for frame in 0..<(hz * 420) {
                let slow = frame < hz * 75 ? PBInput() : moving
                if frame.isMultiple(of: hz) {
                    for seat in 0...1 where seat == leader || frame >= hz * 75 {
                        if (frame / hz).isMultiple(of: 6) { race.requestBoost(seat: seat) }
                        race.useItem(seat: seat)
                    }
                }
                race.step(1 / Double(hz), leader == 0 ? moving : slow, second: leader == 1 ? moving : slow)
                guard let b = race.secondHUD else { preconditionFailure("Lost second seat") }
                let a = race.hud
                precondition(race.karts[0].pose.ticks == race.karts[1].pose.ticks)
                if !a.finished && !b.finished { precondition(a.elapsed == b.elapsed) }
                if a.finished != b.finished {
                    let first = leader == 0 ? a : b, waiting = leader == 0 ? b : a
                    precondition(!race.complete && first.finished && !waiting.finished)
                    if let winner {
                        precondition(winner.elapsed == first.elapsed && winner.place == first.place)
                        precondition(race.karts[leader].position == winningPosition)
                    } else {
                        winner = first
                        winningPosition = race.karts[leader].position
                    }
                    precondition(!race.karts[leader].visible && race.karts[1 - leader].visible)
                }
                if race.complete { break }
            }
            guard let b = race.secondHUD, let winner else { preconditionFailure("Missing split finish") }
            let a = race.hud
            precondition(race.complete && a.finished && b.finished && a.laps.count == 3 && b.laps.count == 3)
            precondition(a.uses > 0 && b.uses > 0 && winner.elapsed < max(a.elapsed, b.elapsed))
            precondition(race.standings[a.place - 1] == race.driver && race.standings[b.place - 1] == race.secondDriver)
            precondition(leader == 0 ? a.place < b.place : b.place < a.place)
            let result = race.raceTime
            race.step(0.1, moving, second: moving)
            precondition(race.raceTime == result && race.hud.elapsed == a.elapsed && race.secondHUD?.elapsed == b.elapsed)
            return (a.laps, b.laps, race.standings)
        }
        let reference = replay(leader: 0, hz: 30)
        let repeated = replay(leader: 0, hz: 120)
        precondition(reference.0 == repeated.0 && reference.1 == repeated.1 && reference.2 == repeated.2)
        _ = replay(leader: 1, hz: 60)
        print("Split full races passed in both finish orders with matching 30/120 Hz seeded replays")
    }

    private static func traction(_ root: URL) throws {
        let race = try RaceSession(code: "JOTR", mode: .timeTrial, routes: root)
        func brake(damp: Double = 0, frost: Double = 0, grit: Double = 0) -> Double {
            race.setWeather(damp: 0, frost: 0, grit: 0)
            race.reset()
            var input = PBInput()
            input.throttle = 1
            for _ in 0..<291 { race.step(1 / 60, input) }
            race.setWeather(damp: damp, frost: frost, grit: grit)
            input.brake = 1
            for _ in 0..<12 { race.step(1 / 60, input) }
            return race.hud.speed
        }
        let clear = brake(), dust = brake(grit: 1), rain = brake(damp: 1), snow = brake(frost: 1)
        precondition(clear < dust && dust < rain && rain < snow)
        precondition(brake(damp: .nan, frost: -1, grit: .infinity) == clear)
        print("Dust, rain and snow braking distances follow the shared tire grip model")
    }

    private static func controls(_ root: URL) throws {
        let race = try RaceSession(code: "JOTR", driver: 8, mode: .watch, difficulty: 2, backRow: true, routes: root)
        precondition(race.hud.total == 12 && race.hud.place == 12 && race.karts[0].driver == 8)
        precondition(Set(race.karts.map(\.driver)).count == 12 && race.hud.watching)
        let start = race.karts[0].station
        for _ in 0..<170 { race.step(1 / 60) }
        precondition(race.hud.countdown == 1 && race.karts[0].station == start && race.hud.elapsed == 0)
        race.step(1 / 60)
        precondition(race.hud.go && race.hud.countdown == 0)
        for _ in 0..<240 { race.step(1 / 60) }
        precondition(race.hud.speed > 10 && race.karts[0].station > 0)
        let before = race.karts[0]
        race.takeOver()
        precondition(race.mode == .race && race.hud.usedAutomatic && !race.hud.watching && race.karts[0].position == before.position)
        let trial = try RaceSession(code: "JOTR", mode: .timeTrial, routes: root)
        precondition(trial.hud.total == 1 && trial.hud.place == 1)
        var input = PBInput()
        input.throttle = 1
        for _ in 0..<162 { trial.step(1 / 60, input) }
        input.boost = 1
        trial.step(1 / 120, input)
        input.boost = 0
        for _ in 0..<19 { trial.step(1 / 120, input) }
        precondition(trial.hud.go && trial.hud.boosts == 0 && trial.hud.boost > 0)
        for _ in 0..<120 { trial.step(1 / 60, input) }
        let speed = trial.hud.speed
        precondition(speed > 20 && trial.hud.gear >= 2)
        let lane = trial.karts[0].lane
        input.steer = 1
        input.jump = 1
        trial.step(1 / 60, input)
        precondition(trial.karts[0].pose.airborne == 1)
        for _ in 0..<21 { trial.step(1 / 60, input) }
        precondition(trial.karts[0].pose.airborne == 0 && trial.karts[0].lane > lane && trial.hud.drift > 0.9)
        trial.release()
        input = PBInput()
        input.brake = 1
        for _ in 0..<105 { trial.step(1 / 60, input) }
        precondition((-4.91 ..< -1).contains(trial.hud.speed) && trial.hud.drift == 0)
        trial.reset()
        precondition(trial.hud.elapsed == 0 && trial.hud.boosts == 1 && trial.hud.countdown == 3)
        trial.step(9)
        precondition(trial.karts[0].pose.ticks == 6)
        trial.step(.nan)
        precondition(trial.karts[0].pose.ticks == 6)
        // Even a no-steer replay stays on the bounded course through three laps.
        input = PBInput()
        input.throttle = 1
        for _ in 0..<4200 where !trial.hud.finished { trial.step(0.1, input) }
        precondition(trial.hud.finished && trial.hud.place == 1 && trial.hud.laps.count == 3)
        print("Controls passed. JOTR solo \(String(format: "%.3f", trial.hud.elapsed))s")
    }

    private static func driftRelease(_ root: URL) throws {
        let race = try RaceSession(code: "JOTR", mode: .timeTrial, routes: root)
        var input = PBInput(), holding = false, charged = false
        input.throttle = 1
        for _ in 0..<600 {
            let car = race.karts[0], bend = race.route.curve(car.station + 3)
            if race.hud.driftLevel > 0 { charged = true; holding = false }
            if !holding && !charged && car.speed > 12 && abs(bend) > 0.24 && race.route.curve(car.station + 18) * bend > 0.09 {
                holding = true
                input.steer = bend < 0 ? -0.3 : 0.3
            } else {
                input.steer = holding ? min(1, max(-1, -car.lane * 0.5)) : 0
            }
            input.jump = holding ? 1 : 0
            race.step(1 / 60, input)
            if race.hud.boost > 0 { break }
        }
        precondition(charged && race.hud.boost > 0 && race.hud.boosts >= 1)
        print("Manual drift released a kick without spending a cell")
    }

    private static func alternatePaths(_ root: URL) throws {
        for (delay, boost, expectJump) in [(0, true, false), (90, false, false), (90, true, true)] {
            let race = try RaceSession(code: "JOTR", mode: .timeTrial, routes: root)
            precondition(race.route.branches.count == 2)
            let sand = race.route.branches[0].start, jump = race.route.branches[1].start
            var input = PBInput(), tookSand = false, tookJump = false, landed = false, rise = 0.0
            for i in 0..<4400 {
                let car = race.karts[0], d = car.station
                input.throttle = i >= 171 + delay ? 1 : 0
                let aim = ((sand - 52...sand).contains(d) || (jump - 48...jump).contains(d)) ? -2.1 : 0
                input.steer = min(1, max(-1, (aim - car.lane) * 0.58))
                input.boost = boost && (jump - 12...jump - 5).contains(d) ? 1 : 0
                race.step(1 / 60, input)
                let next = race.karts[0]
                precondition(simd_distance(next.position, car.position) < 1.41)
                tookSand = tookSand || next.path == 1
                tookJump = tookJump || next.path == 2
                rise = max(rise, next.pose.lift)
                landed = landed || next.pose.landing > 0
                if next.station > 1600 { break }
            }
            precondition(tookSand && tookJump == expectJump && race.karts[0].path == 0)
            precondition((rise > 7 && landed) == expectJump)
        }
        print("Both Joshua Tree cuts passed, including boost and gust timing")
    }

    private static func formats(_ root: URL) throws {
        let driving = try RaceSession(code: "JOTR", mode: .watch, routes: root, rules: .driving)
        var input = PBInput()
        input.throttle = 1
        var draft = false, drift = false
        for i in 0..<1600 {
            input.boost = i.isMultiple(of: 2) ? 1 : 0
            driving.useItem()
            let state = driving.step(0.1, input)
            precondition(state.bank == 0 && state.boost == 0 && state.driftLevel == 0)
            precondition(state.item == nil && driving.pickups.isEmpty && driving.effects.isEmpty)
            precondition(driving.karts.allSatisfy { $0.pose.boosting == 0 })
            draft = draft || state.drafting
            drift = drift || state.drift > 0.5
            if state.finished { break }
        }
        precondition(draft && drift)
        let boosts = try RaceSession(code: "JOTR", mode: .watch, routes: root)
        precondition(boosts.rules == .boosts && boosts.hud.bank == 1 && boosts.pickups.isEmpty)
        print("Driving only retains draft and slide, Boosts only has no mystery pins")
    }

    private static func pinTiming(_ root: URL) throws {
        let race = try RaceSession(code: "JOTR", mode: .timeTrial, routes: root, itemSeed: 91, rules: .full)
        precondition(race.pickups.count == 36 && race.pickups.allSatisfy { $0.ready })
        precondition(race.pickups.prefix(4).map(\.lane) == [-3.48, -1.16, 1.16, 3.48])
        var input = PBInput()
        input.throttle = 1
        for _ in 0..<1000 where race.hud.pickups == 0 { race.step(1 / 60, input) }
        guard let prize = race.hud.item, let pin = race.pickups.first(where: { !$0.ready }) else {
            preconditionFailure("Missed the first supply row")
        }
        precondition(pin.award == prize && pin.owner == race.driver && pin.age == 0)
        for _ in 0..<8 { race.step(1 / 60, input) }
        precondition(!race.pickups[pin.id].ready)
        race.step(1 / 60, input)
        precondition(race.pickups[pin.id].ready && abs(race.pickups[pin.id].age - 0.15) < 1e-8)
        for _ in 0..<1000 where race.karts[0].station < race.pickups[4].station + 3 {
            race.step(1 / 60, input)
        }
        precondition(race.hud.pickups == 1 && race.hud.item == prize)
        precondition(race.pickups[4..<8].allSatisfy { $0.award == nil })
        race.useItem()
        race.release()
        race.step(1 / 60, input)
        precondition(race.hud.uses == 0)
        race.useItem()
        race.useItem()
        race.step(1 / 120, input)
        precondition(race.hud.uses == 0)
        race.step(1 / 120, input)
        precondition(race.hud.uses == 1 && race.hud.item == nil && race.hud.effect == prize)
        race.reset()
        precondition(race.hud.pickups == 0 && race.hud.uses == 0 && race.effects.isEmpty)
        precondition(race.pickups.allSatisfy { $0.award == nil && $0.ready })
        print("Four independent lanes, 9-tick refill, occupied slot, pause and manual item queue passed")
    }

    private static func fullField(_ root: URL) throws {
        let expectedRows = [9, 17, 8, 8, 7, 9, 11, 9, 16, 10, 7, 12, 8]
        var seen = Set<RaceItem>(), caught = Set<RaceItem>()
        var stunned = false, wake = false, aimed = false, hits = 0
        for (index, code) in RaceRoute.codes.enumerated() {
            let race = try RaceSession(code: code, driver: index % 12, mode: .watch, difficulty: index % 3,
                                       backRow: true, routes: root, itemSeed: UInt64(index + 50), rules: .full)
            precondition(race.pickups.count == 4 * expectedRows[index])
            for _ in 0..<6000 {
                let state = race.step(0.1)
                if let item = state.item { caught.insert(item) }
                if let target = state.target {
                    precondition(state.item == .stone && target != race.driver && (0...11).contains(target))
                    aimed = true
                }
                stunned = stunned || state.stunned
                for effect in race.effects {
                    precondition(effect.age >= 0 && effect.age <= effect.duration + 1e-8)
                    precondition((0...11).contains(effect.owner) && effect.position.x.isFinite)
                    seen.insert(effect.kind)
                    wake = wake || effect.trail
                }
                if state.finished { break }
            }
            precondition(race.hud.finished && race.hud.laps.count == 3 && race.hud.uses > 0)
            precondition(race.hud.pickups - race.hud.uses == (race.hud.item == nil ? 0 : 1))
            hits += race.hud.hits
        }
        precondition(seen == Set(RaceItem.allCases) && caught == seen && stunned && wake && aimed && hits > 0)
        print("Full races passed on all 13 courses with all seven badges and \(hits) player hits")
    }

    private static func determinism(_ root: URL) throws {
        func simulate(_ hz: Int) throws -> RaceSession {
            let race = try RaceSession(code: "BRCA", driver: 4, mode: .watch, routes: root, itemSeed: 7, rules: .full)
            for _ in 0..<(hz * 18) { race.step(1 / Double(hz)) }
            return race
        }
        let origin = try simulate(60)
        for hz in [30, 120] {
            let compare = try simulate(hz)
            precondition(origin.hud.elapsed == compare.hud.elapsed && origin.standings == compare.standings)
            precondition(origin.hud.uses == compare.hud.uses && origin.hud.uses > 0)
            precondition(origin.pickups.map(\.award) == compare.pickups.map(\.award))
            for (a, b) in zip(origin.karts, compare.karts) {
                precondition(a.position == b.position && a.station == b.station && a.speed == b.speed)
            }
        }
        print("30/60/120 Hz replay matched all 12 karts")
    }

    private static func allCourses(_ root: URL) throws {
        var drafting = false, staged = false, spent = false
        for (index, code) in RaceRoute.codes.enumerated() {
            let race = try RaceSession(code: code, driver: index % 12, mode: .watch, difficulty: index % 3, routes: root)
            precondition(race.hud.place == 5 && race.hud.countdown == 3)
            let route = race.route
            precondition(simd_distance(route.point(0), route.point(route.length)) < 0.0001)
            precondition(simd_distance(route.point(-1), route.point(route.length - 1)) < 0.0001)
            let origin = route.point(0)
            let right = route.point(0, lane: 1) - origin
            precondition(abs(simd_length(right) - 1) < 0.001 && abs(simd_determinant(route.frame(0)) - 1) < 0.001)
            var priorLap = 1, priorElapsed = 0.0
            for _ in 0..<7500 {
                let state = race.step(0.1)
                precondition((1...12).contains(state.place) && (0...1).contains(state.progress))
                precondition(state.lap >= priorLap && state.elapsed >= priorElapsed)
                priorLap = state.lap
                priorElapsed = state.elapsed
                if state.drafting { drafting = true }
                if state.driftLevel > 0 { staged = true }
                if state.boost > 0 { spent = true }
                for car in race.karts {
                    precondition(car.station.isFinite && car.position.y.isFinite && abs(car.lane) <= 4.281)
                    precondition(car.speed >= 0 && car.speed <= 73 && car.heading.isFinite)
                }
                if state.finished { break }
            }
            let state = race.hud
            precondition(state.finished && state.laps.count == 3 && state.lap == 3 && state.progress == 1)
            precondition(state.laps.allSatisfy { $0 > route.length / 100 && $0 < route.length / 6 })
            precondition(race.standings[state.place - 1] == race.driver)
            precondition(race.karts.dropFirst().allSatisfy { $0.station > route.length })
            let result = race.step(0.1)
            precondition(result.elapsed == state.elapsed && result.place == state.place)
            print("\(code) \(route.points.count) samples, \(String(format: "%.3f", state.elapsed))s, P\(state.place), laps \(state.laps.map { String(format: "%.2f", $0) })")
        }
        precondition(drafting && staged && spent)
        print("All \(RaceRoute.codes.count) courses passed with drafting, drift charge and boost")
    }
}
