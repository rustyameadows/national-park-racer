import Foundation
import simd

/// Run with the bundles and routes directories. Checks the command data
/// for every visible pickup and effect without requiring a Metal device.
@main struct RaceItemsTests {
    static func main() throws {
        let args = CommandLine.arguments
        let data = ParkContent(root: URL(fileURLWithPath: args[1]))
        let routes = URL(fileURLWithPath: args[2])
        let codes = args.count > 3 ? Array(args.dropFirst(3)) : RaceLandscape.codes
        precondition(MemoryLayout<RaceItemsFrame.Pin>.stride == 64 && MemoryLayout<RaceItemsFrame.Mark>.stride == 64)
        var seen = Set<Int>()
        for code in codes {
            let landscape = try RaceLandscape(content: data, code: code)
            let surface = RacePickupSurface(landscape)
            let race = try RaceSession(code: code, driver: landscape.index % 12, mode: .watch,
                                       backRow: true, routes: routes, itemSeed: code == "JOTR" ? 1 : 7243, rules: .full)
            precondition(landscape.pin.kind == 12 && landscape.pin.count == 1152 && race.pickups.count >= 4)
            var fitted = 0
            for item in race.pickups {
                let m = surface.frame(at: item.position, facing: item.model)
                precondition(abs(m.columns.3.y - item.position.y) < 0.75 && m.columns.1.y > 0.7)
                precondition(abs(simd_determinant(m) - 1) < 0.0001)
                if item.position.y != m.columns.3.y { fitted += 1 }
            }
            var frame = RaceItemsFrame()
            var peak = 0, catches = 0, pins = 0, returning = 0
            var won: RaceItem?, activated: RaceItem?
            for _ in 0..<6000 {
                race.step(1.0 / 60)
                let kart = race.karts[0]
                if won == nil, let gate = race.pickups.first(where: { $0.owner == race.driver && $0.age < 0.14 }) {
                    precondition(!gate.ready && gate.award == race.hud.item && race.hud.pickups > 0)
                    won = gate.award
                }
                if let won, let e = race.effects.first(where: { $0.kind == won && $0.owner == race.driver && !$0.trail }) {
                    precondition(race.hud.uses > 0)
                    activated = e.kind
                }
                let eye = kart.position + SIMD3<Float>(0,3,0)
                frame.update(race: race, eye: eye, surface: surface)
                for pin in frame.pins {
                    precondition(pin.center.w == 7 && pin.right.w > 0 && pin.right.w <= 1.01)
                    precondition(simd_length_squared(pin.center).isFinite)
                }
                for mark in frame.marks {
                    precondition(simd_length_squared(mark.center).isFinite && simd_length_squared(mark.color).isFinite)
                    if mark.center.w == 4 { catches += 1 }
                }
                for e in race.effects { seen.insert(e.kind.rawValue) }
                if race.pickups.contains(where: { $0.ready && $0.age < 0.24 }) { returning += 1 }
                pins = max(pins,frame.pins.count)
                peak = max(peak,frame.marks.count)
                if kart.station > race.route.length { break }
            }
            print(code, "fitted", fitted, "/", race.pickups.count, "pins", pins, "peak marks", peak,
                  "catch frames", catches, "respawn frames", returning)
            precondition(fitted == race.pickups.count && pins >= 4 && catches > 0 && returning > 0)
            if code == "JOTR" { precondition(won == .canopy && activated == won) }
            let clean = try RaceSession(code: code, mode: .watch, routes: routes, rules: .driving)
            frame.update(race: clean, eye: clean.karts[0].position, surface: surface)
            precondition(frame.pins.isEmpty && frame.marks.isEmpty && frame.domes.isEmpty)
        }
        print("Observed", seen.count, "distinct power types")
        if codes.count == 13 { precondition(seen.count == 7) }
    }
}
