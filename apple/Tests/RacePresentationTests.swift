import Foundation
import simd

/// Build like RaceTests.swift with World/RaceRoute.swift and
/// Parkbound/RaceSession.swift. Pass the staged routes directory.
@main private enum RacePresentationTests {
    static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        try trace(root,code:"JOTR",pattern:[1/120],split:false)
        try trace(root,code:"BRCA",pattern:[0.0157,2/60-0.0157],split:false)
        try trace(root,code:"MORA",pattern:[1/144,1/85,1/30,0.069,1/120],split:true)
        try scenic(root)
        if CommandLine.arguments.count==3 {
            try capture(root,file:URL(fileURLWithPath:CommandLine.arguments[2]))
        }
    }

    /// Replay the measured simulation intervals in a fresh seeded race.
    /// A delayed display refresh is a separate observation. Feeding those
    /// timestamps into the physics would test a different sequence of ticks.
    static func capture(_ root:URL,file:URL) throws {
        struct Run:Decodable {
            let frames:Int
            let simulationUs:[Int], displayUs:[Int]
        }
        struct Race:Decodable { let code:String, solo:Run, split:Run }
        struct Review:Decodable { let width:Int, height:Int, races:[Race] }
        let review=try JSONDecoder().decode(Review.self,from:Data(contentsOf:file))
        precondition(review.width==3840 && review.height==2160 && review.races.count==4)
        for race in review.races {
            for (split,run) in [(false,race.solo),(true,race.split)] {
                let times=run.simulationUs
                precondition(times.count==run.frames-1 && times.count==run.displayUs.count)
                precondition(times.allSatisfy { $0>0 && $0<=100_000 } && times.reduce(0,+)>15_000_000)
                // Warm the grid first, then exercise each interval exactly once.
                let grid=[Double](repeating:1/60,count:240)
                let intervals=grid+times.map { Double($0)/1e6 }
                print(race.code,split ? "split":"solo",times.count,"recorded intervals")
                try trace(root,code:race.code,pattern:intervals,split:split,measured:true)
            }
        }
    }

    static func trace(_ root:URL, code:String, pattern:[Double], split:Bool, measured:Bool=false) throws {
        func session() throws -> RaceSession {
            let race = try RaceSession(code:code,mode:split ? .race:.watch,routes:root,
                                       itemSeed:7,rules:.full,secondDriver:split ? 6:nil)
            if split { race.toggleAutomatic(); race.toggleAutomatic(seat:1) }
            return race
        }
        let race = try session(), fixed = try session()
        var old = fixed.karts, latest = old, seconds = 0.0, frameCount = 0
        var lastPosition: SIMD3<Float>?, lastShown: SIMD3<Float>?
        var held = 0, shownHeld = 0, checked = 0, twoTicks = 0, maxError:Float = 0
        var lastTick = 0
        while measured ? (frameCount < pattern.count) : (seconds < 24) {
            let dt = pattern[frameCount % pattern.count]
            seconds += dt
            frameCount += 1
            race.step(dt)
            let state = race.karts, time = race.raceTime
            let tick = Int(state[0].pose.ticks)
            while fixed.karts[0].pose.ticks < state[0].pose.ticks {
                old = latest
                fixed.step(1/60)
                latest = fixed.karts
            }
            precondition(latest.map(\.position)==state.map(\.position))
            precondition(time == fixed.raceTime && race.hud.uses == fixed.hud.uses)
            race.beginPresentation()
            let shown = race.karts
            race.beginPresentation()
            precondition(shown.map(\.position)==race.karts.map(\.position))
            if time > 0 {
                let alpha = min(1,max(0,seconds*60-Double(tick)))
                precondition(abs(race.raceTime-(time+(alpha-1)/60))<1e-8)
                for i in latest.indices {
                    let expected = old[i].position+(latest[i].position-old[i].position)*Float(alpha)
                    let error = simd_distance(shown[i].position,expected)
                    maxError = max(maxError,error)
                    let k = shown[i], m = k.model.columns
                    precondition(k.pose.ticks==state[i].pose.ticks && k.pose.heading==Double(k.heading))
                    precondition(m.3 == SIMD4(k.position,1) && k.pose.x==Double(k.position.x))
                    precondition(abs(simd_length(m.0)-1.62/0.62)<0.00002 && abs(simd_dot(m.0,m.2))<0.00002)
                    precondition(abs(remainder(k.heading-old[i].heading,2 * .pi)) <= abs(remainder(latest[i].heading-old[i].heading,2 * .pi))+0.00001)
                }
                if old[0].speed>10 && latest[0].speed>10 && lastPosition != nil {
                    if state[0].position==lastPosition { held += 1 }
                    if tick-lastTick==2 { twoTicks += 1 }
                    if shown[0].position==lastShown { shownHeld += 1 }
                    checked += 1
                }
                lastPosition = state[0].position
                lastShown = shown[0].position
            }
            lastTick = tick
            race.endPresentation()
            precondition(race.karts.map(\.position) == state.map(\.position) && race.raceTime==time)
        }
        if measured { precondition(checked>pattern.count/2 && frameCount==pattern.count) }
        else { precondition(checked>400 && held>0) }
        precondition(shownHeld==0 && maxError < 0.0002)
        race.beginPresentation()
        race.reset()
        race.endPresentation()
        precondition(race.karts.allSatisfy { $0.pose.ticks == 0 })
        print(code,checked,"moving frames,",held,"held and",twoTicks,"double ticks before interpolation,",shownHeld,"held after, max position error",maxError)
    }

    static func scenic(_ root:URL) throws {
        for (code,gps) in [("JOTR",346.0),("BRCA",252.0)] {
            let route = try RaceRoute(code:code,routes:root)
            let start = floor(route.chain(gps)/route.step)*route.step
            var eyes = Set<SIMD3<Float>>()
            for i in 1...8 {
                let d = start+Double(i)*route.step/10
                let shot = RaceScenic.shot(route,d,path:0,anchor:route.axis(d,path:0),continuous:true)
                eyes.insert(shot!.eye)
            }
            precondition(eyes.count==8)
        }
        print("Joshua Tree and Bryce Watch cameras move continuously within a survey row")
    }
}
