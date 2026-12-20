import Foundation
import simd

@main enum LookoutTests {
    typealias Point = SIMD2<Double>
    static func main() throws {
        let args = CommandLine.arguments
        for code in ["SKUL","JUMB","JOTR","OLYM","YOSE"] {
            let path = args[args.count <= 2 || code == "SKUL" || code == "JUMB" ? 1 : 2]
            let ground = try SkullRockGround(content: ParkContent(root: URL(fileURLWithPath: path)), code: code, allowRegion: false)
            let start: Point, heading: Double
            if let walk = ground.walk {
                let line = walk.line
                let j = code == "OLYM" ? Int((0.19-15/walk.length)*Double(line.count)) : 0
                let f = line[(j+11)%line.count]-line[j]
                start = line[j]
                heading = atan2(f.x,-f.y)
            } else {
                start = code == "SKUL" ? Point(3.76,-16.29) : Point(-521,627.3)
                heading = code == "SKUL" ? 2.157 : -1.658
            }
            func check(_ ok: Bool, _ message: String) throws {
                if !ok { throw ParkContentError.invalid("\(code) \(message)") }
            }
            func local(_ p: PBPose) -> Point { Point(p.x-10320,p.z-1800) }
            var walker = Walker(ground: ground)
            try check(walker.place(start,heading:heading), "spawn")
            let parked = walker.pose
            try check(Walker.canExitKart(parked,ground:ground), "exit at rest")
            var hop = parked
            hop.airborne = 1
            try check(!Walker.canExitKart(hop,ground:ground), "airborne exit")
            hop.airborne = 0
            hop.y += 0.13
            try check(!Walker.canExitKart(hop,ground:ground), "raised exit")
            for travel in [Point(0,1),Point(1,1)] {
                var baseline: PBPose?
                for rate in [30,60,120] {
                    walker.place(start,heading:heading)
                    let dt = 1/Double(rate)
                    for _ in 0..<rate {
                        let p = walker.step(dt,travel:travel,fast:false,stop:false,yaw:heading)
                        try check(abs(p.speed) < 2.43001 && !ground.deep(local(p)), "walk speed or water")
                    }
                    let at = walker.pose
                    try check(simd_distance(local(at),start) > 0.3, "motion from entry point")
                    if let expected = baseline {
                        try check(at.x == expected.x && at.z == expected.z && at.y == expected.y, "fixed step")
                    }
                    baseline = at
                    for _ in 0..<rate {
                        let p = walker.step(dt,travel:travel,fast:true,stop:false,yaw:heading)
                        try check(abs(p.speed) < 5.95001 && !ground.deep(local(p)), "run speed or water")
                    }
                    let before = walker.pose
                    let after = walker.step(dt,travel:travel,fast:true,stop:true,yaw:heading)
                    try check(local(before) == local(after) && after.speed == 0, "instant stop")
                }
            }
            var cam = Lookout()
            cam.reset(heading:heading,kart:false)
            cam.frame(parked,dt:0,ground:ground)
            try check(!cam.showKart && abs(Double(cam.eye.y)+46-parked.y-1.61)<0.0001 && cam.lens == 68, "walk lens")
            cam.reset(heading:heading,kart:true)
            cam.frame(parked,dt:0,ground:ground)
            try check(cam.arm>0 && cam.showKart && cam.lens == 57, "chase")
            cam.switchView()
            cam.frame(parked,dt:0,ground:ground)
            try check(!cam.showKart && abs(Double(cam.eye.y)+46-parked.y-0.93)<0.0001 && cam.lens == 68, "driver lens")
            cam.switchView()
            cam.input(0.73,-0.04,0.12)
            for i in 0..<180 {
                let turn = heading+Double(i)*0.06
                cam.follow(1/60,heading:turn,pace:12)
                cam.frame(parked,dt:1/60,ground:ground)
                try check(abs(cos(cam.desired-turn-0.73)-1)<1e-8 && abs(simd_length(cam.direction)-1)<0.00001, "manual orbit")
                let before = cam
                cam.frame(parked,dt:0,ground:ground,rear:true)
                try check(cam.desired == before.desired && cam.pitch == before.pitch && cam.yaw == before.yaw && cam.zoom == before.zoom,"rear glance")
            }
            cam.reset(heading:heading,kart:true,snap:false)
            for _ in 0..<120 { cam.follow(1/60,heading:heading,pace:0) }
            try check(!cam.recentering && !cam.manual && abs(cos(cam.yaw-heading)-1)<1e-6,"recenter")
            hop.airborne = 1
            hop.y += 5
            hop.airAge = 0.7
            hop.lift = 5
            hop.speed = 16
            hop.verticalSpeed = -9
            for _ in 0..<60 { cam.frame(hop,dt:1/60,ground:ground) }
            try check(cam.lens > 65 && cam.direction.y < -0.5,"air camera")
            if let walk = ground.walk {
                let out = walk.outward, facing = atan2(-out.x,out.y)
                walker.place(walk.post+out*3.35,heading:facing)
                for _ in 0..<180 { walker.step(1/60,travel:[0,1],fast:true,stop:false,yaw:facing) }
                let offset = simd_dot(local(walker.pose)-walk.post,out)
                try check(offset > 1.7 && offset < 3 && walker.pose.blocked != 0,"station wall")
                for _ in 0..<40 { walker.step(1/60,travel:[0,-1],fast:false,stop:false,yaw:facing) }
                try check(simd_dot(local(walker.pose)-walk.post,out) > offset+0.9,"station retreat")
            }
            if code == "YOSE" || code == "OLYM" {
                let b = ground.bounds
                var bank = false
                search: for z in stride(from:b.y+8.5,to:b.y+b.w-8,by:8) {
                    for x in stride(from:b.x+8.5,to:b.x+b.z-8,by:2) {
                        let shore = Point(x-2,z)
                        guard ground.deep(Point(x,z)), ground.safe(shore,walking:true),
                              walker.place(shore,heading:.pi/2) else { continue }
                        for _ in 0..<75 {
                            let p = walker.step(1/60,travel:[0,1],fast:true,stop:false,yaw:.pi/2)
                            try check(!ground.deep(local(p)), "walked into deep water")
                            if walker.blocking == "Water’s edge" { bank = true; break search }
                        }
                    }
                }
                try check(bank,"shoreline slide")
            }
            print(code, "walking at 30/60/120 Hz, orbit, recenter, rear, driver and flight passed")
        }
    }
}
