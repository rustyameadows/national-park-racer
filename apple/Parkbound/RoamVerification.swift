import Foundation
import simd

/// Shared by the controller/physics tests and the offscreen Metal captures.
/// Keep using the passport, map, input and drive paths a player uses.
enum RoamVerification {
    @MainActor static func start(_ goal:Freestyle.Goal, in drive:Drive) throws {
        let s=drive.explore
        guard let card=drive.freestyle.cards.first(where:{$0.id==goal.id}),
              let point=card.point, let heading=card.heading else {
            throw ParkContentError.invalid("Missing approach for "+goal.id)
        }
        s.openMap()
        s.pinChallenge(point,title:card.title,heading:heading)
        s.mapKey(.accept)
        guard simd_distance(s.absolute,point)<0.01,
              abs(remainder(drive.pose.heading-heading,Double.pi*2))<0.01 else {
            throw ParkContentError.invalid("Map arrival for "+goal.id+" "+s.mapError)
        }
    }

    /// Times in 60 Hz frames, with an actual press and release at each test rate.
    static func sample(_ goal:Freestyle.Goal, gap:Freestyle.TerrainGap, tick:Int,
                       hz:Int=60, release:Int=66) -> KartSample {
        let move:Freestyle.Move
        if let local=goal.move { move=local }
        else {
            switch gap.finish {
            case .roll: move = .roll
            case .flip: move = .flip
            case .salute: move = .salute
            default: move = .longJump
            }
        }
        let frame=tick*60/hz
        let trick=[Freestyle.Move.roll,.flip,.salute].contains(move)
        let secondTap=trick && tick==(release+(move == .salute ? 69:13))*hz/60
        let charge=move != .sprint && (6..<release).contains(frame)
        let steer:Float=move == .roll && (release+5...release+19).contains(frame) ? 0.64:0
        return KartSample(movement:[steer,0],fast:true,slide:charge || secondTap)
    }

    // A single D-pad turn from the ordinary arrival, followed by boost and
    // repeated jumps. Signed frames of steering, and delay before the turn.
    // No pins, relocations, guide or challenge data in these drives.
    private static let departures:[String:(turn:Int,delay:Int)]=[
        "ABBT":(-41,6), "AKAK":(-11,6), "AMBO":(-81,6), "AMPH":(81,6), "ARTD":(81,6),
        "BALD":(-25,6), "BONI":(-41,6), "BOQU":(-31,6), "BURR":(-41,6), "CHIS":(-52,6),
        "COCR":(-3,6), "DECP":(-41,6), "DIAB":(18,6), "EBEY":(31,6), "ELEN":(31,6),
        "GOOS":(-18,6), "GRCA":(52,6), "HAVO":(11,6), "HILO":(65,6), "HOGB":(-18,6),
        "JOTR":(-11,6), "JUMB":(-52,6), "KELS":(18,6), "KICA":(31,6), "LCYN":(-25,6),
        "LEOC":(81,6), "LINN":(41,160), "MEND":(-31,6), "MOKI":(-25,6), "NABR":(-3,6),
        "OLYM":(-3,6), "PSUR":(-31,6), "ROSS":(-31,6), "SEQU":(-11,6), "SHEN":(3,85),
        "SKUL":(-31,6), "SMKY":(31,160), "TIOG":(-31,6), "VALL":(-31,6), "VOGS":(65,6),
        "WACA":(31,6), "WUPA":(-31,6), "YOSE":(-31,6)
    ]

    @MainActor static func depart(_ drive:Drive,visit:VisitCamera,
                                  record:(Int,PBPose,Int)throws->Void={_,_,_ in}) throws -> Double {
        let s=drive.explore,g=s.ground
        guard let plan=departures[g.code],simd_distance(s.position,s.start)<0.02 else {
            throw ParkContentError.invalid("Missing normal arrival for "+g.code)
        }
        let charge=plan.delay+abs(plan.turn)+12
        var controls=KartControls()
        let dt=1.0/60
        var longest=0.0, off=0.0, prior=0.0, links=0, hits=0
        for t in 0..<930 {
            let turning=(plan.delay..<charge-12).contains(t)
            let jump=t>=charge && (t-charge)%205<57
            let sample=KartSample(fast:true,rb:jump,dpadLeft:turning && plan.turn<0,dpadRight:turning && plan.turn>0)
            let input=controls.poll(sample,dt:dt,exploring:true)
            let p=visit.step(dt,input:input,controls:controls)
            guard p.distance.isFinite,p.y.isFinite,visit.sight.eye.y.isFinite else {
                throw ParkContentError.invalid("Lost contact "+g.code)
            }
            if p.blocked != 0 {hits+=1}
            if hits>7 || !g.ready(s.position,margin:4) {break}
            if g.surface(x:p.x,z:p.z,floorY:p.floorY)==0 {
                off+=max(0,p.distance-prior)
                longest=max(longest,off)
            } else { off=0 }
            prior=p.distance
            let current=drive.freestyle.run.dirtJumps
            try record(t,p,current>links ? current:0)
            links=max(links,current)
        }
        guard longest>=40 && links>=1 else {
            throw ParkContentError.invalid("\(g.code) departure • \(Int(longest)) m off road, \(links) clean jumps")
        }
        return longest
    }
}
