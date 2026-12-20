import Foundation
import CoreGraphics
import simd

struct DriveAssets: Sendable {
    let terrain, maple: SceneMesh
    let actor: Int
    let race: RaceLandscape?
    let opponents: [Int:SceneMesh]
    let ground: SkullRockGround
    let stone, loom, nap, cedar, leaves, signs, sky, transport: Data
    let content: ParkContent
    let poseURL: URL
    let probeRect: V4
    let probeHeight: Float
    let map: CGImage?

    static func load(driver: Int = 0, course: String? = nil, rivals: Bool = true) throws -> Self {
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
                opponents[id] = try ParkGeometry.driver(id:id,content:store,pose:pose,opponent:true)
            }
        }
        guard maple.hubs.count == 4 else { throw ParkContentError.invalid("Missing wheel positions") }
        let ground = try SkullRockGround(content: store)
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
        let terrain = try race == nil ? ParkGeometry.skullRock(content: store) : SceneMesh()
        return try Self(terrain: terrain, maple: maple, actor: driver, race: race, opponents: opponents, ground: ground,
                        stone: image("stone"), loom: image("loom"), nap: image("nap"), cedar: image("cedar"),
                        leaves: race?.spray ?? store.load(site.files.leaves), signs: store.load(site.files.signs),
                        sky: race?.sky ?? store.load(site.files.sky), transport: race?.transport ?? store.load(site.files.light),
                        content: store, poseURL: pose,
                        probeRect: V4(site.map[0], site.map[1], site.map[2], site.map[3]) / 1.62,
                        probeHeight: site.map[4] / 1.62,
                        map: race == nil ? SkullRockMap.image(ground: ground) : nil)
    }
}

final class LocalWorld {
    let ground: SkullRockGround
    init(_ ground: SkullRockGround) { self.ground = ground }
    static let spawn = SIMD2<Double>(10323.76, 1783.71)
    static let radius: Double = 95
    static func inside(_ x: Double, _ z: Double) -> Bool {
        simd_length_squared(SIMD2(x-10320, z-1800)) < radius*radius
    }
}

// The handle never escapes the app's main thread. Terrain samples are synchronous
// and the world stays alive until the last C++ call returns.
final class Drive {
    let world: LocalWorld
    private let handle: OpaquePointer
    var pose: PBPose { PBExplorePose(handle) }
    init(ground: SkullRockGround) throws {
        world = LocalWorld(ground)
        let pointer = Unmanaged.passUnretained(world).toOpaque()
        guard let active = PBExploreCreate({ context, x, z, _, _ in
            guard let context, LocalWorld.inside(x,z) else { return .nan }
            return Unmanaged<LocalWorld>.fromOpaque(context).takeUnretainedValue().ground.floor(x:x, z:z)
        }, pointer) else { throw ParkContentError.invalid("Could not create the drive") }
        handle = active
        PBExploreSetSurfaceQuery(active) { context, x, z in
            guard let context else { return 0 }
            return Int32(Unmanaged<LocalWorld>.fromOpaque(context).takeUnretainedValue().ground.surface(x:x,z:z))
        }
        guard reset() else { throw ParkContentError.invalid("The Skull Rock start is not on supported ground") }
    }
    deinit { PBExploreDestroy(handle) }
    @discardableResult func reset() -> Bool {
        PBExploreReset(handle,LocalWorld.spawn.x,LocalWorld.spawn.y,2.157) != 0
    }
    func release() { PBExploreRelease(handle) }
    @discardableResult func step(_ seconds: Double, _ actions: PBInput) -> PBPose {
        PBExploreStep(handle,seconds,actions)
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
        let a = yaw + orbit
        let f = V3(sin(a),0,-cos(a))
        let slope = Float(kart.pose.pitch)*cos(orbit)
        let c = kart.position + V3(0,1.33-min(0.7,Float(kart.pose.lift)*0.45),0)
        let d = distance+min(0.78,Float(kart.speed)*0.016)
        let y = elevation-slope*0.71
        let eye = c + (V3(0,sin(y),0)-f*cos(y))*d
        return (eye,lookAt(eye,c+f*2.8+V3(0,0.25+slope*1.95,0)))
    }
}
