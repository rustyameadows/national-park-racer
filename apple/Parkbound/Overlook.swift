import Foundation
import simd

struct Sight {
    let eye, direction: V3
    let fov: Float
    let showKart: Bool
    var orthoWidth: Float? = nil
    var shadowCenter: V3? = nil
    /// First-person views hide the model but keep their own night light.
    var headlamps = false
    var eyeRemainder = V3.zero
    /// Only the active chase view may hide soft foliage in front of the kart.
    var attached = false
    var view: (V3, Matrix) { (eye,lookAlong(eye,direction)) }
}

/// The detached rig from explore/overlook.gd. It owns no drivetrain or
/// navigation state. Enter and Space alone can affect the trip below.
struct Overlook {
    typealias Point = SIMD2<Double>
    let ground: SkullRockGround
    let parked: Point
    let walking: Bool
    private(set) var point: Point
    private(set) var level = 0.0, velocity = Point.zero, climb = 0.0
    private(set) var yaw: Double, pitch: Double, zoom = 1.0
    private var desired: Double, elevation = -0.58, scale = 1.0
    private(set) var lift: Double
    private(set) var target: Point?
    private(set) var landing: Point?
    private(set) var landingLevel: Double?
    // A saved cockpit or guided lens may be lower or narrower than normal
    // flight. Keep its exact view until the first deliberate camera input.
    private var recalled: Sight?
    var altitude: Double { level-height(point) }
    var eye: V3 { V3(Float(point.x),Float(level),Float(point.y)) }
    var ray: SIMD3<Double> { [sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch)] }
    var sight: Sight {
        if let recalled { return recalled }
        let below = target ?? point
        let near = simd_length_squared(eye-V3(Float(parked.x),Float(height(parked)+0.45),Float(parked.y))) <= 0.78*0.78
        return Sight(eye:eye,direction:V3(ray),fov:Float(61 / zoom) * .pi/180,showKart:!walking && !near,
                     shadowCenter:V3(Float(below.x),Float(height(below)),Float(below.y)),
                     eyeRemainder:V3(SIMD3(point.x,level,point.y)-SIMD3<Double>(eye)))
    }

    mutating func restore(_ frame: Sight) {
        point = Point(Double(frame.eye.x),Double(frame.eye.z))
        level = Double(frame.eye.y)
        yaw = atan2(Double(frame.direction.x),-Double(frame.direction.z))
        pitch = asin(min(1,max(-1,Double(frame.direction.y))))
        zoom = 61 * .pi / (180 * Double(frame.fov))
        desired = yaw; elevation = pitch; scale = zoom
        lift = 0; climb = 0; velocity = .zero
        target = nil; landing = nil
        aim()
        recalled = frame
    }

    init(ground: SkullRockGround, parked: Point, walking: Bool, eye: V3, direction: V3) {
        self.ground = ground
        self.parked = parked
        self.walking = walking
        point = Point(Double(eye.x),Double(eye.z))
        yaw = atan2(Double(direction.x),-Double(direction.z))
        desired = yaw
        pitch = asin(max(-0.999,min(0.999,Double(direction.y))))
        lift = ground.code == "OLYM" ? 46 : ground.code == "YOSE" ? 32 : 16
        point = bound(point)
        if ground.regional && !ground.ready(point,margin:1.2) { point = parked }
        level = Double(eye.y)
        level = max(level,floorY(point))
        aim()
    }
    private func bound(_ p: Point) -> Point {
        let b = ground.bounds
        return [min(b.x+b.z-1.2,max(b.x+1.2,p.x)),min(b.y+b.w-1.2,max(b.y+1.2,p.y))]
    }
    private func height(_ p: Point) -> Double {
        ground.ridge?.flightSpace(p,eye:level).base ?? ground.elevation(p)
    }
    private func smooth(_ lo: Double, _ hi: Double, _ v: Double) -> Double {
        let t = min(1,max(0,(v-lo)/(hi-lo)))
        return t*t*(3-2*t)
    }
    private func floorY(_ p: Point) -> Double {
        let floor = height(p)+1.42
        guard let park = ground.trailSurvey else { return floor }
        let post = ground.fromRegion(park.post)
        let d = p-post
        guard simd_length_squared(d)<72 else { return floor }
        let margin = max(abs(simd_dot(d,Point(park.outward.y,-park.outward.x)))-3.04,
                         abs(simd_dot(d,park.outward)-0.33)-2.48)
        return floor+max(0,height(post)+4.65-floor)*(1-smooth(0,2.48,margin))
    }
    mutating func reset(_ heading: Double) {
        recalled = nil
        desired = heading
        elevation = -0.58
        scale = 1
    }
    mutating func input(_ x: Double, _ y: Double, _ z: Double = 0) {
        if x == 0 && y == 0 && z == 0 { return }
        recalled = nil
        let ratio = max(1,scale)
        desired = remainder(desired+x/ratio,2 * .pi)
        elevation = max(-1.56,min(1.44,elevation+y/ratio))
        scale = max(0.8,min(4.6,scale*exp(z)))
    }
    mutating func step(_ dt: Double, stick: Point, vertical: Double, fast: Bool) {
        if recalled != nil && simd_length_squared(stick)<1e-8 && abs(vertical)<0.001 { return }
        recalled = nil
        yaw += remainder(desired-yaw,2 * .pi)*(1-exp(-dt*23))
        pitch += (elevation-pitch)*(1-exp(-dt*(lift>0 ? 4.1:22)))
        zoom += (scale-zoom)*(1-exp(-dt*14))
        let forward = Point(sin(yaw),-cos(yaw))
        let right = Point(-forward.y,forward.x)
        let top = fast ? 48 : 5.8+12.2*smooth(2,33,altitude)
        let speed = top / sqrt(max(1,zoom)) / max(1,simd_length(stick))
        let wish = (forward*stick.y+right*stick.x)*speed
        velocity += (wish-velocity)*(1-exp(-dt*(wish == .zero ? 11:7.4)))
        if simd_length_squared(velocity)<0.0004 { velocity = .zero }
        if abs(vertical)>0.001 { lift = 0 }
        var rise = vertical * (fast ? 28:10.5)
        if lift>0 {
            rise = min(27,lift*4.4)
            lift -= dt*rise
            if lift<0.05 { lift = 0 }
        }
        climb += (rise-climb)*(1-exp(-dt*11))
        if abs(climb)<0.01 { climb = 0 }
        // Streaming follows the eye, not its projected target. Keep flying
        // while the ring looks beyond the current sheet, without inventing
        // a landing over unavailable terrain.
        let next = bound(point+velocity*dt)
        if !ground.regional || ground.ready(next,margin:1.2) { point = next }
        else {
            let east = Point(next.x,point.y), south = Point(point.x,next.y)
            if ground.ready(east,margin:1.2) { point = east }
            else if ground.ready(south,margin:1.2) { point = south }
        }
        let floor = floorY(point)
        var ahead = floor
        for j in 0..<3 {
            let at = bound(point+velocity*(0.073*Double(j+1)))
            if ground.regional && !ground.ready(at,margin:0) { break }
            ahead = max(ahead,floorY(at)-0.48*Double(j))
        }
        let roof = ground.ridge?.flightSpace(point,eye:level).roof ?? .infinity
        let topLevel = min(roof,height(point)+126)
        level += climb*dt
        level += max(0,ahead-level)*(1-exp(-dt*11))
        level = min(topLevel,max(floor,level))
        if level>=roof && climb>0 { lift=0; climb=0 }
        aim()
    }
    private mutating func aim() {
        let hit = intersection()
        if hit == target && ground.ridge == nil { return }
        target = hit
        landing = nil; landingLevel = nil
        guard let hit else { return }
        let space=ground.ridge?.flightSpace(hit,eye:level)
        guard space?.land != false,
              let q=ground.safeSpot(hit,walking:walking,aerial:true,below:(space?.base ?? .infinity)+0.52) else {return}
        if let ridge=ground.ridge {
            let place=ridge.flightSpace(q,eye:level)
            guard place.land,abs(place.base-height(hit))<1.5 else {return}
            landingLevel=place.base
        }
        landing=q
    }
    private func intersection() -> Point? {
        let dir = ray, across = Point(dir.x,dir.z)
        var start = 0.0, d = 0.65
        while d <= 420 {
            let p = point+across*d
            guard bound(p) == p, !ground.regional || ground.ready(p,margin:0) else { return nil }
            let clearance = level+dir.y*d-height(p)
            if clearance<=0 {
                for _ in 0..<9 {
                    let mid = (start+d)*0.5
                    if level+dir.y*mid > height(point+across*mid) { start = mid } else { d = mid }
                }
                return point+across*d
            }
            start = d
            d += min(3.2,max(0.32,clearance*0.31))
        }
        return nil
    }
}
