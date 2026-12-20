import Foundation
import simd

extension Freestyle {
    struct Goal {
        let id, title, hint, detail: String
        let point: Point?
        let radius: Double
        init(_ id:String,_ title:String,_ hint:String,_ detail:String,_ point:Point? = nil,_ radius:Double = 0) {
            self.id = id; self.title = title; self.hint = hint; self.detail = detail
            self.point = point; self.radius = radius
        }
        func contains(_ p:Point) -> Bool { point.map { simd_distance_squared($0,p) <= radius*radius } ?? true }
    }
    // In VOGS stop order. The keys and east/south points are checked against
    // the staged itineraries so a passport pin always leads to its arrival.
    static let utahGoals: [Goal] = [
        Goal("switchbacks","Dugway Drift","Find the lower switchbacks on Moki Dugway.",
             "Hold jump and steer at speed to drift for 4 m.",[208.5,377.1],105),
        Goal("gods","Red Dirt Flyer","Start at the west end of Valley of the Gods Road.",
             "Charge a jump and fly at least 10 m before touching down.",[653.9,1273.7],140),
        Goal("muley","Muley Point Salute","Head inland from the San Juan River overlook.",
             "Tap jump a second time in the air and land your salute.",[-4697.9,4782.3],110),
        Goal("castle","Castle Double","Take the northern bend near Castle Butte.",
             "Land two jumps in one combo.",[7655.1,-3509.6],145),
        Goal("rooster","Rooster Roll","Try the road south from Rooster Butte.",
             "Steer and tap jump early in flight to land a full barrel roll.",[11327.2,-1357.2],110),
        Goal("sailors","Seven Sailors","Leave Valley East on the dirt road.",
             "Land after at least 0.7 seconds in the air.",[11157,4397.8],44),
        Goal("cedars","Mesa Sprint","Head south across Cedar Mesa.",
             "Cover 25 m in one boost run above 8 m/s.",[1728.9,-4475.7],150),
        Goal("dugway","Rim Combo","Start where the pavement ends at Dugway Summit.",
             "Land a jump with at least 1,500 points in your combo.",[-287.2,-231.7],125),
        Goal("ascent","Moki Lift","Face uphill at the Moki Ascent start.",
             "Take off under boost and land on the climb.",[123.2,665.3],105),
        Goal("highways","Double Shift","Follow the pavement from Southern Loop.",
             "Link two 15 m boost runs in one combo. Release boost between runs.",[11167.6,4440.7],150)
    ]
    // Locations use the existing JOTR atlas's absolute east/south coordinates.
    // Entry pads stay invisible. A site may be approached from either local
    // origin, on any surface, without visiting a marker or launching a guide.
    static let jumbo = Goal("jumbo","Jumbo Rocks Rollercoaster","Try the campground's rolling granite.",
                            "Link five jumps in one combo at Jumbo Rocks.",[9799,2427.3],305)
    static let cholla = Goal("cholla","Cholla Slalom","Look for a winding line near the cactus garden.",
                             "Weave left, right and left again at speed over at least 8 m.",[22501.5,9716.5],210)
    static let goals: [Goal] = [
        Goal("first","First Flight","Let all four tires leave the ground.","Land your first jump or an unexpected bit of airtime."),
        Goal("silk","Silk Road","Keep the kart straight as you touch down.","Land softly after flying at least 2 m."),
        Goal("crest","Off the Lip","Look for a natural drop.","Carry speed over a crest and land without pressing jump."),
        Goal("gap","Skull Rock Gap","At Skull Rock, head straight from the trailhead toward the granite.",
             "Launch from the sandy lip and land on the high granite shelf at least 8 m away.",[10335.5,1791.5],18),
        jumbo,
        Goal("valley","Hidden Valley Hero","Build a line near the ranger station.",
             "Reach 25,000 in one combo in Hidden Valley.",[225.83,178.75],550),
        Goal("keys","Keys View Descent","Use the road below the overlook.",
             "Hold a charged drift downhill for at least two thirds of a second.",[-1398.75,9804.55],1200),
        cholla,
        Goal("basin","Pinto Express","Try the open desert of Pinto Basin.",
             "Link two distinct 15 m boost runs in one combo.",[29922.4,11746.4],650),
        Goal("arch","Hang Time","Seek out the Twin Tanks trailhead.",
             "Land a full second of airtime near Arch Rock.",[13740.29,2685.8],420),
        Goal("heart","Heartfelt","Head toward the spur from Arch Rock.",
             "Sign off a jump with a midair salute near Heart Rock.",[14357.2,2961.1],170),
        Goal("west","Westward Bound","Use the broad approach at the West Entrance.",
             "Land a clean jump spanning at least 16 m.",[-8766.88,-8693.56],380),
        Goal("south","High Desert Flyer","Follow the road in from the South Entrance.",
             "Carry one boost for 40 m above 8 m/s.",[34589.69,37275.65],390),
        Goal("cove","Cove Double","Find a line near the Indian Cove group camp.",
             "Link two jumps for 3,000 points in one combo.",[1303.7,-9147.6],330),
        Goal("belle","Belle Barrel","Try the granite loop at Belle.",
             "Steer and tap jump again early in a high leap to land a barrel roll.",[13929.5,1291.46],260),
        Goal("tank","White Tank Inversion","Look along White Tank’s sandy lane.",
             "Boost, fully charge a jump, then tap jump again in flight to land a backflip.",[14344.35,3245.41],245),
        Goal("needle","Thread the Needle","Find a rock you can skim.","Pass within a kart width of a raised obstacle above 5 m/s."),
        Goal("triple","Three Ignitions","Time a boost for every takeoff.","Link three boosted jumps in one combo."),
        Goal("variety","Show Your Range","Mix moves on the ground and in the air.","Link three different skills in one combo."),
        Goal("master","Desert Legend","Save your best line for last.","Reach 50,000 points before banking a combo.")
    ]

    /// Sampled directly at 120 Hz from the actual Skull Rock arrival, steering
    /// neutral and full throttle. Release a full charge at 2.10 s. Tire support
    /// then rises 2.45 m over the terrain bed. Two bounded arcs prevent a jump
    /// elsewhere in this district or in the reverse direction from qualifying.
    static func crossedGap(from a:Point,to b:Point,height:Double,peak:Double,blocked:Double) -> Bool {
        simd_distance_squared(a,[10335.5,1791.5]) <= 2.3*2.3 &&
        simd_distance_squared(b,[10344.3,1797.4]) <= 2.1*2.1 &&
        simd_distance_squared(a,b)>=64 && height>=1.35 && peak>=1.8 && blocked<0.12
    }
}
