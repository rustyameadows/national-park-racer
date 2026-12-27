import Foundation
import AVFAudio
import simd

private final class RidgeMemory: UserDefaults {
    private var storage = [String:Data]()
    override func data(forKey key:String) -> Data? { storage[key] }
    override func set(_ value:Any?, forKey key:String) { storage[key] = value as? Data }
}

@main enum BlueRidgeTests {
    @MainActor static func cases(_ g:SkullRockGround, _ atlas:ParkAtlas) throws -> [String] {
        var failures=[String]()
        for walking in [false,true] {
            let memory=RidgeMemory()
            var drive=try Drive(ground:g,defaults:memory)
            if !drive.explore.hasRangerCases { return [g.code+" missing letters"] }
            var throttle=PBInput()
            throttle.throttle=1
            func walkOrDrive() {
                if walking {_=drive.stride(1/60,travel:[0,1],fast:false,stop:false,yaw:drive.pose.heading)}
                else {drive.step(1/60,throttle)}
            }
            for (i,entry) in drive.explore.letters.enumerated() {
                let s=drive.explore
                s.installAtlas(atlas)
                s.walking=walking
                let at=g.code+" "+entry.title+(walking ? " walking":" driving")
                s.revealClue(i);s.revealClue(i)
                let before=s.book.stamps
                guard s.caseFile.clues[i]==2, s.followCase(i,travelToSearch:true), s.book.bag==0, s.target==entry.site,
                      s.kind(i)==entry.kind,atlas.stops.contains(where:{$0.name==entry.place}) else {
                    failures.append("Case start "+at+" "+s.mapError);break
                }
                for _ in 0..<375 where s.book.bag==0 {walkOrDrive()}
                guard s.caseFile.carried==[i],s.book.bag==1,s.target==ExploreSession.desk else {
                    failures.append("Missed "+at+" at "+String(describing:s.position)+" vs "+String(describing:s.point(i)));break
                }
                drive=try Drive(ground:g,defaults:memory)
                let next=drive.explore
                next.installAtlas(atlas)
                next.walking=walking
                guard next.book==s.book,next.followCase(i,travelToSearch:true),next.book.bag==1 else {
                    failures.append("Ranger approach "+at+" "+next.mapError);break
                }
                for _ in 0..<375 where next.book.bag>0 {walkOrDrive()}
                if next.caseFile.solved.count != i+1 || !next.caseFile.carried.isEmpty || next.book.stamps<before+2 ||
                    next.followCase(i,travelToSearch:true) {
                    failures.append("Return "+at+" at "+String(describing:next.position)+" vs "+String(describing:next.window));break
                }
            }
        }
        return failures
    }
    // A mark must earn the assignment at the right place, never in a
    // distant valley. Use bearings and vertical angles in degrees, as the
    // player sees them in a photo caption.
    static func photos(_ atlas:ParkAtlas) throws -> [String] {
        let goals:[String:(Int,Int,Float,Float,Float)] = [
            "portal":(0,0,336,0,58), "hollow":(0,1,90,0,50), "thorn":(1,0,131,1,57),
            "top":(0,0,180,10,55), "reverse":(0,0,356,-15,37),
            "reflection":(1,0,211,2,58), "shore":(0,0,11,-63,54),
            "piers":(0,0,181,24,55), "road":(0,0,270,-50,58), "beacon":(2,0,32,16,50),
            "wheel":(0,0,180,0,28), "grotto":(0,1,124,0,58), "meadow":(1,0,273,0,58)]
        let empty=PhotoAssignment.evaluate([],atlas:atlas)
        var shots=[FieldPhoto]()
        var issues=[String]()
        for goal in empty where goal.stop != nil {
            guard let index=goal.stop, let plan=goals[goal.id] else { return ["Missing photo test "+goal.id] }
            let a=plan.2*Float.pi/180, b=plan.3*Float.pi/180, p=atlas.stops[index]
            let orientation=SIMD3(sin(a)*cos(b),sin(b),-cos(a)*cos(b))
            let url=URL(fileURLWithPath:"/"+goal.id+".png")
            func take(_ offset:Double,_ time:Int) throws -> FieldPhoto {
                let stamp=Postmark(version:1,park:atlas.code,place:p.name,date:Date(timeIntervalSince1970:1234),
                    eye:[p.point.x+offset,1.6,p.point.y], direction:orientation,fov:plan.4*Float.pi/180,
                    showKart:false,time:time,weather:plan.1,favorite:false)
                let copy=try JSONDecoder().decode(Postmark.self,from:JSONEncoder().encode(stamp))
                if !copy.valid || copy.point != stamp.point {issues.append("Postmark "+goal.id)}
                return FieldPhoto(url:url,stamp:copy)
            }
            let near=try take(0,plan.0), far=try take(351,plan.0)
            let result=PhotoAssignment.evaluate([far,near],atlas:atlas).first { $0.id==goal.id }
            if result?.matches != [1] {issues.append("Lens / position "+goal.id)}
            shots.append(near)
            if shots.count==1 {shots.append(try take(0,(plan.0+1)%3))}
        }
        if !shots.contains(where:{$0.stamp.weather==1}),let first=shots.first {
            let a=first.stamp
            shots.append(FieldPhoto(url:first.url,stamp:Postmark(version:1,park:a.park,place:a.place,date:a.date,
                eye:a.eye,direction:a.direction,fov:a.fov,showKart:false,time:a.time,weather:1,favorite:false)))
        }
        for job in PhotoAssignment.evaluate(shots,atlas:atlas) where job.matches.isEmpty {
            issues.append(atlas.code+" photo "+job.id)
        }
        return issues
    }
    // Exercise both levels at the same map coordinate, including a live
    // walk under the span and a return to a five-contact kart.
    static func underpass(_ drive:Drive,at p:SIMD2<Double>,height h:Double,yaw:Double) -> [String] {
        let g=drive.explore.ground
        let deck=g.elevation(p)
        var failures=[String]()
        let label=g.code+" underpass "
        for sign in [-1.0,1.0] {
            let heading=yaw+(sign<0 ? Double.pi:0)
            let s=drive.explore
            s.walking=true
            guard deck-h>3.5, drive.relocate(p,heading:heading,level:h) else {return [label+"placement at "+String(deck)]}
            var eye=Lookout()
            eye.reset(heading:heading,kart:false)
            for _ in 0..<42 {
                let pose=drive.stride(1/60,travel:[0,1],fast:false,stop:false,yaw:heading)
                eye.frame(pose,dt:1/60,ground:g)
            }
            let here=s.position
            let floor=drive.pose.floorY-46
            if simd_distance(here,p)<1.1 || abs(floor-h)>0.6 || drive.walker.surface != 1 ||
                abs(Double(eye.eye.y)-floor-1.61)>0.24 || !g.safe(here,walking:false,below:floor+0.52) {
                failures.append(label+"walk \(here), \(floor), \(eye.eye.y), ground \(drive.walker.surface)")
            }
            s.walking=false
            guard drive.relocate(here,heading:heading,level:floor) else {return failures+[label+"mount"]}
            eye.reset(heading:heading,kart:true)
            let pose=drive.step(1/60,PBInput())
            eye.frame(pose,dt:1/60,ground:g)
            let tires=[pose.wheelFL,pose.wheelFR,pose.wheelRL,pose.wheelRR,pose.floorY]
            if !tires.allSatisfy({ abs($0-46-floor)<0.32 }) || Double(eye.eye.y)>deck-1.3 ||
                g.surface(x:pose.x,z:pose.z,floorY:pose.floorY) != 1 {
                failures.append(label+"vehicle \(tires), camera \(eye.eye)")
            }
            guard drive.relocate(p,heading:heading), abs(drive.pose.floorY-46-deck)<0.2 else {
                return failures+[label+"upper level"]
            }
        }
        return failures
    }
    // Traverse to the end, including an ordinary steer input and a guide
    // resume far from the entry. Check actual tire supports independently.
    @MainActor static func traverse(_ driver:Drive,_ route:ParkAtlas.Guide) -> [String] {
        let s=driver.explore, g=s.ground
        let title=g.code+" "+route.title
        guard s.visitStop(route.stop,guided:true),s.isRegionalDrive else {return [title+" failed to start"]}
        var tookOver=false, count=0, distance=0.0, steering=0.0, low=0.0, high=0.0
        var previous=s.absolute
        while !s.completed && count<90_000 {
            let pose=driver.step(0.1,PBInput())
            let step=simd_distance(previous,s.absolute)
            guard pose.y.isFinite, pose.pitch.isFinite, pose.roll.isFinite,
                  pose.airborne==0, pose.stuntRoll==0, pose.stuntFlip==0,
                  abs(pose.steer)<=1, step<1.3, s.running || s.completed else {
                return [title+" interrupted at \(Int(distance)) m • \(step) m • "+s.notice]
            }
            low=min(low,pose.roll);high=max(high,pose.roll)
            steering=max(steering,abs(pose.steer))
            if count%19==0 {
                let c=cos(pose.heading), t=sin(pose.heading)
                for (along,across,tire) in [(0.78,-0.590,pose.wheelFL),(0.78,0.590,pose.wheelFR),
                                             (-0.748,-0.70,pose.wheelRL),(-0.748,0.70,pose.wheelRR)] {
                    let x=pose.x+(along*t+across*c)*(0.62/1.62)
                    let z=pose.z+(across*t-along*c)*(0.62/1.62)
                    if abs(g.floor(x:x,z:z)-tire)>0.0001 { return [title+" floating wheel at \(distance)"] }
                }
            }
            previous=s.absolute; distance+=step; count+=1
            if !tookOver && s.tourMetres>0.48*route.span {
                let at=s.tourMetres
                var input=PBInput()
                input.steer=0.4
                let free=driver.step(1/60,input)
                guard !s.touring, free.speed>0, abs(free.speed-pose.speed)<0.5,
                      abs(free.roll-pose.roll)<0.05, simd_distance(s.absolute,previous)<0.4,
                      s.toggleTour(), s.isRegionalDrive, s.regionalGuide?.stop==route.stop,
                      abs(s.tourMetres-at)<0.55 else {return [title+" failed handoff/resume at \(at)"]}
                previous=s.absolute; tookOver=true
            }
        }
        guard s.completed, !s.touring, !s.walking, tookOver, driver.pose.speed>0,
              abs(distance-route.span)<1.2, simd_distance(s.absolute,route.point(route.span))<0.3,
              steering>0.001 else {return [title+" did not complete \(distance) m of \(route.span) m"]}
        if g.code=="LINN", route.title.contains("Viaduct"), !(low < -0.06 && high > 0.06) {
            return [title+" missing bank reversal"]
        }
        print(String(format:"PASS • %@ • %.1f m • handoff, resume, finish • bank %.2f° to %.2f°",title,distance,low*180/Double.pi,high*180/Double.pi))
        return []
    }
    static func sounds(_ root:URL) throws -> [String] {
        var failures=[String]()
        for name in ["road.wav","sand.wav","wash_run.wav","snow_run.wav","ridge_flow.m4a","ridge_shore.m4a"] {
            let file=try AVAudioFile(forReading:root.appendingPathComponent(name))
            let format=file.processingFormat
            let frames=AVAudioFrameCount(file.length)
            guard frames>0, frames<1_000_000, let buffer=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:frames) else {
                failures.append(name+" invalid duration")
                continue
            }
            try file.read(into:buffer)
            guard let samples=buffer.floatChannelData else { failures.append(name+" format"); continue }
            let seconds=Double(buffer.frameLength)/format.sampleRate
            for channel in 0..<Int(format.channelCount) {
                let values=UnsafeBufferPointer(start:samples[channel],count:Int(buffer.frameLength))
                let rms=sqrt(values.reduce(0.0){ $0+Double($1*$1) }/Double(values.count))
                if !(0.001..<0.6).contains(rms) { failures.append(name+" silent or clipped") }
            }
            if name.hasPrefix("ridge_") {
                let duration = name=="ridge_flow.m4a" ? 20.0 : 28.0
                if abs(seconds-duration)>0.04 || format.channelCount != 2 { failures.append(name+" water loop") }
            } else if frames>480_000 { failures.append(name+" too long for the mixer") }
        }
        for (kind,weather,channel) in [(5,0,0),(6,0,1),(1,0,1),(2,0,0),(4,0,2),(5,1,2),(6,6,2),(5,2,3)] {
            for (speed,jump) in [(9.0,false),(-5.0,false),(0.0,false),(13.5,true)] {
                let mix=RidgeGround.tires(kind:UInt8(kind),phenomenon:weather,speed:speed,airborne:jump)
                if jump || speed==0 {
                    if mix != .zero { failures.append("Airborne or stopped tires") }
                } else if mix[channel]<=0 || mix.sum() != mix[channel] {
                    failures.append("Wrong tire mix")
                }
            }
        }
        return failures
    }

    @MainActor static func main() throws {
        let root=URL(fileURLWithPath:CommandLine.arguments[1])
        let content=ParkContent(root:root.appendingPathComponent("bundles"))
        let routes=root.appendingPathComponent("routes")
        var issues=try sounds(root)
        for d in DesertDistrict.blueRidge {
            let atlas=try ParkAtlas(content:content,code:d.code)
            let g=try SkullRockGround(content:content,code:d.code)
            guard let terrain=g.ridge else {throw ParkContentError.invalid(d.code)}
            for stop in atlas.stops {
                let p=stop.point
                if !atlas.contains(p) || !g.safe(p,walking:false) || !g.safe(p,walking:true) {
                    issues.append("\(d.code) \(stop.name) arrival \(p) \(terrain.sample(p))")
                }
            }
            issues+=try photos(atlas)
            issues+=try cases(g,atlas)
            // Walk every published centerline, including the spurs that
            // do not have a guided drive. Test the road's own height so a
            // pier on a lower path cannot hide behind the overhead deck.
            var samples=0
            for (area,sheet) in terrain.manifest.areas.enumerated() {
                let raw=try content.load(sheet.road)
                raw.withUnsafeBytes { bytes in
                    let v=bytes.bindMemory(to:Float.self)
                    var path=0,blocked=0,air=0
                    for j in stride(from:0,to:v.count,by:8) {
                        let point=SIMD2(Double(v[j]),Double(v[j+2]))
                        let y=Double(v[j+1])
                        let h=terrain.sample(point,cap:y+0.38)
                        if simd_distance(point,terrain.push(point,radius:0.4,limit:y+0.15))>0.03 {
                            if blocked==0 { print("Block",d.code,area,path,point,y) }
                            blocked+=1
                        }
                        if abs(h.h-y)>0.51 || !g.ready(point) {
                            if air==0 {print("Step",d.code,area,path,point,y,h.h)}
                            air+=1
                        }
                        samples+=1
                        if v[j+7]==0 {
                            if blocked>0 || air>0 {issues.append("\(d.code) area \(area) lane \(path) · \(blocked) bumps, \(air) wrong level")}
                            path+=1;blocked=0;air=0
                        }
                    }
                }
            }
            print(d.code,samples,"footpath and road checks")
            let goals=Freestyle.goals(for:d.code)
            let driver=try Drive(ground:g,defaults:nil)
            driver.explore.installAtlas(atlas)
            precondition(goals.count==atlas.stops.count && Set(goals.map(\.id)).count==goals.count)
            let briefs=PhotoAssignment.evaluate([],atlas:atlas)
            let assignments=d.code=="ABBT" ? 4:3
            if briefs.count != assignments+3 || Set(briefs.compactMap(\.stop)).count != assignments {issues.append(d.code+" photo assignments")}
            for stop in atlas.stops {
                let goal=goals[stop.i],game=driver.freestyle
                guard let move=goal.move,goal.point==stop.point,driver.relocate(stop.point,heading:stop.heading) else {
                    issues.append("Stamp anchor "+goal.id);continue
                }
                var earned=false
                for i in 0..<405 {
                    driver.step(1/60,StampVerification.input(move,frame:i))
                    if game.hud.noticeID==goal.id {
                        earned=game.cards[stop.i].best>0 && driver.bank() && driver.beginReplay()
                        driver.scrub(to:0)
                        driver.cancelReplay()
                        earned=earned && game.cards[stop.i].unlocked
                        break
                    }
                }
                if !earned { issues.append("Stamp "+goal.id+" at "+String(describing:driver.explore.absolute)) }
            }
            for guide in atlas.guides {
                issues+=traverse(driver,guide)
                var maximum=0.0,at=0.0,old=Double.nan
                var obstacles=0
                for p in guide.samples {
                    let q=SIMD2(p.x,p.y)
                    let h=g.elevation(q)
                    guard g.ready(q), h.isFinite, !g.deep(q) else {
                        issues.append("Invalid \(guide.title) at \(p.z)"); break
                    }
                    let jump=abs(old-h)
                    if jump>maximum {maximum=jump;at=p.z}
                    old=h
                    if simd_distance_squared(q,terrain.push(q,radius:0.4,limit:h+0.15))>0.001 {
                        if obstacles==0 { print("obstacle",guide.title,q,p.z,h) }
                        obstacles+=1
                    }
                }
                let text="\(guide.title) · \(guide.samples.count) points · \(Int(maximum*1000)) mm step at \(Int(at)) m · \(obstacles) contacts"
                print(text)
                if maximum>0.23 || obstacles>0 {issues.append(text)}
            }
            if d.code=="ABBT" {
                let checks:[(SIMD2<Double>,UInt8)]=[([40.56,-170.43],3),([86.64,-71.48],2),
                                                     ([230.53,174.77],6),([-66.43,-175.74],2)]
                for (p,kind) in checks where terrain.sample(p).kind != kind {issues.append("Abbott tread "+String(describing:p))}
                issues+=underpass(driver,at:[-59.785,-228.864],height:0.179,yaw:1.7115)
            }
            if d.code=="LINN" {
                if terrain.sample([711.11,-178.0]).kind != 5 {issues.append("Parkway asphalt")}
                issues+=underpass(driver,at:[-257.028,452.297],height:79.09,yaw:-2.7793)
            }
            if d.code=="SMKY" {
                let falls=atlas.stops[9].point
                if terrain.ambience(at:falls,floor:.infinity).flow<0.39 ||
                    terrain.ambience(at:falls,floor:.infinity,altitude:100).flow != 0 ||
                    terrain.ambience(at:[-27655,10423],floor:.infinity).flow<0.25 ||
                    terrain.ambience(at:atlas.stops[11].point,floor:.infinity).flow != 0 {
                    issues.append("Waterfall and mill proximity")
                }
                continue
            }
            let route=try RaceRoute(code:d.code,routes:routes)
            var maximum:Double=0,at:Double=0
            for i in 0...2048 {
                let station=route.length*Double(i)/2048
                for lane in [-3.75,0,3.75] {
                    let p=SIMD3<Double>(route.point(station,lane:lane))/route.scale
                    let diff=abs(terrain.sample([p.x,p.z]).h-p.y)
                    if diff>maximum { maximum=diff; at=station/route.scale }
                }
            }
            print(d.code,"race and Explore gap",maximum,"m at",at)
            if maximum>0.13 {issues.append(d.code+" mismatch")}
            if d.code=="LINN" {
                let p=SIMD2<Double>(-190.57,389.74)
                let deck=terrain.sample(p),bed=terrain.sample(p,cap:72)
                if deck.structure != 1 || abs(deck.h-87.593)>0.1 || deck.h-bed.h<14 {
                    issues.append("Linn Cove fitted deck \(deck) below \(bed)")
                }
            }
            if d.code=="SHEN" {
                let p=SIMD3<Double>(route.point(route.chain(1010)))/route.scale
                if terrain.ambience(at:[p.x,p.z],floor:p.y).rain>0.1 {issues.append("Tunnel ambience")}
            }
            if d.code=="ABBT" {
                if terrain.ambience(at:[0,0],floor:0).shore<0.20 ||
                    terrain.ambience(at:atlas.stops[7].point,floor:.infinity).shore != 0 {
                    issues.append("Lake and summit proximity")
                }
                if !g.deep([0,0]) || g.deep([-9,-87]) {issues.append("Lake water or island")}
                for split in [false,true] {
                    let race=try RaceSession(code:d.code,driver:0,mode:.watch,difficulty:1,backRow:split,routes:routes,itemSeed:41,rules:.full,secondDriver:split ? 1:nil)
                    if split { race.toggleAutomatic(seat:0);race.toggleAutomatic(seat:1) }
                    for _ in 0..<21600 where !race.complete { _=race.step(1/60) }
                    print(d.code,split ? "split":"solo",race.hud.elapsed,"s",race.hud.laps)
                    if !race.complete || race.hud.laps.count != 3 || race.pickups.count != 16 {issues.append("Abbott Lake lap count or pins")}
                }
            }
        }
        if !issues.isEmpty {print(issues.joined(separator:"\n")); exit(1)}
        print("PASS • Blue Ridge starts, guides, 38 freestyle stamps, 13 local photo briefs and repeat shots, 20 ranger searches and returns on foot and by kart, local ambience and tires, race contact and lap scoring")
    }
}
