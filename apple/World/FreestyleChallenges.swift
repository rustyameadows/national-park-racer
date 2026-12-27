import Foundation
import simd

extension Freestyle {
    struct Goal {
        let id, title, hint, detail: String
        let point: Point?
        let radius: Double
        let move:Move?
        init(_ id:String,_ title:String,_ hint:String,_ detail:String,_ point:Point? = nil,_ radius:Double = 0,move:Move? = nil) {
            self.id = id; self.title = title; self.hint = hint; self.detail = detail
            self.point = point; self.radius = radius; self.move=move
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

extension Freestyle {
    enum Move {
        case salute, longJump, boostJump, roll, flip, air, double, combo, drift, sprint, shifts, slalom
        var instructions:String {
            switch self {
            case .salute: "Tap jump again in the air. Land the salute."
            case .longJump: "Land at least 10 m from takeoff in one jump."
            case .boostJump: "Take off under boost and land inside the area."
            case .roll: "Steer as you tap jump again in the air. Land a full barrel roll."
            case .flip: "Boost into a charged jump. Tap jump again early without steering and land a backflip."
            case .air: "Stay airborne for at least 0.7 seconds, then land."
            case .double: "Land two jumps in one combo."
            case .combo: "Land a jump with at least 1,500 points in the combo."
            case .drift: "At speed, hold jump and steer to slide for 4 m."
            case .sprint: "Boost for 25 m above 18 mph in one run."
            case .shifts: "Link two 15 m boost runs. Release boost briefly in between."
            case .slalom: "At speed, weave left, right and left again over at least 8 m."
            }
        }
    }
    // One challenge per arrival, in the same order as the district atlas.
    // These points are in survey metres even when a race uses a scaled road.
    private static func stamp(_ id:String,_ title:String,_ hint:String,_ move:Move,
                              _ point:Point,_ radius:Double=85) -> Goal {
        Goal(id,title,hint,move.instructions,point,radius,move:move)
    }
    static let amboyGoals:[Goal] = [
        stamp("north-rim","Crater Salute","Look over the bowl from the North Rim.",.salute,[-16,-358],60),
        stamp("sixty-six","Get Your Kicks","Find the long stretch of Route 66.",.shifts,[1965.5,-1800.7],142),
        stamp("cinder-road","Cinder Sprint","Follow Crater Road toward the trailhead.",.sprint,[1400.4,-1948.5]),
        stamp("cone-trail","Trailhead Lift","Start on the apron at the trailhead.",.boostJump,[819.7,-1589.5],65),
        stamp("cone-view","Overlook Air","Line up at Crater Overlook.",.air,[841,-1498],61),
        stamp("basalt","Basalt Drift","Try the gap through Basalt Narrows.",.drift,[449,-889]),
        stamp("breach","Through the Breach","Look for the opening on the west wall.",.longJump,[-263,-289]),
        stamp("caldera","Bowl Double","Find room for two landings on the crater floor.",.double,[-41,-256],77),
        stamp("south-rim","Rim Roll","Climb to the South Rim above the pale bowl.",.roll,[-47,-120],74),
        stamp("motel","Neon Slalom","Look for open ground in Amboy.",.slalom,[4156.3,-1778]),
        stamp("rail","Railway Combo","Start near the rail crossing.",.combo,[3468.5,-1451.7]),
        stamp("southern-flow","Lava Flip","Head out to the Southern Flow.",.flip,[-4068,6142],98)
    ]
    static let kelsoGoals:[Goal] = [
        stamp("high-crest","Crest Rider","Take off near the High Crest.",.air,[102.5,917.5]),
        stamp("kelbaker","Kelbaker Sprint","Start at the junction on Kelbaker Road.",.sprint,[6425.2,1090.8]),
        stamp("fan-bend","Fan Drift","Carry speed into Fan Bend.",.drift,[2645.8,1880]),
        stamp("dune-trail","Dunes Salute","Wave on landing near the Dunes Trailhead.",.salute,[1870.1,2116.7]),
        stamp("ripples","Ripple Double","Follow the wind lines across Ripple Field.",.double,[1116,1610],113),
        stamp("saddle","Saddle Roll","Drop from the saddle between the crests.",.roll,[254,793],59),
        stamp("east-crest","East Crest Lift","Take the high line on the East Crest.",.boostJump,[294,745],58),
        stamp("clearing","Sand Slalom","Weave across the Western Clearing.",.slalom,[272,2599]),
        stamp("east-dunes","Long Shadow","Try a long takeoff on the Eastern Dunes.",.longJump,[3016,-144]),
        stamp("north-dunes","Wind Rider","Find the Northeast Dunes beyond the main ridge.",.combo,[5842,-3994]),
        stamp("west-dunes","Sundown Flip","Look for a smooth landing in the Western Dunes.",.flip,[-5552,-3287])
    ]
    static let artistsGoals:[Goal] = [
        stamp("palette","Painted Salute","Face the mineral bands at Artists Palette.",.salute,[1698,-285]),
        stamp("south-fan","Fan Speed","Follow the start of Artists Drive.",.shifts,[-742.6,3443.3],138),
        stamp("first-hill","First Flight","Pick a line over First Hill.",.longJump,[1355.9,3192.8]),
        stamp("high-cut","Canyon Air","Find space between the walls at High Cut.",.air,[2539.8,1280.3]),
        stamp("palette-spur","Spur Combo","Start near the Palette Spur turnoff.",.combo,[1497,-301.4]),
        stamp("hairpin","Hairpin Slide","Enter the hairpin at speed.",.drift,[286.6,-1130.5]),
        stamp("esses","Through the Esses","Find a winding line in the Esses.",.slalom,[-190.8,-2440.4]),
        stamp("salt-flat","Salt Flat Sprint","Look for the first view of the salt flat.",.sprint,[-1275.6,-2473.5]),
        stamp("desolation","Canyon Roll","Take off near Desolation Canyon.",.roll,[-2230.3,-3943.1]),
        stamp("sea-level","Below Sea Level","Find the low point on the valley floor.",.boostJump,[-3222,2750])
    ]
    static let skylineGoals:[Goal] = [
        stamp("marys","Over the Gap","Find your line on the climb at Marys Rock.",.roll,[243.249,-2410.064]),
        stamp("portal","Daylight","Start on the open ledge at Tunnel Overlook.",.salute,[974.892,-1527.03]),
        stamp("buck","Hollow Air","Look for the drop on the Buck Hollow side.",.air,[1320.106,-899.194]),
        stamp("hazel","Granite Lift","Return to the road at Hazel Mountain.",.boostJump,[1135.143,-605.356]),
        stamp("pinnacles","High Five","Set up beside the long wall at Pinnacles.",.flip,[62.715,1720.98]),
        stamp("saddle","Over the Saddle","Follow the Skyline link toward the second climb.",.shifts,[-491.178,1686.265],125),
        stamp("high-crest","Skyline Sprint","Open up on the High crest run.",.sprint,[-3551.93,3985.583]),
        stamp("rag","Two Ridges","Find a line beside the Thorofare view.",.double,[-3033.583,5683.44]),
        stamp("skyland","Skyland Switch","Take the sweeping return at Skyland.",.slalom,[-5093.308,7129.115])
    ]
    static let otterGoals:[Goal] = [
        stamp("meadow","Meadow Roll","Start by the west shore of Abbott Lake.",.roll,[-156.408,-19.051]),
        stamp("summit","Peak Salute","Visit the Sharp Top view above the water.",.salute,[-30.034,-222.73],62),
        stamp("plaza","Plaza Air","Find a little space in front of the lodge.",.air,[45.955,-93.101],60),
        stamp("dam","Long Way Across","Take the gravel track along the dam.",.longJump,[229.291,179.592]),
        stamp("fallingwater","Down the Parkway","Start on the Fallingwater descent.",.shifts,[2157.984,-2880.347],130),
        stamp("entrance","Lodge Lift","Look for the turnoff at Lodge entry.",.boostJump,[-41.598,-269.823],62),
        stamp("farm","Farmyard Flip","Head toward the Johnson Farm underpass.",.flip,[36.802,-615.901]),
        stamp("reverse-view","Looking Down","Find the summit trail high above the lake.",.salute,[22.185,1416.314],70)
    ]
    static let linnGoals:[Goal] = [
        stamp("linn","Along the Contour","Take the southbound road toward Linn Cove.",.roll,[1139.879,24.603]),
        stamp("pilot","Pilot Run","Follow the approach from Pilot Ridge.",.sprint,[2797.278,-273.806]),
        stamp("rough","Rough Air","Look for the path at Rough Ridge.",.air,[1215.236,-135.355]),
        stamp("back","Second Look","Head down the trail at Looking back.",.salute,[1031.081,-8.234]),
        stamp("south","Southern Swing","Head back toward the piers at South approach.",.slalom,[-400.06,718.296]),
        stamp("below","Low Clearance","Stay on the lower path Below the deck.",.boostJump,[-270.515,469.667]),
        stamp("beacon","Beacon Combo","Find an open line at Beacon Heights.",.combo,[-1740.736,1421.782])
    ]
    static let smokiesGoals:[Goal] = [
        stamp("sugar","Sweet Start","Follow the trail out of Sugarlands.",.salute,[490.054,41.956]),
        stamp("creek","Creek Roll","Set up on the Fighting Creek loop.",.roll,[158.429,-113.736],63),
        stamp("porch","Front Porch","Find the bend by John Ownby Cabin.",.air,[-262.232,133.862]),
        stamp("cataract","Forest Fork","Head up the Cataract Falls branch.",.boostJump,[225.914,-142.465],66),
        stamp("falls","Signpost Salute","Start at the sign by Falls junction.",.salute,[345.437,-383.964]),
        stamp("roaring","Ravine Rush","Set off down Roaring Fork.",.shifts,[5624.023,1002.208],145),
        stamp("first-look","Over the Trees","Try a takeoff at First overlook.",.longJump,[6040.142,880.08]),
        stamp("marker","Third Time Lucky","Use the bend at Third marker.",.drift,[6524.211,484.77]),
        stamp("gap","Trillium Flip","Find the first clearing on Trillium Gap.",.flip,[7215.174,799.278]),
        stamp("mist","In the Spray","Follow the shelf by Grotto Falls.",.salute,[8371.523,1534.451]),
        stamp("cades","Valley Glide","Start at the entrance to Cades Cove.",.air,[-21210.77,8231.392]),
        stamp("shelter","Shelter Slalom","Take the road from Orientation shelter.",.slalom,[-21483.691,8227.104]),
        stamp("oliver","Cabin Double","Look for the short lane at John Oliver access.",.double,[-23065.134,8147.577]),
        stamp("mill","Waterwheel","Go for a spin beside Cable Mill.",.roll,[-27583.014,10436.398])
    ]
    static let akakGoals:[Goal] = [
        stamp("akak-spray","Gorge Salute","Find the opening above Kolekole Stream.",.salute,[-552.359,159.328],38),
        stamp("akak-veil","Between the Leaves","Jump down the deck from Kahūnā Falls toward the fern path.",.air,[-429.75,41.202],38),
        stamp("akak-fern","Fern Roll","Start just before the timber span at Fern bridge.",.roll,[-440.666,73.628],42),
        stamp("akak-plunge","Balcony Return","Turn back east along the balcony at The plunge pool and land on the main path.",.roll,[-609.881,204.249],31),
        stamp("akak-ginger","Red Ginger","Use the curve before the last stream at Ginger bend.",.drift,[-539.763,255.445],39),
        stamp("akak-town","Uphill Start","Leave Honomū on the approach to the falls.",.shifts,[3704.845,-1321.527],110),
        stamp("akak-fields","Pasture Flip","Take the uphill line through Field bends.",.flip,[722.925,679.275],64),
        stamp("akak-crown","Last Rise","Make a run at the park entrance.",.flip,[-387.241,227.555],57),
        stamp("akak-two","Canopy Double","Return to the start of the Two falls drive.",.double,[-398.49,181.169],55),
        stamp("akak-climb","Coast to Forest","Begin the long climb out of Honomū.",.sprint,[3732.713,-1352.95],76),
        stamp("akak-return","Down to Honomū","Head back down from the park entrance.",.longJump,[-371.735,283.965],64)
    ]
    static let hiloGoals:[Goal] = [
        stamp("hilo-pond","Still Water","Find the low crossing over Waihonu Pond.",.salute,[172.286,-6.959],34),
        stamp("hilo-wall","Seawall Slide","Follow the seawall past the open bay.",.drift,[101.142,-12.744],51),
        stamp("hilo-lawn","Across the Lawn","Start on the path into Liliʻuokalani Gardens.",.roll,[96.234,45.937],45),
        stamp("hilo-stone","Lantern Light","Follow the path northwest past Stone lanterns.",.air,[289.432,-68.845],48),
        stamp("hilo-landing","Island Bound","Weave on the approach to the Mokuʻola bridge.",.slalom,[293.772,-230.044],34),
        stamp("hilo-palm","Back to Shore","Turn south at Mokuʻola and take the island path back toward the bridge.",.salute,[214.075,-372.707],49),
        stamp("hilo-banyan","Under the Roots","Leave the gardens under the canopy on Banyan Drive.",.flip,[345.477,-51.074],61),
        stamp("hilo-point","Waterfront Run","Take the long way round the Waiākea Peninsula.",.shifts,[555.989,-232.756],110),
        stamp("hilo-ice","Ice Pond Drift","Set up for the turn inland at Ice Pond.",.drift,[777.933,127.846],53),
        stamp("hilo-garden","Garden Circuit","Begin a loop around the gardens by the water.",.combo,[55.32,174.264],57),
        stamp("hilo-bayside","Bayside Sprint","Pick up speed on the Peninsula drive.",.sprint,[362.236,-101.989],69),
        stamp("hilo-walk","Stepping Stones","Find the start of Garden walk beside the lawn.",.double,[81.184,39.833],54),
        stamp("hilo-cross","Across the Bay","Start the narrow crossing to Mokuʻola.",.longJump,[294.857,-264.006],61)
    ]
    static let havoGoals:[Goal] = [
        stamp("havo-iki","Lava Lake","Frame the crater from Kīlauea Iki Overlook.",.salute,[-4518.116,-7455.691],42),
        stamp("havo-crest","High Road","Turn northeast at Uēkahuna and roll down Crater Rim Trail.",.roll,[-9086.347,-8096.232],54),
        stamp("havo-view","Double Rim","From Kīlauea Overlook, jump northeast along Crater Rim Trail.",.air,[-8826.711,-8279.852],54),
        stamp("havo-steam","Vapour Trail","Find the grass around Steam Vents.",.boostJump,[-7112.964,-9128.097],58),
        stamp("havo-ledge","Rim Retreat","Turn north at Wahinekapu and head back toward Steam Vents.",.salute,[-7034.296,-8983.211],47),
        stamp("havo-flow","Floor It","Make a run along the pale trail on the crater floor.",.sprint,[-5346.837,-7208.979],80),
        stamp("havo-tree","Fern Turn","Find the switchbacks up into the forest.",.air,[-4314.79,-6887.61],40),
        stamp("havo-ash","Above the Ash","Look over the cinders at Puʻupuaʻi.",.roll,[-5200.3,-6828.817],52),
        stamp("havo-dust","Cinder Lift","Take the north path at Devastation Trail.",.longJump,[-5586.58,-6414.985],57),
        stamp("havo-sea","Chain Reaction","Leave the forest junction on the road to the sea.",.combo,[-5596.516,-6185.353],83),
        stamp("havo-rim","Rim Runner","Find the high end of Crater Rim Drive.",.shifts,[-9385.04,-7937.386],117),
        stamp("havo-loop","Into Iki","Find the start of the Kīlauea Iki loop.",.roll,[-5849.722,-7400.809],54),
        stamp("havo-walk","Cinder Steps","Enter the cinder walk from the access road.",.double,[-5587.346,-6366.048],63),
        stamp("havo-through","First Bend","Follow the start of Summit to sea.",.slalom,[-9377.632,-7949.225],92),
        stamp("havo-ledge-line","Rim Hop","Jump into Crater Rim Trail from the western end.",.boostJump,[-9305.868,-7954.914],46)
    ]
    static let cocrGoals:[Goal] = [
        stamp("cocr-deck","Open Ocean","Look out from the deck at Kealakomo.",.salute,[3821.802,3672.409],48),
        stamp("cocr-pit","Pit Stop","Find the turnaround at Puhimau Crater.",.roll,[-5219.003,-4765.494],46),
        stamp("cocr-seam","Black Seam","Leave the upper turnout for the forest edge.",.air,[-2778.469,-2403.585],56),
        stamp("cocr-ulu","Across the Flow","Take the side road to Maunaulu.",.double,[-1971.174,-1783.325],68),
        stamp("cocr-high","Second Wind","Start above Kealakomo on the high shelf.",.shifts,[3171.096,3690.186],125),
        stamp("cocr-pali","Over the Pali","Find the long downhill arc at Hōlei Pali.",.flip,[7250.323,3949.749],75),
        stamp("cocr-low","Hairpin Slide","Hold your line around the low switchback.",.drift,[4557.994,5431.32],64),
        stamp("cocr-wall","Facing the Pali","Look uphill across the plain on the inland side.",.boostJump,[7369.796,6963.316],61),
        stamp("cocr-wave","Wave Break","Keep to the coast above the Pacific surf.",.combo,[8964.566,7151.065],68),
        stamp("cocr-bluff","Last Bluff","Face the water at the end of the road.",.salute,[10538.134,6167.697],44),
        stamp("cocr-crater","Crater Weave","Pick up the road down through the craters.",.slalom,[-5596.946,-6193.341],75),
        stamp("cocr-run","Downhill Run","Start the Pali descent before the first big turn.",.sprint,[3211.265,3682.735],79),
        stamp("cocr-surf","Long Wave","Set up on the low road at Lava and surf.",.longJump,[7205.155,6849.776],61),
        stamp("cocr-home","Up from the Sea","Leave the turnaround on the way back to the rim.",.roll,[10557.478,6159.525],55)
    ]
    static func goals(for park:String) -> [Goal] {
        switch park {
        case "VOGS": utahGoals
        case "AMBO": amboyGoals
        case "KELS": kelsoGoals
        case "ARTD": artistsGoals
        case "SHEN": skylineGoals
        case "ABBT": otterGoals
        case "LINN": linnGoals
        case "SMKY": smokiesGoals
        case "AKAK": akakGoals
        case "HILO": hiloGoals
        case "HAVO": havoGoals
        case "COCR": cocrGoals
        case "JOTR","SKUL","JUMB": goals
        default: []
        }
    }
}
