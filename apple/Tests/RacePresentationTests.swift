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
        steeringPan()
        try routePan(root)
        try boostLens(root)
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
            for seat in 0..<(split ? 2:1) {
                precondition(race.chaseFieldOfView(seat:seat,aspect:16/9)==fixed.chaseFieldOfView(seat:seat,aspect:16/9))
            }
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

    static func boostLens(_ root:URL) throws {
        // The meter reacts on the trigger tick while the lens eases. A
        // control replay keeps the same throttle but never boosts.
        let race=try RaceSession(code:"YOSE",routes:root,secondDriver:6)
        let reference=try RaceSession(code:"YOSE",routes:root,secondDriver:6)
        var gas=PBInput()
        gas.throttle=1
        func difference(_ seat:Int)->Float {
            race.chaseFieldOfView(seat:seat,aspect:16/9) - reference.chaseFieldOfView(seat:seat,aspect:16/9)
        }
        func drive(_ dt:Double) {
            race.step(dt,gas,second:gas)
            reference.step(dt,gas,second:gas)
        }
        for seat in 0..<2 {
            for _ in 0..<180 { drive(1/60) }
            precondition(difference(0)==0 && difference(1)==0)
            race.requestBoost(seat:seat)
            drive(1/60)
            let meter=seat==0 ? race.hud.boost : race.secondHUD!.boost
            let first=difference(seat)
            precondition(meter>0.9 && first>0 && first<0.0025 && difference(1-seat)==0)
            drive(1/120)
            for _ in 0..<3 {
                race.beginPresentation()
                reference.beginPresentation()
                precondition(abs(difference(seat)-first/2)<0.00001 && difference(1-seat)==0)
                race.endPresentation()
                reference.endPresentation()
                precondition(difference(seat)==first)
            }
            for _ in 0..<12 { drive(1/60) }
            precondition(difference(seat)>0.017 && difference(1-seat)==0)
            race.reset()
            reference.reset()
            precondition(race.chaseFieldOfView(seat:seat,aspect:16/9)==0.83)
        }
        print("PASS • independent boost lenses, fixed clock, fractional frames and reset")
    }

    // A continuous turn has an exact lag in the existing 60 Hz camera.
    // Match it at each refresh rate, including crossings in either direction.
    static func steeringPan() {
        let lag=(1.0 / 60.0) / expm1(9.5 / 60.0)
        for speed in [-2.1, 2.1] {
            var profiles=[[Float]]()
            for fps in [30,60,120] {
                let start=Float(speed>0 ? 3.05 : -3.05)
                var yaw=start, pan=RacePan(yaw)
                let dt=1/Double(fps)
                var angles=[Float]()
                for i in 1...(3*fps) {
                    let t=Double(i)*dt
                    let target=remainder(Double(start)+speed*min(2,t),2 * .pi)
                    let before=yaw
                    yaw=pan.advance(yaw,to:target,dt:dt)
                    let step=remainder(yaw-before,2 * .pi)
                    precondition(abs(Double(step)) < abs(speed)*dt+0.00001)
                    if i%(fps/30)==0 { angles.append(yaw) }
                    if i==fps {
                        let gap=remainder(target-Double(yaw),2 * .pi)
                        precondition(abs(gap-speed*lag)<0.00001)
                        precondition(pan.advance(yaw,to:0,dt:0)==yaw)
                    }
                    if i==3*fps { precondition(abs(target-Double(yaw))<0.00001) }
                }
                profiles.append(angles)
            }
            for view in profiles.dropFirst() {
                precondition(zip(view,profiles[0]).allSatisfy { abs(remainder($0 - $1,2 * .pi))<0.00001 })
            }
        }
        print("PASS • 30, 60 and 120 Hz steering views, steady lag, pause and wraparound")
    }

    // Present the same seeded steering at two refresh rates. Feed every
    // heading to the fast camera and alternate headings to the slower one.
    static func routePan(_ root:URL) throws {
        let courses = RaceRoute.codes + RaceRoute.ridgeCircuits + RaceRoute.stages
        precondition(Set(courses).count == courses.count)
        var peak=0.0, power=0.0, count=0
        for code in courses {
            let race=try RaceSession(code:code,driver:0,mode:.watch,backRow:true,routes:root,
                                     itemSeed:126315,rules:.full)
            var fast=race.karts[0].heading, slow=fast
            var a=RacePan(fast), b=RacePan(slow)
            for tick in 1...72000 {
                race.step(1/60)
                let heading=race.karts[0].pose.heading
                fast=a.advance(fast,to:heading,dt:1/60)
                if tick.isMultiple(of:2) {
                    slow=b.advance(slow,to:heading,dt:1/30)
                    let degrees=abs(Double(remainder(fast-slow,2 * .pi)))*180 / .pi
                    precondition(degrees < 0.5, "Camera diverged on \(code) at tick \(tick)")
                    peak=max(peak,degrees)
                    power+=degrees*degrees
                    count+=1
                }
                if race.complete { break }
            }
            precondition(race.complete,code)
        }
        print("PASS • 30 and 60 Hz • \(courses.count) races • \(count) camera pairs • peak \(peak)°, RMS \(sqrt(power/Double(count)))°")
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
