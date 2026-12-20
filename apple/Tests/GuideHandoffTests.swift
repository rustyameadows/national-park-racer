import Foundation
import simd

// Real staged survey data, including the transitions between resident and
// streamed ground. Exercise the handoff separately from the long atlas drive.
@main enum GuideHandoff {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        let content = ParkContent(root:root), atlas = try ParkAtlas(content:content)
        let worker = RegionWorker(content:content,script:root.appendingPathComponent("region-worker.js"))
        let ground = try SkullRockGround(content:content,code:"JOTR")
        let driver = try Drive(ground:ground,defaults:nil), s = driver.explore
        s.installAtlas(atlas)
        s.prepareTravel = { p in
            do { ground.install(try worker.prepareSync(x:p.x,z:p.y).contact()); return true }
            catch { print("Unable to prepare terrain at",p,error); return false }
        }
        func check(_ result: Bool, _ id: String) throws {
            guard result else { throw ParkContentError.invalid(id+" · "+s.notice+" "+s.mapError) }
        }
        func roll() -> PBPose {
            for _ in 0..<45 { driver.step(1.0/60,PBInput()) }
            return driver.pose
        }
        func checkDrop(_ title: String) throws {
            let before = roll()
            try check(s.toggleTour() && !s.touring,"drop "+title)
            let after = driver.pose
            try check(before.speed > 0.5 && after.speed == before.speed,"speed on takeover "+title)
            try check(abs(after.velocityX - sin(before.heading)*before.speed) < 1e-8 &&
                      abs(after.velocityZ + cos(before.heading)*before.speed) < 1e-8,"velocity on takeover "+title)
            try check(after.ticks == before.ticks && after.spinDistance == before.spinDistance &&
                      after.distance == before.distance,"wheel and clock continuity "+title)
            let coast = driver.step(1.0/60,PBInput())
            try check(coast.speed > 0 && coast.distance > after.distance && coast.ticks == after.ticks+2,
                      "first free frame "+title)
        }
        try check(atlas.guides.count == 9,"missing regional guides")
        for guide in atlas.guides {
            try check(s.visitStop(guide.stop,guided:true) && s.isRegionalDrive,guide.title)
            try checkDrop(guide.title)
            let at = s.absolute, coasting = driver.pose
            try check(s.toggleTour() && s.isRegionalDrive,"rejoin "+guide.title)
            try check(simd_distance(s.absolute,at)<4.3,"rejoin location")
            try check(driver.pose.speed == coasting.speed && driver.pose.spinDistance == coasting.spinDistance,
                      "momentum on rejoin "+guide.title)
            let moving = roll()
            var press = PBInput()
            press.jumpPressed = 1
            let manual = driver.step(1.0/60,press)
            try check(!s.touring && moving.speed > 0.5 && manual.speed > moving.speed*0.8,
                      "jump handoff "+guide.title)
            let mid = guide.span*0.47, forward = guide.bearing(mid)
            try check(s.travel(to:ground.fromRegion(guide.point(mid)),heading:forward + .pi),"mid-point")
            try check(driver.pose.speed == 0 && driver.pose.spinDistance == 0,"ordinary travel retains no speed")
            try check(s.toggleTour() && !s.touring && s.notice.contains("Face along"),"heading "+guide.title)
            try check(s.travel(to:ground.fromRegion(guide.point(guide.span-4)),heading:guide.bearing(guide.span-4)),"near end")
            try check(s.toggleTour() && s.isRegionalDrive,"last segment "+guide.title)
            for _ in 0..<250 where s.touring { _=s.tourStep(0.1,input:PBInput()) }
            try check(s.completed && !s.touring && !s.running && driver.pose.speed > 0,"finish "+guide.title)
            print("PASS",guide.title,s.notice)
        }
        try check(s.visitStop(20) && s.toggleTour() && s.isRegionalDrive,"skull")
        try checkDrop("Skull Rock")
        try check(s.visitStop(23) && !s.toggleTour(),"atlas needed")
        s.showTrailGuide()
        try check(s.toggleTour() && s.touring && s.isWalk && !s.trailPreview && !s.isRegionalDrive,"trail from Cottonwood")
        print("PASS Skull, no-guide atlas and trail preview")
    }
}
