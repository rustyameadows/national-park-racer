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
            "sequ-sherman":(0,0,21,32,67), "sequ-meadow":(1,0,304,1,54), "sequ-summit":(0,0,168,-3,64), "sequ-portal":(0,0,62,2,56),
            "kica-dome":(0,0,338,19,51), "kica-sentinel":(1,0,100,9,43), "kica-roaring":(0,0,189,9,55), "kica-span":(0,0,84,2,53),
            "tiog-pothole":(0,0,101,2,54), "tiog-lembert":(1,0,74,3,47), "tiog-dana":(0,0,108,6,54), "tiog-shore":(0,0,39,-4,56),
            "diab-colonial":(0,0,201,6,38), "diab-arm":(0,0,54,3,52), "diab-gates":(1,0,25,0,54), "diab-knob":(0,0,5,-8,48),
            "decp-steel":(0,0,97,3,29), "decp-beach":(0,0,30,10,49), "decp-canoe":(1,0,142,0,53), "decp-goose":(0,0,327,-9,48),
            "ebey-prairie":(0,0,115,-6,40), "ebey-hairpin":(1,0,131,-6,48), "ebey-light":(0,0,22,7,38), "ebey-keystone":(0,0,55,-2,56),
            "goos-meanders":(0,0,213,-16,51), "goos-crosscut":(1,0,318,-17,49), "goos-alhambra":(0,0,168,0,19), "goos-lamps":(2,0,9,-3,48),
            "vall-castle":(0,0,240,15,51), "vall-seven":(0,0,213,2,22), "vall-rooster":(1,0,353,4,27), "vall-shelf":(0,0,287,6,18),
            "moki-valley":(0,0,107,-6,29), "moki-tiers":(0,0,196,-38,45), "moki-gusts":(0,1,87,0,26), "moki-beyond":(1,0,142,-6,46),
            "nabr-sipapu":(0,0,50,-9,31), "nabr-kachina":(0,0,321,-10,17), "nabr-owachomo":(0,0,26,43,51), "nabr-stars":(2,0,174,41,58),
            "amph-rose":(1,0,142,-19,53), "amph-hammer":(0,0,36,6,36), "amph-snow":(0,1,45,5,34), "amph-window":(0,0,272,25,27),
            "hogb-crown":(0,1,152,-5,34), "hogb-span":(0,0,208,10,31), "hogb-swing":(1,0,261,1,51), "hogb-mist":(0,0,326,14,46),
            "lcyn-red":(0,1,51,12,54), "lcyn-echo":(0,0,300,38,56), "lcyn-first-light":(1,0,84,1,16), "lcyn-five":(0,0,66,0,26),
            "burr-fold":(1,0,49,-11,42), "burr-strike":(0,0,69,-5,37), "burr-turns":(0,0,115,-32,48), "burr-dust":(0,1,50,12,54),
            "portal":(0,0,336,0,58), "hollow":(0,1,90,0,50), "thorn":(1,0,131,1,57),
            "top":(0,0,180,10,55), "reverse":(0,0,356,-15,37),
            "reflection":(1,0,211,2,58), "shore":(0,0,11,-63,54),
            "piers":(0,0,181,24,55), "road":(0,0,270,-50,58), "beacon":(2,0,32,16,50),
            "wheel":(0,0,180,0,28), "grotto":(0,1,124,0,58), "meadow":(1,0,273,0,58),
            "waca-ceiling":(0,1,215,37,54), "waca-island":(0,0,181,-13,42), "waca-bands":(0,0,166,-12,29), "waca-path":(1,0,83,-41,55),
            "boni-cone":(1,0,238,4,32), "boni-lava":(0,0,240,-33,42), "boni-oleary":(0,0,352,4,39), "boni-back":(0,1,256,0,45),
            "wupa-plain":(0,0,37,-3,57), "wupa-peaks":(0,0,229,1,21), "wupa-doney":(0,1,281,2,41), "wupa-stars":(2,0,183,17,49),
            "bald-crown":(0,0,0,43,56), "bald-timber":(0,0,116,-39,55), "bald-mist":(0,1,322,4,43), "bald-creek":(0,0,209,-6,41),
            "mend-island":(1,0,258,-5,55), "mend-window":(0,0,312,-9,23), "mend-roofs":(0,0,71,0,25), "mend-bay":(0,1,86,0,54),
            "psur-arch":(0,0,138,-13,47), "psur-return":(0,0,359,-3,13), "psur-spit":(1,0,355,-9,46), "psur-light":(2,0,295,0,28),
            "leoc-camp":(0,1,87,32,48), "leoc-below":(0,0,147,7,52), "leoc-rock":(0,0,246,-6,53), "leoc-beach":(1,0,240,-4,56),
            "grca-duck":(0,0,41,-2,14), "grca-temple":(1,0,25,-8,37), "grca-river":(0,0,325,-13,34), "grca-tower":(0,1,338,13,50),
            "boqu-gap":(0,0,51,0,35), "boqu-bank":(0,0,151,2,45), "boqu-bore":(0,0,87,2,49), "boqu-dusk":(1,0,169,-7,44),
            "chis-window":(0,0,292,1,37), "chis-massif":(0,0,190,10,42), "chis-bends":(0,0,256,-38,40), "chis-oak":(0,1,199,8,50),
            "ross-canyon":(0,0,256,-1,12), "ross-ears":(0,0,128,0,21), "ross-tuff":(0,0,250,-31,48), "ross-stars":(2,0,35,28,52),
            "elen-rim":(0,0,245,8,39), "elen-water":(0,0,250,10,48), "elen-mist":(0,1,306,0,41), "elen-bridge":(0,0,331,-50,53),
            "akak-window":(0,0,239,-5,54), "akak-veil":(0,0,331,-8,30), "akak-pool":(0,0,239,-30,46), "akak-ginger":(0,1,30,-19,53),
            "hilo-bridge":(0,0,48,1,45), "hilo-waterline":(1,0,319,0,57), "hilo-reverse":(0,0,151,0,55), "hilo-roots":(0,1,135,29,58),
            "havo-bowl":(0,0,246,-6,57), "havo-nested":(1,0,144,-15,49), "havo-steam":(0,1,149,0,39), "havo-above":(2,0,54,26,54),
            "cocr-ledge":(0,0,159,-12,53), "cocr-pit":(0,0,7,-55,56), "cocr-inland":(0,1,322,7,50), "cocr-surf":(1,0,148,-8,52)]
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
                    eye:[p.subject.x+offset,1.6,p.subject.y], direction:orientation,fov:plan.4*Float.pi/180,
                    showKart:false,time:time,weather:plan.1,favorite:false,
                    dawn:goal.id=="lcyn-first-light" && time==1 ? 0.5:nil)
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

    // Each listener uses its own wheel height. A single plan coordinate
    // at Arroyo Sequit can be a rain-exposed deck or a sheltered drive.
    static func californiaAir(_ t:RidgeGround, _ atlas:ParkAtlas) -> [String] {
        let code=atlas.code
        func at(_ i:Int,_ fly:Double=0) -> RidgeGround.Ambience {
            t.ambience(at:atlas.stops[i].subject,floor:.infinity,altitude:fly)
        }
        var issues=[String]()
        if code=="BALD" {
            let woods=at(1),prairie=at(5),river=at(7)
            if woods.leaves<1 || woods.flow != 0 || prairie.flow<0.09 || river.flow<0.01 ||
               at(7,92).flow != 0 || prairie.surf != 0 {
                issues.append("Prairie Creek, Redwood Creek and the dry grove \(prairie) \(river)")
            }
            return issues
        }
        let shore=code=="MEND" ? 2:code=="PSUR" ? 0:10
        let inland=code=="MEND" ? 8:code=="PSUR" ? 3:1
        let coast=at(shore),high=at(shore,95),dry=at(inland)
        if coast.surf<0.03 || coast.shore<0.01 || coast.wind<=dry.wind ||
           high.surf != 0 || high.shore != 0 || dry.surf>0.02 {
            issues.append(code+" shore / high camera / inland \(coast) \(high) \(dry)")
        }
        if code=="PSUR" && at(6).flow<0.005 { issues.append("Little Sur River \(at(6))") }
        if code=="LEOC" {
            let crossing=SIMD2<Double>(-567,2137.5)
            let top=t.sample(crossing),low=t.sample(crossing,cap:top.h-1)
            let deck=t.roadAir(crossing,floor:top.h)
            let under=t.roadAir(crossing,floor:low.h)
            let split=t.roadAir(crossing,crossing,floor:top.h,otherFloor:low.h)
            let reverse=t.roadAir(crossing,crossing,floor:low.h,otherFloor:top.h)
            if top.structure != 1 || top.h-low.h<3.8 || deck.rain != 1 || under.rain>0.25 ||
               under.wind>=deck.wind || at(8).flow<0.10 || at(8,95).flow != 0 ||
               t.roadAir([-573.91,2127.01],floor:2.24).rain != 1 {
                issues.append("Coast Highway leaves shelter \(deck) \(under)")
            }
            for key in [\.wind,\.leaves,\.rain,\.flow,\.shore,\.surf,\.steam] as [KeyPath<RidgeGround.Ambience,Double>] {
                let both=(deck[keyPath:key]+under[keyPath:key])*0.5
                if both != split[keyPath:key] || both != reverse[keyPath:key] {
                    issues.append("Split sound at Arroyo Sequit \(key)")
                }
            }
        }
        return issues
    }

    // Follow the free-camera line inside each opening, then pass over
    // its roof at the same coordinates. Neither level is a landing pad.
    static func rockWindows(_ g:RidgeGround) -> [String] {
        let men=g.manifest.code=="MEND"
        let paths:[[SIMD2<Double>]]
        if men {
            paths=[stride(from:-17.0,through:9.5,by:0.125).map { z in
                let x = -555.0 + z * (0.192 + z * 0.015)
                return SIMD2(x,231.0+z)
            }]
        } else {
            paths=[2291.0,2286.57].map { z in
                stride(from:-591.13,through:-587.47,by:0.064).map { x in SIMD2(x,z) }
            }
        }
        var count=0
        for line in paths {
            for point in line {
                let inside=g.flightSpace(point,eye:2.21)
                let over=g.flightSpace(point,eye:41)
                guard !inside.land,!over.land,inside.roof.isFinite,inside.roof>2.23,
                      inside.base<0.798,over.roof == .infinity,over.base>inside.roof else {
                    return ["\(g.manifest.code) rock opening at \(point) • \(inside) / \(over)"]
                }
                count+=1
            }
        }
        print(g.manifest.code,"•",paths.count,"coastal openings •",count,"paired flight probes")
        return []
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
        var previous=s.absolute, previousY=driver.pose.floorY
        let twoLevels=g.code=="LEOC" && route.stop==15
        var crossed=false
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
                    let y = g.ridge == nil ? g.floor(x:x,z:z):g.wheelFloor(x:x,z:z,cap:pose.floorY+0.52)
                    if !y.isFinite || abs(y-tire)>0.0001 { return [title+" floating wheel at \(distance)"] }
                }
            }
            if twoLevels && count>0 && abs(pose.floorY-previousY)>0.29 {
                return [title+" changed level at \(s.tourMetres)"]
            }
            previous=s.absolute; previousY=pose.floorY; distance+=step; count+=1
            let passBelow=twoLevels && !crossed && s.tourMetres>7500 &&
                              (g.ridge?.sample(s.absolute).h ?? 0)+46>pose.floorY+2
            if passBelow || (!tookOver && s.tourMetres>0.48*route.span) {
                let at=s.tourMetres
                var input=PBInput()
                input.steer=0.4
                let free=driver.step(1/60,input)
                guard !s.touring, free.speed>0, abs(free.speed-pose.speed)<0.5,
                      abs(free.roll-pose.roll)<0.05, abs(free.floorY-pose.floorY)<0.23,
                      simd_distance(s.absolute,previous)<0.4,
                      s.toggleTour(), s.isRegionalDrive, s.regionalGuide?.stop==route.stop,
                      abs(s.tourMetres-at)<0.55 else {return [title+" failed handoff/resume at \(at)"]}
                previous=s.absolute; tookOver=true
                if passBelow { crossed=true; print("PASS • below PCH at",at,"m • takeover and resume") }
            }
        }
        guard s.completed, !s.touring, !s.walking, tookOver, (!twoLevels || crossed), driver.pose.speed>0,
              abs(distance-route.span)<1.2, simd_distance(s.absolute,route.point(route.span))<0.3,
              steering>0.001 else {return [title+" did not complete \(distance) m of \(route.span) m"]}
        if DesertDistrict.find(g.code)?.hasWalkingStarts == true {
            guard let card = s.atlas?.driveCard(route.stop), !card.direction.isEmpty,
                  card.direction != route.title, abs(card.miles*1609.344-route.span)<0.01,
                  abs(Double(card.minutes)*60 - Double(count)*0.1) <= 60 else {
                return [title+" misleading map directions or duration, actual \(Double(count)*0.1) s"]
            }
            if route.span > 50_000, ["HOGB","BURR"].contains(g.code) {
                let other = g.code == "HOGB" ? "Fold":"Escalante River"
                if !card.direction.contains(other) || !card.line.contains("54.3 mi") {
                    return [title+" missing Staircase destination or mileage"]
                }
            } else if route.span > 50_000 {
                let other = g.code == "BONI" ? "Wupatki" : "Sunset Crater Volcano"
                if !card.direction.contains(other) || !card.line.contains("34.5 mi") {return [title+" missing Loop Road destination"]}
            }
            print(String(format:"Map • %@ • %.1f s",card.line,Double(count)*0.1))
        }
        if g.code=="LINN", route.title.contains("Viaduct"), !(low < -0.06 && high > 0.06) {
            return [title+" missing bank reversal"]
        }
        print(String(format:"PASS • %@ • %.1f m • handoff, resume, finish • bank %.2f° to %.2f°",title,distance,low*180/Double.pi,high*180/Double.pi))
        return []
    }
    /// Reconstruct stems from the nearest mesh tier. The shader uses
    /// the opposite end of the draw table. Compare every ground contact.
    static func cinderShade(_ ground:RidgeGround, _ content:ParkContent) throws -> [String] {
        let geometry=ground.manifest.geometry
        guard let solids=geometry["solids"], let models=geometry["objects"], let draws=geometry["rows"]
        else { return ["Missing Loop Road trees"] }
        let columns=try content.load(solids)
        let objects=try content.load(models), ranges=try content.load(draws)
        let field=try CinderShade.field(objects,ranges)
        guard field.count==6144*2560*2 else { return ["Loop Road shade extent"] }
        var counts=[0,0], bare=0, trunks=Set<Int>(), lava=[Int]()
        func cell(_ x:Float,_ z:Float)->Int? {
            guard x >= -11008, x < 4352, z >= 8192, z < 14592 else { return nil }
            return Int((Double(z)-8192)*0.4)*6144 + Int((Double(x)+11008)*0.4)
        }
        ranges.withUnsafeBytes { bytes in
            let batches=bytes.bindMemory(to:Float.self)
            objects.withUnsafeBytes { raw in
                let model=raw.bindMemory(to:Float.self)
                for j in stride(from:0,to:batches.count,by:13) where batches[j+11]==0 {
                    let end=batches[j+12]
                    guard end==53 || end==57 || end==59 else { continue }
                    let first=Int(batches[j+2]), n=Int(batches[j+3]), tier=end==57 ? 0:1
                    for i in first..<(first+n) {
                        guard let index=cell(model[16*i+3],model[16*i+11]) else { continue }
                        counts[tier]+=1
                        trunks.insert(index)
                        if field[index*2+tier] < 104 { bare+=1 }
                    }
                }
            }
        }
        columns.withUnsafeBytes { bytes in
            let v=bytes.bindMemory(to:Float.self)
            for i in stride(from:0,to:v.count,by:5) where v[i+3]-v[i+2]<1.3 {
                if let index=cell(v[i],v[i+1]) { lava.append(index) }
            }
        }
        // A lava boulder can be under a tree. Test only those beyond
        // every crown footprint, up to four texels either side of a trunk.
        var open=0
        rocks: for index in lava {
            for dz in -4...4 {
                for dx in -4...4 where trunks.contains(index+6144*dz+dx) { continue rocks }
            }
            if field[index*2] != 0 || field[index*2+1] != 0 { return ["Canopy shadow on open cinders"] }
            open+=1
        }
        guard counts==[17705,21830], bare==0, lava.count>20000, open>5000 else {
            return ["Loop Road shade: \(bare) bare roots in \(counts), \(open) rocks outside the canopy"]
        }
        print("PASS •",ground.manifest.code,counts[0],"junipers,",counts[1],"pines,",open,"rocks clear of all crowns")
        return []
    }

    /// Check the shipped bytes through the same sampler used for wheels
    /// and flight. Include fractional coordinates on both subcell triangles
    /// and the occluded side of the cliff, where the coarse error is largest.
    static func volcanicContact(_ terrain:RidgeGround, _ content:ParkContent) throws -> [String] {
        let area=terrain.area(.zero)
        guard let detail=area.detail else { return ["Kīlauea has no fine relief"] }
        let probes:[(SIMD2<Double>,Double)] = [
            ([-5213.75,-4789.50],459.308594), ([-5213.24,-4789.13],458.244376),
            ([-5206,-4788],360.1875), ([-5215,-4778],464.875),
            ([-5509.75,-6985.50],527.484375), ([-5509.24,-6985.13],527.615312),
            ([-9236.75,-6316.50],391.652344), ([-7362,-6504],340.78125),
            ([10478.25,6262.5],-643.8125), ([10482,6250],-623.921875)
        ]
        var failures=[String]()
        for (p,h) in probes {
            let y=area.earth(p).height
            if abs(y-h)>0.002 { failures.append("Kīlauea relief at \(p) gave \(y), expected \(h)") }
        }
        // Independently projected onto both tilted lava meshes along the
        // departure from the Chain of Craters turnaround. The coarse
        // relief sits between 7 and 41 cm under the visible surface.
        let lava:[(SIMD2<Double>,Double)] = [
            ([10546.29,6171.50],-622.013070), ([10547.20,6171.92],-621.903837),
            ([10548.10,6172.35],-621.887757), ([10549.01,6172.77],-621.755605),
            ([10550.82,6173.61],-621.762331), ([10552.63,6174.46],-621.734739)
        ]
        for (p,h) in lava {
            let top=terrain.sample(p)
            if abs(top.h-h)>0.001 || h-area.earth(p).height<0.05 {
                failures.append("Coast lava at \(p) gave \(top.h), expected \(h)")
            }
        }
        // The game blends the lane into the soil over the last 48 cm.
        // Check both shoulders of the closed Iki loop against the actual
        // exported bank, including the lower treads under the switchbacks.
        let roads=try content.load(terrain.manifest.areas[0].road)
        var checked=0, gap=0.0
        roads.withUnsafeBytes { bytes in
            let v=bytes.bindMemory(to:Float.self)
            func position(_ j:Int)->SIMD2<Double> { [Double(v[j]),Double(v[j+2])] }
            var start=0
            for end in stride(from:0,to:v.count,by:8) where v[end+7]==0 {
                defer { start=end+8 }
                guard end>start, v[start+5]==1, abs(v[start+4]-1.76)<0.001,
                      simd_distance(position(start),position(end))<0.01 else { continue }
                for j in stride(from:start,through:end,by:8) {
                    let d=position(j==end ? start+8 : j+8)-position(j==start ? end-8 : j-8)
                    guard simd_length_squared(d)>0.000001 else { continue }
                    let normal=simd_normalize(SIMD2(-d.y,d.x))
                    for side in [-1.0,1.0] {
                        let lateral=side*(Double(v[j+4])+0.48)
                        let point=position(j)+normal*lateral
                        let deck=Double(v[j+1])+Double(v[j+3])*lateral
                        gap=max(gap,abs(area.earth(point).height-deck))
                        checked+=1
                    }
                }
            }
        }
        if checked<20000 || gap>0.30 { failures.append("Iki shoulders · \(checked) contacts, worst step \(gap) m") }
        print("Iki shoulders",checked,"contacts · worst step",gap,"m")
        let count=detail.columns*detail.rows
        let pages=detail.pixels.prefix(count).filter { $0 != 0 }
        if Set(pages).count != pages.count || pages.count<500 || detail.pixels.count != count+pages.count*16641 {
            return failures+["Incomplete Kīlauea relief directory"]
        }
        for i in 0..<count where detail.pixels[i] != 0 {
            let base=count+(Int(detail.pixels[i])-1)*16641
            for z in stride(from:0,through:128,by:4) {
                for x in stride(from:0,through:128,by:4) where detail.pixels[base+129*z+x] != 0 {
                    return failures+["Kīlauea detail changed a parent vertex"]
                }
            }
            let west=Double(detail.bounds.x)+Double((i%detail.columns)*128)
            let north=Double(detail.bounds.y)+Double((i/detail.columns)*128)
            for k in 0...128 {
                let x=west+Double(k),z=north+Double(k)
                if abs(detail.height([x,north-0.000001])-detail.height([x,north]))>0.001 ||
                    abs(detail.height([x,north+128-0.000001])-detail.height([x,north+128]))>0.001 ||
                    abs(detail.height([west-0.000001,z])-detail.height([west,z]))>0.001 ||
                    abs(detail.height([west+128-0.000001,z])-detail.height([west+128,z]))>0.001 {
                    return failures+["Open metre-patch seam at \(west), \(north)"]
                }
            }
        }
        if failures.isEmpty { print("PASS •",pages.count,"Kīlauea pages, shared edges, anchors and fine heights") }
        return failures
    }

    static func sounds(_ root:URL) throws -> [String] {
        var failures=[String]()
        for name in ["road.wav","sand.wav","wash_run.wav","snow_run.wav","ridge_flow.m4a","ridge_shore.m4a","island_vents.m4a","island_surf.m4a"] {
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
            if name.hasSuffix(".m4a") {
                let duration = ["ridge_flow.m4a","island_vents.m4a"].contains(name) ? 20.0 : 28.0
                if abs(seconds-duration)>0.04 || format.channelCount != 2 { failures.append(name+" water loop") }
            } else if frames>480_000 { failures.append(name+" too long for the mixer") }
        }
        // Steady state is independent of frame rate. Use the same gains
        // that feed AVAudioPlayer, the engine nodes and the film recorder.
        for hz in [30,60,120] {
            var mix=DriveMix(),pose=PBPose()
            pose.speed=13.5
            let storm=Conditions(weather:2,code:"LEOC")
            for _ in 0..<hz*6 {
                mix.drive(pose,throttle:1,dt:1/Double(hz),surface:5,phenomenon:storm.phenomenon)
                mix.atmosphere(conditions:storm,dt:1/Double(hz),ridge:.init(wind:0.48,rain:0.22,flow:0.17))
            }
            if abs(mix.rpm-1.24)>1e-6 || abs(mix.gain-0.068)>1e-6 ||
               abs(mix.intakeGain-0.032)>1e-6 || abs(mix.tireGains[2]-0.12)>1e-6 ||
               abs(mix.bedGain(0)-0.165*0.48)>1e-6 || abs(mix.bedGain(2)-0.286*0.22)>1e-6 ||
               abs(mix.bedGain(3)-0.17)>1e-6 || mix.bedGain(5) != 0 {
                failures.append("Continuous sound at \(hz) Hz")
            }
            pose.speed=0
            for _ in 0..<hz*2 { mix.drive(pose,throttle:0,dt:1/Double(hz),surface:5,phenomenon:0) }
            if max(mix.gain,mix.intakeGain,mix.tireGains.max())>1e-6 {failures.append("Motor at rest")}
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

    /// Coordinates on the headwaters, exposed ledges and pool below each
    /// drop. A top-down cast into the exported static triangle ranges gives
    /// these heights. Excluding the overhang can put the drone *inside*
    /// the cliff. Counting the moving water curtain can create a ramp.
    static func cascadeContact(_ terrain:RidgeGround) -> [String] {
        let probes:[(RidgeGround.Point,Double,Double)] = [
            ([-785.12,305.14],18.494810,0.29), ([-787.2,306.2],18.390920,0.29),
            ([-510.27,-142.07],-35.498049,0.29), ([-515,-149],-35.562742,0),
            ([-799,278],17.370016,0), ([-528,-121],-40.865081,0),
            ([-782,310.65],18.218512,0), ([-793.31,291.5],15.277787,0),
            ([-504.6,-132.1],-107.955002,1), ([-767,295],-116.675003,1),
            ([-525.1,-131.7],-36.221952,0), ([-505.4,-150.1],-35.246384,0),
            // Pool neck, outlets, shared channel and the upstream runs.
            ([-762,289],-116.675003,1), ([-761,263],-116.675407,0.29),
            ([-463,-130],-108.335670,0.29), ([-405,-86],-140.289993,0.29),
            ([-656,117],-118.202068,0.29), ([-746,211],-116.982307,0.29),
            ([1440,-1152],-222.377777,0.29), ([-558,-158],-27.122250,0.29),
            ([-965,353],24.883536,0.29),
            ([-777.19,296.81],-116.675003,1), ([-520.88,-147.9],-35.953191,0)
        ]
        var errors=[String]()
        for (p,shell,water) in probes {
            let bed=terrain.area(p).earth(p).height
            let top=terrain.sample(p)
            let room=terrain.flightSpace(p,eye:bed+1)
            if abs(top.h-max(shell,bed))>0.001 || abs(top.h-room.base)>0.0001 ||
                (shell>bed && top.water != water) {
                errors.append("ʻAkaka ledge at \(p) • bed \(bed) • shell \(shell) • \(top) • \(room)")
            }
        }
        if errors.isEmpty { print("ʻAkaka • \(probes.count) free-camera, bank and water contacts") }
        return errors
    }

    // One regional sheet must support both decks, the rock above the
    // tunnel and both reaches of the river, regardless of entry point.
    static func bendContact(_ t:RidgeGround) -> [String] {
        let span = SIMD2(-27400.33,9348.80), bore = SIMD2(28685.48,3916.32)
        let road=t.sample(span), under=t.flightSpace(span,eye:road.h-3)
        var errors=[String]()
        if road.structure != 1 || road.water != 0 || !(4...4.8).contains(road.h-under.base)
            || !under.roof.isFinite || under.roof<under.base+1.5 || !t.flightSpace(span,eye:road.h+2).roof.isInfinite {
            errors.append("Santa Elena bridge levels \(road) \(under)")
        }
        let lane=t.sample(bore), tunnel=t.flightSpace(bore,eye:lane.h+1), ridge=t.flightSpace(bore,eye:lane.h+28)
        if lane.structure != 2 || !(6...7.2).contains(tunnel.roof-lane.h) || ridge.land
            || ridge.base<lane.h+20 || !ridge.roof.isInfinite
            || t.ambience(at:bore,floor:lane.h).rain>0.1 || t.ambience(at:bore,floor:lane.h,altitude:30).rain<0.9 {
            errors.append("East tunnel contact, flight or sound \(lane) \(tunnel) \(ridge)")
        }
        for p in [SIMD2(-32951.78,8838.78),SIMD2(34748.52,3905.84)] {
            let y=t.sample(p).h
            if t.ambience(at:p,floor:y).flow<=0 || t.ambience(at:p,floor:y,altitude:90).flow>0 {
                errors.append("Rio Grande water sound at \(p)")
            }
        }
        if errors.isEmpty { print("PASS • Rio Grande banks, east tunnel, dry crossing and airborne listener") }
        return errors
    }

    @MainActor static func regionalAtlas(_ atlas:ParkAtlas,_ ground:SkullRockGround,texas:Bool) throws -> [String] {
        let d=try Drive(ground:ground,defaults:nil)
        let s=d.explore
        s.installAtlas(atlas)
        s.openAtlas()
        let scale=s.mapScale, size=ExploreSession.chartSize
        let cols=Double(atlas.relief.width),rows=Double(atlas.relief.height)
        // Texas is 73.4 km east to west but only 32.4 km north to south.
        // Fit the entire sheet to the width, retaining both canyon rims.
        let canyon=ground.district?.hasWalkingStarts==true
        let inherited = atlas.code=="BONI"
        let mesa=ground.district?.isCanyonCountry == true
        let corridor=["HOGB","LCYN","BURR"].contains(atlas.code)
        let fit = corridor
            ? (abs(atlas.extent.width*scale-size.x/1.114)<0.01 && cols==3584 && rows==2048 &&
               atlas.lines.filter{$0.kind==6}.count==1 && atlas.backdrop?.frame.contains(atlas.openingBounds)==true)
            : canyon
            ? (abs(atlas.extent.height*scale-size.y/1.114)<0.01 && (mesa ? cols==2048 && rows==3584:atlas.code=="PSUR" ? rows*4==cols*5:rows==cols) &&
               atlas.lines.filter{$0.kind==6}.count==(inherited ? 0:1) &&
               atlas.backdrop?.frame.contains(atlas.openingBounds)==true)
            : texas
            ? (abs(atlas.extent.width*scale-size.x/1.114)<0.01 && cols==4608 && rows==2048 &&
               atlas.lines.filter{$0.kind==6}.count==4 && atlas.backdrop?.frame.contains(atlas.openingBounds)==true)
            : (atlas.extent.width*scale>=size.x*0.78 && atlas.extent.height*scale>=size.y*0.51)
        guard atlas.reliefStep<=(texas || canyon ? 16:8), cols*atlas.reliefStep==atlas.bounds.z,rows*atlas.reliefStep==atlas.bounds.w,
              atlas.lines.allSatisfy({ $0.kind==0 || (canyon && $0.kind==2) || (4...6).contains($0.kind) }),
              atlas.lines.contains(where:{ $0.kind==(inherited ? 5:6) }),
              fit
        else { return [atlas.code+" regional atlas scale or routes"] }
        var failures=[String]()
        for stop in atlas.stops {
            let p=s.atlasProject(stop.point)
            guard p.x>0,p.x<size.x,p.y>0,p.y<size.y,
                  simd_distance(s.atlasPixel(p),stop.point)<0.001,
                  let route=atlas.nearest(stop.point,radius:12000,minimum:4),
                  let ridge=ground.ridge else {
                failures.append(atlas.code+" atlas at "+stop.name)
                continue
            }
            // Island Time and Big Bend draw footpaths in the road legend.
            // Their original atlas destinations must still rejoin on foot.
            if !canyon {
                s.walking=true
                if !d.relocate(stop.point,heading:stop.heading) || !s.returnToTrail() ||
                    simd_distance(route.point,s.absolute)>=2.5 {
                    failures.append(atlas.code+" Back to trail at "+stop.name)
                }
                s.walking=false
            }
            guard d.relocate(stop.point,heading:stop.heading), s.returnToTrail(),
                  atlas.nearest(s.absolute,radius:2.5,minimum:4) != nil else {
                failures.append(atlas.code+" Back to road at "+stop.name+" "+s.mapError)
                continue
            }
            let kind=ridge.sample(s.absolute,cap:d.pose.floorY-46+0.52).kind
            let atStop=ridge.sample(stop.point).kind
            let roadKinds:[UInt8]=canyon ? [5,6]:[3,5]
            if !roadKinds.contains(kind) ||
                ((canyon || roadKinds.contains(atStop)) && simd_distance(route.point,s.absolute)>=2.5) {
                failures.append("\(atlas.code) wrong road at \(stop.name), contact \(kind), from \(atStop)")
            }
        }
        if texas || canyon {
            let here = s.absolute
            for guide in atlas.guides {
                s.focusStop(guide.stop)
                let pixels = guide.samples.map { s.atlasProject(SIMD2($0.x,$0.y)) }
                let inside = pixels.allSatisfy { p in
                    p.x>=48 && p.y>=64 && p.x<=size.x-48 && p.y<=size.y-64
                }
                let visible = pixels.contains { simd_distance($0,pixels[0])>160 }
                let marks = s.atlasMarkers()
                let stroke = guide.display.map { s.atlasProject($0) }
                let clear = marks.allSatisfy { mark in
                    let edge = mark.center+mark.half
                    if edge.y>452 && mark.center.x-mark.half.x<204 { return false }
                    if edge.y>444 && edge.x>372 { return false }
                    return !stroke.contains { p in
                        let d = simd_abs(mark.center-p)
                        return d.x<mark.half.x+3 && d.y<mark.half.y+3
                    }
                }
                let wanted = atlas.stops.filter { stop in
                    let p = s.atlasProject(stop.point)
                    return p.x>0 && p.y>0 && p.x<size.x && p.y<size.y
                }
                guard inside, visible, clear, marks.count==wanted.count,
                      s.atlasStop==guide.stop, s.atlasCanGuide,
                      s.atlasDestination==atlas.stops[guide.stop].point, s.absolute==here,
                      marks.contains(where:{ $0.index==guide.stop }) else {
                    failures.append(atlas.code+" guide framing or travel target at "+guide.title +
                        " (clear \(clear), \(marks.count) of \(wanted.count) pins)")
                    continue
                }
            }
            s.focusStop(0)
            if s.mapScale != scale { failures.append(atlas.code+" park scale after guide") }
            s.cycleGuides(1)
            s.mapZoom(1)
            let manual = s.mapScale
            s.cycleGuides(1)
            if manual<=scale || s.mapScale != manual { failures.append(atlas.code+" lost manual zoom") }
            s.resetMap()
        }
        if atlas.code=="COCR", let end = atlas.stops.first(where:{$0.name=="End of the road"}),
           let ridge=ground.ridge {
            guard d.relocate(end.point,heading:end.heading) else {return ["Coastal turnaround departure"]}
            var gas=PBInput(), gain=0.0, ticks=0
            gas.throttle=1
            for _ in 0..<180 {
                let car=d.step(1/60,gas)
                let p=s.absolute
                let bed=ridge.area(p).earth(p).height
                let y=car.floorY-46+ground.regionOrigin.y
                let lift=y-bed
                if lift>0.06 && ridge.sample(p).kind==0 {
                    ticks+=1
                    gain=max(gain,lift)
                    if abs(y-ridge.sample(p).h)>0.001 || car.y+0.001<car.floorY || !lift.isFinite {
                        failures.append("Contact under lava at \(p)")
                        break
                    }
                }
            }
            let travelled=simd_distance(end.point,s.absolute)
            print("Chain of Craters surface •",travelled,"m •",ticks,"raised frames •",gain,"m maximum")
            if gain<0.14 || ticks<8 || travelled<10 { failures.append("No sustained contact over the lava shelf") }
        }
        if failures.isEmpty {
            print("PASS •",atlas.code,atlas.relief.width,"×",atlas.relief.height,"map •",atlas.stops.count,"kart recoveries")
        }
        return failures
    }

    /// An eye can clear the heightfield by forty metres and still sit inside
    /// a projecting shelf. Check actual close-tier stone, including the far
    /// face of a shelf when a camera *starts* inside it. Sample both lanes
    /// throughout each Watch move, independent of the seed and frame rate.
    static func watchClearance(_ route:RaceRoute,_ t:RidgeGround,_ content:ParkContent) throws -> [String] {
        typealias P=SIMD3<Float>
        struct Ray {
            let eye:P, tip:P, metres:Double
            func hits(_ a:P,_ b:P,_ c:P) -> Bool {
                let d=tip-eye, e=b-a, f=c-a, h=simd_cross(d,f)
                let det=simd_dot(e,h)
                guard abs(det)>1e-7 else { return false }
                let from=eye-a, u=simd_dot(from,h)/det
                guard u>=0 && u<=1 else { return false }
                let q=simd_cross(from,e), v=simd_dot(d,q)/det
                guard v>=0 && u+v<=1 else { return false }
                let along=simd_dot(f,q)/det
                return along>=0 && along<=1
            }
        }
        let mesa=DesertDistrict.find(route.code)?.isCanyonCountry == true
        let passage=DesertDistrict.find(route.code)?.isPassage == true
        let sierra=DesertDistrict.find(route.code)?.isSierra == true
        if mesa || passage || sierra {
            // Surveyed camera windows must open on the same metre as the
            // route and the HUD, for both Watch playback and live drawing.
            let windows:[String:[(Double,Double)]]=[
                "SEQU":[(707,815),(3724,3858),(6708,6812)],
                "KICA":[(983,1127),(2765,2907),(8655,8771)],
                "TIOG":[(2138,2326),(4538,4680),(13697,13860)],
                "DIAB":[(129,274),(4385,4513),(6589,6767)],
                "DECP":[(3583,3699),(3855,4038),(5702,5842)],
                "EBEY":[(1015,1184),(2697,2845),(3430,3592)],
                "GOOS":[(153,296),(2871,3024),(3531,3700)],
                "VALL":[(86,234),(8187,8369),(13284,13475)],
                "MOKI":[(1156,1328),(2974,3147),(3848,3997)],
                "NABR":[(864,1018),(5440,5610),(8597,8767)]
            ]
            guard let rails=windows[route.code] else { return ["Missing survey cues"] }
            for (a,b) in rails {
                for m in [a-0.1,a+0.1,b-0.1,b+0.1] {
                    let d=route.chain(m)
                    guard abs(route.surveyMetres(at:d)-m)<1e-6,
                          route.stage.map({ abs($0.length_gps-route.remaining(d)-m)<1e-6 }) ?? (route.code=="EBEY") else {
                        return ["\(route.code) mismatch at survey metre \(m)"]
                    }
                    for mode in [false,true] {
                        let shot=RaceScenic.shot(route,d,path:0,anchor:route.point(d),continuous:mode)
                        guard (shot != nil)==(m>=a && m<b) else {
                            return ["\(route.code) Watch cue off at \(m) m"]
                        }
                    }
                }
            }
        }
        var cuts=[[Ray]](), active=false
        for i in 0..<Int(route.length/route.scale*2) {
            let m=Double(i)/2, d=m*route.scale
            guard let shot=RaceScenic.shot(route,d,path:0,anchor:route.point(d),continuous:true) else {
                active=false
                continue
            }
            if !active { cuts.append([]); active=true }
            let eye=shot.eye/Float(route.scale)
            // Sipapu, Kachina, Owachomo and the view back to the valley
            // intentionally leave the race. Test the sightline to the
            // opening or the first 90 m of the distant valley view.
            let target=shot.target/Float(route.scale)
            let landmark=(route.code=="SEQU" && m>6600) || route.code=="NABR" || (route.code=="DIAB" && (m<330 || m>6000)) || (route.code=="MOKI" && simd_distance(eye,target)>240)
            for lane in landmark ? [0.0]:[-3.75,0,3.75] {
                let aim=eye+simd_normalize(target-eye)*min(90,simd_distance(eye,target)*0.84)
                let tip=landmark ? aim:route.point(d,lane:lane,y:0.92)/Float(route.scale)
                for j in 0...80 {
                    let p=eye+(tip-eye)*(Float(j)/80)
                    if Double(p.y)<t.sample([Double(p.x),Double(p.z)]).h+0.12 {
                        return ["\(route.code) Watch below terrain at \(m) m"]
                    }
                }
                cuts[cuts.count-1].append(Ray(eye:eye,tip:tip,metres:m))
            }
        }
        guard cuts.count==((mesa || passage || sierra) ? 3:route.code=="BURR" ? 5:4) else { return ["\(route.code) missing Watch cut"] }
        func buffer<T>(_ key:String,_ type:T.Type) throws -> [T] {
            guard let block=t.manifest.geometry[key] else { throw ParkContentError.invalid(key) }
            return try content.load(block).withUnsafeBytes { Array($0.bindMemory(to:type)) }
        }
        let rows=try buffer("rows",Float.self), objects=try buffer("objects",SIMD4<Float>.self)
        let positions=try buffer("v",Float.self), indices=try buffer("i",UInt32.self)
        for rays in cuts {
            let lo=rays.reduce(P(repeating:Float.infinity)) { simd_min($0,simd_min($1.eye,$1.tip)) }
            let hi=rays.reduce(P(repeating:-Float.infinity)) { simd_max($0,simd_max($1.eye,$1.tip)) }
            for j in stride(from:0,to:rows.count,by:13) where rows[j+11]==0 {
                let mid=P(rows[j+4],rows[j+5],rows[j+6]), half=P(rows[j+7],rows[j+8],rows[j+9])
                if any(mid+half .< lo) || any(mid-half .> hi) { continue }
                let first=Int(rows[j]),start=Int(rows[j+2])
                let material=positions[Int(indices[first])*8+7].bitPattern & 65535
                let tree=sierra && (material==0 || material==1 || material==53)
                guard material==46 || material==18 || tree else { continue }
                for instance in start..<(start+Int(rows[j+3])) {
                    let mat=instance*4
                    func point(_ n:Int) -> P {
                        let k=8*Int(indices[n])
                        let a=SIMD4(positions[k],positions[k+1],positions[k+2],1)
                        return P(simd_dot(a,objects[mat]),simd_dot(a,objects[mat+1]),simd_dot(a,objects[mat+2]))
                    }
                    for f in stride(from:first,to:first+Int(rows[j+1]),by:3) {
                        let a=point(f),b=point(f+1),c=point(f+2)
                        if any(simd_min(a,simd_min(b,c)) .> hi) || any(simd_max(a,simd_max(b,c)) .< lo) { continue }
                        if let hit=rays.first(where:{$0.hits(a,b,c)}) {
                            return ["\(route.code) Watch obscured by \(tree ? "tree":"stone") \(instance) at \(hit.metres) m"]
                        }
                    }
                }
            }
        }
        print("PASS •",route.code,cuts.count,"Watch cuts •",cuts.reduce(0){$0+$1.count},"clear sightlines")
        return []
    }

    @MainActor static func tunnelLog(_ g:SkullRockGround, _ t:RidgeGround, _ route:RaceRoute) throws -> [String] {
        let log=TunnelLog.self
        let lane=route.chain(log.station)
        let q=SIMD3<Double>(route.point(lane))/route.scale
        guard simd_distance(SIMD2(q.x,q.z),log.center)<0.21,
              abs(TunnelLog.lane(route,lane,4.28)/route.scale-1.7488)<0.001 else {
            return ["SEQU route missed the opening \(q)"]
        }
        var scans=0
        for i in -16...16 {
            for j in -24...24 {
                let at=log.center+log.direction*(Double(i)*0.1)+log.right*(Double(j)*0.1)
                let y=t.sample(at).h
                let under=t.flightSpace(at,eye:y+1.6)
                let over=t.flightSpace(at,eye:y+4.9)
                let roof=log.roof(log.local(at))
                guard under.land,!over.land,over.roof == .infinity,over.base>y+roof+0.44,
                      abs(under.base-y)<0.001,abs(under.roof-y+0.16-roof)<0.001 else {
                    return ["SEQU camera or landing under Tunnel Log at \(i), \(j)"]
                }
                scans+=1
            }
        }
        let d=try Drive(ground:g,defaults:nil)
        var passes=0,high=0.0,headroom=10.0
        for sign in [-1.0,1.0] {
            for across in [-1.14,0,1.14] {
                for jump in [false,true] {
                    let at=log.center+log.right*across-log.direction*(sign*6.22)
                    let yaw=atan2(sign*log.direction.x,-sign*log.direction.y)
                    guard d.relocate(at,heading:yaw) else {return ["SEQU departure \(at)"]}
                    var input=PBInput(),eye=Lookout()
                    eye.reset(heading:yaw,kart:true)
                    _=d.step(1/60,PBInput())
                    if jump {
                        input.jump=1
                        for _ in 0..<55 {d.step(1/60,input)}
                        guard d.pose.charge>0.99 else {return ["SEQU jump did not fully charge"]}
                    }
                    var inside=0,escaped=false,peak=0.0
                    input.jump=0
                    input.throttle=1
                    input.boost=1
                    for _ in 0..<160 {
                        let body=d.step(1/60,input)
                        let pos=log.local([body.x-10320,body.z-1800])
                        if abs(pos.x)<1.64 {
                            inside+=1
                            peak=max(peak,body.lift)
                            if abs(pos.y)>log.half-0.52 || body.lift+1.45>log.roof([pos.x,abs(pos.y)+0.47])+0.01 {
                                return ["SEQU kart intersects cut \(pos) \(body.lift)"]
                            }
                        }
                        eye.frame(body,dt:1/60,ground:g)
                        let camera=SIMD3<Double>(eye.eye)
                        let point=SIMD2(camera.x,camera.z)
                        let local=log.local(point)
                        if abs(local.x)<1.72 {
                            let space=t.sample(point).h+log.roof(local)-camera.y
                            headroom=min(headroom,space)
                            if space<0.11 || abs(local.y)>log.half-0.14 {return ["SEQU chase hits log \(camera) \(space)"]}
                        }
                        if pos.x*sign>7.18 {escaped=true;break}
                    }
                    if !escaped || inside<2 || (jump && peak<0.12) {return ["SEQU failed crossing \(sign) \(across) \(inside) \(peak)"]}
                    passes+=1
                    high=max(high,peak)
                }
            }
        }
        print("PASS • SEQU Tunnel Log •",passes,"drives, both directions •",scans,"flight pairs • peak",high,"m • camera margin",headroom,"m")
        return []
    }

    @MainActor static func sierraFinishes(_ code:String, _ routes:URL) throws -> [String] {
        for split in [false,true] {
            let race=try RaceSession(code:code,driver:0,mode:.watch,difficulty:1,backRow:split,routes:routes,
                                     itemSeed:41,rules:.full,secondDriver:split ? 1:nil)
            if split {race.toggleAutomatic(seat:0);race.toggleAutomatic(seat:1)}
            let route=race.route
            let bound=Int((route.length/12+90)*60)
            var through=Set<Int>(), frames=0
            for _ in 0..<bound {
                if race.complete {break}
                _=race.step(1/60)
                if code=="SEQU" {
                    for (i,kart) in race.karts.enumerated() where abs(route.surveyMetres(at:kart.station)-TunnelLog.station)<1.72 {
                        let local=SIMD3<Double>(kart.position)/route.scale
                        let point=TunnelLog.local([local.x,local.z])
                        guard abs(kart.lane)/route.scale<1.758,abs(point.y)<2.0 else {
                            return ["SEQU rider \(i) outside bore \(point)"]
                        }
                        through.insert(i)
                        var chase=Chase()
                        chase.yaw=kart.heading
                        chase.orbit=0
                        let camera=SIMD3<Double>(chase.raceView(kart,route:route).0)/route.scale
                        let p=TunnelLog.local([camera.x,camera.z])
                        if abs(p.x)<1.76 && (abs(p.y)>2.45 || camera.y > -55.034+0.077*p.x+0.004*p.x*p.x+TunnelLog.roof(p)-0.105) {
                            return ["SEQU race camera hit \(i) \(camera)"]
                        }
                        frames+=1
                    }
                }
            }
            print(code,split ? "split":"solo",race.hud.elapsed,"s",race.hud.laps,"pickup count",race.pickups.count,
                  "riders under log",through.count,"frames",frames)
            if !race.complete || race.hud.laps.count != 1 || (split && race.secondHUD?.laps.count != 1)
                || race.pickups.count != (code=="TIOG" ? 32:28) || race.hud.pickups<1 ||
                (code=="SEQU" && through.count != race.karts.count) {
                return [code+" stage finish, pins or tunnel \(race.hud.laps) \(race.hud.pickups) \(race.karts.count)"]
            }
        }
        return []
    }

    static func countryAir(_ t:RidgeGround,_ atlas:ParkAtlas) -> [String] {
        typealias Point = RidgeGround.Point
        let water=Point(1274.2,11636), rim=Point(1216,11270)
        let valley=Point(7819,-4505), shelf=Point(199,234), woodland=Point(-4417,-36957)
        func at(_ p:Point, _ altitude:Double = 0) -> RidgeGround.Ambience {
            t.ambience(at:p,floor:.infinity,altitude:altitude)
        }
        var issues=[String]()
        if t.sample(water).water<=0 || at(water).flow<0.39 || at(water).shore<0.11 ||
            at(water,80).flow>0 || at(rim).flow>0 || at(rim).wind<1.21 ||
            at(shelf).wind<1.23 || at(valley).leaves>0.14 || at(woodland).leaves<0.85 {
            issues.append(atlas.code+" river, rim and plateau "+String(describing:[at(water),at(rim),at(valley),at(shelf),at(woodland)]))
        }
        if t.camp(at:[1613,11237]) != .rim || t.camp(at:[1484,11160]) != .westRim ||
            t.camp(at:woodland) != .bridges || t.camp(at:rim) != nil ||
            t.camp(at:RidgeGround.tent) != nil || t.sample(woodland).water>0 {
            issues.append(atlas.code+" camp clearings")
        }
        let bridges:[(String,Point,Double,Double)]=[
            ("Sipapu",[-6757,-37674],259,322.8), ("Kachina",[-8472,-35899],219.75,279.4),
            ("Owachomo",[-6954,-33932],308.53,336.8)]
        for (bridge,p,bed,crown) in bridges {
            let below=t.flightSpace(p,eye:bed+2)
            let above=t.flightSpace(p,eye:crown+8)
            let echo=at(p), mix=t.roadAir(p,rim)
            if !below.roof.isFinite || below.roof<=below.base+8 || abs(below.base-bed)>2 ||
                above.roof.isFinite || abs(above.base-crown)>2 || above.base<below.roof+2 ||
                above.land || below.land || echo.echo<0.88 || echo.rain>0.4 ||
                abs(mix.echo-(echo.echo+at(rim).echo)/2)>0.0001 || at(p,80).echo>0.01 {
                issues.append(atlas.code+" "+bridge+" "+String(describing:(below,above,echo)))
            }
        }
        if issues.isEmpty { print("PASS •",atlas.code,"San Juan channel, rim, dry valley, camps, three open spans and shared sound") }
        return issues
    }

    static func staircaseAir(_ t:RidgeGround,_ atlas:ParkAtlas) -> [String] {
        var issues=[String]()
        func at(_ i:Int,_ subject:Bool=true) -> RidgeGround.Ambience {
            let p=subject ? atlas.stops[i].subject:atlas.stops[i].point
            return t.ambience(at:p,floor:.infinity)
        }
        switch atlas.code {
        case "AMPH":
            if at(10,false).leaves<=at(7).leaves || at(7).wind<=at(10,false).wind || t.hasTent {
                issues.append("Bryce woods, exposed rim and camp boundary")
            }
        case "HOGB":
            if at(0).flow != 0 || at(0).wind<1.3 || at(5).flow<0.08 ||
                at(6).flow<0.51 || at(11).flow<0.48 || at(6).flow<=at(6,false).flow ||
                t.ambience(at:atlas.stops[6].subject,floor:.infinity,altitude:100).flow>0 {
                issues.append("Calf Creek approaches, falls and departure into the air")
            }
            let lens=t.flightSpace([-19161.15,11340.67],eye:-227)
            if lens.base > -229 || !lens.roof.isFinite || lens.roof < -224 || lens.roof > -202 {
                issues.append("Escalante opening "+String(describing:lens))
            }
        case "LCYN":
            let room=at(3), roadside=at(3,false), camp=at(8)
            let p=atlas.stops[3].subject,q=atlas.stops[8].subject
            let together=t.roadAir(p,q)
            if room.echo<0.95 || roadside.echo>0.35 || camp.echo>0.001 ||
                abs(together.echo-0.5*(room.echo+camp.echo))>0.0001 || room.wind>=roadside.wind ||
                camp.flow>0.01 || t.camp(at:RidgeGround.tent) != .slickrock || t.sample(RidgeGround.tent).water>0 {
                issues.append("Singing Canyon reflections or Slickrock camp")
            }
            let cover=t.ambience(at:p,floor:.infinity,altitude:200)
            if cover.echo != 0 { issues.append("Echo above Singing Canyon") }
        case "BURR":
            let p=atlas.stops[5].point
            let gravel=t.sample(p).kind
            let gains=RidgeGround.tires(kind:gravel,phenomenon:0,speed:8,airborne:false)
            if gravel != 6 || gains.y<=0 || gains.x>0 || t.sample(p).water>0 || t.sample(p).clearance<0 {
                issues.append("Loose switchbacks, both modes")
            }
            let hike=atlas.stops[11].subject
            if t.sample(hike).h > -343 || at(11).echo<0.25 {
                issues.append("Headquarters Canyon wash")
            }
        default: issues.append("Unexpected Staircase district")
        }
        return issues
    }

    @MainActor
    static func echoTest(_ amount:Double) throws -> [Float] {
        let engine=AVAudioEngine(),send=CanyonEcho(),tap=AVAudioPlayerNode()
        let format=AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)!
        let packet:AVAudioFrameCount=512
        try engine.enableManualRenderingMode(.offline,format:format,maximumFrameCount:packet)
        send.attach(to:engine)
        engine.attach(tap)
        engine.connect(tap,to:send.physical,format:format)
        let click=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:packet)!
        click.frameLength=packet
        for i in 0..<2 {
            click.floatChannelData![i].initialize(repeating:0,count:Int(packet))
            click.floatChannelData![i][192]=0.85
        }
        try engine.start()
        defer { tap.stop();engine.stop() }
        for _ in 0..<72 { send.set(amount,dt:1/60) }
        tap.scheduleBuffer(click)
        tap.play()
        let buffer=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:packet)!
        var peaks=[Float]()
        for _ in 0..<25 {
            guard try engine.renderOffline(packet,to:buffer) == .success else {
                throw ParkContentError.invalid("Echo loopback")
            }
            let pcm=UnsafeBufferPointer(start:buffer.floatChannelData![0],count:Int(buffer.frameLength))
            peaks.append(pcm.map(abs).max() ?? 0)
        }
        return peaks
    }

    @MainActor static func main() throws {
        let root=URL(fileURLWithPath:CommandLine.arguments[1])
        let content=ParkContent(root:root.appendingPathComponent("bundles"))
        let routes=root.appendingPathComponent("routes")
        var issues=try sounds(root)
        let island=CommandLine.arguments.contains("--island-time")
        let bend=CommandLine.arguments.contains("--big-bend")
        let canyon=CommandLine.arguments.contains("--grand-canyon")
        let california=CommandLine.arguments.contains("--california")
        let sierra=CommandLine.arguments.contains("--high-sierra")
        let passage=CommandLine.arguments.contains("--pacific-passage")
        let mesa=CommandLine.arguments.contains("--canyon-country")
        let staircase=CommandLine.arguments.contains("--grand-staircase")
        if staircase {
            let dry=try echoTest(0), wet=try echoTest(1)
            guard dry[0]>0.5, dry.dropFirst().max()!<0.001, wet[0]>0.5,
                  wet[8]>0.1, wet[8]>wet[16], wet[16]>wet[24], wet[24]>0.001 else {
                throw ParkContentError.invalid("Canyon returns and dry signal")
            }
        }
        if california {
            // Use the racing asset loader's fallback ground for the
            // legacy loop. Its coordinates must never query BALD roads.
            let legacy=try SkullRockGround(content:content,code:"SKUL",allowRegion:false)
            let lap=try RaceRoute(code:"REDW",routes:routes)
            let grove=RaceListener(PBPose(),ground:legacy,route:lap)
            if grove.surface != 5 || grove.ambience()?.leaves != 1.21 || grove.ambience()?.surf != 0 {
                issues.append("Redwood forest lap sound")
            }
        }
        let visits=sierra ? DesertDistrict.highSierra:passage ? DesertDistrict.passage:mesa ? DesertDistrict.canyonCountry:staircase ? DesertDistrict.staircase:california ? DesertDistrict.california:canyon ? DesertDistrict.grandCanyon:bend ? DesertDistrict.bigBend:island ? DesertDistrict.islandTime:DesertDistrict.blueRidge
        for d in visits {
            let atlas=try ParkAtlas(content:content,code:d.code)
            let g=try SkullRockGround(content:content,code:d.code)
            guard let terrain=g.ridge else {throw ParkContentError.invalid(d.code)}
            for stop in atlas.stops {
                let p=stop.point
                if !atlas.contains(p) || !g.safe(p,walking:false) || !g.safe(p,walking:true) {
                    issues.append("\(d.code) \(stop.name) arrival \(p) \(terrain.sample(p))")
                }
            }
            if d.code=="HAVO" || d.code=="COCR" { issues+=try volcanicContact(terrain,content) }
            if d.code=="AKAK" { issues+=cascadeContact(terrain) }
            if d.isIsland || d.usesSparseRelief { issues+=try regionalAtlas(atlas,g,texas:d.isBend) }
            if d.isBend { issues+=bendContact(terrain) }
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
            precondition(goals.count==atlas.stops.count+1 && Set(goals.map(\.id)).count==goals.count &&
                         goals.last?.id==Freestyle.terrainGaps[d.code]?.id)
            let briefs=PhotoAssignment.evaluate([],atlas:atlas)
            let assignments=d.code=="ABBT" || d.isIsland || d.usesSparseRelief ? 4:3
            if briefs.count != assignments+3 || Set(briefs.compactMap(\.stop)).count != assignments {issues.append(d.code+" photo assignments")}
            for stop in atlas.stops {
                let goal=goals[stop.i],game=driver.freestyle
                // Some tricks use the return path at an overlook or begin
                // left of center for a slalom. Start at the pin and turn
                // as directed in its hint and play the inputs normally.
                let turn:[String:Double]=[
                    "akak-veil":160,"akak-plunge":91,"hilo-stone":312,
                    "hilo-palm":176,"havo-crest":41,"havo-view":48,"havo-ledge":352,
                    "waca-mesa-line":168,"boni-meadow-flight":98,"boni-night-stone":92,
                    "boni-red-horizon":239,"wupa-skyline-roll":0,"wupa-doney-double":324,
                    "wupa-red-hill":160,"grca-double-take":168,"grca-horseshoe-turn":310,
                    "grca-moran-arc":242,"grca-river-bend":174,"grca-tower-road":28,
                    "waca-last-left":244,"boni-cone-to-cone":114,"wupa-valley-wind":30,
                    "bald-gravel-shift":100,"psur-headland-flip":180,"psur-signal-light":145,
                    "leoc-overlook-shift":245,"leoc-long-afternoon":90,
                ]
                let heading=turn[goal.id].map { $0 * .pi/180 } ?? stop.heading
                guard let move=goal.move,goal.point==stop.point,driver.relocate(stop.point,heading:heading) else {
                    issues.append("Stamp anchor "+goal.id);continue
                }
                // A nearby challenge earned earlier can mask a competing HUD
                // notice. Also start at each marker with a blank passport.
                if d.isUtahPlateau || d.usesHighHorizon {
                    let solo=try Drive(ground:g,defaults:nil)
                    solo.explore.installAtlas(atlas)
                    guard solo.explore.visitStop(stop.i) else {
                        issues.append("Cold start "+goal.id);continue
                    }
                    for i in 0..<405 {
                        solo.step(1/60,StampVerification.input(move,frame:i))
                        if solo.freestyle.cards[stop.i].best>0 { break }
                    }
                    let book=solo.freestyle
                    if book.hud.noticeID != goal.id || !solo.bank() || !book.cards[stop.i].unlocked {
                        issues.append("First stamp "+goal.id+" showed "+(book.hud.noticeID ?? "none"))
                    }
                }
                // A line can reach a second challenge before its turn in
                // the atlas. First-time notifications are never repeated.
                let alreadyEarned=game.cards[stop.i].unlocked
                let attempt=alreadyEarned ? try Drive(ground:g,defaults:nil):driver
                if alreadyEarned && !attempt.relocate(stop.point,heading:heading) {
                    issues.append("Repeat approach "+goal.id); continue
                }
                var earned=false
                for i in 0..<405 {
                    attempt.step(1/60,StampVerification.input(move,frame:i))
                    if attempt.freestyle.hud.noticeID==goal.id {
                        earned=attempt.freestyle.cards[stop.i].best>0 && attempt.bank() && attempt.beginReplay()
                        attempt.scrub(to:0)
                        attempt.cancelReplay()
                        earned=earned && attempt.freestyle.cards[stop.i].unlocked && game.cards[stop.i].unlocked
                        break
                    }
                }
                if !earned { issues.append("Stamp "+goal.id+" at "+String(describing:attempt.explore.absolute)) }
            }
            for guide in atlas.guides {
                issues+=traverse(driver,guide)
                var maximum=0.0,at=0.0,old=Double.nan
                var obstacles=0
                for p in guide.samples {
                    let q=SIMD2(p.x,p.y)
                    let a=guide.bearing(p.z)
                    let h=terrain.sample(q,drive:[sin(a),-cos(a)]).h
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
            if staircase { issues+=staircaseAir(terrain,atlas) }
            if mesa { issues+=countryAir(terrain,atlas) }
            if d.isCalifornia { issues+=californiaAir(terrain,atlas) }
            if d.code=="LEOC" || d.code=="MEND" { issues+=rockWindows(terrain) }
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
            if d.hasWalkingStarts {
                if d.code=="BONI" || d.code=="WUPA" { issues+=try cinderShade(terrain,content) }
                var walks=0
                for stop in atlas.stops where stop.walk != nil {
                    walks+=1
                    driver.explore.walking=true
                    // A walk marker names an arrival. It must still land on
                    // the exact trail, and that terrain now supports wheels.
                    let floor=g.wheelFloor(x:stop.subject.x+10320,z:stop.subject.y+1800,cap:.infinity)
                    if !driver.explore.visitStop(stop.i) || simd_distance(driver.explore.absolute,stop.subject)>0.05 ||
                        !g.safe(stop.subject,walking:true) ||
                        !floor.isFinite || abs(floor-driver.pose.floorY)>0.01 {
                        issues.append(d.code+" path access "+stop.name+" "+driver.explore.mapError)
                    }
                    driver.explore.walking=false
                    if !driver.explore.visitStop(stop.i) || simd_distance(driver.explore.absolute,stop.point)>0.05 ||
                       driver.explore.pin != stop.subject {issues.append(d.code+" turnout "+stop.name)}
                }
                if walks != ["WACA":3,"BONI":2,"WUPA":0,"GRCA":4,"BALD":5,"MEND":6,"PSUR":6,"LEOC":7,
                             "AMPH":12,"HOGB":9,"LCYN":9,"BURR":9,
                             "GOOS":9,"VALL":11,"MOKI":10,"NABR":10,
                             "DIAB":4,"DECP":5,"EBEY":6,"SEQU":10,"KICA":10,"TIOG":10][d.code] { issues.append(d.code+" missing paired arrivals") }
                let outside=SIMD2<Double>(g.bounds.x-2,g.bounds.y-2)
                if g.safe(outside,walking:false) || g.safe(outside,walking:true) ||
                    g.wheelFloor(x:outside.x+10320,z:outside.y+1800,cap:.infinity).isFinite {
                    issues.append(d.code+" unsupported ground outside survey")
                }
                if d.code=="GRCA" {
                    let rim=terrain.ambience(at:atlas.stops[5].point,floor:.infinity)
                    let wood=terrain.ambience(at:atlas.stops[2].point,floor:.infinity)
                    let both=terrain.roadAir(atlas.stops[5].point,atlas.stops[2].point)
                    if !(rim.wind>both.wind && both.wind>wood.wind && rim.leaves<both.leaves &&
                         both.leaves<wood.leaves && both.rain==1) {issues.append(d.code+" rim ambience")}
                }
            }
            if d.code=="AMPH" {
                if d.courseCode != "BRCA" || d.hasStage || !atlas.lines.contains(where:{$0.kind==6 && $0.name=="Navajo Loop"}) {
                    issues.append("Use the original Navajo Loop")
                }
                continue
            }
            if d.code=="BALD" {
                if d.courseCode != "REDW" || d.hasStage || !atlas.lines.contains(where:{$0.kind==6 && $0.name=="Grove circuit"}) {
                    issues.append("Use the original Lady Bird Johnson Grove lap")
                }
                continue
            }
            if d.code=="BONI" {
                if d.courseCode != "SUCR" || d.hasStage || atlas.lines.contains(where:{$0.kind==6}) {
                    issues.append("Use the original Sunset Crater lap")
                }
                continue
            }
            let route=try RaceRoute(code:d.code,routes:routes)
            if staircase || mesa || passage || sierra { issues+=try watchClearance(route,terrain,content) }
            if d.code=="SEQU" {issues+=try tunnelLog(g,terrain,route)}
            if sierra {issues+=try sierraFinishes(d.code,routes)}
            if mesa { issues+=try checkDetail(route,terrain,content) }
            if d.code=="LEOC" {
                func listener(_ metres:Double) -> RaceListener {
                    let q=route.point(metres*route.scale,lane:0)
                    var pose=PBPose()
                    pose.x=Double(q.x)
                    pose.z=Double(q.z)
                    pose.floorY=Double(q.y)
                    return RaceListener(pose,ground:g,route:route)
                }
                let highway=listener(6764),beach=listener(7409)
                if highway.ambience()?.rain != 1 || beach.ambience()?.rain != 0.22 ||
                   highway.ambience(with:beach)?.rain != 0.61 ||
                   beach.ambience(with:highway)?.rain != 0.61 {
                    issues.append("Different road heights on the two racing passes at Sequit")
                }
            }
            var maximum:Double=0,at:Double=0
            for i in 0...2048 {
                let station=route.length*Double(i)/2048
                for lane in [-3.75,0,3.75] {
                    let p=SIMD3<Double>(route.point(station,lane:lane))/route.scale
                    let diff=abs(terrain.sample([p.x,p.z],cap:p.y+0.20).h-p.y)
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
            if d.isIsland {
                let air=terrain.ambience(at:atlas.stops[0].point,floor:.infinity)
                switch d.code {
                case "AKAK":
                    if air.flow<0.15 || terrain.ambience(at:atlas.stops[5].point,floor:.infinity).flow != 0 {
                        issues.append("Kolekole water reach")
                    }
                case "HILO":
                    if terrain.ambience(at:atlas.stops[5].point,floor:.infinity).shore<0.035 { issues.append("Mokuʻola water reach") }
                case "HAVO":
                    if air.surf != 0 || air.steam != 0 || air.shore != 0 { issues.append("Surf or steam at Iki Overlook") }
                    let at = atlas.stops[3].point
                    if terrain.ambience(at:at,floor:.infinity).steam < 0.09 ||
                        terrain.ambience(at:at,floor:.infinity,altitude:91).steam != 0 { issues.append("Steam Vents proximity") }
                default:
                    if terrain.ambience(at:atlas.stops[9].point,floor:.infinity).surf<0.04 || air.surf != 0 {
                        issues.append("Coastal shore reach")
                    }
                }
                guard !d.hasStage else { continue }
            }
            if d.code=="ABBT" {
                if terrain.ambience(at:[0,0],floor:0).shore<0.20 ||
                    terrain.ambience(at:atlas.stops[7].point,floor:.infinity).shore != 0 {
                    issues.append("Lake and summit proximity")
                }
                if !g.deep([0,0]) || g.deep([-9,-87]) {issues.append("Lake water or island")}
            }
            if !d.hasStage {
                let pickups=d.code=="EBEY" ? 28:d.code=="ABBT" ? 16:d.code=="AKAK" ? 20:24
                for split in [false,true] {
                    let race=try RaceSession(code:d.code,driver:0,mode:.watch,difficulty:1,backRow:split,routes:routes,itemSeed:41,rules:.full,secondDriver:split ? 1:nil)
                    if split { race.toggleAutomatic(seat:0);race.toggleAutomatic(seat:1) }
                    // A full 4.28-mile lap of the prairie takes nearly four
                    // minutes. Check the finish and all pickups across three.
                    let budget=d.code=="EBEY" ? 60*840:21600
                    for _ in 0..<budget where !race.complete { _=race.step(1/60) }
                    print(d.code,split ? "split":"solo",race.hud.elapsed,"s",race.hud.laps)
                    if !race.complete || race.hud.laps.count != 3 || race.pickups.count != pickups || race.hud.pickups<1 ||
                        (split && race.secondHUD?.laps.count != 3) {issues.append(d.name+" lap count or pins")}
                }
            }
        }
        if !issues.isEmpty {print(issues.joined(separator:"\n")); exit(1)}
        let total=visits.reduce(0) { $0+$1.stops }
        print("PASS •",sierra ? "High Sierra":passage ? "Pacific Passage":mesa ? "Canyon Country":staircase ? "The Grand Staircase":california ? "California Dreamin’":canyon ? "Grand Canyon Country":bend ? "Far West Texas":island ? "Island Time":"Blue Ridge","starts, guides,",total,
              "arrival stamps,",sierra || passage ? 12:island || bend || canyon || california || staircase || mesa ? 16:13,"local photo briefs and repeat shots,",visits.count*5,"ranger searches and returns on foot and by kart, local ambience and tires, race contact and lap scoring")
    }
}
