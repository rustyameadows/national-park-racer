import simd

func mph(_ kph: Double) -> Int { Int((max(0,kph) / 1.609344).rounded()) }

struct Conditions: Equatable, Sendable {
    var time = 0
    var weather = 0
    var code = "JOTR"
    /// Fraction of the morning at camp. The final pose is the
    /// ordinary golden-hour sun and has the same projected relief.
    var daybreak:Float = 1
    static let times = ["Day","Golden hour","Night"]
    private static let local: [String:(String,Int)] = [
        "SEQU":("Grove mist",4), "KICA":("Sun shower",6), "TIOG":("Pass snow",2),
        "DIAB":("Mountain mist",4), "DECP":("Channel rain",1), "EBEY":("Sea fog",4),
        "GOOS":("Rim wind",9), "VALL":("Dust gusts",3), "MOKI":("High wind",9), "NABR":("Sun shower",6),
        "AMPH":("Snow",2), "HOGB":("High wind",9), "LCYN":("Sun shower",6), "BURR":("Sand gusts",3),
        "BALD":("Grove mist",4), "MEND":("Sea fog",4), "PSUR":("Coast mist",4), "LEOC":("Sun shower",6),
        "WACA":("Pine shower",6), "BONI":("Cinder gusts",9), "WUPA":("Dust gusts",3), "GRCA":("Snow",2),
        "BOQU":("Dust gusts",3), "CHIS":("Mountain shower",6), "ROSS":("Dust gusts",3), "ELEN":("River mist",4),
        "AKAK":("Passing rain",6), "HILO":("Bay shower",6), "HAVO":("Crater mist",4), "COCR":("Trade shower",6),
        "SHEN":("Ridge mist",4), "ABBT":("Lake mist",4), "LINN":("Sun shower",6),
        "SMKY":("Leaf fall",5), "GRSM":("Leaf fall",5), "YOSE":("Sun shower",6), "ACAD":("Sea fog",4),
        "REDW":("Forest mist",4), "ROMO":("Snow",2), "YELL":("Steam",7),
        "MORA":("Snow",2), "OLYM":("Rain",1), "WHSA":("Gypsum drift",8),
        "LAVO":("Lake mist",4), "SUCR":("Cinder gusts",9), "JOTR":("Sand gusts",3), "BRCA":("Snow",2)
    ]
    private var signature: (String,Int) { Self.local[code] ?? ("Sand gusts",3) }
    var title: String { ["Fair","Local · "+signature.0,"Rain","Snow"][weather] }
    var phenomenon: Int { [0,signature.1,1,2][weather] }
    var uniforms: SIMD4<Float> {
        switch phenomenon {
        case 1: [1,0,0,0.47]
        case 2: [0,1,0,0.56]
        case 3,8,9: [0,0,1,0.38]
        case 4: [0.12,0,0,code == "ACAD" ? 1.0 : 0.78]
        case 6: [0.57,0,0,0.12]
        case 7: [0,0,0,0.34]
        default: .zero
        }
    }
    func light(_ original: SIMD3<Float>) -> SIMD3<Float> {
        guard time != 0 else { return original }
        let dir = simd_normalize(SIMD2(original.x,original.z))
        if time==1 && ["GOOS","VALL","MOKI","NABR"].contains(code) {
            // Same azimuth as the two baked relief passes. The San Juan
            // rim clears first (0.6°), then the high treeline (3.1°).
            let a=min(1,max(0,daybreak))
            let rise:Float=0.205*a*(0.09+0.91*a*a)
            return simd_normalize(SIMD3<Float>(0.99489,rise,-0.10099))
        }
        if time==1 && (code=="HOGB" || code=="LCYN" || code=="BURR") {
            // Surveyed azimuth from camp to the north shoulder of Mount Pennell.
            // Use the same direction as the golden-hour relief in exposure.py.
            let a=min(1,max(0,daybreak))
            let rise:Float=0.008+0.197*a*(0.23+0.77*a*a)
            return simd_normalize(SIMD3<Float>(0.99489,rise,-0.10099))
        }
        return time == 1 ? simd_normalize(SIMD3(dir.x,0.205,dir.y))
                         : simd_normalize(SIMD3(-dir.y,0.68,dir.x))
    }
}
