import Foundation
import simd

/// Run the 60 Hz rules against the original signed apron and runoff, once
/// per pilot arrangement. No GPU is needed to exercise a complete long run.
@main enum OpenStageTests {
    static func check(_ condition: Bool, _ detail: String) throws {
        if !condition { throw ParkContentError.invalid(detail) }
    }

    static func validate(_ route: RaceRoute) throws {
        let code = route.code
        guard let stage = route.stage else { throw ParkContentError.invalid(code) }
        try check(route.lapCount == 1 && route.gap(route.length-1)>1000 &&
                  route.ahead(-1).isInfinite && route.ahead(12)==12,code+" seam")
        try check(simd_distance(route.point(-18),route.point(route.length-18))>100 &&
                  abs(simd_distance(route.point(0),route.point(-8))-8)<0.28 &&
                  simd_distance(route.point(0),route.point(route.length))>100 &&
                  simd_distance(route.point(route.length),route.point(route.length+26))>22,
                  code+" missing approach or runoff")
        try check(route.remaining(-1)==stage.length_gps && route.remaining(route.length)==0 &&
                  route.sector(-10)==stage.titles.first && route.sector(route.length)==stage.titles.last,code+" finish")
        var last = Double.infinity
        for j in 0...1500 {
            let station = route.length*Double(j)/1500, p = route.point(station)
            let distance = route.remaining(station)
            guard let y = route.stageHeight(p) else { throw ParkContentError.invalid("No road at \(station)") }
            try check(abs(y-p.y)<0.06 && abs(simd_determinant(route.frame(station))-1)<0.0001 &&
                      distance<last && abs(route.chain(stage.length_gps-distance)-station)<0.01,
                      code+" station "+String(station))
            last = distance
        }
        print("PASS",code,"• 1,501 stage stations •",stage.rows.count,"pickup rows •",stage.titles.count,"sections")
    }

    static func race(_ root: URL, _ code: String, split: Bool, rules: RaceRules, delay: Int = 0) throws {
        let game = try RaceSession(code:code,driver:split ? 8:0,mode:.watch,difficulty:split ? 2:1,
                                   backRow:split,routes:root,itemSeed:126315,rules:rules,secondDriver:split ? 1:nil)
        if split { game.toggleAutomatic(seat:0) }
        let route = game.route
        if !split { try validate(route) }
        let full = rules == .full
        try check(game.pickups.count == (full ? (route.stage?.rows.count ?? 0)*4:0),code+" pickup grid")
        var peak = 0.0, frozen:Double?, secondFrozen:Double?
        var sections = Set<String>()
        for t in 0..<Int(60*(route.length/11+160)) {
            if split && t==delay { game.toggleAutomatic(seat:1) }
            let hud = game.step(1/60)
            if let sector = hud.section { sections.insert(sector) }
            try check(game.karts[0].station.isFinite && hud.lap==1 && hud.progress>=0 && hud.progress<=1 &&
                      hud.remainingMetres != nil && hud.isStage,code+" readout")
            if hud.finished {
                if let frozen { try check(frozen==hud.elapsed,code+" runaway P1 clock") }
                frozen = hud.elapsed
            }
            if let partner = game.secondHUD {
                let d = abs(game.karts[0].station-game.karts[1].station)
                peak = max(peak,d)
                if partner.finished {
                    if let secondFrozen { try check(secondFrozen==partner.elapsed,code+" runaway P2 clock") }
                    secondFrozen = partner.elapsed
                }
            }
            if game.complete { break }
        }
        let hud = game.hud
        try check(game.complete && hud.laps.count==1 && hud.remainingMetres==0 && hud.progress==1 &&
                  hud.finished && hud.elapsed.isFinite && (!full || hud.pickups>0) &&
                  sections==Set(route.stage?.titles ?? []),code+" incomplete first stage")
        if split {
            try check(game.secondHUD?.laps.count==1 && secondFrozen != nil && frozen != nil &&
                      (delay==0 || peak>600),code+" split finish")
        }
        print("PASS",code,split ? "split":"solo",rules,"•",Int(hud.elapsed),"s •",hud.pickups,
              "pickups •",Int(peak/route.scale),"m max split")
        game.reset()
        try check(!game.complete && game.hud.laps.isEmpty && game.hud.section==route.stage?.titles.first &&
                  game.karts[0].station<0,code+" replay")
    }
    static func main() {
        do {
            let root = URL(fileURLWithPath:CommandLine.arguments[1])
            for code in RaceRoute.stages {
                try race(root,code,split:false,rules:.full)
                try race(root,code,split:true,rules:.full,delay:3600)
                try race(root,code,split:true,rules:.driving)
                try race(root,code,split:true,rules:.boosts)
            }
            print("PASS • open stages • \(RaceRoute.stages.count * 4) complete races • \(RaceRoute.stages.count * 3) two-player finishes")
        } catch { print("FAIL",error); exit(1) }
    }
}
