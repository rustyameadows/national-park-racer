import Foundation
import simd

// Explore uses local park metres. Convert to the C++ coordinate system only
// where a PBPose or a contact query crosses that boundary.
private typealias TrailPoint = SIMD2<Double>
private typealias TrailVector = SIMD3<Double>
private let parkOffset = TrailPoint(10320, 1800)

private func bounded(_ x: Double, _ a: Double, _ b: Double) -> Double { min(b, max(a, x)) }
private func ramp(_ lo: Double, _ hi: Double, _ x: Double) -> Double {
    let t = bounded((x-lo)/(hi-lo), 0, 1)
    return t*t*(3-2*t)
}
private func advanceTo(_ x: Double, _ target: Double, _ by: Double) -> Double {
    x + bounded(target-x, -by, by)
}
private func limited(_ v: TrailPoint, _ cap: Double) -> TrailPoint {
    let length = simd_length(v)
    return length > cap && length > 0 ? v * (cap/length) : v
}
private func unit(_ v: TrailPoint) -> TrailPoint {
    let n = simd_length(v)
    return n > 1e-12 ? v/n : .zero
}
private func slide(_ step: TrailPoint, along normal: TrailPoint) -> TrailPoint {
    step - normal * simd_dot(step, normal)
}
private func forward(_ angle: Double) -> TrailPoint { TrailPoint(sin(angle), -cos(angle)) }
private func ray(_ yaw: Double, _ pitch: Double) -> TrailVector {
    TrailVector(sin(yaw)*cos(pitch), sin(pitch), -cos(yaw)*cos(pitch))
}
private func wrap(_ angle: Double) -> Double {
    angle - floor((angle + .pi) / (2 * .pi)) * (2 * .pi)
}
private func localPoint(_ pose: PBPose) -> TrailPoint { TrailPoint(pose.x, pose.z)-parkOffset }

private extension SkullRockGround {
    func constrained(_ p: TrailPoint, _ margin: Double = 0.00001) -> TrailPoint {
        let b = bounds
        return TrailPoint(bounded(p.x, b.x+margin, b.x+b.z-margin), bounded(p.y, b.y+margin, b.y+b.w-margin))
    }
    func terrainY(_ p: TrailPoint, below:Double = .infinity) -> Double {
        if let ridge { return ridge.sample(constrained(p),cap:below).h }
        let q = constrained(p)+parkOffset
        return altitude(x: q.x, z: q.y)-46
    }
    func resolve(_ p: TrailPoint, radius: Double, base: Double) -> TrailPoint {
        let query = p+parkOffset
        let q = contact(x: query.x, z: query.y, radius: radius, limit: base+46, chip: 0)
        return TrailPoint(q.x, q.z)-parkOffset
    }
    func slideOnShore(from: TrailPoint, to: TrailPoint, below: Double) -> TrailPoint {
        let x = TrailPoint(0.36, 0), z = TrailPoint(0, 0.36)
        let gradient = unit(TrailPoint(waterLevel(to+x)-waterLevel(to-x), waterLevel(to+z)-waterLevel(to-z)))
        guard gradient != .zero else { return from }
        let shift = slide(to-from, along: gradient)
        let candidate = from + shift - gradient * min(0.018, simd_length(shift)*0.11)
        return deep(candidate,below:below) ? from : candidate
    }
}

/// Free walking from explore/rover.gd. The travel stick is view-relative,
/// including its analog magnitude. Physics uses the same 120 Hz clock as the kart.
struct Walker {
    private static let tick = 1.0/120
    private let ground: SkullRockGround
    private var position = SIMD2<Double>.zero
    private var velocity = SIMD2<Double>.zero
    private var residual = 0.0, blockedFor = 0.0, nextSample = 0.0
    private(set) var pose = PBPose()
    private(set) var surface: UInt8 = 0
    private(set) var blocking = ""

    init(ground: SkullRockGround) { self.ground = ground }

    static func canExitKart(_ pose: PBPose, ground: SkullRockGround) -> Bool {
        pose.airborne == 0 && pose.y - 46 - ground.terrainY(localPoint(pose),below:pose.floorY-46+0.52) <= 0.12
    }

    @discardableResult mutating func place(_ local: SIMD2<Double>, heading: Double, level:Double? = nil) -> Bool {
        guard local.x.isFinite, local.y.isFinite, heading.isFinite else { return false }
        if ground.regional && !ground.ready(local,margin:1) { return false }
        let p = ground.constrained(local, 0.266)
        guard !ground.deep(p,below:(level ?? .infinity)+0.52) else {return false}
        let h = ground.terrainY(p,below:(level ?? .infinity)+0.52)
        guard h.isFinite else { return false }
        position = p
        release()
        pose.heading = heading
        pose.gesture = -1
        publish(height: h)
        sampleSurface()
        return true
    }

    mutating func release() {
        velocity = .zero
        residual = 0
        blockedFor = 0
        blocking = ""
        nextSample = 0
        pose.speed = 0
        pose.blocked = 0
        pose.velocityX = 0
        pose.velocityZ = 0
    }

    @discardableResult mutating func step(_ dt: Double, travel: SIMD2<Double>, fast: Bool,
                                         stop: Bool, yaw: Double) -> PBPose {
        guard dt.isFinite, dt >= 0, yaw.isFinite, travel.x.isFinite, travel.y.isFinite else { return pose }
        residual += min(dt, 0.125)
        let stick = limited(travel, 1)
        let direction = forward(yaw), right = TrailPoint(-direction.y, direction.x)
        let aim = (direction*stick.y + right*stick.x) * (fast ? 5.95 : 2.43)
        let acceleration = simd_length_squared(aim) < 1e-10 ? 24.0 : 17.0
        let h = Self.tick
        while residual >= h-1e-9 {
            residual -= h
            pose.ticks &+= 1
            pose.heading = yaw
            nextSample -= h
            if nextSample <= 0 { sampleSurface() }
            blockedFor = max(0, blockedFor-h)
            if blockedFor <= 0 { blocking = "" }
            velocity += limited(aim-velocity, h*acceleration)
            if stop { velocity = .zero }
            let start = position
            let intended = velocity*h
            if simd_length_squared(velocity) >= 0.000001 { walk(intended) }
            else { velocity = .zero }
            let moved = position-start
            // Preserve submillimetre analog inputs on clear ground. A contact
            // can remove velocity, never add momentum at a concave corner.
            if simd_length_squared(intended-moved) > 1e-8 { velocity = moved/h }
            pose.distance += simd_length(moved)
            pose.spinDistance += simd_dot(moved, direction)
            pose.speed = simd_length(velocity) * (stick.y < -0.05 ? -1 : 1)
            pose.velocityX = velocity.x
            pose.velocityZ = velocity.y
            pose.blocked = blockedFor > 0 ? 1 : 0
        }
        publish(height: ground.terrainY(position,below:pose.floorY-46+0.62))
        return pose
    }

    private mutating func publish(height: Double) {
        let p = position+parkOffset
        pose.x = p.x
        pose.z = p.y
        pose.y = height+46
        pose.floorY = pose.y
        pose.wheelFL = pose.y
        pose.wheelFR = pose.y
        pose.wheelRL = pose.y
        pose.wheelRR = pose.y
    }

    private mutating func sampleSurface() {
        let p = position+parkOffset
        surface = ground.surface(x: p.x, z: p.y, floorY:pose.floorY)
        nextSample = 0.062
    }

    private mutating func obstacle(_ label: String) {
        blocking = label
        blockedFor = 0.58
    }

    private mutating func walk(_ step: TrailPoint) {
        let p = position, r = 0.226
        var target = ground.constrained(p+step, r+0.04)
        if ground.regional && !ground.ready(target,margin:1) {
            let east = TrailPoint(target.x,p.y), south = TrailPoint(p.x,target.y)
            target = ground.ready(east,margin:1) ? east : (ground.ready(south,margin:1) ? south:p)
            obstacle("Loading terrain")
        }
        if simd_distance_squared(target, p+step) > 1e-7 { obstacle("Map edge") }
        // Keep the active level through each contact test. At stacked
        // crossings the next tread can lie metres below a second road.
        let bound=pose.floorY-46+0.62
        let height = ground.terrainY(p,below:bound)
        let span = 0.39, limit = 1.14, heading = unit(step)
        let rise = abs(ground.terrainY(p+heading*span,below:bound)-height)
        func support(_ at: TrailPoint) -> Double {
            // Ordinary plank lift does not change the side slope. On a
            // spanning bridge the navigable surface is the deck itself.
            ground.walkingUp(ground.constrained(at, 0.43001),below:bound)
        }
        var dangerous = rise > limit*span
        if dangerous && rise < (limit+0.24)*span {
            let before = support(p)
            if before < 0.866 && support(p+heading*span) >= min(0.729, before-0.003) { dangerous = false }
        }
        if dangerous, ground.ridge != nil, rise<=0.65+span*0.5 {
            // A knee-high lip on a mild grade can rise further over the
            // whole look-ahead. Check both halves and the actual step below.
            let mid=ground.terrainY(p+heading*(span*0.5),below:bound)
            let end=ground.terrainY(p+heading*span,below:bound)
            let lip=max(abs(mid-height),abs(end-mid))
            if ground.lowStep(at:p+heading*span,rise:lip,below:bound) { dangerous=false }
        }
        if dangerous {
            let n = ground.normal(p+heading*(span*0.48), span: span*0.42,below:bound)
            let outward = unit(TrailPoint(n.x, n.z))
            target = outward == .zero || abs(simd_dot(heading, outward)) > 0.976
                ? p : p+slide(step, along: outward)
            obstacle("Steep ground")
        }
        // Reject sideways travel across an unsupported bank, but leave a
        // retreat toward more level footing. This uses a wider slope sample.
        let up = support(target)
        if up < 0.59 && up < support(p) {
            let x = TrailPoint(0.23,0), z = TrailPoint(0,0.23)
            let normal = unit(TrailPoint(support(p+x)-support(p-x), support(p+z)-support(p-z)))
            let shift = slide(target-p, along: normal)
            target = support(p+shift) >= min(0.59, support(p))-0.0002 ? p+shift : p
            obstacle("Steep ground")
        }
        if ground.deep(target,below:bound) {
            target = ground.slideOnShore(from: p, to: target, below:bound)
            obstacle("Water’s edge")
        }
        for _ in 0..<3 {
            let next = ground.resolve(target, radius: r, base: min(height, ground.terrainY(target,below:bound))+0.144)
            if simd_distance_squared(next, target) < 1e-8 { break }
            target = next
            obstacle("Obstacle")
        }
        target = ground.constrained(p+limited(target-p, simd_length(step)), r+0.04)
        guard simd_distance_squared(target, p) > 1e-7 else { return }
        if ground.regional && !ground.ready(target,margin:1) { obstacle("Loading terrain"); return }
        let nextY = ground.terrainY(target,below:bound)
        guard nextY.isFinite, abs(nextY-height) <= 0.33 ||
            ground.lowStep(at:target,rise:nextY-height,below:bound) else { obstacle("Steep ground"); return }
        let overlap = simd_distance_squared(ground.resolve(target, radius: r, base: nextY+0.144), target)
        if overlap > 0.0001 && overlap >= simd_distance_squared(ground.resolve(p, radius: r, base: height+0.144), p) {
            obstacle("Obstacle")
            return
        }
        if !ground.deep(target,below:bound) { position = target }
    }
}

/// Explore's free-look, chase and driver's-eye cameras. The renderer consumes
/// local metres and a vertical field of view in degrees. Yaw increases clockwise.
struct Lookout {
    var yaw = 0.0, pitch = 0.0, zoom = 1.0
    var desired = 0.0, elevation = 0.0, scale = 1.0
    var driverView = false
    private var exactEye = TrailVector.zero
    var eye:V3 { V3(exactEye) }
    var eyeRemainder:V3 { V3(exactEye-TrailVector(eye)) }
    private(set) var direction = V3(0,0,-1)
    private(set) var lens = 67.0
    private(set) var showKart = false
    private(set) var orbit = false, manual = false, recentering = false
    private(set) var arm = 0.0
    private var floorEye = 0.0, bankUp = 0.0, neutral = 0.0
    private var previousHeading = 0.0, rise = 0.0, tiltLimit = 0.24
    private var airtime = 0.0, landingTilt = 0.0, chaseSpeed = 0.0
    private var settled = false
    enum Overlook {
        case none, cascade, plunge, rim, basin, lake, ocean, pit, bluff

        // Offsets from the normal chase camera at rest. Use view angles
        // and height appropriate to the drop beyond each foreground rail.
        var view:(height:Double, distance:Double, dip:Double, fov:Double) {
            switch self {
            case .none:    (0,0,0,0)
            case .cascade: (0.92,1.58,0.178,0)
            case .plunge:  (4.00,2.63,0.228,20)
            case .rim:     (0.92,2.86,0.008,-17)
            case .basin:   (1.31,3.06,0.069,-6)
            case .lake:    (1.41,2.41,0.061,-7)
            case .ocean:   (1.68,2.81,0.096,-2)
            case .pit:     (3.58,5.63,0.168,4)
            case .bluff:   (1.55,2.93,0.066,-5)
            }
        }
    }
    private var balcony = 0.0, framing = Overlook.none
    private var arrival = TrailPoint.zero, outward = TrailPoint.zero
    var bearing: Double { atan2(Double(direction.x), -Double(direction.z)) }
    var view: (V3, Matrix) { (eye, lookAlong(eye,direction)) }

    mutating func reset(heading: Double, kart: Bool, snap: Bool = true) {
        orbit = kart
        previousHeading = heading
        tiltLimit = 0.24
        neutral = kart && !driverView ? -0.235 : -0.055
        desired = heading
        elevation = neutral
        scale = 1
        manual = false
        recentering = !snap
        guard snap else { return }
        yaw = heading
        pitch = neutral
        zoom = 1
        arm = 0
        settled = false
        balcony = 0
        bankUp = 0
        airtime = 0
        landingTilt = 0
        rise = 0
        direction = V3(ray(yaw, pitch))
        showKart = orbit && !driverView
    }

    mutating func switchView() {
        driverView.toggle()
        neutral = driverView ? -0.055 : -0.235
        elevation = manual ? bounded(elevation, -1.19, 0.23) : neutral
        pitch = elevation
        arm = 0
        settled = false
        balcony = 0
        zoom = 1
        scale = 1
        bankUp = 0
        rise = 0
        showKart = orbit && !driverView
    }

    mutating func input(_ x: Double, _ y: Double, _ z: Double = 0) {
        guard x.isFinite, y.isFinite, z.isFinite else { return }
        let chase = orbit && !driverView
        if abs(x)+abs(y) > 0.000001 {
            let sensitivity = bounded(scale, 1, 2.5)
            desired = wrap(desired + x/sensitivity)
            if abs(y) > 0.00001 {
                if chase { elevation = min(elevation, tiltLimit) }
                elevation = bounded(elevation+y/sensitivity, chase ? -1.19 : -1.47, chase ? tiltLimit : 1.47)
            }
            manual = true
            recentering = false
        }
        scale = bounded(scale*exp(z), chase ? 0.57 : 0.81, chase ? 1.74 : 3.45)
    }

    /// Rotate the entire smoothing path with the kart, preserving a manual
    /// side view through a bend. Walking turns before its movement sample.
    mutating func follow(_ dt: Double, heading: Double, pace: Double) {
        guard dt.isFinite, dt >= 0, heading.isFinite, pace.isFinite else { return }
        let turn = wrap(heading-previousHeading)
        previousHeading = heading
        if orbit && manual {
            desired = wrap(desired+turn)
            yaw = wrap(yaw+turn)
        } else if orbit { desired = heading }
        let rate = recentering ? 10.5 : (manual || !orbit ? 31 : 7.3 + abs(pace)*0.29)
        var across = wrap(desired-yaw) * (1-exp(-dt*rate))
        if recentering || (orbit && !manual) {
            let limit = dt * (recentering ? 4.75 : 3.48)
            across = bounded(across, -limit, limit)
        }
        yaw = wrap(yaw+across)
        var up = (elevation-pitch) * (1-exp(-dt*(recentering ? 11 : 29)))
        if recentering { up = bounded(up, -dt*2.86, dt*2.86) }
        pitch += up
        zoom += (scale-zoom)*(1-exp(-dt*15))
        if recentering && abs(wrap(desired-yaw)) < 0.009 { recentering = false }
    }

    /// Rear is transient. A glance never redirects movement or resets a
    /// chosen orbit, zoom or tilt. No distance is integrated while paused.
    mutating func frame(_ pose: PBPose, dt: Double, ground: SkullRockGround, rear: Bool = false, overlook: Overlook = .none) {
        guard dt.isFinite, dt >= 0 else { return }
        let angleH = rear ? wrap(pose.heading + .pi) : yaw
        let angleV = rear ? neutral : pitch
        let p = localPoint(pose)
        let level=pose.floorY-46+0.75
        func floorAt(_ at:TrailPoint) -> Double {ground.terrainY(at,below:level)}
        let h = orbit ? pose.y-46 : floorAt(p)
        let k = settled ? 1-exp(-dt*13) : 1
        let soaring = orbit && pose.airborne != 0 && pose.rebounding == 0
        var weight = 0.0, dip = 0.0
        if soaring && !rear && !manual {
            let velocity = TrailPoint(pose.velocityX, pose.velocityZ)
            let ahead = ground.constrained(p+velocity*0.34, 0.42)
            let below = max(pose.lift, h-floorAt(ahead))
            weight = ramp(0.03,0.33,pose.airAge)*(0.28+0.72*ramp(0.65,3.6,below))
            dip = ramp(0.35,4,below)*(0.15+0.26*ramp(0,8,-pose.verticalSpeed))
        }
        let ease = settled ? 1-exp(-dt*(soaring ? 9.2 : 5.3)) : 1
        airtime += (weight-airtime)*ease
        landingTilt += (dip-landingTilt)*ease
        let extraY = 0.25*airtime
        floorEye = bounded(floorEye+(h-floorEye)*k, h-0.13-extraY, h+0.16+extraY)
        showKart = orbit
        if orbit && driverView {
            showKart = false
            let aim = forward(angleH)
            let slope = floorAt(p+aim*1.47)-floorAt(p-aim*0.93)
            let lean = soaring ? bounded(pose.verticalSpeed*0.019,-0.13,0.085)
                               : bounded(atan(slope/2.4)*0.76,-0.39,0.42)
            bankUp += (lean*(manual ? 0.18 : 1)-bankUp)*(1-exp(-dt*5))
            exactEye = TrailVector(p.x, floorEye+0.93, p.y)
            direction = V3(ray(angleH, bounded(angleV+bankUp-0.55*landingTilt,-1.47,1.47)))
            lens = bounded((68+ramp(3,14,abs(pose.speed))*4)/zoom,20,85)
            arm = 0
        } else if !orbit {
            lens = bounded(68/zoom,18,84)
            exactEye = TrailVector(p.x, floorEye+1.61, p.y)
            direction = V3(ray(angleH,angleV))
        } else {
            // A tree can stop the kart in one physics tick. Ease the
            // speed-dependent field of view and chase distance across it.
            let targetSpeed = ramp(1,14,abs(pose.speed))
            chaseSpeed = settled ? advanceTo(chaseSpeed,targetSpeed,dt*4) : targetSpeed
            let fast = chaseSpeed
            lens = 57+6*fast+2.1*airtime+bounded((1-zoom)*11,-7,6)
            // Start high enough to see beyond the near lip of a drop.
            // Release once, on departure or a camera gesture. Never pull the
            // view back up on braking or when passing the overlook later.
            if !settled && overlook != .none {
                framing=overlook
                balcony=1
                arrival=p
                outward=forward(pose.heading)
            }
            if rear { balcony=0 }
            // Kealakomo has 18 m of straight deck ahead of the start. The
            // open view stays above the rail until the kart turns or backs
            // away. Keep the two rim layers visible while approaching the
            // low rocks at Kīlauea. A camera gesture always takes priority.
            var departing = abs(pose.speed)>0.25
            if balcony>0 && (framing == .ocean || framing == .basin) {
                let delta=p-arrival
                let along=simd_dot(delta,outward)
                // Allow for the end rail's contact radius, including the
                // sub-metre movement while the bumper comes to rest.
                let end=framing == .ocean ? 19.0:5.8
                departing = along < -0.48 || along > end || soaring ||
                    simd_length_squared(delta-along*outward)>6.25 || simd_dot(forward(pose.heading),outward)<0.74
            }
            if balcony>0 && (manual || recentering || scale != 1 || departing || balcony<1) {
                balcony=max(0,balcony-dt*1.66)
            }
            let opening=rear ? 0 : ramp(0,1,balcony)
            var view=framing.view
            if opening>0 && framing == .ocean {
                let edge=ramp(3,16,simd_dot(p-arrival,outward))
                view.height+=0.48*edge
                view.distance+=1.7*edge
                view.dip+=0.103*edge
            }
            lens += opening*view.fov
            var center = TrailVector(p.x,floorEye+0.525+opening*view.height,p.y)
            let chase = bounded((2.53+0.34*fast+0.94*airtime+opening*view.distance)/zoom,
                                1.06,max(5.16,2.53+opening*view.distance))
            let move = forward(angleH)
            let slope = floorAt(p+move*1.65)-floorAt(p-move*1.1)
            let target = soaring ? -landingTilt : bounded(slope*0.205,-0.19,0.19)
            bankUp += (target*(manual ? 0.25 : 1)-bankUp)*(1-exp(-dt*(soaring ? 7.1 : 4.7)))
            var angle = bounded(angleV+bankUp-opening*view.dip,-1.24,0.27)
            let end = center-ray(angleH,angle)*chase
            let lift = (floorAt(TrailPoint(end.x,end.z))+0.38-center.y)/chase
            let limit = -asin(bounded(lift,-0.84,0.84))
            angle = min(angle,limit)
            if !rear { tiltLimit = bounded(limit-bankUp,-1.19,0.24) }
            let front = ground.clearArm(center,-ray(angleH,angle),chase)
            let extra = max(0,angle+0.56)*(1-ramp(0.83,1.95,front))
            rise = settled ? advanceTo(rise,extra,dt*(extra > rise ? 1.6 : 0.91)) : extra
            angle = bounded(angle-rise,-1.43,0.28)
            var look = ray(angleH,angle)
            var hard = ground.clearArm(center,-look,chase,obstacles: false)
            if hard < 1.29 {
                for theta in [-0.65,-0.9,-1.14,-1.36] where theta < angle {
                    let trial = ground.clearArm(center,-ray(angleH,theta),chase,obstacles: false)
                    if trial > hard+0.09 {
                        hard = trial
                        rise += angle-theta
                        angle = theta
                        look = ray(angleH,angle)
                        if trial >= 1.43 { break }
                    }
                }
            }
            let available = bounded(ground.clearArm(center,-look,chase), min(1.71,chase),chase)
            if !settled { arm = available }
            else {
                let speed = available < arm ? 4.4 : 2.46
                let eased = arm+(available-arm)*(1-exp(-dt*7.5))
                arm = advanceTo(arm,eased,dt*speed)
            }
            arm = min(arm,hard)
            if arm < 0.73 {
                showKart = false
                center.y = floorEye+0.93
                look = ray(angleH,angleV)
                angle = pitch
                // Keep integrating the arm while the kart is out of view,
                // so backing away can actually restore the chase view.
            }
            var at = center-look*(showKart ? arm:0)
            at.y = max(at.y,floorAt(TrailPoint(at.x,at.z))+0.20)
            if ground.code=="SEQU" {
                let adjusted=TunnelLog.chase(at,focus:center)
                if adjusted != at {
                    let delta=center-adjusted
                    angle=atan2(delta.y,simd_length(TrailPoint(delta.x,delta.z)))
                    at=adjusted
                }
            }
            exactEye = at
            let ahead = !manual && !rear ? pose.steer*fast*0.069 : 0
            direction = V3(ray(angleH+ahead,bounded(angle+0.013,-1.465,0.53)))
        }
        settled = true
    }
}

private extension SkullRockGround {
    /// Sweep the near plane after each uphill adjustment. Terrain and the
    /// solid ranger station constrain every ray, individual trees can cause
    /// a gradual lift and retraction instead of a sudden overhead view.
    func clearArm(_ eye: TrailVector, _ direction: TrailVector, _ length: Double, obstacles: Bool = true) -> Double {
        let distance = roofClearance(eye, direction, length)
        var d = 0.15
        while d < distance+0.12 {
            let v = eye + direction * min(distance,d)
            let p = TrailPoint(v.x,v.z)
            if v.y < terrainY(p,below:v.y+0.65)+0.215 { return max(0.06,d-0.21) }
            // The Skull Rock archive bakes tall granite into a height atlas,
            // separate from its bed. A cliff in this atlas is a hard limit.
            if regional {
                if let cap = obstacle(p,eye:v.y), v.y < cap+0.146 { return max(0.06,d-0.21) }
            } else if walk == nil && v.y < floor(x: p.x+10320,z: p.y+1800)-46+0.215 { return max(0.06,d-0.21) }
            if obstacles && simd_distance_squared(p,resolve(p,radius: 0.16,base: v.y-0.15)) > 1e-12 {
                return max(0.06,d-0.21)
            }
            d += 0.115
        }
        return distance
    }

    /// Original ranger_station.gd foundation, counter, overhang and posts.
    /// Segment/box intersections prevent a thin roof slipping between samples.
    func roofClearance(_ eye: TrailVector, _ direction: TrailVector, _ length: Double) -> Double {
        guard let walk = trailSurvey else { return length }
        let post = fromRegion(walk.post)
        let delta = TrailPoint(eye.x,eye.z)-post
        guard simd_length_squared(delta) <= (length+6)*(length+6) else { return length }
        let out = walk.outward, axis = TrailPoint(out.y,-out.x)
        var bed = terrainY(post)
        for a in [-1.0,0,1] {
            for b in [-1.0,0,1] { bed = max(bed,terrainY(post+axis*(2.1*a)+out*(1.48*b))) }
        }
        let origin = TrailVector(simd_dot(delta,axis),eye.y-bed-0.037,simd_dot(delta,out))
        let flat = TrailPoint(direction.x,direction.z)
        let slope = TrailVector(simd_dot(flat,axis),direction.y,simd_dot(flat,out))
        var result = length
        func box(_ low: TrailVector, _ size: TrailVector) {
            let high = low+size
            var entry = 0.0, exit = result
            for i in 0..<3 {
                if abs(slope[i]) < 1e-10 {
                    if origin[i] < low[i] || origin[i] > high[i] { return }
                } else {
                    let a = (low[i]-origin[i])/slope[i], b = (high[i]-origin[i])/slope[i]
                    entry = max(entry,min(a,b))
                    exit = min(exit,max(a,b))
                    if entry > exit { return }
                }
            }
            result = min(result,max(0.06,entry-0.082))
        }
        box([-2.19,-0.48,-1.57],[4.38,2.95,3.14])
        box([-1.56,0.674,1.51],[3.12,0.215,0.465])
        box([-2.24,2.28,-1.83],[4.48,0.57,4.51])
        if code == "JOTR" { box([-2.82,2.49,-2.08],[5.86,0.385,4.84]) }
        else { box([-2.64,2.34,-1.91],[5.28,0.53,4.66]) }
        let radius = code == "YOSE" ? 0.27 : 0.136
        for side in [-1.0,1] { box([1.966*side-radius,-0.35,2.32-radius],[radius*2,2.91,radius*2]) }
        return result
    }
}
