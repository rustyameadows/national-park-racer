import Foundation
import simd

/// Ground, guide and survey keep independent orientation. Flying never
/// advances the rover or spends a return bookmark.
@MainActor final class VisitCamera {
    private(set) var rig = Lookout()
    private(set) var flight: Overlook?
    private var guideAim = SIMD2<Double>.zero, guideTurn = SIMD2<Double>.zero
    private var guideZoom = 1.0, guideScale = 1.0
    private var lastStop = -1
    private var lastArrival = -1
    private var clock = 0.0
    private let drive: Drive
    private let state: Dashboard
    private var s: ExploreSession { drive.explore }

    init(_ drive:Drive, state:Dashboard) {
        self.drive = drive
        self.state = state
        sync()
    }
    private func resetGuide() {
        guideAim = .zero
        guideTurn = .zero
        guideZoom = 1
        guideScale = 1
    }
    func sync() {
        if lastStop != s.lookoutIndex { lastStop = s.lookoutIndex; resetGuide() }
        guard lastArrival != s.relocation else { return }
        lastArrival = s.relocation
        let p = drive.pose
        rig.reset(heading:p.heading,kart:!s.walking)
        var overlook=Lookout.Overlook.none
        if let atlas=s.atlas, !s.touring, !s.walking {
            // At a viewpoint, frame the subject before the first input.
            // Other visits, nearby respawns and drive-by passes retain the
            // ordinary chase rig, including when the player comes back.
            let i=atlas.nearestStop(s.absolute)
            if atlas.stops.indices.contains(i),
               simd_distance(s.absolute,atlas.stops[i].point)<0.5 {
                switch (atlas.code,i) {
                case ("AKAK",1): overlook = .cascade
                case ("AKAK",3): overlook = .plunge
                case ("HAVO",0): overlook = .lake
                case ("HAVO",1): overlook = .rim
                case ("HAVO",2): overlook = .basin
                case ("COCR",0): overlook = .ocean
                case ("COCR",1): overlook = .pit
                case ("COCR",9): overlook = .bluff
                default: break
                }
            }
        }
        rig.frame(p,dt:0,ground:s.ground,overlook:overlook)
        resetGuide()
    }
    func look(_ x:Double, _ y:Double, _ z:Double = 0) {
        if flight != nil { flight?.input(x,y,z); return }
        if !s.touring || s.tourView == nil { rig.input(x,y,z); return }
        if abs(x)+abs(y)+abs(z)>0.0001 && s.atLookout { s.pauseAtView() }
        guideAim.x = remainder(guideAim.x+x/guideZoom,2 * .pi)
        guideAim.y = min(1.42,max(-1.42,guideAim.y+y/guideZoom))
        guideScale = min(3.7,max(0.72,guideScale*exp(z)))
    }
    func recenter() {
        if flight != nil { flight?.reset(drive.pose.heading) }
        else if s.touring && s.tourView != nil { resetGuide() }
        else { rig.reset(heading:s.walking ? rig.yaw : drive.pose.heading,kart:!s.walking,snap:false) }
    }
    func changeView() {
        guard (!s.touring || s.isRegionalDrive) && !s.walking && flight == nil else { return }
        rig.switchView()
        state.cameraIndex = rig.driverView ? 1:0
        s.signal(rig.driverView ? "Driver’s view":"Chase view")
    }
    func vehicle() {
        if s.touring && !s.takeOver() { return }
        let p = drive.pose
        guard Walker.canExitKart(p,ground:s.ground) else { s.signal("Find solid ground to step out"); return }
        guard !s.walking || s.ground.safe(s.position,walking:false,below:p.floorY-46+0.52) else {
            s.signal(s.ground.ridge?.roadAndTrail==true ? "Return to a road or turnout to drive" : "Move to flatter, open ground to drive"); return
        }
        let pin = s.pin, chosen = s.target
        let at = s.position
        s.walking.toggle()
        if !drive.relocate(at,heading:rig.bearing,level:p.floorY-46) { s.walking.toggle(); s.signal("Choose more open ground"); return }
        if let pin { s.mark(pin) } else { s.choose(chosen) }
        s.signal(s.walking ? "On foot":"Free drive")
        sync()
    }
    func returnFromFlight() {
        if flight != nil { s.ground.restoreContact() }
        flight = nil
        state.cameraInfo = nil
        state.message = ""
        sync()
    }
    func launch() {
        if s.isRegionalDrive {
            guard s.takeOver() else { return }
            sync()
        }
        guard !s.touring else { return }
        if flight != nil { returnFromFlight(); return }
        guard Walker.canExitKart(drive.pose,ground:s.ground) else {
            s.signal("Find solid ground before flying"); return
        }
        drive.halt()
        let next = Overlook(ground:s.ground,parked:s.position,walking:s.walking,eye:rig.eye,direction:rig.direction)
        flight = next
        state.cameraInfo = FlightReadout(next)
    }
    func pin() -> String {
        guard let p = flight?.target else { return "Aim at ground inside the map" }
        s.mark(p)
        return "Pinned   ·   Return to follow the marker"
    }
    func land() -> Bool {
        guard let flight, let q = flight.landing, s.travel(to:q,heading:flight.yaw,level:flight.landingLevel) else { return false }
        returnFromFlight()
        return true
    }
    func step(_ dt:Double, input:PBInput, controls:KartControls) -> PBPose {
        sync()
        let stick = SIMD2<Double>(controls.travel)
        if flight != nil {
            flight?.step(dt,stick:stick,vertical:Double(controls.lift),fast:controls.boost)
            if let flight {
                let info = FlightReadout(flight)
                if info != state.cameraInfo { state.cameraInfo = info }
            }
            var parked = drive.pose
            clock += dt
            parked.ticks &+= UInt64(clock*120)
            return parked
        }
        // Regional guide takeover runs in tourStep so a jump or boost
        // reaches the vehicle on the same simulation tick as steering.
        if s.touring && !s.isRegionalDrive && (simd_length_squared(stick)>0.000001 || input.brake>0 || input.throttle>0) {
            _ = s.takeOver()
            sync()
        }
        let p: PBPose
        if !s.touring && s.walking {
            rig.follow(dt,heading:drive.pose.heading,pace:abs(drive.pose.speed))
            p = drive.stride(dt,travel:stick,fast:controls.boost,stop:controls.drift,yaw:rig.yaw)
        } else {
            p = drive.step(dt,input)
            sync()
            rig.follow(dt,heading:p.heading,pace:abs(p.speed))
        }
        rig.frame(p,dt:dt,ground:s.ground,rear:controls.rear && !s.walking && (!s.touring || s.isRegionalDrive))
        guideTurn.x += remainder(guideAim.x-guideTurn.x,2 * .pi)*(1-exp(-dt*29))
        guideTurn.y += (guideAim.y-guideTurn.y)*(1-exp(-dt*29))
        guideZoom += (guideScale-guideZoom)*(1-exp(-dt*15))
        return p
    }
    var sight: Sight {
        if let flight { return flight.sight }
        if let v = s.tourView {
            let h = atan2(v.direction.x,-v.direction.z)+Float(guideTurn.x)
            let a = min(1.56,max(-1.56,asin(v.direction.y)+Float(guideTurn.y)))
            return Sight(eye:v.eye,direction:V3(sin(h)*cos(a),sin(a),-cos(h)*cos(a)),
                         fov:v.fov/Float(guideZoom),showKart:false)
        }
        return Sight(eye:rig.eye,direction:rig.direction,fov:Float(rig.lens) * .pi/180,showKart:rig.showKart,
                     headlamps:rig.driverView || s.walking,eyeRemainder:rig.eyeRemainder)
    }
}

extension VisitCamera {
    var fieldSession: ExploreSession { s }
    var fieldPark: String { ["SKUL","JOTR","JUMB"].contains(s.ground.code) ? "JOTR":s.ground.code }

    func postmark(sight frame: Sight? = nil) -> Postmark {
        let frame = frame ?? sight
        let eye = SIMD3<Double>(frame.eye)+s.ground.regionOrigin
        let point = SIMD2(eye.x,eye.z)
        var place = s.homeStop.title
        if let atlas = s.atlas {
            var closest = atlas.stops[atlas.nearestStop(point)]
            let distance2 = closest.squaredDistance(to:point)
            // Shared trailheads can be the departure for two visits.
            // Break ties with the actual visit, never the map cursor.
            let title = s.regionalGuide?.title ?? s.regionalTitle
            if !title.isEmpty, closest.name != title,
               let start = atlas.stops.first(where: { $0.name == title }),
               start.squaredDistance(to:point) == distance2 {
                closest = start
            }
            place = distance2 < 800*800 ? closest.name : "Near "+closest.name
            if let camp = atlas.camps.min(by: { simd_distance_squared($0.label,point)<simd_distance_squared($1.label,point) }),
               simd_distance(point,camp.label)<38, let stop = atlas.stops.first(where: { $0.camp==camp.camp }) {
                place = stop.name+" · "+camp.title
            }
        }
        if let walk = s.ground.trailSurvey,
           let view = walk.nav.lookouts.min(by: { simd_distance_squared(SIMD3<Double>($0.eye/walk.scale),eye) <
                                                   simd_distance_squared(SIMD3<Double>($1.eye/walk.scale),eye) }),
           simd_distance(SIMD3<Double>(view.eye/walk.scale),eye)<60 { place = view.title }
        return Postmark(version:1,park:fieldPark,place:place,date:.now,eye:eye,direction:frame.direction,
                        fov:frame.fov,showKart:frame.showKart,time:state.trip.time,weather:state.trip.weather,favorite:false)
    }

    /// Only the camera travels. Use the regular parked contact for Tab / B
    /// and do not replace the player’s travel bookmark or collect any finds.
    func returnToShot(_ stamp: Postmark) -> Bool {
        guard stamp.valid, stamp.park == fieldPark else { return false }
        let frame = Sight(eye:V3(stamp.eye-s.ground.regionOrigin),direction:stamp.direction,
                          fov:stamp.fov,showKart:stamp.showKart)
        let p = SIMD2(Double(frame.eye.x),Double(frame.eye.z))
        if s.touring && !s.takeOver() { return false }
        let start = flight?.point ?? s.position
        if flight == nil { drive.halt() }
        let prepared = !s.ground.regional || s.prepareTravel(stamp.point)
        let base = s.ground.ridge?.flightSpace(p,eye:stamp.eye.y).base ?? s.ground.elevation(p)
        guard prepared, s.ground.ready(p,margin:0), base.isFinite,
              Double(frame.eye.y)>=base-0.3, Double(frame.eye.y)<base+550 else {
            if flight == nil { s.ground.restoreContact() }
            if s.ground.regional { _ = s.prepareTravel(s.ground.toRegion(start)) }
            return false
        }
        var view = Overlook(ground:s.ground,parked:s.position,walking:s.walking,eye:frame.eye,direction:frame.direction)
        view.restore(frame)
        flight = view
        state.cameraInfo = FlightReadout(view)
        return true
    }
    func searchCase(_ index: Int, travel: Bool) -> Bool {
        if flight != nil { returnFromFlight() }
        if s.touring && !s.takeOver() { return false }
        let success = s.followCase(index,travelToSearch:travel)
        sync()
        return success
    }
}
