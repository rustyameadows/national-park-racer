// Replay the same controller actions in the 60 Hz physics suite and the
// Metal camera checks. No synthetic scores, collectibles or pose changes.
enum StampVerification {
    static func input(_ move:Freestyle.Move,frame i:Int) -> PBInput {
        var input=PBInput()
        input.throttle=1
        switch move {
        case .sprint: input.boost=1
        case .shifts: input.boost=i%156<110 ? 1:0
        case .slalom:
            if i>60 { input.steer=(i/29)%2==0 ? 0.72:-0.72 }
        case .drift:
            if i>48 { input.jump=1; input.steer=0.95 }
        default:
            let part=i%195
            input.jump=(9..<67).contains(part) ? 1:0
            if [.longJump,.boostJump,.flip,.combo].contains(move) { input.boost=1 }
            if [.flip,.roll,.salute,.combo].contains(move) && part==80 { input.jumpPressed=1 }
            if move == .roll && (72...91).contains(part) { input.steer=0.8 }
        }
        return input
    }
}
