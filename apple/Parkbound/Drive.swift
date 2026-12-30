import Foundation
import CoreGraphics
import simd

struct DriveAssets: Sendable {
    let terrain, maple: SceneMesh
    let actor: Int
    let race: RaceLandscape?
    let districtSun: V3?
    let explore: ExploreLandscape?
    let companion: ExploreLandscape?
    let opponents: [Int:SceneMesh]
    let ground: SkullRockGround
    let stone, loom, nap, cedar, leaves, signs, sky, transport: Data
    let content: ParkContent
    let poseURL: URL
    let probeRect: V4
    let probeHeight: Float
    let map: CGImage?

    static func load(driver: Int = 0, course: String? = nil, rivals: Bool = true, exploreCode: String = "SKUL", secondDriver: Int? = nil) throws -> Self {
        guard let resources = Bundle.main.resourceURL,
              let pose = Bundle.main.url(forResource: "cast-poses", withExtension: "json")
        else { throw ParkContentError.unreadable("cast-poses.json") }
        let folder = ProcessInfo.processInfo.environment["PARKBOUND_GPU"].map { URL(fileURLWithPath: $0) }
            ?? resources.appendingPathComponent("bundles")
        let store = ParkContent(root: folder)
        let maple = try ParkGeometry.driver(id:driver,content:store,pose:pose)
        let race = try course.map { try RaceLandscape(content:store,code:$0) }
        var opponents = [Int:SceneMesh]()
        if race != nil && rivals {
            for id in 0..<12 where id != driver {
                opponents[id] = try ParkGeometry.driver(id:id,content:store,pose:pose,opponent:id != secondDriver)
            }
        }
        guard maple.hubs.count == 4 else { throw ParkContentError.invalid("Missing wheel positions") }
        let stage = course.flatMap(DesertDistrict.find)
        let ground = try SkullRockGround(content:store,code:course == nil ? exploreCode : (stage?.code ?? "SKUL"),allowRegion:course == nil)
        let desert = ground.district != nil
        let explore = try race == nil && !desert ? ExploreLandscape(content:store,ground:ground) : nil
        let textures = try JSONDecoder().decode([String:ParkBlock].self, from: store.manifest("textures"))
        struct Site: Decodable {
            struct Files: Decodable { let leaves, signs, sky, light: ParkBlock }
            let files: Files
            let map: [Float]
            let irr: Int
        }
        let site = try JSONDecoder().decode(Site.self, from: store.manifest("JOTR-skull"))
        struct DesertKit: Decodable {
            struct Files: Decodable { let sky, leaves, inscriptions: ParkBlock }
            let files: Files
        }
        let mesa = try desert && ground.ridge == nil ? JSONDecoder().decode(DesertKit.self,from:store.manifest(ground.code+"-kit")).files : nil
        func image(_ name: String) throws -> Data {
            guard let block = textures[name], block.size == 1024*1024*4 else {
                throw ParkContentError.invalid("Expected a 1024px material named \(name)")
            }
            return try store.load(block)
        }
        guard site.irr == 2048, site.files.light.size == site.irr * site.irr * 4,
              site.map.count == 5, site.map.allSatisfy(\.isFinite), site.map[2] > 0, site.map[4] > 0 else {
            throw ParkContentError.invalid("Invalid Skull Rock light probe atlas")
        }
        let terrain = SceneMesh()
        let companion = try (race == nil && explore != nil ? ground.companion : nil).map { try ExploreLandscape(content:store,ground:$0) }
        struct Sky: Decodable { let sun: V3 }
        let districtSun = try ground.ridge?.manifest.sun ?? (desert ? JSONDecoder().decode(Sky.self,from:store.manifest(ground.code+"-walk")).sun : nil)
        let circuit = stage == nil ? race:nil
        return try Self(terrain: terrain, maple: maple, actor: driver, race: race, districtSun:districtSun, explore: explore, companion: companion, opponents: opponents, ground: ground,
                        stone: image("stone"), loom: image("loom"), nap: image("nap"), cedar: image("cedar"),
                        leaves: circuit?.spray ?? explore?.spray ?? store.load(mesa?.leaves ?? site.files.leaves), signs: store.load(mesa?.inscriptions ?? site.files.signs),
                        sky: circuit?.sky ?? explore?.sky ?? store.load(mesa?.sky ?? site.files.sky), transport: circuit?.transport ?? explore?.transport ?? store.load(site.files.light),
                        content: store, poseURL: pose,
                        probeRect: explore?.probeRect ?? V4(site.map[0], site.map[1], site.map[2], site.map[3]) / 1.62,
                        probeHeight: explore?.probeHeight ?? site.map[4] / 1.62,
                        map: race == nil && !desert ? (explore?.map ?? SkullRockMap.image(ground: ground)) : nil)
    }
}

final class LocalWorld {
    let ground: SkullRockGround
    init(_ ground: SkullRockGround) { self.ground = ground }
    func floor(_ x: Double, _ z: Double, _ previous: Double, _ cap: Double) -> Double {
        ground.wheelFloor(x:x,z:z,cap:cap,previous:previous)
    }
}

// The handle never escapes the app's main thread. Terrain samples are synchronous
// and the world stays alive until the last C++ call returns.
final class Drive {
    let world: LocalWorld
    let explore: ExploreSession
    let freestyle: Freestyle
    private let tape = FreestyleTape()
    private var scoringTicks = [PBPose](repeating:PBPose(),count:Int(PBExploreMaxTicks))
    private var preserveOnRearm = false
    private let handle: OpaquePointer
    private(set) var walker: Walker
    var pose: PBPose {
        if let frame = tape.preview { return frame.pose }
        if let guided = explore.tourPose { return guided }
        if explore.walking { return walker.pose }
        return presented(PBExplorePose(handle))
    }
    init(ground: SkullRockGround, defaults: UserDefaults? = .standard, arrival:ParkAtlas.Stop? = nil) throws {
        explore = ExploreSession(ground:ground,defaults:defaults,arrival:arrival)
        freestyle = Freestyle(park:ground.code,defaults:defaults)
        world = LocalWorld(ground)
        walker = Walker(ground:ground)
        let pointer = Unmanaged.passUnretained(world).toOpaque()
        guard let active = PBExploreCreate({ context, x, z, previous, cap in
            guard let context else { return .nan }
            return Unmanaged<LocalWorld>.fromOpaque(context).takeUnretainedValue().floor(x,z,previous,cap)
        }, pointer) else { throw ParkContentError.invalid("Could not create the drive") }
        handle = active
        PBExploreSetSurfaceQuery(active) { context, x, z, h in
            guard let context else { return 0 }
            return Int32(Unmanaged<LocalWorld>.fromOpaque(context).takeUnretainedValue().ground.surface(x:x,z:z,floorY:h))
        }
        if ground.ridge != nil {
            PBExploreSetLandingQuery(active) { context,x,z,limit in
                guard let context else {return -.infinity}
                return Unmanaged<LocalWorld>.fromOpaque(context).takeUnretainedValue().ground.landingTop(x:x,z:z,cap:limit)
            }
        }
        if ground.code=="SEQU" {
            PBExploreSetHeadroomQuery(active) { _, x, z in
                TunnelLog.permittedLift([x-10320,z-1800])
            }
        }
        explore.driver = self
        guard reset() else { throw ParkContentError.invalid("The visit start is not on supported ground") }
    }
    deinit { PBExploreDestroy(handle) }
    @discardableResult func reset() -> Bool {
        relocate(explore.start,heading:explore.heading)
    }
    @discardableResult func relocate(_ p: SIMD2<Double>, heading: Double, carrying guide: PBPose? = nil, level: Double? = nil) -> Bool {
        guard p.x.isFinite, p.y.isFinite, heading.isFinite else { return false }
        if world.ground.regional && !world.ground.ready(p,margin:1) { return false }
        if explore.walking {
            guard walker.place(p,heading:heading,level:level) else { return false }
        } else if let guide {
            guard PBExploreHandoff(handle,p.x+10320,p.y+1800,heading,guide) != 0 else { return false }
        } else if let level, world.ground.ridge != nil {
            guard PBExploreResetBelow(handle,p.x+10320,p.y+1800,heading,46+level+0.52) != 0 else {return false}
        } else if PBExploreReset(handle,p.x+10320,p.y+1800,heading) == 0 { return false }
        world.ground.discardParkedContact()
        explore.arrive(p)
        resetRecording()
        return true
    }
    func seatGuide(_ guide:inout PBPose, curvature:Double) -> Bool {
        PBExploreGuidePose(handle,&guide,curvature) != 0
    }
    func setWeather(_ weather: SIMD4<Float>) {
        PBExploreSetWeather(handle,Double(weather.x),Double(weather.y),Double(weather.z))
    }
    func halt() { PBExploreHalt(handle); walker.release(); world.ground.parkContact() }
    func release() {
        walker.release()
        // Opening the replay and closing it both neutralize the host's key
        // and controller edges. Do not let that UI-only reset discard the
        // charged jump, fractional tick or boost stored in the selected frame.
        guard tape.preview == nil else { return }
        if preserveOnRearm { preserveOnRearm = false; return }
        PBExploreRelease(handle)
    }
    func stride(_ seconds:Double, travel:SIMD2<Double>, fast:Bool, stop:Bool, yaw:Double) -> PBPose {
        let after = walker.step(seconds,travel:travel,fast:fast,stop:stop,yaw:yaw)
        explore.advance(seconds,pose:after)
        return after
    }
    @discardableResult func step(_ seconds: Double, _ actions: PBInput) -> PBPose {
        if tape.generation != freestyle.generation { resetRecording() }
        if tape.preview != nil { return replayStep(seconds) }
        preserveOnRearm = false
        if let touring = explore.tourStep(seconds,input:actions) { return touring }
        if explore.walking { return walker.pose }
        let prior = PBExplorePose(handle)
        let after = freestyle.enabled
            ? PBExploreTrace(handle,seconds,actions,&scoringTicks,Int32(PBExploreMaxTicks))
            : PBExploreStep(handle,seconds,actions)
        explore.advance(seconds,pose:after)
        guard freestyle.enabled, after.ticks > prior.ticks else { return presented(after) }
        // Do not resample input at the physics rate. The solver exposes each
        // integrated pose so landings, near misses and airtime have one clock
        // even when a display update covers several ticks.
        var previous = prior
        for i in 0..<Int(after.ticks-prior.ticks) {
            let current = scoringTicks[i]
            let launching=previous.airborne == 0 && current.airborne != 0 && current.rebounding == 0
            let landing=previous.airborne != 0 && current.airborne == 0 && previous.rebounding == 0
            if launching {
                tape.rememberApproach(before:previous.ticks)
            }
            freestyle.step(1.0/120,from:sample(previous,atEnd:false,checkSoil:launching),
                           to:sample(current,atEnd:true,checkSoil:landing))
            previous = current
        }
        let shown = presented(after)
        tape.append(handle,pose:shown,state:freestyle.run)
        return shown
    }
}

extension PBPose {
    var position: V3 { V3(Float(x-10320),Float(y-46),Float(z-1800)) }
    var model: Matrix { model(at:position) }
    func model(at position:V3) -> Matrix {
        let chassis = translation(position) * rotation(-Float(heading),V3(0,1,0))
            * rotation(Float(pitch),V3(1,0,0)) * rotation(Float(roll),V3(0,0,1))
        guard stuntRoll != 0 || stuntFlip != 0 else { return chassis }
        // Spin the complete rider and kart around the seat, without rotating
        // the camera, steering the physics body, or moving any wheel probe.
        let pivot = V3(0,0.40,0)
        return chassis * translation(pivot) * rotation(Float(stuntRoll),V3(0,0,1))
            * rotation(Float(stuntFlip),V3(1,0,0)) * translation(-pivot)
    }
}

struct Chase {
    var racePan: RacePan?
    var sight: Sight?
    // Scoped to this seat. The other player may still be on the road.
    var finishShot: RaceScenic?
    var raceBlend:Float = 0
    var hideKart: Bool { sight?.showKart == false }
    var orbit: Float = -0.292
    var elevation: Float = 0.174
    var distance: Float = 3.05
    var yaw: Float = 2.157
    var grace = 0.0
    var keepOrbit = false
    mutating func drag(dx: Float, dy: Float) {
        orbit = remainder(orbit - dx,2 * .pi)
        elevation = min(1.31,max(-0.1,elevation + dy))
        grace = 1.15
    }
    mutating func update(_ dt: Double, pose: PBPose) {
        grace -= dt
        if let angle = racePan?.advance(yaw, to: pose.heading, dt: dt) {
            yaw = angle
        } else {
            let amount = 1-exp(-Float(dt)*9.5)
            yaw += remainder(Float(pose.heading)-yaw,2 * .pi)*amount
        }
        if !keepOrbit && grace <= 0 && abs(pose.speed) > 0.5 {
            orbit *= exp(-Float(dt)*3.9)
        }
    }
    func view(_ pose: PBPose, ground: SkullRockGround) -> (V3, Matrix) {
        if let sight { return sight.view }
        let angle = yaw + orbit
        let forward = V3(sin(angle), 0, -cos(angle))
        let center = pose.position + V3(0,0.50,0)
        let offset = (V3(0,sin(elevation),0)-forward*cos(elevation))*distance
        var eye = center + offset
        // Sweep from the kart outwards so the boom stays on this side of a rock.
        for i in 1...24 {
            let p = center + offset * (Float(i)/24)
            let floor = Float(ground.floor(x:10320+Double(p.x),z:1800+Double(p.z))-46)
            if p.y < floor + 0.11 {
                eye = center + offset * max(0.22,Float(i-1)/24)
                eye.y = max(eye.y,min(center.y+1.8,floor+0.16))
                break
            }
        }
        let target = center+V3(0,0.115,0)+forward*0.36
        return (eye, lookAt(eye,target))
    }
}

extension Chase {
    static func racing(_ kart: RaceKart) -> Chase {
        Chase(racePan:RacePan(kart.heading),orbit:0,elevation:0.286,distance:7.1,yaw:kart.heading,keepOrbit:true)
    }
    func raceView(_ kart: RaceKart,route:RaceRoute? = nil) -> (V3, Matrix, V3) {
        let a = yaw + remainder(kart.heading-yaw,2 * .pi)*raceBlend + orbit
        let f = V3(sin(a),0,-cos(a))
        let slope = Float(kart.pose.pitch)*cos(orbit)
        let center = V3(0,1.33-min(0.7,Float(kart.pose.lift)*0.45),0)
        let d = distance+min(0.78,Float(kart.speed)*0.016)*(1-raceBlend)
        let y = elevation-slope*0.71
        let boom = (V3(0,sin(y),0)-f*cos(y))*d
        let offset=center+boom
        let eye=kart.position+offset
        let direction=(f*2.8+V3(0,0.25+slope*1.95,0))*(1-raceBlend)-boom
        if let route,route.code=="SEQU" {
            let at=TunnelLog.chase(SIMD3<Double>(eye)/route.scale,focus:SIMD3<Double>(kart.position)/route.scale)
            let corrected=V3(at*route.scale)
            return (corrected,lookAlong(corrected,direction+(eye-corrected)),corrected-kart.position)
        }
        return (eye,lookAlong(eye,direction),offset)
    }
}

extension Chase {
    // Cut to the flag camera for the driver's finish reaction. A player still
    // racing keeps their normal chase view and controls.
    static func finishing(_ race:RaceSession,seat:Int,extra:Double) -> Chase {
        let end = seat == 0 ? race.hud.elapsed : (race.secondHUD?.elapsed ?? race.raceTime)
        let seconds = max(0,race.raceTime-end+extra)
        let ease = Float(1-exp(-seconds*1.4))
        var v = Chase.racing(race.karts[seat])
        if RaceScenic.hasArrival(race.route.code) {
            // Keep each finish on its own clock in split screen.
            if let scene=RaceScenic.arrival(race.route,seconds) {
                v.finishShot=scene
            } else {
                let kart=race.karts[seat]
                let forward=V3(sin(kart.heading),0,-cos(kart.heading))
                let side=V3(-forward.z,0,forward.x)
                let eye=kart.position+forward*(6.9+ease*2.85)+side*(ease*2.38)+V3(0,2.1+ease*1.21,0)
                v.finishShot=RaceScenic(eye:eye,target:kart.position+V3(0,0.74,0),fov:46)
            }
            return v
        }
        if race.route.code == "BURR" {
            // Let the driver celebrate at the stripe, then cut back to
            // the line just driven. Jumping to the upper turnout avoids
            // racing the lens through 700 m of rock in two seconds.
            let kart=race.karts[seat]
            let scale=Float(race.route.scale)
            if seconds<1.36 {
                let ahead=V3(0.781,0,-0.625), side=V3(0.625,0,0.781)
                let eye=kart.position+V3(0,2.15+1.15*ease,0)+ahead*(6.78+3.14*ease)+side*ease*2.61
                v.finishShot=RaceScenic(eye:eye,target:kart.position+V3(0,0.68,0),fov:48)
            } else {
                let u=min(1,Float((seconds-1.36)/1.69))
                let t=u*(2-u)
                let eye=V3(17644+26*t,32+18*t,3053+18*t)*scale
                let ray=normalize(V3(0.439+0.04*t,-0.868+0.031*t,-0.882))
                v.finishShot=RaceScenic(eye:eye,target:eye+ray*200,fov:47-3*t)
            }
            return v
        }
        if race.route.code == "LEOC" {
            // Arrive from the canyon. Stay on the approach side of the
            // bunting as the camera rises and looks down North Beach.
            let kart=race.karts[seat]
            let start=v.raceView(kart).0
            let a=min(1,Float(seconds/2.32))
            let t=a*a*(3-2*a)
            let scale=Float(race.route.scale)
            let end=V3(-1241,46,2087)*scale
            var eye=start+(end-start)*t
            eye.y+=14*scale*t*(1-t)
            let heading=V3(sin(kart.heading),-0.206,-cos(kart.heading))
            let ray=heading+(V3(-0.993,-0.265,-0.112)-heading)*t
            v.finishShot=RaceScenic(eye:eye,target:eye+ray*200,fov:52-10*t)
            return v
        }
        if race.route.code == "GRCA" {
            // Grandview. Clear the line with the kart, then rise above
            // the turn and settle on Vishnu Temple, 25° from grid north.
            let kart=race.karts[seat]
            let a=min(1,Float(seconds/2.65))
            let t=a*a*(3-2*a)
            let scale=Float(race.route.scale)
            let forward=V3(0.428,0,-0.904)
            let start=kart.position+V3(0,3.57,0)-forward*7.2
            let rim=V3(-2007,195,2792)*scale
            var eye=start+(rim-start)*t
            eye.y+=11*scale*t*(1-t)
            let ray=forward-V3(0,0.226-0.075*t,0)
            v.finishShot=RaceScenic(eye:eye,target:eye+ray*200,fov:50-22*t)
            return v
        }
        v.orbit = (seat == 0 ? 1 : -1) * (2.45 + 0.46*ease)
        v.distance = (race.isSplit ? 6.7:6.15)-0.65*ease
        v.elevation = 0.094+0.037*ease
        return v
    }
}

/// A checkpoint owns a full copy of the native solver and its input latch.
/// Its world pointer is borrowed from Drive and never used outside that drive.
private final class FreestyleFrame {
    let snapshot: OpaquePointer
    let pose: PBPose
    let run: FreestyleRun
    init?(_ handle: OpaquePointer, pose: PBPose, state: FreestyleRun) {
        guard let copy = PBExploreCopy(handle) else { return nil }
        snapshot = copy; self.pose = pose; run = state
    }
    deinit { PBExploreDestroy(snapshot) }
}

private final class FreestyleTape {
    // The clock advances at most 120 times a second, independent of the
    // display's refresh rate. Store at most one state per distinct solver tick.
    private var frames = [FreestyleFrame?](repeating:nil,count:3602)
    private var start = 0, count = 0
    private var playing = false, cursor = 0.0
    var generation = 0
    var preview: FreestyleFrame?
    var mark: FreestyleFrame?
    var approach: FreestyleFrame?
    var prior: FreestyleRun?
    private func at(_ offset: Int) -> FreestyleFrame {
        frames[(start+offset)%frames.count]!
    }
    private var first: UInt64 { count>0 ? at(0).pose.ticks : 0 }
    var duration: Double { count>0 ? Double(at(count-1).pose.ticks-first)/120 : 0 }
    var status: FreestyleReplay {
        .init(duration:duration,cursor:preview == nil ? duration : cursor,
              active:preview != nil,playing:playing,canRetry:mark != nil || approach != nil,hasMark:mark != nil)
    }
    var selected: FreestyleFrame? { preview ?? (count>0 ? at(count-1) : nil) }
    func clear(preservingMark:Bool) {
        stop()
        for i in 0..<count { frames[(start+i)%frames.count] = nil }
        start = 0; count = 0; approach = nil
        if !preservingMark { mark = nil }
    }
    func append(_ handle:OpaquePointer,pose:PBPose,state:FreestyleRun) {
        guard let frame = FreestyleFrame(handle,pose:pose,state:state) else { return }
        if count>0 && pose.ticks<=at(count-1).pose.ticks { clear(preservingMark:true) }
        while count>0 && pose.ticks-first>3600 {
            frames[start] = nil; start = (start+1)%frames.count; count-=1
        }
        frames[(start+count)%frames.count] = frame; count+=1
    }
    func rememberApproach(before tick:UInt64) {
        guard count>0 else { return }
        let target = tick>240 ? tick-240 : 0
        var candidate:FreestyleFrame?
        for i in stride(from:count-1,through:0,by:-1) {
            let sample = at(i)
            guard sample.pose.airborne==0, sample.pose.charging==0 else { continue }
            candidate = sample
            if sample.pose.ticks<=target { break }
        }
        if let candidate { approach = candidate }
    }
    func stop() {
        preview = nil; prior = nil; playing = false; cursor = 0
    }
    func begin(_ live:FreestyleRun) -> Bool {
        guard count>1 else { return false }
        if preview == nil { prior = live; cursor = duration; preview = at(count-1); playing = false }
        return true
    }
    private func seek(_ seconds:Double) {
        guard count>0, seconds.isFinite else { return }
        cursor = min(duration,max(0,seconds))
        let target = Double(first)+cursor*120
        var low = 0, high = count-1
        while low<high {
            let mid = (low+high)/2
            if Double(at(mid).pose.ticks)<target { low = mid+1 } else { high = mid }
        }
        if low>0 && target-Double(at(low-1).pose.ticks)<Double(at(low).pose.ticks)-target { low-=1 }
        preview = at(low)
    }
    func scrub(_ seconds:Double) {
        guard preview != nil else { return }
        playing = false; seek(seconds)
    }
    func play(_ on:Bool) {
        guard preview != nil else { return }
        if on && cursor>=duration { seek(0) }
        playing = on
    }
    func advance(_ dt:Double) {
        guard playing, dt>0, dt.isFinite else { return }
        seek(cursor+dt)
        if cursor>=duration { playing = false }
    }
    func branch(at frame:FreestyleFrame) {
        stop()
        if count>0 && frame.pose.ticks>=first && frame.pose.ticks<=at(count-1).pose.ticks {
            while count>0 && at(count-1).pose.ticks>frame.pose.ticks {
                count-=1; frames[(start+count)%frames.count] = nil
            }
            if count>0 && at(count-1) === frame {
                if let approach, approach.pose.ticks>frame.pose.ticks { self.approach = nil }
                return
            }
        }
        // A saved run-up can outlive the circular buffer or a fast travel.
        clear(preservingMark:true)
        frames[0] = frame; count = 1
    }
}

extension Drive {
    private func presented(_ original:PBPose) -> PBPose {
        var p = original
        if freestyle.enabled && p.airborne != 0 {
            p.stuntRoll = freestyle.run.roll; p.stuntFlip = freestyle.run.flip
        }
        return p
    }
    private func sample(_ p:PBPose,atEnd:Bool,checkSoil:Bool) -> FreestyleSample {
        let ground = world.ground
        let point = ground.toRegion([p.x-10320,p.z-1800])
        let side = p.velocityX*cos(p.heading)+p.velocityZ*sin(p.heading)
        var aboveBed = 0.0, near = false
        if atEnd && p.airborne==0 {
            if freestyle.run.flight != nil {
                aboveBed = p.floorY-ground.altitude(x:p.x,z:p.z)
            }
            if p.speed>5 && p.blocked==0 {
                // Probe a slightly wider footprint without applying the push.
                // A solid at axle height counts, a painted shoulder does not.
                let contact = ground.contact(x:p.x,z:p.z,radius:0.80,limit:p.floorY+0.43,chip:0)
                near = hypot(contact.x-p.x,contact.z-p.z)>0.015
            }
        }
        return .init(point:point,height:p.floorY,aboveBed:aboveBed,speed:p.speed,steer:p.steer,
                     heading:p.heading,side:side,distance:p.distance,lift:p.lift,age:p.airAge,
                     vertical:p.verticalSpeed,power:p.jumpPower,landing:p.landing,gesture:p.gesture,
                     airborne:p.airborne != 0,rebounding:p.rebounding != 0,boosted:p.boosting != 0,
                     blocked:p.blocked != 0,charging:p.charging != 0,rolledOff:p.rolledOff != 0,closePass:near,
                     onSoil:checkSoil && ground.surface(x:p.x,z:p.z,floorY:p.floorY)==0)
    }
    private func resetRecording() {
        preserveOnRearm = false
        let same = tape.generation == freestyle.generation
        tape.clear(preservingMark:same)
        tape.generation = freestyle.generation
        freestyle.reset()
        if freestyle.enabled && !explore.walking { tape.append(handle,pose:PBExplorePose(handle),state:freestyle.run) }
    }
    var replay: FreestyleReplay {
        guard freestyle.enabled && tape.generation==freestyle.generation else { return .init() }
        return tape.status
    }
    @discardableResult func bank() -> Bool {
        guard tape.preview == nil && !explore.walking && !explore.touring else { return false }
        return freestyle.bank()
    }
    @discardableResult func beginReplay() -> Bool {
        guard freestyle.enabled, !explore.walking, !explore.touring, tape.generation==freestyle.generation else { return false }
        return tape.begin(freestyle.run)
    }
    func scrub(to seconds:Double) {
        tape.scrub(seconds)
        if let frame = tape.preview { freestyle.restore(frame.run) }
    }
    func playReplay(_ playing:Bool) {
        tape.play(playing)
        if let frame = tape.preview { freestyle.restore(frame.run) }
    }
    @discardableResult func replayStep(_ dt:Double) -> PBPose {
        tape.advance(dt)
        if let frame = tape.preview { freestyle.restore(frame.run); return frame.pose }
        return pose
    }
    func cancelReplay() {
        if let prior = tape.prior { freestyle.restore(prior); preserveOnRearm = true }
        tape.stop()
    }
    @discardableResult func markRetry() -> Bool {
        guard freestyle.enabled, !explore.walking, !explore.touring, let frame = tape.selected,
              tape.generation==freestyle.generation else { return false }
        tape.mark = frame
        return true
    }
    func clearRetry() { tape.mark = nil }
    @discardableResult func retry() -> Bool {
        guard let frame = tape.mark ?? tape.approach else { return false }
        let automatic = tape.mark == nil
        guard restore(frame) else { return false }
        if automatic { tape.approach = frame }
        return true
    }
    @discardableResult func resumeReplay() -> Bool {
        guard let frame = tape.preview else { return false }
        return restore(frame)
    }
    private func restore(_ frame:FreestyleFrame) -> Bool {
        guard freestyle.enabled, tape.generation==freestyle.generation,
              !explore.walking, !explore.touring else { return false }
        let ground = world.ground
        let p = SIMD2(frame.pose.x-10320,frame.pose.z-1800)
        if ground.regional && !ground.ready(p,margin:1) {
            guard explore.prepareTravel(ground.toRegion(p)), ground.ready(p,margin:1) else {
                if !ground.ready(explore.position,margin:1) { _ = explore.prepareTravel(explore.absolute) }
                return false
            }
        }
        guard PBExploreRestore(handle,frame.snapshot) != 0 else { return false }
        ground.discardParkedContact()
        // Relocation (never advance) establishes the first *new* swept segment.
        // The journal and already-earned park records remain on the live timeline.
        explore.arrive(p)
        freestyle.restore(frame.run)
        tape.branch(at:frame)
        preserveOnRearm = true
        return true
    }
}
