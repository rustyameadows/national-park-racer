import simd

/// WSDOT ferry alignment in the prairie district's metre grid. Both
/// approaches terminate at the vessel centre, clear of the loading ramp.
/// A bad polyline must not strand a player on a results screen.
struct FerryPath: Sendable {
    private let points: [SIMD3<Double>]
    let length: Double

    init?(_ points: [SIMD3<Double>]) {
        guard let first=points.first, let last=points.last, (100...4096).contains(points.count),
              first.x == 0, (9400...9700).contains(last.x),
              abs(first.y-1344)<1, abs(first.z-5512)<1,
              abs(last.y+5055)<1, abs(last.z-10851)<1 else { return nil }
        var tangent:SIMD2<Double>?
        for (a,b) in zip(points,points.dropFirst()) {
            let delta=SIMD2(b.y-a.y,b.z-a.z)
            let d=simd_length(delta)
            guard (1...32).contains(d), abs(d-(b.x-a.x))<0.002 else { return nil }
            let unit=delta/d
            if let tangent, simd_dot(tangent,unit)<0.98 { return nil }
            tangent=unit
        }
        self.points=points
        length=last.x
    }

    func point(_ station:Double) -> SIMD2<Double> {
        let d=min(length,max(station,0))
        var i=0,j=points.count-1
        while j-i>1 {
            let k=(i+j)/2
            if points[k].x>d { j=k } else { i=k }
        }
        let a=points[i], b=points[j]
        let p=a+(b-a)*((d-a.x)/(b.x-a.x))
        return SIMD2(p.y,p.z)
    }

    func vessel(_ d:Double, at t: Double) -> simd_float4x4 {
        let p=point(d)
        let s=simd_normalize(point(d+14)-point(d-14))
        let a=Float(s.x), b=Float(s.y)
        let heave=1.38+0.042*sin(t*1.13)+0.021*sin(t*1.76)
        return simd_float4x4(SIMD4(-b,0,a,0),SIMD4(0,1,0,0),SIMD4(-a,0,-b,0),
                            SIMD4(Float(p.x),Float(heave),Float(p.y),1))
    }
}

/// One shared camera, even in a two-seat trip. The boat and its wake use
/// metres. The camera, karts and coat simulation use scaled race space.
struct FerryView {
    let vessel, driver: simd_float4x4
    let passenger: simd_float4x4?
    let eye,target: SIMD3<Float>
    let fov,seconds,speed: Float
}

struct FerryRide {
    enum Angle:Int,CaseIterable {
        case automatic, deck, bow, broadside, overhead
        var name:String {
            switch self {
            case .automatic: "Tour"
            case .deck: "On deck"
            case .bow: "Bow"
            case .broadside: "Alongside"
            case .overhead: "Above the Sound"
            }
        }
    }
    static let duration:Double = 60
    let path:FerryPath
    let next:Int
    var elapsed:Double = 0
    var angle:Angle = .automatic
    var clean=false

    mutating func change(_ step:Int) {
        let choices=Angle.allCases
        angle=choices[(angle.rawValue+step+choices.count)%choices.count]
    }

    // This is an edit, not a 150 m/s boat. Run five portions at
    // displacement speed with a cut between them. Ease at both docks.
    var shot:(metres:Double,speed:Double,angle:Angle,phase:Float) {
        let t=min(max(elapsed,0),Self.duration)
        switch t {
        case ..<11: return (0.22*t*t,0.44*t,.deck,Float(t/11))
        case ..<23: return (177+5.64*(t-11),5.64,.broadside,Float((t-11)/12))
        case ..<37: return (3850+7.07*(t-23),7.07,.overhead,Float((t-23)/14))
        case ..<49: return (path.length-746+6.57*(t-37),6.57,.broadside,Float((t-37)/12))
        default:
            let r=Self.duration-t
            return (path.length-0.22*r*r,0.44*r,.bow,Float(1-r/11))
        }
    }

    func view(scale:Float,two:Bool) -> FerryView {
        let s=shot, t=Float(elapsed)
        let ship=path.vessel(s.metres,at:elapsed)
        typealias V=SIMD3<Float>
        func xyz(_ p:SIMD4<Float>) -> V { V(p.x,p.y,p.z) }
        func scene(_ p:V) -> V { xyz(ship*SIMD4(p,1))*scale }
        func parked(_ x:Float) -> simd_float4x4 {
            let a=scale/0.62
            return simd_float4x4(ship.columns.0*a,ship.columns.1*a,ship.columns.2*a,
                                SIMD4(scene(V(x,1.927,-33.68)),1))
        }
        let u=s.phase*s.phase*(3-2*s.phase)
        let camera:(V,V,Float)
        switch angle == .automatic ? s.angle:angle {
        case .automatic,.deck:
            camera=(V(-2.36+3.61*u,4.1+0.96*u,-39.81),V(0,3.18,-33.68),two ? 51:43)
        case .bow:
            camera=(V(0,5.97-0.09*u,-31.37),V(0,3.63,-48.8),52)
        case .broadside:
            if t<37 {
                camera=(V(-81+2*u,12.5+6*u,-66+23*u),V(0,6.34,1),38)
            } else {
                camera=(V(82+9*u,19-8*u,66-27*u),V(0,7,-5),36)
            }
        case .overhead:
            camera=(V(46-51*u,44+6*u,86+13*u),V(0,1.41,-10),45)
        }
        return FerryView(vessel:ship,driver:parked(two ? -1.8:0),passenger:two ? parked(1.8):nil,
                         eye:scene(camera.0),target:scene(camera.1),fov:camera.2,seconds:t,speed:Float(s.speed))
    }
}
