import Foundation
import CoreGraphics
import simd

struct DriveAssets: Sendable {
    let terrain, maple: SceneMesh
    let actor: Int
    let race: RaceLandscape?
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
        let ground = try SkullRockGround(content: store,code:course == nil ? exploreCode : "SKUL",allowRegion:course == nil)
        let explore = try race == nil ? ExploreLandscape(content:store,ground:ground) : nil
        let textures = try JSONDecoder().decode([String:ParkBlock].self, from: store.manifest("textures"))
        struct Site: Decodable {
            struct Files: Decodable { let leaves, signs, sky, light: ParkBlock }
            let files: Files
            let map: [Float]
            let irr: Int
        }
        let site = try JSONDecoder().decode(Site.self, from: store.manifest("JOTR-skull"))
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
        return try Self(terrain: terrain, maple: maple, actor: driver, race: race, explore: explore, companion: companion, opponents: opponents, ground: ground,
                        stone: image("stone"), loom: image("loom"), nap: image("nap"), cedar: image("cedar"),
                        leaves: race?.spray ?? explore?.spray ?? store.load(site.files.leaves), signs: store.load(site.files.signs),
                        sky: race?.sky ?? explore?.sky ?? store.load(site.files.sky), transport: race?.transport ?? explore?.transport ?? store.load(site.files.light),
                        content: store, poseURL: pose,
                        probeRect: explore?.probeRect ?? V4(site.map[0], site.map[1], site.map[2], site.map[3]) / 1.62,
                        probeHeight: explore?.probeHeight ?? site.map[4] / 1.62,
                        map: race == nil ? (explore?.map ?? SkullRockMap.image(ground: ground)) : nil)
    }
}

final class LocalWorld {
    let ground: SkullRockGround
    init(_ ground: SkullRockGround) { self.ground = ground }
    func floor(_ x: Double, _ z: Double, _ cap: Double) -> Double {
        ground.wheelFloor(x:x,z:z,cap:cap)
    }
}

// The handle never escapes the app's main thread. Terrain samples are synchronous
// and the world stays alive until the last C++ call returns.
final class Drive {
    let world: LocalWorld
    let explore: ExploreSession
    private let handle: OpaquePointer
    private(set) var walker: Walker
    var pose: PBPose { explore.tourPose ?? (explore.walking ? walker.pose : PBExplorePose(handle)) }
    init(ground: SkullRockGround, defaults: UserDefaults? = .standard) throws {
        explore = ExploreSession(ground:ground,defaults:defaults)
        world = LocalWorld(ground)
        walker = Walker(ground:ground)
        let pointer = Unmanaged.passUnretained(world).toOpaque()
        guard let active = PBExploreCreate({ context, x, z, _, cap in
            guard let context else { return .nan }
            return Unmanaged<LocalWorld>.fromOpaque(context).takeUnretainedValue().floor(x,z,cap)
        }, pointer) else { throw ParkContentError.invalid("Could not create the drive") }
        handle = active
        PBExploreSetSurfaceQuery(active) { context, x, z in
            guard let context else { return 0 }
            return Int32(Unmanaged<LocalWorld>.fromOpaque(context).takeUnretainedValue().ground.surface(x:x,z:z))
        }
        explore.driver = self
        guard reset() else { throw ParkContentError.invalid("The visit start is not on supported ground") }
    }
    deinit { PBExploreDestroy(handle) }
    @discardableResult func reset() -> Bool {
        relocate(explore.start,heading:explore.heading)
    }
    @discardableResult func relocate(_ p: SIMD2<Double>, heading: Double, carrying guide: PBPose? = nil) -> Bool {
        guard p.x.isFinite, p.y.isFinite, heading.isFinite else { return false }
        if world.ground.regional && !world.ground.ready(p,margin:1) { return false }
        if explore.walking {
            guard walker.place(p,heading:heading) else { return false }
        } else if let guide {
            guard PBExploreHandoff(handle,p.x+10320,p.y+1800,heading,guide) != 0 else { return false }
        } else if PBExploreReset(handle,p.x+10320,p.y+1800,heading) == 0 { return false }
        world.ground.discardParkedContact()
        explore.arrive(p)
        return true
    }
    func setWeather(_ weather: SIMD4<Float>) {
        PBExploreSetWeather(handle,Double(weather.x),Double(weather.y),Double(weather.z))
    }
    func halt() { PBExploreHalt(handle); walker.release(); world.ground.parkContact() }
    func release() { PBExploreRelease(handle); walker.release() }
    func stride(_ seconds:Double, travel:SIMD2<Double>, fast:Bool, stop:Bool, yaw:Double) -> PBPose {
        let after = walker.step(seconds,travel:travel,fast:fast,stop:stop,yaw:yaw)
        explore.advance(seconds,pose:after)
        return after
    }
    @discardableResult func step(_ seconds: Double, _ actions: PBInput) -> PBPose {
        if let touring = explore.tourStep(seconds,input:actions) { return touring }
        if explore.walking { return walker.pose }
        let after = PBExploreStep(handle,seconds,actions)
        explore.advance(seconds,pose:after)
        return after
    }
}

extension PBPose {
    var position: V3 { V3(Float(x-10320),Float(y-46),Float(z-1800)) }
    var model: Matrix {
        translation(position) * rotation(-Float(heading),V3(0,1,0))
            * rotation(Float(pitch),V3(1,0,0)) * rotation(Float(roll),V3(0,0,1))
    }
}

struct Chase {
    var sight: Sight?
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
        let amount = 1-exp(-Float(dt)*9.5)
        yaw += remainder(Float(pose.heading)-yaw,2 * .pi)*amount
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
        Chase(orbit:0,elevation:0.286,distance:7.1,yaw:kart.heading,keepOrbit:true)
    }
    func raceView(_ kart: RaceKart) -> (V3, Matrix) {
        let a = yaw + remainder(kart.heading-yaw,2 * .pi)*raceBlend + orbit
        let f = V3(sin(a),0,-cos(a))
        let slope = Float(kart.pose.pitch)*cos(orbit)
        let c = kart.position + V3(0,1.33-min(0.7,Float(kart.pose.lift)*0.45),0)
        let d = distance+min(0.78,Float(kart.speed)*0.016)*(1-raceBlend)
        let y = elevation-slope*0.71
        let eye = c + (V3(0,sin(y),0)-f*cos(y))*d
        return (eye,lookAt(eye,c+(f*2.8+V3(0,0.25+slope*1.95,0))*(1-raceBlend)))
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
        v.orbit = (seat == 0 ? 1 : -1) * (2.45 + 0.46*ease)
        v.distance = (race.isSplit ? 6.7:6.15)-0.65*ease
        v.elevation = 0.094+0.037*ease
        return v
    }
}
