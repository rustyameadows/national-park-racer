import Foundation
import simd

/// Reproduce model_studio.gd's 36 mm sensor in the original model units.
/// Framing is local to the parked kart, independent of the park's north.
struct StudioRig {
    private typealias Point = SIMD3<Double>
    static let angles = ["Hero","Front","Left","Rear","Rear 3/4","Right","Top","Chase"]
    static let details = ["Racer","Face","Tire","Cockpit","Nose","Badge","Eyes","Tread"]
    private static let heroYaw = [-42.0,52,39,-48,-36,-44,37,-33,-38,43,29,-56]
    private static let heroPitch = [1.7,4,2.7,1.6,2.3,3,3,3,2.1,1,2.1,3]
    private static let height = [1.037,1.157,1.198,1.065,1.098,1.128,1.148,1.099,1.079,1.189,1.169,1.169]
    private static let eyes = [1.60048,1.47848,1.69162,1.60137,1.63423,1.55091,1.52070,1.60642,1.48413,1.68510,1.59888,1.79972]
    private static let depth = [-0.53803,-0.35423,-0.52457,-0.51079,-0.38916,-0.36710,-0.41385,-0.39049,-0.38637,-0.35521,-0.45777,-0.20192]

    var angle = 0
    private(set) var detail = 0
    var clean = false
    var performing = false
    private(set) var zoom = 1.0, yaw = 0.0, pitch = 0.0, span = 1.0
    private var focus = Point.zero
    var emptyCockpit: Bool { detail == 3 }
    var side: Double {
        let x = -sin(yaw)
        return abs(x) <= 1e-8 ? 0 : x < 0 ? -1 : 1
    }
    private var outward: Point { Point(-sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch)) }

    init() { frame(0,driver:0) }

    mutating func frame(_ index: Int, driver: Int) {
        let id = (driver % 12 + 12) % 12
        detail = (index % 8 + 8) % 8
        angle = (angle % 8 + 8) % 8
        var origin = angle == 6 ? Point(0,0.9,0.087) : Point(0,Self.height[id],0.038)
        let heading = [Self.heroYaw[id],0,90,180,217,-90,180,180][angle]
        let elevation = [Self.heroPitch[id],4,4,4,16,4,89.98,21][angle]
        var width = [3.19,3.04,3.19,3.04,3.19,3.19,4.04,3.68][angle]
        if id == 11 && [2,5,6].contains(angle) { width += 0.12; origin.z += 0.13 }
        if [2,5,9,10,11].contains(id) { width += 0.145 }
        switch angle {
        case 0: width += 0.204
        case 4: width += 0.33; origin.y += 0.02
        case 1,2,3,5: width += 0.20
        default: break
        }
        let shot: (Point,Double,Double,Double)
        switch detail {
        case 1: shot = ([0,Self.eyes[id]+0.015,-0.095],10,15,1.46)
        case 2: shot = ([-0.799,0.332,0.708],14,119,1.09)
        case 3: shot = ([0,0.775,-0.225],42,153,1.57)
        case 4: shot = ([0,0.588,-0.95],14,16,1.51)
        case 5: shot = ([0,0.532,1.065],10,167,1.43)
        case 6: shot = ([-0.128,Self.eyes[id]+0.021,Self.depth[id]*0.83],7,42,0.75)
        case 7: shot = ([-0.77,0.355,0.673],19,154,1.02)
        default: shot = (origin,elevation,heading,width)
        }
        focus = shot.0
        pitch = shot.1 * .pi/180
        yaw = shot.2 * .pi/180
        span = shot.3
        zoom = 1
    }

    mutating func nextAngle(driver: Int) {
        angle = (angle+1) % 8
        frame(0,driver:driver)
    }

    mutating func zoomBy(_ factor: Double) {
        guard factor.isFinite else { return }
        zoom = min(5,max(0.65,zoom*factor))
    }

    /// Deltas are in window points, with positive Y down as in Godot.
    mutating func drag(dx: Double, dy: Double, pan: Bool, height: Double) {
        guard dx.isFinite, dy.isFinite, height.isFinite else { return }
        if pan {
            let z = outward, right = normalize(cross(Point(0,1,0),z))
            let up = cross(z,right)
            let delta = (up*dy-right*dx) * (span / max(1,height*zoom))
            focus = simd_clamp(focus+delta,[-1.3,0.07,-1.5],[1.3,2.3,1.5])
        } else {
            yaw -= dx*0.007
            pitch = min(1.54,max(0.035,pitch+dy*0.007))
        }
    }

    /// The raw Linux axis points down, before any gameplay stick processing.
    mutating func stick(_ raw: SIMD2<Float>, dt: Double) {
        guard dt.isFinite, dt > 0, raw.x.isFinite, raw.y.isFinite, simd_length(raw) >= 0.19 else { return }
        yaw -= dt*Double(raw.x)*2.2
        pitch = min(1.54,max(0.035,pitch+dt*Double(raw.y)*2.2))
    }

    func apply(to camera: inout Chase, pose: PBPose, aspect: Float) {
        guard aspect.isFinite, aspect > 0 else { return }
        let ratio = Double(aspect)
        var fit = max(1,ratio*(detail == 0 ? 0.829 : 0.75)/(clean ? 1 : 0.8))
        if detail == 0 && performing { fit *= 1.13 }
        let lens = detail == 0 ? 169.0 : 95.0
        let distance = span*lens/36
        let metres = 0.62/1.62
        let local = (focus+outward*distance)*metres
        let model = pose.model
        let eye = model * V4(V3(local),1)
        let direction = model * V4(V3(-outward),0)
        let hfov = min(150 * .pi/180,max(.pi/180,2*atan(18/lens*fit/zoom)))
        let vfov = 2*atan(tan(hfov/2)/ratio)
        let width = detail == 0 && angle != 0 ? Float(span*fit/zoom*metres) : nil
        camera.sight = Sight(eye:V3(eye.x,eye.y,eye.z), direction:normalize(V3(direction.x,direction.y,direction.z)),
                             fov:Float(vfov), showKart:true, orthoWidth:width)
        camera.distance = Float(distance*metres)
        camera.keepOrbit = true
    }
}

/// Right-handed, reversed depth. Preserve the same width on every aspect ratio.
func studioProjection(width: Float, aspect: Float) -> Matrix {
    let near: Float = 0.035, far: Float = 1000
    return Matrix(V4(2/width,0,0,0),V4(0,2*aspect/width,0,0),
                  V4(0,0,1/(far-near),0),V4(0,0,far/(far-near),1))
}
