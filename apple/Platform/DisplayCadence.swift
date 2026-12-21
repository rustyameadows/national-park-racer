/// Choose a stable refresh divisor for native Metal windows. This only
/// schedules presentation. Simulation and controls still use elapsed time.
struct DisplayCadence {
    private(set) var rate:Int
    private let supportsForty:Bool
    private var costs=[Double]()
    private var fastWindows=0
    private var nextRate=0

    init(pixels:Int,maximumRefresh:Int) {
        supportsForty=maximumRefresh>=120 && maximumRefresh.isMultiple(of:40)
        // Start large surfaces conservatively until the first GPU samples.
        rate=pixels>=5_000_000 ? 30:60
        costs.reserveCapacity(30)
    }

    /// GPU times in milliseconds. Ignore first-frame allocation outliers.
    /// A busy view can step down after half a second at 60 Hz. Only speed
    /// up after two full windows with headroom to prevent oscillation.
    mutating func observe(_ ms:Double) -> Int? {
        guard ms.isFinite && ms>0 else { return nil }
        costs.append(ms)
        guard costs.count==30 else { return nil }
        costs.sort()
        let typical=costs[15], busy=costs[22]
        costs.removeAll(keepingCapacity:true)
        let choice:Int
        if typical>25 {
            choice=30
        } else if rate==60 && typical>17.2 {
            choice=supportsForty && busy<24 ? 40:30
        } else if busy<14.0 {
            choice=60
        } else if rate==30 && supportsForty && busy<21 {
            choice=40
        } else {
            choice=rate
        }
        if choice != nextRate { nextRate=choice; fastWindows=0 }
        guard choice != rate else { fastWindows=0; return nil }
        if choice>rate {
            fastWindows+=1
            guard fastWindows>=2 else { return nil }
        }
        fastWindows=0
        rate=choice
        return choice
    }
}
