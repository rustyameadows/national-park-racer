import Foundation
import simd

extension Freestyle {
    struct Goal {
        let id, title, hint, detail: String
        let point: Point?
        let radius: Double
        let move:Move?
        let heading:Double?
        init(_ id:String,_ title:String,_ hint:String,_ detail:String,_ point:Point? = nil,_ radius:Double = 0,move:Move? = nil,heading:Double? = nil) {
            self.id = id; self.title = title; self.hint = hint; self.detail = detail
            self.point = point; self.radius = radius; self.move=move; self.heading=heading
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
                              _ point:Point,_ radius:Double=85,heading:Double?=nil) -> Goal {
        Goal(id,title,hint,move.instructions,point,radius,move:move,heading:heading.map { $0 * .pi/180 })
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
    static let boquGoals:[Goal] = [
        stamp("boqu-daybreak","Daybreak","Take the straight east of the village junction.",.sprint,[29703.967,4679.889],102),
        stamp("boqu-white-limestone","White Limestone","Find the bluff facing the canyon mouth.",.salute,[33818.573,4696.328],49),
        stamp("boqu-two-countries","Two Countries","Use the loop above the village.",.air,[33015.778,4495.386],48),
        stamp("boqu-wash-and-roll","Wash and Roll","At the parking loop, line up with the open road.",.roll,[34283.467,3982.388],55),
        stamp("boqu-river-echo","River Echo","Take the low path beside the canyon wall.",.salute,[34748.521,3905.837],39),
        stamp("boqu-ranch-run","Ranch Run","Use the road toward Daniel’s Ranch.",.shifts,[29987.649,5975.554],94),
        stamp("boqu-cottonwood-slide","Cottonwood Slide","Take the broad turn around the campground.",.drift,[30912.18,6353.927],49),
        stamp("boqu-to-the-light","To the Light","Start outside the west entrance to the tunnel.",.boostJump,[28566.546,3920.031],65),
        stamp("boqu-dust-arc","Dust Arc","Stay on the gravel spur at Hot Springs.",.slalom,[26387.278,5385.031],71),
        stamp("boqu-desert-garden","Desert Garden","Reach the end of the road to Dugout Wells.",.double,[13128.274,-3422.514],57),
        stamp("boqu-westbound","Westbound","Start along West Entrance Road.",.longJump,[6149.657,-9732.496],81),
        stamp("boqu-first-ridge","First Ridge","Find the rise at the start of Over the ridge.",.flip,[29554.91,4684.828],70),
        stamp("boqu-village-air","Village Air","Try the long eastbound run before the tunnel.",.air,[27534.785,3948.19],72),
        stamp("boqu-upriver","Upriver","Follow the return above the river valley.",.combo,[29495.578,4624.148],79),
        stamp("boqu-two-canyons","Two Canyons","Leave the east trailhead toward Panther Junction.",.shifts,[34244.719,3935.523],110),
    ]
    static let chisGoals:[Goal] = [
        stamp("chis-green-light","Green Light","Find the first climb up Green Gulch.",.sprint,[633.247,-7118.658],96),
        stamp("chis-up-in-the-oaks","Up in the Oaks","Use the straight through the tree line.",.boostJump,[-591.228,-5308.161],68),
        stamp("chis-turn-one","Turn One","Approach the first hairpin below Panther Pass.",.drift,[-1216.81,-3585.723],61),
        stamp("chis-rock-castle","Rock Castle","Look south from the pass toward Casa Grande.",.salute,[-1469.987,-3593.288],52),
        stamp("chis-summit-sketch","Summit Sketch","Reach the upper switchbacks on Lost Mine.",.salute,[-70.412,-3255.67],45),
        stamp("chis-in-the-bowl","In the Bowl","Keep to the road above the basin.",.slalom,[-1706.752,-3617.315],65),
        stamp("chis-low-gear","Low Gear","Start on the road into the lower basin.",.roll,[-2856.365,-3720.385],62),
        stamp("chis-foot-of-the-trail","Foot of the Trail","Head toward the loop from the basin path.",.air,[-2880.782,-3126.37],53),
        stamp("chis-framed","Framed","Find the western side of the Window View loop.",.salute,[-3119.806,-3175.746],41),
        stamp("chis-long-road-west","Long Road West","Head west from the junction with Basin Road.",.shifts,[1242.213,-10349.828],117),
        stamp("chis-down-to-the-river","Down to the River","Take the east road from Panther Junction.",.flip,[6287.991,-9656.451],72),
        stamp("chis-first-ascent","First Ascent","Start the climb from the foot of the mountains.",.combo,[1248.391,-10262.756],81),
        stamp("chis-back-over","Back Over","Leave the basin toward the pass.",.double,[-2784.915,-3265.027],68),
        stamp("chis-foothill-flight","Foothill Flight","Set up by the turn below the Chisos.",.longJump,[1329.021,-10264.192],88),
        stamp("chis-tunnel-bound","Tunnel Bound","Follow the first sweep of the eastern road.",.roll,[6282.749,-9659.37],81),
    ]
    static let rossGoals:[Goal] = [
        stamp("ross-high-grass","High Grass","Start on the long rise below Sotol Vista.",.shifts,[-10296.674,1860.168],119),
        stamp("ross-distant-notch","Distant Notch","Stand at the west end of the Sotol loop.",.salute,[-10233.673,3140.666],43),
        stamp("ross-tule-turn","Tule Turn","Take the turn facing Tule Mountain.",.drift,[-10251.764,3128.254],46),
        stamp("ross-double-back","Double Back","Find the first part of the downhill S.",.drift,[-11055.968,2778.268],75),
        stamp("ross-into-the-box","Into the Box","Try the far end of the Burro Mesa spur.",.air,[-13202.871,1086.671],65),
        stamp("ross-two-ears","Two Ears","Look southeast from the Mule Ears loop.",.salute,[-15831.153,8558.554],51),
        stamp("ross-pale-rock","Pale Rock","Take the upper trail into Tuff Canyon.",.roll,[-20917.288,10512.07],64),
        stamp("ross-old-store","Old Store","Find the entrance road at Castolon.",.double,[-23460.449,12240.973],62),
        stamp("ross-gravel-weave","Gravel Weave","Follow the winding track toward Oak Springs.",.slalom,[-7757.6,-4427.99],72),
        stamp("ross-blue-distance","Blue Distance","Use the long westbound approach to the scenic drive.",.sprint,[-8539.746,-10160.36],119),
        stamp("ross-old-road","Old Road","Leave the pavement at Maverick Junction.",.boostJump,[-21827.78,-5439.848],83),
        stamp("ross-crest-line","Crest Line","Aim uphill on the approach to Sotol.",.flip,[-10262.519,1969.503],71),
        stamp("ross-out-of-the-hills","Out of the Hills","Start the long descent below the lookout fork.",.longJump,[-9777.486,3064.84],91),
        stamp("ross-tuff-run","Tuff Run","Head down toward Castolon.",.combo,[-20151.486,9993.708],85),
        stamp("ross-west-side","West Side","Start the scenic drive at its north end.",.shifts,[-10965.878,-8698.844],120),
    ]
    static let elenGoals:[Goal] = [
        stamp("elen-floodplain","Floodplain","Take the western road above the bend in the river.",.sprint,[-27113.666,9653.165],117),
        stamp("elen-across-the-wash","Across the Wash","Set up on the approach to the short bridge.",.air,[-27368.629,9398.387],57),
        stamp("elen-field-notes","Field Notes","Look over the old fields from the Dorgan–Sublett path.",.salute,[-29661.706,9967.809],43),
        stamp("elen-landing-strip","Landing Strip","Follow the gravel road to the river.",.drift,[-31656.836,9914.028],52),
        stamp("elen-split-stone","Split Stone","Find the gap from the canyon overlook.",.salute,[-32234.015,8510.751],45),
        stamp("elen-roads-end","Road’s End","Use the trailhead turnaround beneath the cliff.",.double,[-32853.228,8672.876],60),
        stamp("elen-gravel-bar","Gravel Bar","Take the path out to the bank at Terlingua Creek.",.salute,[-32951.783,8838.783],36),
        stamp("elen-green-bend","Green Bend","Circle the cottonwoods by the campground.",.roll,[-24159.425,11936.989],67),
        stamp("elen-maverick-dust","Maverick Dust","Weave on the first gravel stretch north.",.slalom,[-32144.137,7636.332],76),
        stamp("elen-back-to-blacktop","Back to Blacktop","Leave the junction on West Entrance Road.",.longJump,[-21645.824,-5578.89],84),
        stamp("elen-castolon-air","Castolon Air","Follow the first long bend on the river road.",.boostJump,[-23535.72,12162.694],71),
        stamp("elen-along-the-water","Along the Water","Face west from the start of the canyon drive.",.flip,[-23549.307,12175.975],72),
        stamp("elen-washboards","Washboards","Try the first rise on Old Maverick.",.shifts,[-32214.756,8243.07],113),
        stamp("elen-west-loop","West Loop","Find the northern turn onto Ross Maxwell.",.combo,[-10997.866,-8753.516],84),
        stamp("elen-return-ticket","Return Ticket","Head north from the canyon toward the Maverick turn.",.sprint,[-32853.691,8583.146],99),
    ]
    static let wacaGoals:[Goal] = [
        stamp("waca-green-light","Green Light","Build speed on the first straight through the pines.",.sprint,[-1048.91,-2075.458],93),
        stamp("waca-long-shadows","Long Shadows","Drift around the bend at North forest.",.drift,[-947.771,-1796.426],57),
        stamp("waca-reverse-flight","Reverse Flight","Take the lane back toward the gate at Pine hollow.",.flip,[-583.508,-1428.033],66),
        stamp("waca-mesa-line","Mesa Line","Face south on the road at Open shoulder.",.air,[1.325,-669.714],59),
        stamp("waca-sunbreak","Sunbreak","Boost across the clearing between the trees.",.longJump,[89.21,-394.31],83),
        stamp("waca-juniper-twist","Juniper Twist","Roll over the rise at Juniper bend.",.roll,[378.407,451.48],62),
        stamp("waca-last-left","Last Left","Aim just left of the center line at West turn. Weave right as the road opens.",.slalom,[-129.734,1525.266],66),
        stamp("waca-visitor-welcome","Visitor Welcome","Wave from the near side of the visitor loop.",.salute,[-383.014,1756.052],34),
        stamp("waca-turn-and-rise","Turn and Rise","From the patio parking aisle, head back up the loop.",.boostJump,[-378.568,1761.445],39),
        stamp("waca-just-around","Just Around","Use the tight arc by the Rim Trail parking area.",.drift,[-359.042,1762.072],37),
        stamp("waca-back-to-the-trees","Back to the Trees","Roll as you leave the Upper path entrance on the northbound aisle.",.roll,[-365.632,1744.048],51),
        stamp("waca-canopy-run","Canopy Run","Link two boosts at the head of the entrance road.",.shifts,[-1070.766,-2185.163],137),
        stamp("waca-pinecone-pair","Pinecone Pair","Jump twice as you begin The climb back.",.double,[-236.651,1561.838],84),
        stamp("waca-lower-lift","Lower Lift","Go for height at the start of Lower bends.",.combo,[393.259,242.921],93),
        stamp("waca-last-word","Last Word","Build speed as you leave on Shaded return.",.sprint,[-361.639,1749.789],62),
    ]
    static let boniGoals:[Goal] = [
        stamp("boni-volcanic-launch","Volcanic Launch","Ride the first rise on Loop Road.",.boostJump,[-9707.002,11530.39],73),
        stamp("boni-meadow-flight","Meadow Flight","Run east along the road at Bonito Meadow.",.air,[-7903.988,11441.698],65),
        stamp("boni-night-stone","Night Stone","Follow the asphalt east at The dark flow.",.salute,[-5897.431,12346.368],56),
        stamp("boni-lava-lift","Lava Lift","Jump on the short spur before the parking loop.",.air,[-5206.357,12595.509],53),
        stamp("boni-bonito-break","Bonito Break","Carry speed into the aisle beside Bonito path.",.drift,[-5132.891,12627.419],46),
        stamp("boni-broken-edge","Broken Edge","Roll along the return aisle by the Flow edge path.",.roll,[-5115.013,12621.119],49),
        stamp("boni-uphill-kick","Uphill Kick","Boost up Cinder Hills road before the summit bend.",.boostJump,[-2584.227,11577.739],64),
        stamp("boni-cinder-spin","Cinder Spin","Follow the turning circle at Cinder Hills.",.drift,[-2529.988,11649.565],41),
        stamp("boni-cone-to-cone","Cone to Cone","Start left of center and weave right on the descent below the cones.",.slalom,[-1090.268,12019.44],85),
        stamp("boni-red-horizon","Red Horizon","Look southwest and run back toward the volcano from Lenox view.",.longJump,[928.328,10942.975],93),
        stamp("boni-saddle-sprint","Saddle Sprint","Hit a long boost at Forest saddle on the way back.",.sprint,[5562.78,6502.715],109),
        stamp("boni-ash-and-ember","Ash and Ember","Jump twice on the approach to Bonito Meadow.",.double,[-9210.785,11675.41],108),
        stamp("boni-high-gear","High Gear","Link two boosts on the way to Cinder Hills.",.shifts,[-7336.028,11866.492],133),
        stamp("boni-downwind","Downwind","Flip over Loop Road as it bends east.",.flip,[-2276.117,11535.859],82),
        stamp("boni-one-for-the-road","One for the Road","Start the long drive north with a trick combo.",.combo,[-10229.292,11494.386],97),
    ]
    static let wupaGoals:[Goal] = [
        stamp("wupa-grassland-express","Grassland Express","Hold a boost on the pavement at Open grass.",.sprint,[9681.67,-3798.119],111),
        stamp("wupa-on-the-wing","On the Wing","Use the long straight at the top of The descent.",.longJump,[7858.544,3847.838],84),
        stamp("wupa-skyline-roll","Skyline Roll","Follow Loop Road north at Painted horizon.",.roll,[9238.533,-62.271],62),
        stamp("wupa-valley-wind","Valley Wind","Aim left of center as you leave Valley floor and weave right.",.slalom,[10176.761,-2607.609],78),
        stamp("wupa-roadside-turn","Roadside Turn","Slide into the turn on the public visitor loop.",.drift,[8341.294,-4805.68],54),
        stamp("wupa-doney-double","Doney Double","Face northwest along the road at Doney view.",.double,[8210.97,-6504.131],85),
        stamp("wupa-foothold","Foothold","Take off uphill at Foot of the climb.",.boostJump,[6985.303,-7669.636],68),
        stamp("wupa-peak-salute","Peak Salute","Follow the high road southwest toward the peaks.",.salute,[5078.906,-6418.134],63),
        stamp("wupa-juniper-jump","Juniper Jump","Catch air on the pavement by Juniper shelf.",.air,[2395.797,-6342.6],77),
        stamp("wupa-red-hill","Red Hill","Follow the road south at Northern grasslands.",.flip,[-146.944,-7867.895],70),
        stamp("wupa-northbound-wind","Northbound Wind","String two boosts together on the return from North entrance.",.shifts,[-5567.259,-11147.777],135),
        stamp("wupa-painted-sky","Painted Sky","Start a combo at the top of Painted Desert descent.",.combo,[8265.206,3655.183],99),
        stamp("wupa-above-the-wash","Above the Wash","Take the first sweeping turn of Doney climb.",.drift,[9694.783,-3783.019],72),
        stamp("wupa-across-the-plain","Across the Plain","Follow the pavement south from Northern return.",.sprint,[-660.944,-10101.439],108),
        stamp("wupa-coming-home","Coming Home","Wave to the peaks on the first leg back to the volcano.",.salute,[-6054.793,-10914.977],68),
    ]
    static let grcaGoals:[Goal] = [
        stamp("grca-tall-timber","Tall Timber","Charge a jump on the eastbound stretch of Desert View Drive.",.longJump,[-8263.912,1410.889],85),
        stamp("grca-double-take","Double Take","Turn south along the Duck on a Rock pullout.",.salute,[-9035.255,949.18],50),
        stamp("grca-two-clearings","Two Clearings","Jump twice on the pavement through High country.",.double,[-4946.051,3198.068],98),
        stamp("grca-last-junction","Last Junction","Take off uphill on the first straight after Grandview turn.",.boostJump,[-2432.53,3709.305],63),
        stamp("grca-forest-flight","Forest Flight","Fly between the trees on the road at Last pines.",.flip,[-2129.463,3096.681],71),
        stamp("grca-grand-entrance","Grand Entrance","Salute the canyon between the finish posts at Grandview.",.salute,[-2014.485,2869.335],40),
        stamp("grca-horseshoe-turn","Horseshoe Turn","Drift along the westbound aisle by the Grandview rim walk.",.drift,[-2015.595,2833.537],36),
        stamp("grca-moran-arc","Moran Arc","Follow the turn west around the Moran Point loop.",.air,[3715.812,2120.287],43),
        stamp("grca-navajo-swerve","Navajo Swerve","Drift along the bend in the Navajo Point pullout.",.drift,[9925.768,17.544],44),
        stamp("grca-river-bend","River Bend","Face south on the Lipan Point loop.",.salute,[10127.122,-893.909],42),
        stamp("grca-tower-road","Tower Road","Go northeast on the parking loop at Desert View.",.air,[12454.725,-1842.289],48),
        stamp("grca-eastbound","Eastbound","Link two boosts on the way to Grandview.",.shifts,[-8327.041,1380.645],128),
        stamp("grca-across-the-ridge","Across the Ridge","Roll along the first straight of The Moran turn.",.roll,[-982.677,6055.833],67),
        stamp("grca-lipan-lift","Lipan Lift","Gather a combo at the start of Lipan approach.",.combo,[5575.423,1464.027],86),
        stamp("grca-all-the-way","All the Way","Begin the long eastern drive with a sprint.",.sprint,[-12520.223,-3281.567],121),
    ]
    static let baldGoals: [Goal] = [
        stamp("bald-timber-line","Timber Line","Take off along Bald Hills Road below the grove.",.longJump,[-310.607,-974.651],78),
        stamp("bald-trailhead-salute","Trailhead Salute","Use the short straight through the grove parking lot.",.salute,[-237.797,-936.999],36),
        stamp("bald-under-the-span","Under the Span","Follow the uphill lane below the wooden bridge.",.sprint,[-235.888,-965.774],75),
        stamp("bald-berry-turn","Berry Turn","Slide on the upper bend beyond the trailhead.",.drift,[-200.776,-911.823],48),
        stamp("bald-shade-break","Shade Break","Launch under boost through the parking lane by the old growth.",.boostJump,[-232.232,-929.931],37),
        stamp("bald-creek-crossing","Creek Crossing","Take off on the approach to Prairie Creek bridge.",.boostJump,[-2643.03,-722.244],65),
        stamp("bald-gravel-shift","Gravel Shift","Face east along the gravel and link two bursts of boost.",.shifts,[-1974.832,-708.631],91),
        stamp("bald-parking-loop","Parking Loop","Follow the loop near the river trailhead.",.drift,[-1499.693,-486.494],34),
        stamp("bald-needle-drop","Needle Drop","Use the opening stretch at The first hairpin.",.roll,[-498.834,-476.114],56),
        stamp("bald-ridge-flip","Ridge Flip","Find a straight between the trees at Ridge forest.",.flip,[650.703,921.753],80),
        stamp("bald-prairie-pair","Prairie Pair","Link the two landings near Gans Prairie.",.double,[847.747,2090.06],96),
        stamp("bald-among-giants","Among Giants","Weave along the climbing lane by Prairie Creek.",.slalom,[-2664.063,-739.173],92),
        stamp("bald-high-country","High Country","Run downhill at the start of The ridge road.",.sprint,[2384.532,4239.092],102),
        stamp("bald-bank-to-bank","Bank to Bank","Head into the first bend on Creek road.",.air,[-2159.53,-619.008],68),
        stamp("bald-canopy-roll","Canopy Roll","Clear the wooden footbridge before lifting off uphill.",.roll,[-235.888,-965.774],71),
    ]
    static let mendGoals: [Goal] = [
        stamp("mend-heeser-flyer","Heeser Flyer","Boost west along Heeser Drive.",.flip,[-288.476,-668.711],75),
        stamp("mend-island-wave","Island Wave","Face south on the paved curve at Goat Island.",.salute,[-796.313,-163.739],48),
        stamp("mend-bluff-turn","Bluff Turn","Turn through the paved end of the bluff spur.",.drift,[-803.881,122.002],42),
        stamp("mend-through-the-window","Through the Window","Leave the street near the walk to the sea arch.",.air,[-307.526,153.619],57),
        stamp("mend-little-lake-slide","Little Lake Slide","Follow the bend on Little Lake Street.",.drift,[-428.642,-90.282],56),
        stamp("mend-main-street-matinee","Main Street Matinee","Use the long row of roofs on Main Street.",.roll,[-194.26,133.936],71),
        stamp("mend-albion-express","Albion Express","Keep to the middle of Albion Street.",.sprint,[-149.814,58.579],71),
        stamp("mend-kasten-lift","Kasten Lift","Lift off along the street between houses.",.boostJump,[-113.051,-6.708],63),
        stamp("mend-north-rise","North Rise","Keep speed up the rise on Lansing.",.shifts,[73.462,-470.614],84),
        stamp("mend-over-the-bar","Over the Bar","Start above Big River and jump on the paved road.",.longJump,[126.069,64.135],58),
        stamp("mend-bay-breeze","Bay Breeze","Go east past the last homes above the bay.",.salute,[-102.245,114.77],46),
        stamp("mend-two-headlands","Two Headlands","Stay on Heeser Drive as the meadow opens up.",.double,[-273.933,-672.384],105),
        stamp("mend-post-and-beam","Post and Beam","Slalom through the first straight of Village return.",.slalom,[-273.933,-672.384],97),
        stamp("mend-westbound","Westbound","Start toward the bluffs from the north end of town.",.sprint,[51.011,-576.242],87),
        stamp("mend-against-the-wind","Against the Wind","Follow Looking north back along the coast.",.flip,[-71.853,-166.328],78),
    ]
    static let psurGoals: [Goal] = [
        stamp("psur-two-ribs","Two Ribs","Take both jumps on the approach to Rocky Creek.",.double,[-388.66,-3850.131],87),
        stamp("psur-postcard-pose","Postcard Pose","Lift off in the long Bixby turnout.",.salute,[-588.616,-2821.536],45),
        stamp("psur-castle-turn","Castle Turn","Follow the turnout at Castle Rock.",.drift,[-620.132,-2838.727],42),
        stamp("psur-first-ascent","First Ascent","Take the climbing bend uphill.",.boostJump,[-351.356,-2292.076],77),
        stamp("psur-hurricane-roll","Hurricane Roll","Use the highway on the approach to Hurricane Point.",.roll,[-449.535,-1192.343],64),
        stamp("psur-look-back","Look Back","Rise off the road inside the high turnout.",.air,[-347.28,-1323.481],42),
        stamp("psur-river-bend","River Bend","Slide into the bend above Little Sur River.",.drift,[992.693,1449.843],70),
        stamp("psur-spit-take","Spit Take","Jump along the gravel turnout above the sand.",.salute,[473.483,1771.507],48),
        stamp("psur-headland-flip","Headland Flip","Turn south along Highway 1 at The headland.",.flip,[314.36,2569.187],82),
        stamp("psur-signal-light","Signal Light","Face southeast down Highway 1 and link two boosts.",.shifts,[674.853,3677.092],107),
        stamp("psur-gate-run","Gate Run","Run down the highway outside the lightstation gate.",.sprint,[999.74,4120.796],87),
        stamp("psur-lantern-leap","Lantern Leap","Use the straight across from the access road.",.longJump,[1036.873,4170.44],77),
        stamp("psur-keeper-combo","Keeper Combo","Start on Highway 1 at the Keepers’ houses stop.",.combo,[1096.407,4253.253],93),
        stamp("psur-rocky-start","Rocky Start","Jump into the sweeping bend at Rocky Point.",.air,[-1205.612,-6219.487],64),
        stamp("psur-arch-to-arch","Arch to Arch","Take the first straight of The two arches.",.sprint,[-725.918,-5732.595],104),
        stamp("psur-northbound","Northbound","Start back up the hill on Return to Bixby.",.flip,[301.137,191.777],79),
        stamp("psur-across-little-sur","Across Little Sur","Enter the river crossing from the north.",.boostJump,[1014.337,1470.494],74),
        stamp("psur-pacific-roll","Pacific Roll","Leave Rocky Point along Coast Highway.",.roll,[-1298.887,-6430.076],74),
    ]
    static let amphGoals: [Goal] = [
        stamp("amph-curtain-call","Curtain Call","Start on the return loop at Sunset Point.",.salute,[-144.952,-169.694],42),
        stamp("amph-tap-the-hammer","Tap the Hammer","Line up on the road above Thor’s Hammer.",.roll,[-126.117,-171.139],39),
        stamp("amph-between-the-fins","Between the Fins","Leave the Wall Street trailhead on the rim loop.",.boostJump,[-101.168,-191.056],43),
        stamp("amph-two-for-two","Two for Two","Link the two landings before leaving the loop.",.double,[-98.199,-217.266],67),
        stamp("amph-east-of-dawn","East of Dawn","Take off beside the Sunrise Point path.",.air,[135.747,-1135.891],49),
        stamp("amph-queens-spin","Queen’s Spin","Face along the upper lane at Queen’s Garden.",.flip,[134.174,-1251.73],70),
        stamp("amph-pink-slip","Pink Slip","Sweep around the Inspiration Point apron.",.drift,[-410.037,714.954],44),
        stamp("amph-point-to-point","Point to Point","Slide into the bend at Bryce Point.",.drift,[802.971,1976.923],43),
        stamp("amph-open-window","Open Window","Leave the Wall of Windows stop along the rim.",.sprint,[808.422,2020.335],66),
        stamp("amph-peekaboo","Peekaboo","Catch the gap on the way back to the lodge.",.salute,[786.09,1971.883],54),
        stamp("amph-pine-needle","Pine Needle","Jump past the lodge steps.",.longJump,[-215.18,-606.174],54),
        stamp("amph-fairy-dust","Fairy Dust","Lift off beside the Fairyland trailhead.",.roll,[1666.113,-3040.534],51),
        stamp("amph-rim-shot","Rim Shot","Leave the Rim Trail stop on the return road.",.boostJump,[-410.511,743.826],54),
        stamp("amph-southern-exposure","Southern Exposure","Build speed on the run to Bryce Point.",.sprint,[-659.432,-1134.152],90),
        stamp("amph-fairy-ring","Fairy Ring","Start at the turn onto Fairyland Road.",.combo,[255.096,-3241.744],88),
        stamp("amph-lodge-keys","Lodge Keys","Link two boosts along the lodge road.",.shifts,[-579.276,-1377.961],91),
        stamp("amph-end-to-end","End to End","Take the first two jumps on the southbound drive.",.double,[328.651,-3648.955],91),
    ]
    static let hogbGoals: [Goal] = [
        stamp("hogb-knife-edge","Knife Edge","Keep the kart above the stripe on the high ridge.",.roll,[-16496.778,4887.296],68),
        stamp("hogb-river-runner","River Runner","Gather speed on the bridge approach.",.sprint,[-16730.791,11046.598],89),
        stamp("hogb-red-bank","Red Bank","Slide through the turn at the river trailhead.",.drift,[-16949.951,10948.727],47),
        stamp("hogb-through-the-arch","Through the Arch","Jump on the approach to the Natural Bridge walk.",.salute,[-16961.241,10920.375],45),
        stamp("hogb-gold-rush","Gold Rush","Launch under the Calf Creek cottonwoods.",.boostJump,[-16551.791,9021.027],55),
        stamp("hogb-swing-shift","Swing Shift","Take off beside the footbridge approach.",.air,[-16381.867,8883.425],55),
        stamp("hogb-plunge-pool","Plunge Pool","Use the road at the Lower Falls trailhead.",.flip,[-16409.859,8795.179],63),
        stamp("hogb-high-gear","High Gear","Pulse the boost twice on the climb.",.shifts,[-15430.507,7453.846],92),
        stamp("hogb-white-caps","White Caps","Link two landings between the sandstone domes.",.double,[-16425.533,4976.246],94),
        stamp("hogb-no-shoulder","No Shoulder","Weave down the middle of the East rim approach.",.slalom,[-16544.845,4773.28],67),
        stamp("hogb-saddle-up","Saddle Up","Use the stretch before the final ridge.",.longJump,[-17147.293,3627.686],77),
        stamp("hogb-high-dive","High Dive","Launch from the Upper Falls pullout.",.salute,[-18489.894,1676.215],44),
        stamp("hogb-boulder-dash","Boulder Dash","Take off along the main road through Boulder.",.sprint,[-17531.793,-2922.524],84),
        stamp("hogb-crest-to-crest","Crest to Crest","Build a line on the first stretch out of the valley.",.combo,[-16535.621,11253.754],97),
        stamp("hogb-back-to-earth","Back to Earth","Turn into the downhill road towards the creek.",.drift,[-17100.08,3815.019],67),
        stamp("hogb-around-the-bend","Around the Bend","Jump on the drive from the saddle to Boulder.",.roll,[-18221.256,1982.021],73),
        stamp("hogb-cross-country","Cross Country","Start on the byway at Across the Staircase.",.flip,[-19455.859,14431.888],84),
    ]
    static let lcynGoals: [Goal] = [
        stamp("lcyn-red-ribbon","Red Ribbon","Follow the unpainted road inside the canyon.",.flip,[-6842.766,1648.255],76),
        stamp("lcyn-deer-crossing","Deer Crossing","Use the through road beside Deer Creek.",.salute,[-11333.673,2308.673],52),
        stamp("lcyn-round-the-gulch","Round the Gulch","Set up on the sweeping bend into the canyon.",.drift,[-7466.792,2050.131],64),
        stamp("lcyn-call-and-response","Call and Response","Take off at the Singing Canyon turnout.",.air,[-6441.194,1143.485],53),
        stamp("lcyn-under-cover","Under Cover","Launch from the road beneath the dark alcove.",.boostJump,[-4230.82,-659.213],65),
        stamp("lcyn-wall-to-wall","Wall to Wall","Carve across the road below the Wingate wall.",.slalom,[-3610,-1934.535],67),
        stamp("lcyn-twin-towers","Twin Towers","Link two jumps before the last enclosed turn.",.double,[-1438.419,-4371.292],88),
        stamp("lcyn-daylight","Daylight","Pick up speed as the canyon opens out.",.sprint,[-573.632,-5267.149],88),
        stamp("lcyn-rise-and-shine","Rise and Shine","Give the tent a wave from the camp road.",.salute,[410.621,-5132.887],50),
        stamp("lcyn-wolverine","Wolverine","Follow the gravel spur away from the junction.",.roll,[533.565,-5291.964],69),
        stamp("lcyn-wash-out","Wash Out","Use the straight at Wolverine Wash.",.longJump,[1830.984,-4382.772],63),
        stamp("lcyn-painted-circle","Painted Circle","Link a line on the open bench by Circle Cliffs.",.combo,[8963.495,-3752.667],90),
        stamp("lcyn-high-five","High Five","Flip with the Henry Mountains in front of you.",.flip,[12852.2,1477.77],73),
        stamp("lcyn-sound-barrier","Sound Barrier","Build speed at the start of Through Long Canyon.",.sprint,[-7466.792,2050.131],89),
        stamp("lcyn-deer-leap","Deer Leap","Take off on the road out of Boulder.",.longJump,[-17056.584,-2917.872],70),
        stamp("lcyn-bed-roll","Bed Roll","Start the drive back to the tent with a roll.",.roll,[2544.822,-4854.464],69),
        stamp("lcyn-wide-open","Wide Open","Build a line at the start of Out to the Fold.",.combo,[4949.572,-5855.46],90),
    ]
    static let burrGoals: [Goal] = [
        stamp("burr-over-the-fold","Over the Fold","Use the first stretch along the lip.",.boostJump,[17764.624,3140.038],60),
        stamp("burr-big-sky","Big Sky","Take off against the Henry skyline.",.air,[13559.544,1660.726],69),
        stamp("burr-hoofprint","Hoofprint","Slide along the first gravel bend on Upper Muley Road.",.drift,[16386.765,2218.857],63),
        stamp("burr-muley-twist","Muley Twist","Launch from the turnaround above the wash.",.roll,[15899.429,-644.288],53),
        stamp("burr-strike-a-pose","Strike a Pose","Take off on the overlook approach.",.salute,[15943.403,-578.215],45),
        stamp("burr-first-return","First Return","Start the slide on the first return arm.",.drift,[17635.533,2782.088],59),
        stamp("burr-double-back","Double Back","Link two jumps above the lower road.",.double,[17758.192,2767.782],72),
        stamp("burr-low-gear","Low Gear","Make the jump on the way back up the slope.",.boostJump,[17946.898,2860.157],64),
        stamp("burr-thread-the-needle","Thread the Needle","Weave along the floor of the east narrows.",.slalom,[18046.348,2811.686],68),
        stamp("burr-northbound-dust","Northbound Dust","Boost along the valley road north of the junction.",.sprint,[18860.799,2144.012],86),
        stamp("burr-surprise-landing","Surprise Landing","Stay on the road at Surprise Canyon.",.flip,[20949.734,4060.379],74),
        stamp("burr-ranger-slide","Ranger Slide","Kick up gravel on the road at Headquarters Canyon.",.drift,[21559.863,4676.764],55),
        stamp("burr-postage-paid","Postage Paid","Leave The Post with a wave.",.salute,[21907.652,5442.164],48),
        stamp("burr-down-payment","Down Payment","Start a line on the west side of the Fold.",.combo,[14882.808,1801.611],98),
        stamp("burr-hill-climber","Hill Climber","Pulse the boost twice at the foot of the climb.",.shifts,[18541.365,2402.823],90),
        stamp("burr-valley-floor","Valley Floor","Follow the road north along the Fold.",.longJump,[18858.322,2282.448],70),
        stamp("burr-last-look","Last Look","Wave on the return drive across the Staircase.",.salute,[21550.754,4670.598],43),
    ]
    static let sequGoals: [Goal] = [
        stamp("sequ-grove-hello","Grove Hello","Wave at the first bend into Giant Forest.",.salute,[977.479,-2573.984],52),
        stamp("sequ-treetops","Treetops","Hop on the highway near the Sherman trail.",.air,[1043.671,-2124.054],57),
        stamp("sequ-understory","Understory","Slide through the turn at the Congress Trail parking area.",.drift,[1256.817,-2598.412],46),
        stamp("sequ-meadow-roll","Meadow Roll","Roll past the edge of Round Meadow.",.roll,[-528.777,-452.094],69),
        stamp("sequ-side-door","Side Door","Slide into the turn by the museum.",.drift,[-970.911,-397.287],63),
        stamp("sequ-above-the-bends","Above the Bends","Boost off the road beside Amphitheater Point.",.boostJump,[-1756.344,2645.487],55),
        stamp("sequ-low-gear","Low Gear","Get up to speed before the first uphill bend.",.sprint,[-863.098,4061.633],98),
        stamp("sequ-stone-salute","Stone Salute","Wave at the foot of Moro Rock.",.salute,[-231.888,1583.893],44),
        stamp("sequ-wood-grain","Wood Grain","Hold a slide around the forest loop.",.drift,[-23.788,1434.341],65),
        stamp("sequ-thread-the-needle","Thread the Needle","Build speed on the approach to Tunnel Log.",.sprint,[82.237,1012.98],82),
        stamp("sequ-around-the-outside","Around the Outside","Take the curve around the fallen tree.",.drift,[150.792,944.509],48),
        stamp("sequ-clearing","Clearing","Leave the ground at the Crescent Meadow parking loop.",.air,[1266.635,728.722],41),
        stamp("sequ-cabin-call","Cabin Call","Wave by the start of the walk toward Tharp’s Log.",.salute,[1130.206,798.654],43),
        stamp("sequ-redwood-rhythm","Redwood Rhythm","Land twice on the top stretch of Generals Highway.",.double,[1033.027,-2775.673],89),
        stamp("sequ-hairpin-link","Hairpin Link","Connect the first bends on the long drive uphill.",.combo,[-798.14,4386.959],113),
        stamp("sequ-sun-shaft","Sun Shaft","Flip on the approach to the fallen giant.",.flip,[-790.068,255.72],67),
        stamp("sequ-last-light","Last Light","Keep a line going as the return drive begins.",.combo,[971.241,829.345],112),
    ]
    static let kicaGoals: [Goal] = [
        stamp("kica-end-of-the-road","End of the Road","Wave on the way west from Road’s End.",.salute,[4690.966,-288.061],45),
        stamp("kica-water-skipper","Water Skipper","Hop by the path down to Muir Rock.",.air,[4957.523,-361.473],46),
        stamp("kica-dome-roll","Dome Roll","Roll along the road below North Dome.",.roll,[4909.175,-353.852],61),
        stamp("kica-over-the-fence","Meadow Hop","Boost and lift off by the Zumwalt Meadow turn.",.boostJump,[3659.534,-299.182],72),
        stamp("kica-creek-skip","Creek Skip","Build a long jump on the approach to Granite Creek.",.longJump,[3312.366,-9.712],71),
        stamp("kica-sentinel-watch","Sentinel Watch","Wave at the bend facing Grand Sentinel.",.salute,[2116.27,362.882],55),
        stamp("kica-whitewater","Whitewater","Slide into the turn at Roaring River Falls.",.drift,[1487.93,783.016],67),
        stamp("kica-moraine-turn","Moraine Turn","Start a slide on the campground road.",.drift,[-1891.41,608.825],62),
        stamp("kica-into-the-grove","Into the Grove","Accelerate along the lodge road toward the river.",.sprint,[-2917.381,41.382],81),
        stamp("kica-south-fork-turn","South Fork Turn","Catch the bend on the north bank.",.drift,[-2589.98,8.405],49),
        stamp("kica-tent-poles","Tent Poles","Hop on the Sentinel loop.",.air,[-2892.966,-118.25],43),
        stamp("kica-bank-to-bank","Bank to Bank","Get airborne along North Side Road.",.boostJump,[1476.062,448.329],93),
        stamp("kica-river-run","River Run","Use two boosts on the climb from Lewis Creek.",.shifts,[-5000.592,-1223.859],105),
        stamp("kica-canyon-echo","Canyon Echo","Link moves on the approach from the east.",.combo,[-5004.596,-1226.855],106),
        stamp("kica-below-the-wall","Below the Wall","Take the first stretch under the high walls.",.flip,[3807.715,-265.847],82),
        stamp("kica-north-bank","North Bank","Jump along the road north of the river.",.longJump,[-4126.86,-837.953],72),
        stamp("kica-southbound","Southbound","Build a line on the approach to the crossing.",.combo,[-4573.906,-1134.371],109),
    ]
    static let tiogGoals: [Goal] = [
        stamp("tiog-dome-hello","Dome Hello","Wave as the meadows come into view.",.salute,[-6774.621,325.028],47),
        stamp("tiog-golden-mile","Golden Mile","Pick up speed along the grass at Tuolumne Meadows.",.sprint,[-5038.955,1231.744],91),
        stamp("tiog-old-road-roll","Old Road Roll","Roll beside the start of the lodge walk.",.roll,[-4197.494,1436.41],78),
        stamp("tiog-springboard","Springboard","Pop up at the end of the Soda Springs approach.",.air,[-3747.338,715.863],48),
        stamp("tiog-river-air","River Air","Launch on the approach to the Tuolumne bridge.",.longJump,[-2869.532,1056.743],99),
        stamp("tiog-granite-slide","Granite Slide","Hold the turn onto the road below Lembert Dome.",.drift,[-2723.543,875.043],64),
        stamp("tiog-trail-mix","Trail Mix","Roll along the little road to the Dog Lake trailhead.",.roll,[-1415.964,810.616],63),
        stamp("tiog-coast-to-crest","Coast to Crest","Boost into the air by the Pacific Crest Trail.",.boostJump,[-2645.117,917.702],69),
        stamp("tiog-fork-shift","Fork Shift","Use two boosts on the climb beside Dana Fork.",.shifts,[228.951,549.359],107),
        stamp("tiog-sky-flip","Sky Flip","Flip over the road through Dana Meadows.",.flip,[5465.016,-543.665],86),
        stamp("tiog-high-saddle","High Saddle","Wave where the Gaylor Lakes walk begins.",.salute,[5794.63,-2507.429],47),
        stamp("tiog-the-divide","The Divide","Slide into the descent from the pass.",.drift,[5808.895,-2591.16],68),
        stamp("tiog-last-lake","Last Lake","Hop along the loop above Tioga Lake.",.air,[6085.555,-3895.546],54),
        stamp("tiog-mountain-double","Mountain Double","Land twice on the road into the meadows.",.double,[-6863.662,321.991],99),
        stamp("tiog-thin-air","Thin Air","Connect moves at the start of the climb.",.combo,[-2287.202,912.311],121),
        stamp("tiog-over-the-top","Over the Top","Roll on the way down the east side.",.roll,[4715.12,38.229],84),
        stamp("tiog-westward","Westward","Lift off with boost on the return to Tuolumne.",.boostJump,[5793.066,-2501.636],115),
    ]
    static let diabGoals: [Goal] = [
        stamp("diab-lake-hello","Lake Hello","Wave as you head east above Diablo Lake.",.salute,[-1398.751,-479.604],48),
        stamp("diab-spillway","Spillway","Pick up speed on the approach to Diablo Dam.",.sprint,[-1614.21,-691.788],86),
        stamp("diab-pyramid-roll","Pyramid Roll","Use the high shelf below Pyramid Peak.",.roll,[-113.345,129.086],73),
        stamp("diab-head-start","Head Start","Weave past the Thunder Knob trailhead.",.slalom,[830.331,1656.885],61),
        stamp("diab-last-campsite","Last Campsite","Round the bend at the Colonial Creek campsites.",.drift,[1177.595,2070.007],49),
        stamp("diab-launch-day","Launch Day","Pop off the road by the boat launch.",.boostJump,[1115.315,1756.163],44),
        stamp("diab-thunder-air","Thunder Air","Leave the south bank on the Thunder Arm bridge.",.longJump,[1068.36,1683.805],64),
        stamp("diab-other-shore","Other Shore","Slide through the bend on the far side of the bridge.",.drift,[1219.529,1508.206],88),
        stamp("diab-fir-ladder","Fir Ladder","Boost in two bursts up the wooded climb.",.shifts,[1105.058,316.533],105),
        stamp("diab-window-seat","Window Seat","Catch some air where the water comes into view.",.air,[1092.533,-146.138],65),
        stamp("diab-high-water","High Water","Wave by the loop at Diablo Lake Overlook.",.salute,[1000.67,-457.323],44),
        stamp("diab-count-me-in","Count Me In","Build a line past the Ross Dam trailhead.",.combo,[2393.544,-1276.21],104),
        stamp("diab-creek-crossing","Creek Crossing","Carry your speed toward Horsetail Creek.",.boostJump,[2764.909,-1440.836],64),
        stamp("diab-cascade-flip","Cascade Flip","Take the first stretch east through the Cascades.",.flip,[-2426.815,-428.54],76),
        stamp("diab-water-wings","Water Wings","Use the approach to Thunder Arm from the west.",.roll,[524.017,1720.801],74),
        stamp("diab-drop-in","Drop In","Start a slide downhill toward Colonial Creek.",.drift,[1545.403,-250.031],63),
        stamp("diab-goodbye-gorge","Goodbye Gorge","String a line together on the way back to the lake.",.combo,[3319.155,-2228.126],114),
    ]
    static let decpGoals: [Goal] = [
        stamp("decp-island-wave","Island Wave","Head south from Fidalgo Island.",.salute,[-1021.039,-1092.472],45),
        stamp("decp-fly-line","Fly Line","Cast a wide turn along Pass Lake.",.drift,[655.168,-1908.836],64),
        stamp("decp-launch-ramp","Launch Ramp","Jump near the lane down to Bowman Bay.",.boostJump,[-1264.829,-1904.468],50),
        stamp("decp-headland","Headland","Lift off on the road to Rosario Head.",.air,[-1079.251,-1802.13],55),
        stamp("decp-beacon","Beacon","Wave by the path to Lighthouse Point.",.salute,[-1370.871,-1880.458],48),
        stamp("decp-short-span","Short Span","Cross the first arch at Canoe Pass.",.longJump,[-826.366,-900.252],64),
        stamp("decp-between-bridges","Between Bridges","Land twice on the road across Pass Island.",.double,[-699.213,-699.472],72),
        stamp("decp-green-steel","Green Steel","Carry speed off the long span onto Whidbey.",.sprint,[-711.304,-286.091],72),
        stamp("decp-goose-roll","Goose Roll","Take the bend beside Goose Rock.",.roll,[-850.728,-101.014],52),
        stamp("decp-salt-spray","Salt Spray","Lift off on the approach to North Beach.",.air,[-892.042,-163.611],32),
        stamp("decp-berry-picking","Berry Picking","Boost along the north edge of Cranberry Lake.",.shifts,[-1395.824,501.004],92),
        stamp("decp-beach-break","Beach Break","Use the open stretch along West Beach.",.flip,[-2134.683,125.151],66),
        stamp("decp-return-ticket","Return Ticket","Build a northbound line on Whidbey Island.",.combo,[-912.516,1416.394],111),
        stamp("decp-two-islands","Two Islands","Begin with two jumps on the way to Pass Lake.",.double,[1221.214,-2377.16],100),
        stamp("decp-into-the-pass","Into the Pass","Get up to speed heading north on Whidbey.",.sprint,[-1118.508,2208.946],90),
        stamp("decp-cove-approach","Cove Approach","Slide into the turn toward Bowman Bay.",.drift,[1046.625,-2059.448],70),
        stamp("decp-over-the-tide","Over the Tide","Build speed on Pass Island toward the long span.",.sprint,[-701.39,-717.317],92),
    ]
    static let ebeyGoals: [Goal] = [
        stamp("ebey-prairie-hello","Prairie Hello","Give a wave between the fields of Ebey’s Prairie.",.salute,[321.117,842.866],43),
        stamp("ebey-south-fork","South Fork","Take the bend where Engle Road turns south.",.drift,[177.911,2169.969],65),
        stamp("ebey-hay-bale","Hay Bale","Try a roll over Hill Road.",.roll,[-388.473,2378.545],80),
        stamp("ebey-down-to-the-sea","Down to the Sea","Use the slope where the road drops toward the water.",.air,[-818.519,2353.55],67),
        stamp("ebey-first-landing","First Landing","Touch down by the beach at Ebey’s Landing.",.boostJump,[-1249.828,1860.253],65),
        stamp("ebey-low-tide","Low Tide","Slide around the hairpin below the bluff.",.drift,[-1286.5,1823.386],45),
        stamp("ebey-switchback","Switchback","Wave as you pull away from the Bluff Trail entrance.",.salute,[-1247.096,1803.044],50),
        stamp("ebey-up-the-bank","Up the Bank","Boost twice on the climb back to the fields.",.shifts,[-1026.298,1535.184],102),
        stamp("ebey-farm-lane","Farm Lane","Use the stretch of Cook Road above the prairie.",.longJump,[-638.859,339.856],72),
        stamp("ebey-terry-double","Terry Double","Land two jumps on the road toward Coupeville.",.double,[-98.511,29.052],88),
        stamp("ebey-town-line","Town Line","Head out of Coupeville toward the prairie.",.flip,[317.26,-220.006],72),
        stamp("ebey-keepers-wave","Keeper’s Wave","Wave at the start of the walk to Admiralty Head Light.",.salute,[951.883,4946.985],54),
        stamp("ebey-last-boat","Last Boat","Pick up speed on the way to Keystone Harbor.",.sprint,[1225.866,5319.075],90),
        stamp("ebey-full-circle","Full Circle","Start a line at the top of the prairie circuit.",.combo,[320.587,704.868],110),
        stamp("ebey-ferry-fare","Ferry Fare","Link two boosts on the road to the ferry.",.shifts,[321.968,1044.85],98),
        stamp("ebey-on-the-rise","On the Rise","Get some distance on the climb back from the beach.",.longJump,[-1167.495,1947.545],64),
        stamp("ebey-bluff-run","Bluff Run","Connect a run on the way back over the bluff.",.combo,[-333.724,607.182],104),
    ]
    static let goosGoals: [Goal] = [
        stamp("goos-two-bends","Two Bends","Wave from the turn by San Juan overlook.",.salute,[1260.548,11238.188],48),
        stamp("goos-rim-runner","Rim Runner","Thread the first bends on the east rim.",.slalom,[1357.948,11193.382],65),
        stamp("goos-point-of-return","Point of Return","Turn on the gravel at the far end of the rim road.",.drift,[1902.965,12248.471],48),
        stamp("goos-off-the-highway","Off the Highway","Build speed toward the first rise on Utah 316.",.sprint,[5401.956,8458.079],94),
        stamp("goos-heat-shimmer","Heat Shimmer","Start under the wide sky at High desert.",.longJump,[4071.103,8342.867],71),
        stamp("goos-road-to-the-rim","Road to the Rim","Link two boosts out of the San Juan Rim grid.",.shifts,[2982.921,8935.647],106),
        stamp("goos-elbow-room","Elbow Room","Launch on the curve at The elbow.",.roll,[2715.844,9047.952],65),
        stamp("goos-ship-in-sight","Ship in Sight","Lift off on the approach to Alhambra Rock.",.air,[2183.036,9800.809],62),
        stamp("goos-over-the-rise","Over the Rise","Kick up dust on the approach to the visitor area.",.boostJump,[1383.469,10979.604],60),
        stamp("goos-tent-flap","Tent Flap","Spin above the gravel near the tents at Rim camp.",.flip,[1612.959,11237.129],66),
        stamp("goos-red-steps","Red Steps","Roll over the gravel beside Red ledges.",.roll,[1839.35,11560.843],91),
        stamp("goos-roadside-combo","Roadside Combo","Start your line on the return to the junction.",.combo,[5177.87,8381.041],102),
        stamp("goos-hat-trick","Hat Trick","Slide through the Mexican Hat turn on Utah 261.",.drift,[6536.586,8874.422],57),
        stamp("goos-along-the-edge","Along the Edge","Run a line from the start of The rim road.",.combo,[1508.43,10758.528],91),
        stamp("goos-desert-wind","Desert Wind","Jump twice on the first stretch of Down to the river.",.double,[5764.805,8842.529],95),
        stamp("goos-roll-up-camp","Roll Up Camp","Roll away from the tents on North from camp.",.roll,[1710.274,11350.832],72),
        stamp("goos-leaving-the-rim","Leaving the Rim","Boost up the road out of the overlook.",.sprint,[1246.089,11220.074],82),
    ]
    static let vallGoals: [Goal] = [
        stamp("vall-castle-guard","Castle Guard","Greet the towers from the Castle Butte shoulder.",.salute,[7818.783,-4504.585],45),
        stamp("vall-first-dust","First Dust","Slide onto the dirt at East entrance.",.drift,[11134.645,4390.664],55),
        stamp("vall-all-aboard","All Aboard","Roll along the road by Seven Sailors.",.roll,[10994.237,2387.003],67),
        stamp("vall-rooster-tail","Rooster Tail","Launch beneath Rooster Butte.",.boostJump,[11521.019,905.16],71),
        stamp("vall-the-gate","The Gate","Build a line between the towers.",.combo,[11335.67,-1498.47],89),
        stamp("vall-overboard","Overboard","Clear a long jump beside Battleship Rock.",.longJump,[9885.743,-2494.829],64),
        stamp("vall-pinch-point","Pinch Point","Weave up the road at The notch.",.slalom,[7330.749,-4512.387],77),
        stamp("vall-double-wall","Double Wall","Start below Red ramparts and stay on the road.",.double,[7854.63,-2721.367],96),
        stamp("vall-lone-spire","Lone Spire","Get some air west of the wash.",.air,[7284.948,-750.941],56),
        stamp("vall-bottoms-up","Bottoms Up","Kick off from the low crossing at Dry wash.",.flip,[6388.836,1701.519],62),
        stamp("vall-flat-out","Flat Out","Accelerate west under the long red cliff.",.sprint,[4896.211,1912.035],86),
        stamp("vall-two-gears","Two Gears","Start your run where the Dugway comes into view.",.shifts,[2007.888,793.025],95),
        stamp("vall-westward","Westward","Turn out of the valley at West entrance.",.drift,[747.234,1252.437],62),
        stamp("vall-eastbound-sail","Eastbound Sail","Start at East wall and leap toward Seven Sailors.",.longJump,[11103.75,4361.751],73),
        stamp("vall-under-the-crown","Under the Crown","Make two landings on Under the castle.",.double,[9470.32,-2774.048],98),
        stamp("vall-low-road","Low Road","Slide into Valley floor from the west side of the wash.",.drift,[7340.681,-772.394],53),
        stamp("vall-cliff-hanger","Cliff Hanger","Take off at the beginning of Valley to rim.",.flip,[3643.038,1471.839],71),
    ]
    static let mokiGoals: [Goal] = [
        stamp("moki-across-the-valley","Across the Valley","Wave back toward the dirt road from The shelf.",.salute,[199.49,234.067],49),
        stamp("moki-base-camp","Base Camp","Begin with a run on the pavement at The foot.",.sprint,[563.029,1182.011],87),
        stamp("moki-pavement-ends","Pavement Ends","Hit the gravel with a boost at End of the pavement.",.boostJump,[181.677,710.431],62),
        stamp("moki-round-one","Round One","Slide through First hairpin.",.drift,[-350.159,326.443],51),
        stamp("moki-cliff-roll","Cliff Roll","Roll along the lane at Across the face.",.roll,[10.771,363.111],63),
        stamp("moki-in-the-trough","In the Trough","Weave along the road out of The trough.",.slalom,[265.735,121.856],72),
        stamp("moki-red-air","Red Air","Stay over the shelf across from Red towers.",.air,[191.554,357.48],59),
        stamp("moki-round-two","Round Two","Drift on the shelf at Upper turns.",.drift,[251.003,-118.696],53),
        stamp("moki-cap-flip","Cap Flip","Lift off by the white band at the top of the grade.",.flip,[46.112,-100.683],71),
        stamp("moki-above-the-grade","Above the Grade","Do two jumps on the high road at Cedar Mesa.",.double,[-204.165,-343.436],94),
        stamp("moki-mesa-run","Mesa Run","Link two boosts out on Muley Point Road.",.shifts,[-509.433,-231.07],96),
        stamp("moki-high-five","High Five","Wave on the turn at Muley Point.",.salute,[-4692.454,4773.907],51),
        stamp("moki-cedar-line","Cedar Line","Build a combo on The high road.",.combo,[-209.425,-11146.809],101),
        stamp("moki-going-up","Going Up","Launch toward the first bends of Up the Dugway.",.longJump,[315.001,800.916],76),
        stamp("moki-downshift","Downshift","Slip into the first bend of From the top.",.drift,[-201.786,-346.652],61),
        stamp("moki-muley-leap","Muley Leap","Start at the high end of the Muley Point drive.",.air,[-105.169,-475.438],68),
        stamp("moki-long-way-north","Long Way North","Take the first stretch of High country under boost.",.sprint,[3598.836,-24373.461],97),
    ]
    static let nabrGoals: [Goal] = [
        stamp("nabr-stone-ribbon","Stone Ribbon","Wave from the road above Owachomo Bridge.",.salute,[-6929.896,-34253.772],29),
        stamp("nabr-front-desk","Front Desk","Slide through the visitor center loop.",.drift,[-3696.155,-36939.795],44),
        stamp("nabr-sun-powered","Sun Powered","Jump from the parking lane by the solar trail.",.boostJump,[-3719.733,-36928.882],52),
        stamp("nabr-night-shift","Night Shift","Spin out of the campground loop.",.roll,[-4417.283,-36957.042],58),
        stamp("nabr-one-way","One Way","Take the first stretch of Bridge View Drive at speed.",.sprint,[-4604.906,-36979.757],81),
        stamp("nabr-canyon-air","Canyon Air","Get air at the Sipapu Bridge turnout.",.air,[-6049.183,-37469.237],53),
        stamp("nabr-high-arch","High Arch","Flip above the bend near Upper Sipapu Trail.",.flip,[-6554.145,-37361.366],62),
        stamp("nabr-white-water","White Water","String two jumps together above White Canyon.",.double,[-7176.113,-37063.659],90),
        stamp("nabr-second-span","Second Span","Slide around the Kachina Bridge turn.",.drift,[-8068.23,-35689.419],31),
        stamp("nabr-mesa-hop","Mesa Hop","Jump as you come out of the bend at Mesa trail.",.air,[-8062.35,-35667.604],37),
        stamp("nabr-armstrong-weave","Armstrong Weave","Weave through the long bend above Armstrong Canyon.",.slalom,[-6510.28,-34976.261],68),
        stamp("nabr-below-the-span","Below the Span","Roll on the approach to Under Owachomo.",.roll,[-6889.506,-34245.256],28),
        stamp("nabr-juniper-rush","Juniper Rush","Link two boosts through the juniper flats.",.shifts,[-5472.082,-35412.139],99),
        stamp("nabr-pair-of-windows","Pair of Windows","Jump twice at the start of Two overlooks.",.double,[-5957.725,-37626.039],87),
        stamp("nabr-light-foot","Light Foot","Wave as you leave on Last light.",.salute,[-8036.402,-35654.953],44),
        stamp("nabr-into-the-loop","Into the Loop","Start a line on the first stretch of Bridge View loop.",.combo,[-3780.278,-36860.426],85),
        stamp("nabr-last-approach","Last Approach","Make a long jump on the Approach road.",.longJump,[1860.484,-34274.297],73),
    ]
    static let leocGoals: [Goal] = [
        stamp("leoc-park-turn","Park Turn","Follow the park entrance road away from the highway.",.drift,[-400.97,1971.226],54),
        stamp("leoc-over-the-ridge","Over the Ridge","Start above the canyon on Upper Mulholland.",.longJump,[4121.788,-2417.322],81),
        stamp("leoc-canyon-roll","Canyon Roll","Keep the kart over the road through Sequit Canyon.",.roll,[1911.021,-2323.663],73),
        stamp("leoc-lower-slide","Lower Slide","Lean into the lower bends of Mulholland.",.drift,[-436.18,181.144],68),
        stamp("leoc-pacific-pair","Pacific Pair","Link two jumps on Pacific Coast Highway.",.double,[-1883.277,1813.456],106),
        stamp("leoc-camp-salute","Camp Salute","Stay on the shaded campground lane.",.salute,[-495.433,1762.139],49),
        stamp("leoc-white-bark","White Bark","Take off between the sycamores.",.air,[-572.621,1107.521],58),
        stamp("leoc-overlook-shift","Overlook Shift","Follow the road west toward the canyon overlook trail.",.shifts,[-464.207,2038.123],84),
        stamp("leoc-before-the-bridge","Before the Bridge","Use the lower road before it dips under the highway.",.boostJump,[-588.642,2103.931],41),
        stamp("leoc-point-break","Point Break","Follow the road above Sequit Point.",.flip,[-859.616,2235.437],65),
        stamp("leoc-rock-window","Rock Window","Catch air on the curve above South cove.",.salute,[-580.123,2210.736],49),
        stamp("leoc-long-afternoon","Long Afternoon","Face east and slide across the South Beach lot.",.drift,[-421.989,2025.294],47),
        stamp("leoc-breaking-wave","Breaking Wave","Keep west along the North Beach road.",.roll,[-1178.538,2140.673],71),
        stamp("leoc-dune-lift","Dune Lift","Turn east and launch with boost beside the dunes.",.boostJump,[-1240.435,2120.856],61),
        stamp("leoc-down-to-the-sea","Down to the Sea","Build a combo at the start of From the ridge.",.combo,[4343.384,-2479.489],106),
        stamp("leoc-sunlit-bend","Sunlit Bend","Link two landings on Out to the beach.",.double,[2203.544,-2445.983],98),
        stamp("leoc-coast-sprint","Coast Sprint","Run west along the highway at the start of Along the Pacific.",.sprint,[1923.819,2406.619],99),
        stamp("leoc-return-run","Return Run","Take off at the top of the campground road.",.boostJump,[-596.162,977.701],71),
    ]

    // The pin is the run-up, not the target. Measurements are unscaled
    // east/south metres with a clockwise compass bearing, then the two
    // distances along that line at takeoff and first wheel contact.
    struct TerrainGap: Sendable {
        enum Finish: Sendable {
            case cross, long, roll, flip, salute
            var instructions:String {
                switch self {
                case .cross: "Fly at least 12 m and land on the far side."
                case .long: "Carry at least 18 m in the air and land straight."
                case .roll: "Steer and tap jump again early to land a barrel roll."
                case .flip: "Tap jump again early without steering and land a backflip."
                case .salute: "Tap jump again on the way down to salute, then land."
                }
            }
        }
        let code, title, hint:String
        let start:Point
        let heading, takeoff, landing:Double
        let finish:Finish
        var id:String { code.lowercased()+"-gap" }
        var axis:Point { [sin(heading),-cos(heading)] }
        var goal:Goal {
            Goal(id,title,hint,"From the pin, boost straight and release a full charge. "+finish.instructions,
                 start,50,heading:heading)
        }
        init(_ code:String,_ title:String,_ hint:String,_ start:Point,_ degrees:Double,
             _ takeoff:Double,_ landing:Double,_ finish:Finish) {
            self.code=code; self.title=title; self.hint=hint; self.start=start
            heading=degrees * .pi/180; self.takeoff=takeoff; self.landing=landing; self.finish=finish
        }
        // Both ends of one flight must be on the line. Leave enough room
        // to pick a different run-up, carve in the air or release a bit late.
        func crossed(_ flight:FreestyleRun.Flight,at end:Point) -> Bool {
            guard flight.peak>=1, flight.blocked<0.10,
                  simd_distance_squared(flight.start,start)<22*22 else { return false }
            let along=axis, across=Point(-along.y,along.x)
            let a=flight.start-start, b=end-start
            guard abs(dot(a,along)-takeoff)<=7.5, abs(dot(a,across))<=7,
                  abs(dot(b,along)-landing)<=10, abs(dot(b,across))<=10,
                  dot(b-a,along)>=(finish == .long ? 18:12) else { return false }
            switch finish {
            case .cross,.long: return true
            case .salute: return flight.salute
            case .roll: return flight.completed && abs(flight.trick)==1
            case .flip: return flight.completed && flight.trick==2
            }
        }
    }
    static let terrainGaps:[String:TerrainGap] = Dictionary(uniqueKeysWithValues: ([
        .init("OLYM","Mossy Crossing","Find a window in the ferns where the Hall of Mosses loop begins.",[-64.701,162.706],-50.625,10.4,33.8,.cross),
        .init("YOSE","Meadowlark","Look for a straight line through the long grass in Cook’s Meadow.",[-90.33,98.232],101.25,10.3,32.2,.long),
        .init("VOGS","Muley Launch","Find the red bench above the San Juan at Muley Point.",[-4731.413,4800.213],-151.875,10.2,34.7,.salute),
        .init("AMBO","Cinder Roll","Use the strip of pale sand beside Basalt Narrows.",[461.223,-870.708],180,10.4,34.7,.roll),
        .init("KELS","Slip Face","Set up on the high side of the saddle between dunes.",[254,815],67.5,10.7,36.3,.long),
        .init("ARTD","Watercolor Wash","Aim into the purple folds at Artists Palette.",[1797.518,-294.802],84.375,10.2,36.7,.cross),
        .init("SHEN","Autumn Traverse","Cut across the grassy slope near Pinnacles.",[87.972,1781.956],-90,9.9,34.2,.long),
        .init("ABBT","Lake Effect","Look downhill toward Abbott Lake from Sharp Top view.",[69.484,-212.928],-151.875,10.2,35.0,.salute),
        .init("LINN","Laurel Gap","Find the short opening beside the path at Looking back.",[1034.806,-46.051],5.625,9.9,29.7,.cross),
        .init("SMKY","Mill Run","Find the sunny strip between trees near Cable Mill.",[-27620.831,10432.673],-118.125,10.2,33.1,.flip),
        .init("AKAK","Waterfall Wave","Aim toward ʻAkaka Falls through the opening beside the rail.",[-559.316,165.038],-129.375,10.4,33.0,.salute),
        .init("HILO","Garden Hop","Cross the fork in the path at Liliʻuokalani Gardens.",[91.942,24.36],101.25,10.1,34.1,.cross),
        .init("HAVO","Lava Spring","Line up with a crease on the Kīlauea Iki crater floor.",[-5350.562,-7246.796],-5.625,9.8,34.8,.flip),
        .init("COCR","Pali Glider","Face the coast from the open slope near Kealakomo.",[3801.477,3663.99],-101.25,10.3,34.9,.long),
        .init("BOQU","Bluffside Wave","Follow the high bank below the river overlook.",[33757.597,4671.071],-101.25,10.5,33.4,.salute),
        .init("CHIS","Green Gulch Gap","Thread the shrubs at the mouth of Green Gulch.",[633.247,-7118.658],-56.25,10.4,32.7,.cross),
        .init("ROSS","Sotol Drop","Leave the pavement facing south at Sotol Vista.",[-10233.673,3140.666],180,10.2,36.7,.roll),
        .init("ELEN","River Arc","Follow the bend in the river at Terlingua Creek.",[-32973.783,8838.783],-123.75,10.2,32.3,.long),
        .init("WACA","Pine Thread","Find the space between the pines by Patio view.",[-378.568,1761.445],-78.75,10.9,34.3,.cross),
        .init("BONI","Cinder Flip","Use the black cinder slope beside the Cinder Hills road.",[-2525.745,11641.628],61.875,10.5,36.6,.flip),
        .init("WUPA","Horizon Line","Cross the scrub facing the Painted Desert horizon.",[9238.533,-62.271],33.75,11.8,39.3,.long),
        .init("GRCA","Grandview Salute","Look for an open landing on the rim at Grandview Point.",[-2008.775,2862.378],39.375,10.5,35.4,.salute),
        .init("BALD","Fern Flight","Find the fern beds by the Lady Bird Johnson Grove walk.",[-247.153,-1014.936],-33.75,10.0,31.1,.cross),
        .init("MEND","Headlands Hop","Cut southwest across the meadow beside the bluff path.",[-780.732,-464.251],-135,10.2,32.7,.cross),
        .init("PSUR","Sandbar Roll","Aim across the sand spit where the Little Sur meets the sea.",[403.09,1698.259],-50.625,10.5,37.2,.roll),
        .init("LEOC","South Beach Air","Look for a line along the water at South Beach.",[-106.119,2048.852],95.625,10.3,33.5,.salute),
        .init("AMPH","Sunset Pines","Look between the trunks along the walk at Sunset Point.",[-90.54,-220.715],78.75,10.3,33.9,.cross),
        .init("HOGB","Dome to Dome","Line up on the pale sandstone domes above the highway.",[-16450.79,5037.222],-78.75,10.6,37.3,.long),
        .init("LCYN","Canyon Encore","Find the opening under the red wall at Singing Canyon.",[-6441.194,1165.485],-101.25,10.6,37.1,.flip),
        .init("BURR","Fold Rider","Run the sandstone bench beside the Waterpocket Fold.",[17802.441,3136.313],-28.125,10.5,36.2,.long),
        .init("GOOS","River Bend Roll","Find the broad, flat bench above Red ledges.",[1846.721,11570.062],73.125,10.3,33.0,.roll),
        .init("VALL","Castle Air","Ride the open slope beneath Castle Butte.",[9488.612,-2786.271],-56.25,10.4,33.0,.flip),
        .init("MOKI","Red Shelf","Follow the red shelf across the face of the Dugway.",[110.289,353.309],50.625,10.4,36.3,.cross),
        .init("NABR","Kachina Crossing","Look for a sandstone lip off the Kachina Bridge trail.",[-8288.604,-35513.444],-174.375,10.4,36.4,.salute),
        .init("DIAB","Turquoise Turn","Find the strip of grass between the trees and Thunder Arm.",[1068.36,1683.805],123.75,10.8,35.2,.cross),
        .init("DECP","Driftwood Flight","Follow the tree line west along North Beach.",[-837.399,-291.401],-90,10.2,32.5,.long),
        .init("EBEY","Prairie Roll","Turn off the road into the open fields of Ebey’s Prairie.",[321.117,842.866],90,10.2,32.2,.roll),
        .init("SEQU","Granite Glide","Start on the open slope below Moro Rock.",[-227.645,1591.83],151.875,10.1,36.2,.salute),
        .init("KICA","Riverbank Skip","Follow the river past the boulders at Zumwalt Meadow.",[3667.953,-278.857],-168.75,10.2,35.5,.cross),
        .init("TIOG","High Country Flip","Look for a long stretch of open grass near Lembert Dome.",[-2693.109,722.04],-101.25,10.0,35.1,.flip)
    ] as [TerrainGap]).map { ($0.code,$0) })

    // The two trail surveys use local metres. Align each map jump with
    // its tested approach, just like the regional passports.
    static let olymGoals: [Goal] = [
        stamp("olym-hello","Canopy Wave","Start among the ferns at the Hall of Mosses.",.salute,[-98.184,49.184],50,heading:-140.625),
        stamp("olym-camp","Campground Flyer","Find the clearing at Hoh Campground.",.longJump,[-40.922,798.39],60,heading:84.375),
        stamp("olym-river","Hoh Express","Head out from the Hoh River Trail.",.sprint,[308.923,38.672],52,heading:112.5),
        stamp("olym-spruce","Spruce Flip","Look for a gap in the trees beside the Spruce Nature Trail.",.flip,[406.917,505.233],57,heading:-28.125),
        stamp("olym-loop","Little Loop Lift","Take off west of the Hoh Mini-Loop.",.boostJump,[-184.727,288.395],60,heading:-95.625)
    ]
    static let yoseGoals: [Goal] = [
        stamp("yose-sentinel","Sentinel Salute","Cross the grass southeast of Sentinel Bridge.",.salute,[206.539,295.151],60,heading:140.625),
        stamp("yose-bank","Bank Shot","Launch along the river near Northside Drive.",.boostJump,[-364.516,-60.743],55,heading:78.75),
        stamp("yose-south","Valley Roll","Use the open meadow off Southside Drive.",.roll,[630.098,336.593],68,heading:-5.625),
        stamp("yose-falls","Free Fall","Face the valley near Lower Yosemite Fall Trail.",.air,[-278.053,-543.927],68,heading:174.375),
        stamp("yose-gold","Golden Hour Flip","Look for the gold trees off the bike path.",.flip,[511.165,-188.447],66,heading:-118.125)
    ]
    static func goals(for park:String) -> [Goal] {
        let original=arrivalGoals(for:park)
        guard let gap=terrainGaps[park] else {return original}
        // Append only. Saved IDs, sticker positions and all arrival indexes
        // keep their original meanings as new terrain challenges are added.
        return original+[gap.goal]
    }
    private static func arrivalGoals(for park:String) -> [Goal] {
        switch park {
        case "OLYM": olymGoals
        case "YOSE": yoseGoals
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
        case "BOQU": boquGoals
        case "CHIS": chisGoals
        case "ROSS": rossGoals
        case "ELEN": elenGoals
        case "WACA": wacaGoals
        case "BONI": boniGoals
        case "WUPA": wupaGoals
        case "GRCA": grcaGoals
        case "BALD": baldGoals
        case "MEND": mendGoals
        case "PSUR": psurGoals
        case "SEQU": sequGoals
        case "KICA": kicaGoals
        case "TIOG": tiogGoals
        case "DIAB": diabGoals
        case "DECP": decpGoals
        case "EBEY": ebeyGoals
        case "GOOS": goosGoals
        case "VALL": vallGoals
        case "MOKI": mokiGoals
        case "NABR": nabrGoals
        case "AMPH": amphGoals
        case "HOGB": hogbGoals
        case "LCYN": lcynGoals
        case "BURR": burrGoals
        case "LEOC": leocGoals
        case "JOTR","SKUL","JUMB": goals
        default: []
        }
    }
}
