import Foundation
import simd

/// Unconnected to the user's preferences, even if the test is interrupted.
private final class MemoryDefaults: UserDefaults {
    private var memory = [String:Data]()
    override func data(forKey key: String) -> Data? { memory[key] }
    override func set(_ value: Any?, forKey key: String) { memory[key] = value as? Data }
}

@main enum ExploreTests {
    static func main() throws {
        let content = ParkContent(root:URL(fileURLWithPath:CommandLine.arguments[1]))
        let defaults = MemoryDefaults()
        func check(_ pass: Bool, _ message: String) throws {
            if !pass { throw ParkContentError.invalid(message) }
        }
        for site in ExploreStop.all {
            let visitRoot = CommandLine.arguments.count > 2 ? ParkContent(root:URL(fileURLWithPath:CommandLine.arguments[2])) : content
            let ground = try SkullRockGround(content:["SKUL","JUMB"].contains(site.code) ? content:visitRoot,code:site.code)
            let driver = try Drive(ground:ground,defaults:defaults)
            let s = driver.explore
            try check(s.edgeDistance>0 && driver.pose.floorY.isFinite,"Invalid start "+site.code)
            try check(!driver.relocate(SIMD2(5000,5000),heading:0),"Left the mapped field")
            try check(simd_distance(s.position,s.start)<0.001,"Rejected relocation changed arrival")
            try check(!s.trail.isEmpty,"Missing guide for "+site.code)
            s.toggleGuide()
            try check(s.guide && simd_distance(s.position,s.destination!) < 4,"Distant guide start")
            var longest: Double = 0
            for (i,p) in s.trail.enumerated() { longest = max(longest,simd_distance(p,s.trail[(i+1)%s.trail.count])) }
            try check(longest<5,"Disconnected guide")
            var launch = PBInput(); launch.throttle = 1
            for _ in 0..<55 { driver.step(1.0/60,launch) }
            try check(simd_distance(s.start,s.position)>2.5 && s.book.bag == 0,"Start blocked")
            try check(driver.reset(),"Restart failed")
            guard let survey = ground.walk else {
                try check(driver.relocate(SIMD2(-521,627.3),heading:-1.658),"Campground unavailable")
                try check(driver.relocate(SIMD2(3.76,-16.29),heading:2.157),"Skull Rock unavailable")
                print(site.code,"valid start and cross-map return,",s.trail.count,"guide samples")
                continue
            }
            let blockedLine = survey.line.filter { survey.support($0.x,$0.y)-survey.height($0.x,$0.y)>0.2 }
            try check(blockedLine.isEmpty,"Obstacle covers the marked trail in "+site.code)
            let solid = survey.support(s.post.x,s.post.y)-survey.height(s.post.x,s.post.y)
            try check(solid>2,"No ranger station contact")
            try check(survey.line.allSatisfy { s.height($0).isFinite },"Survey line broke")
            try check(s.sites.allSatisfy { $0.points.allSatisfy { s.height($0).isFinite } },"Missing find support")
            try check(s.book.bag == 0 && s.kind(0)==s.request,"Unexpected initial journal")
            try check(s.visit(0) && s.book.bag == 0,"Map travel scored")
            var gas = PBInput(); gas.throttle = 1
            for _ in 0..<240 where s.book.bag == 0 { driver.step(1.0/60,gas) }
            try check(s.book.bag==1 && s.requested && s.book.turns[0] == -1,"Physical find failed "+site.code)
            let next = try Drive(ground:ground,defaults:defaults)
            try check(next.explore.book == s.book,"Bag did not restore")
            try check(next.explore.visit(-1) && next.explore.book.bag==1,"Desk travel scored")
            for _ in 0..<240 where next.explore.book.bag>0 { next.step(1.0/60,gas) }
            for _ in 0..<60 { next.step(1.0/60,gas) }
            try check(simd_distance(next.explore.position,next.explore.post)>1.55,"Drove through the station")
            var reverse = PBInput(); reverse.brake = 1
            let stop = next.explore.position
            for _ in 0..<110 { next.step(1.0/60,reverse) }
            try check(simd_distance(stop,next.explore.position)>1,"Could not back away from the station")
            let book = next.explore.book
            try check(book.bag==0 && book.returned==1 && book.stamps==2 && book.awards == [1,0,0],"Return failed "+site.code)
            defaults.set(Data([0xFF]),forKey:"Parkbound.LostFound.v2."+site.code)
            let backup = try Drive(ground:ground,defaults:defaults)
            try check(backup.explore.book == book && backup.explore.recovered,"Recovery failed")
            try check(backup.explore.request == (s.request+5)%12,"Request did not advance")
            print(site.code,s.sites.count,"sites,",survey.line.count,"trail samples, collection, recovery, hand-in and badge passed")
        }
    }
}
