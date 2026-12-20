import Foundation
import simd

/// Run against the actual app resources. No mock floor, stunts, impulses,
/// scoring events, controller latch or generated placements.
@main private enum FreestyleTests {
    static func check(_ condition:Bool, _ failure:String) throws {
        guard condition else { throw ParkContentError.invalid(failure) }
    }
    static func equal(_ a:PBPose,_ b:PBPose) -> Bool {
        a.ticks==b.ticks && a.heading==b.heading && a.distance==b.distance && a.spinDistance==b.spinDistance &&
        a.speed==b.speed && a.x==b.x && a.y==b.y && a.z==b.z && a.charge==b.charge &&
        a.airAge==b.airAge && a.airborne==b.airborne && a.velocityX==b.velocityX && a.velocityZ==b.velocityZ &&
        a.stuntRoll==b.stuntRoll && a.stuntFlip==b.stuntFlip && a.trick==b.trick && a.landing==b.landing &&
        a.rebounding==b.rebounding && a.blocked==b.blocked && a.pitch==b.pitch && a.roll==b.roll
    }
    static func gapInput(_ tick:Int) -> PBInput {
        var i = PBInput()
        i.throttle = 1; i.jump = (144..<252).contains(tick) ? 1:0
        return i
    }
    static func rewards(_ d:Drive,_ hz:Int) throws -> Int {
        let fs = d.freestyle
        func land() throws -> FreestyleHUD {
            try check(d.reset(),"Reset the approach for rewards")
            for i in 0..<(4*hz) {
                d.step(1/Double(hz),gapInput(i*(120/hz)))
                if fs.hud.landed > 0 { return fs.hud }
            }
            throw ParkContentError.invalid("No landing in the reward check")
        }
        let landing = try land()
        try check(landing.noticeID == "gap" && landing.notice == "Skull Rock Gap" &&
                  landing.extraStamps > 0 && landing.extraStamps+1 == landing.discovered &&
                  abs(landing.noticeLeft-Freestyle.stampDuration)<1/Double(hz),"Lost concurrent stamps at \(hz) Hz")
        try check(abs(landing.landingLeft-Freestyle.landingDuration)<1/Double(hz) && landing.airTime > 0 &&
                  landing.airDistance >= 8 && !landing.airborne,"Landing measurements")
        try check(d.bank() && !d.bank(),"Quick bank must pay exactly once")
        let bank = fs.hud
        try check(bank.notice == landing.notice && bank.extraStamps == landing.extraStamps &&
                  bank.newBest && bank.banked == landing.score && bank.best == landing.score &&
                  bank.bankLeft == Freestyle.bankDuration && bank.bankNotice.contains(bank.banked.formatted()),
                  "Stamp and record must be visible together")
        let cards = fs.cards
        try check(d.beginReplay(),"Replay after a new record")
        d.scrub(to:1)
        try check(fs.hud.noticeID == nil && fs.hud.bankNotice.isEmpty && fs.hud.best == bank.best,
                  "Preview leaked a future notice or rewound the record")
        d.cancelReplay()
        try check(fs.hud == bank && fs.cards == cards,"Replay changed live reward timers")
        for _ in 0..<(hz*5/2) { d.step(1/Double(hz),PBInput()) }
        let after = fs.hud
        try check(after.bankLeft == 0 && after.bankNotice.isEmpty && !after.newBest &&
                  after.noticeID == "gap" && after.noticeLeft > 0 && after.landingLeft == 0,
                  "Bank and stamp durations must be independent")
        for _ in 0..<hz { d.step(1/Double(hz),PBInput()) }
        try check(fs.hud.notice.isEmpty && fs.hud.noticeID == nil && fs.hud.extraStamps == 0,
                  "Stamp group failed to expire")
        // Coasting beyond the ledge can independently score another jump.
        let beforeRepeat = fs.cards
        let repeatJump = try land()
        try check(repeatJump.score == landing.score,"Repeated jump changed score at \(hz) Hz")
        try check(repeatJump.noticeID == nil && repeatJump.extraStamps == 0 && fs.cards == beforeRepeat,
                  "Repeated stamps issued another reward at \(hz) Hz")
        try check(d.bank() && !fs.hud.newBest && fs.hud.bankNotice == "Banked  ·  " + landing.score.formatted(),
                  "Tied score was announced as a new best")
        print("PASS •",hz,"Hz •",landing.notice,"+",landing.extraStamps,"•",bank.bankNotice,"• replay, expiry and tied bank")
        return bank.banked
    }
    static func gap(_ d:Drive,_ hz:Int) throws {
        let stride = 120/hz
        try check(d.reset(),"Arrival")
        var frames = [d.pose]
        for i in 0..<(4*hz) {
            if i==hz { try check(d.markRetry(),"Could not save an approach") }
            frames.append(d.step(1/Double(hz),gapInput(i*stride)))
        }
        let fs = d.freestyle
        let passport = fs.cards
        try check(passport.count==20 && Set(passport.map(\.id)).count==20,"Twenty distinct challenges")
        try check(passport.contains(where:{$0.id=="gap" && $0.unlocked}),"No Skull Rock Gap at \(hz) Hz")
        try check(fs.hud.jumps==1 && fs.hud.landed==1,"Suspension counted as another jump")
        let live = d.pose, journal = d.explore.book, hud = fs.hud
        try check(d.beginReplay(),"Start replay")
        d.release()
        d.scrub(to:2.75)
        let branch = Int((2.75*Double(hz)).rounded(.toNearestOrEven))
        try check(d.pose.airborne != 0 && d.pose.ticks>260,"Airborne preview")
        d.playReplay(true)
        for _ in 0..<220 { d.replayStep(1.0/60) }
        try check(d.replay.active && !d.replay.playing && equal(d.pose,live),"Hold last frame")
        d.cancelReplay()
        d.release()
        try check(equal(d.pose,live) && d.explore.book==journal && fs.cards==passport && fs.hud==hud,"Replay changed live state")
        try check(d.beginReplay(),"Second replay")
        d.scrub(to:Double(branch)/Double(hz))
        try check(d.resumeReplay() && equal(d.pose,frames[branch]),"Resume exact checkpoint")
        d.release()
        for i in branch..<(4*hz) {
            let p = d.step(1/Double(hz),gapInput(i*stride))
            try check(equal(p,frames[i+1]),"Branched solver diverged at frame \(i), \(hz) Hz")
        }
        try check(fs.cards==passport && d.explore.book==journal,"Replay duplicated records")
        try check(d.beginReplay(),"Replay from a charged approach")
        d.release()
        let charging = Int(1.8*Double(hz))
        d.scrub(to:Double(charging)/Double(hz))
        try check(d.pose.charging != 0 && d.pose.charge>0 && d.resumeReplay(),"Charged checkpoint")
        d.release()
        try check(equal(d.pose,frames[charging]),"Host rearm lost a charged jump")
        for i in charging..<(4*hz) {
            let p = d.step(1/Double(hz),gapInput(i*stride))
            try check(equal(p,frames[i+1]),"Charged branch diverged at frame \(i)")
        }
        for _ in 0..<2 {
            try check(d.retry() && equal(d.pose,frames[hz]),"Retry marked approach")
            d.release()
            for i in hz..<(4*hz) { d.step(1/Double(hz),gapInput(i*stride)) }
            try check(equal(d.pose,live),"Retry diverged")
        }
        d.clearRetry()
        try check(d.retry() && d.pose.ticks<140 && d.pose.charging==0,"Automatic run-up before charging")
        print("PASS •",hz,"Hz measured Skull Rock Gap, moving retry, exact midair branch and journal isolation")
    }
    static func presentation(_ d:Drive) throws {
        try check(d.reset(),"Reset for presentation")
        var notice = false, maximum = 0.0
        for i in 0..<223 {
            _ = d.step(1.0/60,gapInput(i*2))
            if i==59 { try check(d.markRetry(),"Save film approach") }
            if d.freestyle.hud.notice=="Skull Rock Gap" { notice = true }
        }
        try check(notice && d.beginReplay(),"Capture landing notice")
        d.scrub(to:2.7)
        try check(d.pose.airborne != 0,"Preview the apex")
        d.playReplay(true)
        for _ in 0..<119 { d.replayStep(0.55/60) }
        try check(!d.replay.playing && d.retry() && d.pose.ticks==120,"Resume saved film approach")
        for i in 60..<225 {
            var actions = gapInput(i*2)
            if (134...145).contains(i) { actions.steer = 0.59 }
            if i==141 { actions.jumpPressed = 1 }
            let p = d.step(1.0/60,actions)
            maximum = max(maximum,abs(p.stuntRoll))
        }
        try check(maximum>6 && d.freestyle.hud.landed>0,"Land the airborne barrel roll")
        print("PASS • Cinematic input sequence, saved approach and gesture")
    }
    @MainActor static func terrain(_ d:Drive,store:ParkContent) throws {
        let ground = d.world.ground, fs = d.freestyle
        let atlas = try ParkAtlas(content:store)
        d.explore.installAtlas(atlas)
        let worker = RegionWorker(content:store,script:store.root.appendingPathComponent("region-worker.js"))
        d.explore.prepareTravel = { p in
            do { ground.install(try worker.prepareSync(x:p.x,z:p.y).contact()); return true }
            catch { print(error); return false }
        }
        let ids = [0,3,4,7,10,12,13,14,16,20,21,22]
        var roll = 0.0, flip = 0.0
        var saved: PBPose?
        for id in ids {
            try check(d.explore.visitStop(id),"Missing real arrival at "+atlas.stops[id].name)
            let start = d.explore.position, h = d.pose.heading
            let count = fs.hud.discovered
            let available = fs.cards.filter { card in
                guard let p = card.point else { return false }
                return simd_distance(p,d.explore.absolute)<5
            }
            try check(!available.isEmpty,"No challenge at "+atlas.stops[id].name)
            let seek = available[0].id
            if id==7 {
                try check(d.markRetry(),"Save regional start")
                saved = d.pose
            }
            for trial in 0..<12 {
                if fs.cards.contains(where:{$0.id==seek && $0.unlocked}) { break }
                let q = h + .pi*Double(trial)/6
                try check(d.relocate(start,heading:q),"Reposition at "+seek)
                let steps = [0,20].contains(id) ? 1400 : 460
                for i in 0..<steps {
                    var input = PBInput()
                    input.throttle = 1
                    switch id {
                    case 10:
                        if i>70 { input.jump = 1; input.steer = trial%2==0 ? 1 : -1 }
                    case 4:
                        if i>55 { input.steer = ((i-55)/34)%2==0 ? 0.76 : -0.76 }
                    case 7:
                        input.boost = i%180<120 ? 1:0
                    case 16:
                        input.boost = 1
                    default:
                        let part = i%155
                        input.jump = (8..<65).contains(part) ? 1:0
                        input.boost = [14,22,0].contains(id) ? 1:0
                        if part==86 { input.jumpPressed = 1 }
                        if id==21 && (72...95).contains(part) { input.steer = 0.8 }
                    }
                    let pose = d.step(1.0/60,input)
                    roll = max(roll,abs(pose.stuntRoll)); flip = max(flip,abs(pose.stuntFlip))
                    if i%20==0 && fs.cards.contains(where:{$0.id==seek && $0.unlocked}) {
                        if ![0,20].contains(id) || fs.cards.contains(where:{$0.id=="master" && $0.unlocked}) { break }
                    }
                }
            }
            print("SITE",seek,fs.cards.first(where:{$0.id==seek})!.best,"awards",fs.hud.discovered-count)
        }
        try check(roll>6 && flip>6,"Aerial rotations were not completed")
        let missing = fs.cards.filter{!$0.unlocked}.map(\.id)
        try check(missing.isEmpty,"Unreached challenges "+missing.joined(separator:", "))
        guard let saved else { throw ParkContentError.invalid("No saved run-up") }
        try check(d.retry() && equal(d.pose,saved) && ground.ready(d.explore.position,margin:1),
                  "Reinstall a remote approach after moving to another district")
        print("PASS • All 20 stamps earned by live controls on real park terrain, both rotations and distant retry")
    }
    @MainActor static func run() throws {
        let store = ParkContent(root:URL(fileURLWithPath:CommandLine.arguments[1]))
        let ground = try SkullRockGround(content:store,code:"SKUL")
        let suite = "org.parkbound.tests.freestyle." + UUID().uuidString
        guard let defaults = UserDefaults(suiteName:suite) else { throw ParkContentError.invalid("No test defaults") }
        defer { defaults.removePersistentDomain(forName:suite) }
        let d = try Drive(ground:ground,defaults:defaults)
        try presentation(Drive(ground:ground,defaults:nil))
        let scores = try [30,60,120].map { try rewards(Drive(ground:ground,defaults:nil),$0) }
        try check(Set(scores).count==1,"Same jump produced different scores across display rates")
        for hz in [30,60,120] { try gap(d,hz) }
        try check(!Freestyle.crossedGap(from:[10335.5,1791.5],to:[10344.3,1797.4],height:0,peak:3,blocked:0) &&
                  !Freestyle.crossedGap(from:[10344.3,1797.4],to:[10335.5,1791.5],height:2,peak:3,blocked:0),
                  "Rejected a flat or reversed crossing")
        try check(d.reset(),"Reset before ordinary jump")
        var jump = PBInput(); jump.jumpPressed = 1
        d.step(1.0/60,jump)
        for _ in 0..<58 { d.step(1.0/60,PBInput()) }
        try check(d.freestyle.hud.score>0 && d.bank() && !d.bank(),"Explicit bank must pay once")
        let best = d.freestyle.hud.best
        try check(best>0 && Freestyle(park:"JUMB",defaults:defaults).hud.best==best &&
                  Freestyle(park:"YOSE",defaults:defaults).hud.best==0,"Shared Joshua passport and separate parks")
        for _ in 0..<2000 { d.step(1.0/60,PBInput()) }
        try check(d.replay.duration>=29.98 && d.replay.duration<=30 && d.beginReplay(),"30-second bound")
        d.scrub(to:-1); let first = d.pose.ticks
        d.scrub(to:100)
        try check(d.pose.ticks-first==3600,"Exact 30 s wheel clock")
        d.cancelReplay()
        d.freestyle.enabled = false
        try check(!Freestyle(park:"JOTR",defaults:defaults).enabled,"Persist the preference")
        d.step(1.0/60,jump)
        try check(!d.beginReplay() && !d.replay.canRetry && !d.freestyle.hud.active,"Quiet mode")
        d.freestyle.enabled = true
        print("PASS • bank once, persistent park records, opt out, 30-second history and bounded gap")
        try terrain(d,store:store)
    }
    @MainActor static func main() {
        do { try run() }
        catch { print("FAIL",error); exit(1) }
    }
}
