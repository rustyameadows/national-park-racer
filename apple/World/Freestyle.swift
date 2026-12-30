import Foundation
import simd

/// All distances are park metres. These values are independent of the C++
/// bridge so World remains usable by the content tools and offline tests.
struct FreestyleHUD: Equatable, Sendable {
    var score = 0, multiplier = 1, jumps = 0, banked = 0, best = 0, landed = 0, discovered = 0
    var label = "", notice = ""
    var noticeID: String?
    var extraStamps = 0, offRoadBonus = 0
    var bankNotice = "", bankLeft = 0.0, newBest = false
    var timeLeft = 0.0, noticeLeft = 0.0, airTime = 0.0, airDistance = 0.0, landingLeft = 0.0
    var airborne = false, canBank = false, active = false
    var showingFeedback:Bool {
        active && (score>0 || (airborne && airTime>0.14) || (noticeLeft>0 && !notice.isEmpty) || bankLeft>0)
    }
}

struct FreestyleReplay: Equatable, Sendable {
    var duration = 0.0, cursor = 0.0
    var active = false, playing = false, canRetry = false, hasMark = false
}

struct FreestyleCard: Equatable, Identifiable, Sendable {
    let id, title, hint, detail: String
    let best: Int
    var unlocked: Bool { best > 0 }
    let point: SIMD2<Double>?
    let heading: Double?
}

struct FreestyleSample {
    let point: SIMD2<Double>
    let height, aboveBed, speed, steer, heading, side, distance, lift, age, vertical: Double
    let power, landing, gesture: Double
    let airborne, rebounding, boosted, blocked, charging, rolledOff, closePass, onSoil: Bool
}

/// A replay checkpoint contains only the current attempt. Park records live
/// outside this value, so rewinding can never roll back or mint collectibles.
struct FreestyleRun {
    struct Flight {
        let start: SIMD2<Double>
        let heading: Double
        var boost = false, natural = false, salute = false, fromSoil = false
        var peak = 0.0, blocked = 0.0, time = 0.0
        var trick = 0, rotation = 0.0, duration = 0.0
        var distance = 0.0
        var completed: Bool { trick != 0 && rotation >= duration }
        var angle: Double {
            guard duration > 0 else { return 0 }
            let t = min(1,rotation/duration)
            return t*t*(3-2*t)*2*Double.pi
        }
    }
    var flight: Flight?
    var chain = 0, links = 0, jumps = 0, boostedJumps = 0, style = 0
    var landed = 0, banked = 0, localJumps = 0, boostLinks = 0, dirtJumps = 0
    var remaining = 0.0, crash = 0.0, noticeLeft = 0.0
    var label = "", notice = ""
    var noticeID: String?
    var extraStamps = 0
    var bankNotice = "", bankLeft = 0.0, newBest = false
    var landingLeft = 0.0, lastAirTime = 0.0, lastAirDistance = 0.0
    var slide = 0.0, slideStart = 0.0, driftPoints = 0.0
    var boostRun = 0.0, boostReady = true, offBoost = 0.0
    var passCooldown = 0.0, near = false
    var weave = 0, turn = 0, weaveTime = 0.0, turnTime = 0.0
    var streakStart = SIMD2<Double>.zero
    var offRoadBonus: Int { min(3,max(0,dirtJumps-1))*250 }
    var multiplier: Int { min(8,max(1,links)) }
    var points: Int { min(999_999_999,chain * multiplier) }
    var roll: Double { guard let f = flight, abs(f.trick)==1 else { return 0 }; return Double(f.trick)*f.angle }
    var flip: Double { guard let f = flight, f.trick == 2 else { return 0 }; return f.angle }
}

final class Freestyle {
    typealias Point = SIMD2<Double>
    private struct Records: Codable {
        var best = 0
        var stamps: [String:Int] = [:]
    }
    static let window = 4.5
    static let stampDuration = 3.25, bankDuration = 2.25, landingDuration = 0.75
    let park: String
    private let catalogue: [Goal]
    private let terrainGap: TerrainGap?
    private let defaults: UserDefaults?
    private let recordKey: String, enabledKey: String
    private var records = Records()
    private(set) var run = FreestyleRun()
    private(set) var generation = 0
    var enabled: Bool {
        didSet {
            guard enabled != oldValue else { return }
            defaults?.set(enabled,forKey:enabledKey)
            generation += 1
            reset()
        }
    }
    init(park code: String, defaults: UserDefaults?) {
        let name = ["SKUL","JUMB"].contains(code) ? "JOTR" : code
        park = name
        catalogue = Self.goals(for:name)
        terrainGap = Self.terrainGaps[name]
        self.defaults = defaults
        recordKey = "Parkbound.Freestyle.1." + name
        enabledKey = "Parkbound.Freestyle.enabled." + name
        enabled = defaults?.object(forKey:enabledKey) as? Bool ?? !catalogue.isEmpty
        if let data = defaults?.data(forKey:recordKey),
           let saved = try? JSONDecoder().decode(Records.self,from:data),
           (0...999_999_999).contains(saved.best), saved.stamps.count <= 100,
           saved.stamps.values.allSatisfy({ (1...999_999_999).contains($0) }) { records = saved }
    }
    private func save() {
        guard let defaults, let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data,forKey:recordKey)
    }
    func reset() { run = FreestyleRun() }
    func restore(_ state: FreestyleRun) { run = state }
    var hud: FreestyleHUD {
        .init(score:run.points,multiplier:run.multiplier,jumps:run.jumps,banked:run.banked,
              best:records.best,landed:run.landed,discovered:records.stamps.count,
              label:run.label,notice:run.notice,noticeID:run.noticeID,extraStamps:run.extraStamps,
              offRoadBonus:run.landingLeft>0 ? run.offRoadBonus:0,
              bankNotice:run.bankNotice,bankLeft:run.bankLeft,newBest:run.newBest,
              timeLeft:run.remaining,noticeLeft:run.noticeLeft,
              airTime:run.flight?.time ?? run.lastAirTime,airDistance:run.flight?.distance ?? run.lastAirDistance,
              landingLeft:run.landingLeft,
              airborne:run.flight != nil,canBank:enabled && run.flight == nil && run.chain>0,
              active:enabled)
    }
    var cards: [FreestyleCard] {
        catalogue.map { goal in
            FreestyleCard(id:goal.id,title:goal.title,hint:goal.hint,detail:goal.detail,
                          best:records.stamps[goal.id] ?? 0,point:goal.point,heading:goal.heading)
        }
    }
    /// Keep a single headline while awards overlap. A named location leads
    /// a general achievement, with the smaller target winning local ties.
    /// The passport orders general goals from first flight to mastery.
    private func announce(_ index:Int) {
        let goal = catalogue[index]
        run.noticeLeft = Self.stampDuration
        if let id = run.noticeID, let prior = catalogue.firstIndex(where: { $0.id == id }) {
            run.extraStamps += 1
            let previous = catalogue[prior]
            if previous.id==terrainGap?.id { return }
            let currentRadius = previous.point == nil ? .infinity : previous.radius
            let candidateRadius = goal.point == nil ? .infinity : goal.radius
            if goal.id != terrainGap?.id && (currentRadius < candidateRadius || (currentRadius == candidateRadius && prior > index)) { return }
        }
        run.noticeID = goal.id
        run.notice = goal.title
    }
    private func earn(_ title:String, _ value:Int, style:Int = 0) {
        run.chain = min(120_000_000,run.chain+value)
        run.links = min(8,run.links+1)
        run.style |= style
        run.remaining = Self.window
        run.label = title
    }
    private func clearChain() {
        run.chain = 0; run.links = 0; run.jumps = 0; run.localJumps = 0; run.dirtJumps = 0
        run.style = 0; run.boostLinks = 0; run.boostedJumps = 0
        run.remaining = 0; run.label = ""; run.driftPoints = 0
    }
    @discardableResult func bank() -> Bool {
        guard enabled, run.chain>0, run.flight == nil else { return false }
        let score = run.points, record = score > records.best
        run.banked = score
        if record { records.best = score; save() }
        run.bankNotice = (record ? "New best  ·  " : "Banked  ·  ") + score.formatted()
        run.bankLeft = Self.bankDuration
        run.newBest = record
        clearChain()
        return true
    }
    private func award(_ id:String, _ at:Point) {
        guard let index = catalogue.firstIndex(where:{$0.id == id}), catalogue[index].contains(at) else { return }
        let prior = records.stamps[id] ?? 0, score = max(1,run.points)
        guard score > prior else { return }
        records.stamps[id] = score
        if prior == 0 { announce(index) }
        save()
    }
    private var hasLocalMoves:Bool { catalogue.first?.move != nil }
    private func award(_ move:Move,_ point:Point) {
        guard hasLocalMoves,let goal=catalogue.first(where:{ $0.move==move && $0.contains(point) }) else { return }
        award(goal.id,point)
    }
    private func checkCombo(_ p:Point) {
        guard park == "JOTR" else { return }
        if run.points >= 25_000 { award("valley",p) }
        if run.points >= 50_000 { award("master",p) }
        if run.style.nonzeroBitCount >= 3 { award("variety",p) }
    }

    /// Count a physical launch once. A return of the suspension spring is
    /// neither another jump nor an opportunity to replay the landing bonus.
    func step(_ dt:Double, from a:FreestyleSample, to b:FreestyleSample) {
        guard enabled, dt>0, dt.isFinite else { return }
        let metres = max(0,b.distance-a.distance)
        run.noticeLeft = max(0,run.noticeLeft-dt)
        if run.noticeLeft == 0 { run.notice = ""; run.noticeID = nil; run.extraStamps = 0 }
        run.bankLeft = max(0,run.bankLeft-dt)
        if run.bankLeft == 0 { run.bankNotice = ""; run.newBest = false }
        run.landingLeft = max(0,run.landingLeft-dt)
        if run.landingLeft == 0 { run.lastAirTime = 0; run.lastAirDistance = 0 }
        run.passCooldown = max(0,run.passCooldown-dt)
        if b.airborne && !b.rebounding {
            if run.flight == nil {
                run.landingLeft = 0
                run.flight = .init(start:a.point,heading:a.heading,boost:a.boosted || b.boosted,
                                   natural:b.rolledOff,fromSoil:a.onSoil)
                run.label = b.rolledOff ? "Off the lip" : "Airtime"
            }
            guard var f = run.flight else { return }
            f.time = max(f.time+dt,b.age)
            f.peak = max(f.peak,b.lift)
            f.distance = simd_distance(f.start,b.point)
            if b.blocked { f.blocked += dt }
            if b.gesture >= 0 && !f.salute {
                f.salute = true
                // Require enough time above the ground for a complete turn.
                // A late gesture stays a salute, even on a hard landing.
                let t = (b.vertical + sqrt(b.vertical*b.vertical+31.6*max(0,b.lift)))/15.8
                if b.lift > 0.35 && t > 0.64 {
                    if abs(b.steer)>0.18 { f.trick = b.steer>0 ? -1:1 }
                    else if f.boost && b.power>0.55 { f.trick = 2 }
                    if f.trick != 0 { f.duration = min(0.76,t*0.79) }
                }
            }
            if f.trick != 0 {
                f.rotation += dt
                // A rising shelf shortens available airtime. Ease back to
                // wheels-down on approach, never give credit for a cut short spin.
                if b.vertical < 0 && b.lift<0.42 && !f.completed && f.rotation < f.duration*0.62 {
                    f.trick = 0
                }
            }
            if f.salute { run.label = f.trick == 2 ? "Backflip" : (f.trick != 0 ? "Barrel roll":"Salute") }
            run.flight = f
            run.slide = 0; run.driftPoints = 0
            return
        }
        if let flight = run.flight {
            run.flight = nil
            land(flight,at:b)
        }
        guard !b.airborne else { return }
        run.crash = b.blocked ? run.crash+dt : max(0,run.crash-3*dt)
        if run.crash>0.32, run.chain>0, abs(b.speed)<1.2 {
            run.notice = "Line broken"; run.noticeLeft = 1.4
            run.noticeID = nil; run.extraStamps = 0
            clearChain()
        }
        guard !b.blocked else { return }
        onGround(dt,b,metres)
        run.remaining = max(0,run.remaining-dt)
        if run.remaining == 0 && run.chain>0 { bank() }
    }

    private func land(_ f:FreestyleRun.Flight, at b:FreestyleSample) {
        let distance = simd_distance(f.start,b.point)
        guard f.time>=0.125, f.peak>=0.075, distance>0.5 || f.peak>0.35 else {
            run.label = run.chain>0 ? "Combo" : ""; return
        }
        run.landingLeft = Self.landingDuration
        run.lastAirTime = f.time; run.lastAirDistance = distance
        let clean = f.blocked < 0.10 && abs(b.side)<3.4 && (distance<1 || b.speed>1.45)
        let precision = clean && b.landing<0.59 && abs(b.side)<0.85 && distance>2
        let angle = abs(remainder(b.heading-f.heading,2*Double.pi))
        let points = Int(f.time*310+min(40,distance)*34+min(12,f.peak)*92)
        var label = f.natural ? "Off the lip" : (f.boost ? "Boost jump":"Airtime")
        var extra = 0, style = 1
        if f.salute { label = "Salute"; extra += 375; style |= 2 }
        if f.completed { label = f.trick == 2 ? "Backflip":"Barrel roll"; extra += 950; style |= f.trick == 2 ? 8:4 }
        if angle > 0.66 { extra += 230; label += " + carve" }
        if precision { extra += 240 }
        // Link deliberate, clean jumps from open ground to open ground.
        // No prompts for ordinary driving, bumps or suspension rebounds.
        if clean && !f.natural && f.fromSoil && b.onSoil && distance>=6 {
            run.dirtJumps += 1
        } else { run.dirtJumps = 0 }
        extra += run.offRoadBonus
        if precision { label+=" · clean" }
        run.landed += 1; run.jumps += 1
        if f.boost { run.boostedJumps += 1 }
        if !clean && f.blocked>0.22 { extra = 0; label = "Scrape" }
        earn(label,max(80,points+extra),style:style)
        if clean, let gap=terrainGap, gap.crossed(f,at:b.point) { award(gap.id,b.point) }
        if park == "VOGS" {
            if distance >= 10 { award("gods",b.point) }
            if f.salute { award("muley",b.point) }
            if run.jumps >= 2 { award("castle",b.point) }
            if f.completed && abs(f.trick) == 1 { award("rooster",b.point) }
            if f.time >= 0.7 { award("sailors",b.point) }
            if run.points >= 1500 { award("dugway",b.point) }
            if f.boost { award("ascent",b.point) }
            return
        }
        if hasLocalMoves {
            if distance>=10 { award(.longJump,b.point) }
            if f.salute { award(.salute,b.point) }
            if f.boost { award(.boostJump,b.point) }
            if f.completed { award(f.trick == 2 ? .flip:.roll,b.point) }
            if f.time>=0.7 { award(.air,b.point) }
            if run.jumps>=2 { award(.double,b.point) }
            if run.points>=1500 { award(.combo,b.point) }
            return
        }
        award("first",b.point)
        if precision { award("silk",b.point) }
        if f.natural && distance>0.75 { award("crest",b.point) }
        if f.time>=1 { award("arch",b.point) }
        if f.salute { award("heart",b.point) }
        if f.completed { award(f.trick == 2 ? "tank":"belle",b.point) }
        if distance>=16 && clean { award("west",b.point) }
        if run.boostedJumps>=3 { award("triple",b.point) }
        if run.jumps>=2 && run.points>=3000 { award("cove",b.point) }
        if Self.jumbo.contains(b.point) { run.localJumps+=1 } else { run.localJumps = 0 }
        if run.localJumps>=5 { award("jumbo",b.point) }
        checkCombo(b.point)
        if Self.crossedGap(from:f.start,to:b.point,height:b.aboveBed,peak:f.peak,blocked:f.blocked) {
            award("gap",b.point)
        }
    }

    private func onGround(_ dt:Double,_ b:FreestyleSample,_ metres:Double) {
        let speed = abs(b.speed)
        // The kart's charged, steering slide uses the same thresholds as the
        // native grip solver. A press at rest or ordinary steering is not a drift.
        if b.charging && abs(b.steer)>0.57 && b.speed>4 && abs(b.side)>0.30 {
            if run.slide==0 { run.slideStart = b.height }
            run.slide += dt; run.driftPoints += metres
            if run.driftPoints>=4 {
                run.driftPoints -= 4
                earn("Drift",220,style:16)
                if park == "VOGS" { award("switchbacks",b.point) }
                else { award(.drift,b.point) }
                checkCombo(b.point)
            }
            if run.slide>=0.65 && run.slideStart-b.height>0.05 { award("keys",b.point) }
        } else { run.slide = 0; run.driftPoints = 0 }
        if b.boosted {
            run.offBoost = 0
            if b.speed>8 { run.boostRun += metres }
            if run.boostReady && run.boostRun>=15 {
                run.boostReady = false; run.boostLinks+=1
                earn("Boost run",340,style:32)
                if run.boostLinks>=2 {
                    if hasLocalMoves { award(.shifts,b.point) }
                    else { award(park == "VOGS" ? "highways":"basin",b.point) }
                }
                checkCombo(b.point)
            }
            if park == "VOGS" {
                if run.boostRun>=25 { award("cedars",b.point) }
            } else if hasLocalMoves {
                if run.boostRun>=25 { award(.sprint,b.point) }
            } else if run.boostRun>=40 { award("south",b.point) }
        } else {
            run.offBoost += dt
            if run.offBoost>0.32 { run.boostRun = 0; run.boostReady = true }
        }
        if b.closePass && speed>5 && !run.near && run.passCooldown<=0 {
            run.passCooldown = 2.2
            earn("Close pass",350,style:64)
            award("needle",b.point)
            checkCombo(b.point)
        }
        run.near = b.closePass
        run.weaveTime = max(0,run.weaveTime-dt)
        if (run.weaveTime==0 && run.weave>0) || speed<3 {
            run.turn = 0; run.weave = 0; run.turnTime = 0
        }
        let side = b.steer>0.44 ? 1 : (b.steer < -0.44 ? -1:0)
        if speed>4 && side != 0 && side != run.turn {
            run.turnTime += dt
            if run.turnTime>=0.16 {
                if run.weave==0 { run.streakStart = b.point }
                run.weave+=1; run.turn = side; run.weaveTime = 2.4; run.turnTime = 0
                if run.weave>=3 && simd_distance(run.streakStart,b.point)>8 {
                    if hasLocalMoves && catalogue.contains(where:{ $0.move == .slalom && $0.contains(b.point) }) {
                        earn("Slalom",620,style:128)
                        award(.slalom,b.point)
                        run.weave=0
                    } else if park=="JOTR" && Self.cholla.contains(b.point) {
                        earn("Slalom",620,style:128)
                        award("cholla",b.point)
                        run.weave=0
                    }
                }
            }
        } else { run.turnTime = 0 }
    }
}
