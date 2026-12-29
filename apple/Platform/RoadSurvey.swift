import Foundation
import Observation

enum RoadStudy: String, CaseIterable, Sendable {
    case amboy = "amboy-crater", kelso = "kelso-dunes", artists = "artists-drive"

    case skyline = "skyline-drive", peaks = "peaks-of-otter", linn = "linn-cove-viaduct", smokies = "great-smoky-mountains"

    case falls = "akaka-falls", bay = "hilo-bay", summit = "hawaii-volcanoes", coast = "chain-of-craters"

    case boquillas = "boquillas-canyon", chisos = "chisos-basin", ross = "ross-maxwell", elena = "santa-elena-canyon"

    case walnut = "walnut-canyon", sunset = "sunset-crater", wupatki = "wupatki", grandview = "grand-canyon-south-rim"

    case grove = "redwood", heeser = "mendocino-headlands", pointSur = "point-sur", carrillo = "leo-carrillo"

    case bryce = "bryce-canyon", hogback = "hogback", longCanyon = "long-canyon", switchbacks = "burr-trail-switchbacks"

    case goosenecks = "goosenecks", valley = "valley-of-the-gods", moki = "moki-dugway", bridges = "natural-bridges"

    case diablo = "diablo-lake", deception = "deception-pass", ebeys = "ebeys-landing"

    case sequoia = "sequoia", kings = "kings-canyon", tioga = "tioga-pass"

    var sierra:Bool { (34...36).contains(index) }
    var passage:Bool { (31...33).contains(index) }
    var index:Int { Self.allCases.firstIndex(of:self)! }
    var island:Bool { (7...10).contains(index) }
    var bend:Bool { (11...14).contains(index) }
    var arizona:Bool { (15...18).contains(index) }
    var california:Bool { (19...22).contains(index) }
    var staircase:Bool { (23...26).contains(index) }
    var canyonCountry:Bool { (27...30).contains(index) }
    var ridge:Bool { index>=3 }
    var code:String { ["AMBO","KELS","ARTD","SHEN","ABBT","LINN","SMKY","AKAK","HILO","HAVO","COCR","BOQU","CHIS","ROSS","ELEN","WACA","BONI","WUPA","GRCA","BALD","MEND","PSUR","LEOC","AMPH","HOGB","LCYN","BURR","GOOS","VALL","MOKI","NABR","DIAB","DECP","EBEY","SEQU","KICA","TIOG"][index] }
    var title:String { ["Amboy Crater","Kelso Dunes","Artists Drive","Skyline Drive","Abbott Lake","Linn Cove Viaduct","Fighting Creek",
        "ʻAkaka Falls","Hilo Bay","Crater Rim Drive","Chain of Craters Road",
        "Boquillas Canyon","Chisos Basin","Ross Maxwell Scenic Drive","Santa Elena Canyon",
        "Walnut Canyon","Sunset Crater Volcano","Wupatki","Grand Canyon South Rim",
        "Lady Bird Johnson Grove","Heeser Drive","Highway 1","Mulholland to North Beach",
        "Navajo Loop","The Hogback","Long Canyon","Burr Trail Switchbacks",
        "San Juan Rim","Valley of the Gods","Moki Dugway","Bridge View Drive",
        "Diablo Lake","Deception Pass","Ebey’s Landing",
        "Sequoia","Kings Canyon","Tioga Pass"][index] }
    var area:String { ["Route 66","Mojave National Preserve","Death Valley National Park",
        "Shenandoah National Park","Peaks of Otter · Blue Ridge Parkway","Grandfather Mountain · Blue Ridge Parkway",
        "Great Smoky Mountains · Sugarlands Explore trail",
        "Hāmākua Coast · Rainforest loop","Waiākea Peninsula · Liliʻuokalani Gardens",
        "Hawaiʻi Volcanoes · Summit","Hawaiʻi Volcanoes · Hōlei Pali to the Pacific",
        "Big Bend National Park · Texas","Big Bend National Park · Texas",
        "Big Bend National Park · Texas","Big Bend National Park · Texas",
        "Walnut Canyon National Monument · Arizona","Sunset Crater Volcano National Monument · Arizona",
        "Wupatki National Monument · Arizona","Grand Canyon National Park · Arizona",
        "Redwood National and State Parks · California","Mendocino Headlands State Park · California",
        "Point Sur State Historic Park · California","Leo Carrillo State Park · California",
        "Bryce Canyon National Park · Utah","Grand Staircase–Escalante National Monument · Utah","Grand Staircase–Escalante National Monument · Utah","Capitol Reef National Park · Utah",
        "Goosenecks State Park · Utah","Bears Ears National Monument · Utah","Cedar Mesa · UT 261 · Utah","Natural Bridges National Monument · Utah",
        "Ross Lake National Recreation Area · Washington","Deception Pass State Park · Washington",
        "Ebey’s Landing National Historical Reserve · Washington",
        "Sequoia National Park · California","Kings Canyon National Park · California",
        "Yosemite National Park · California"][index] }
    var heading:Float { [2.76,3.1,-1.32,1.78,1.03,2.83,-0.44,0.18,0.70,0.45,0.37,0.14,1.1,1.32,-0.38,1.38,0.42,-0.41,0.15,-0.3,0.56,1.36,2.27,0.37,-0.54,0.92,1.29,1.77,2.57,-1.94,1.88,2.47,1.83,2.58,1.32,2.49,2.17][index] }
    var scale:Float { [4.6,3.2,1.9,1.68,1.74,1.22,1.58,0.84,4.2,1.37,1.68,2.65,1.16,1.37,1.79,2.69,1.67,1.93,1.18,2.47,2.86,1.37,1.61,2.4,1.63,1.62,1.78,1.81,2.23,1.37,1.63,1.87,2.05,2.13,1.63,1.26,1.51][index] }
    var wideScale:Float { [11,4,1.6,2.5,1.6,1.7,2.5,2.2,6.5,1.6,1.6,2.6,2.6,2.6,2.6,2.1,2.3,2.3,1.77,2.21,2.66,1.84,1.97,2.14,1.81,1.94,1.77,2.1,2.1,2.1,2.1,2.12,2.08,2.23,1.48,1.2,1.47][index] }
    var routePitch:Float { [2,3,4,4,1,3,1,1,1,4,5,4,4,4,4,2,1,4,4,1,1,4,3,1,3,3,2,3,3,2,3,3,3,2,2,3,4][index] }
    var regionPitch:Float { [16,16,16,16,8,12,32,8,4,16,16,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32][index] }

    struct Stop: Sendable {
        let distance: Float
        let title, note: String
        init(_ distance:Float,_ title:String,_ note:String) {
            self.distance=distance
            self.title=title
            self.note=note
        }
    }
    // Interpretive stops on the stage. Distances follow the
    // original station axis. The Palette spur is not part of the race line.
    var stops: [Stop] {
        switch self {
        case .amboy:
            [Stop(0,"Route 66","Look left across the lava field for the black cone."),
             Stop(565,"Crater Road","The line turns southwest toward the monument."),
             Stop(1455,"Lava apron","A sandy path threads between low ridges of basalt."),
             Stop(3460,"Western breach","The steep climb leads through a break in the cone."),
             Stop(4491,"South rim","Two pale patches lie inside the bowl below the finish.")]
        case .kelso:
            [Stop(0,"Dunes Road","The first long bend drops away toward the sand."),
             Stop(1360,"Trailhead","The line leaves the gravel and slips between the fences."),
             Stop(2220,"Low dunes","The sand bottoms out here before the long climb."),
             Stop(3570,"The shoulder","A fold in the dune hides the highest crest."),
             Stop(3893,"High crest","The field of dunes stretches out to the west.")]
        case .artists:
            [Stop(0,"South entrance","The climb begins below sea level on the valley floor."),
             Stop(4855,"High shelf","The road crests the fan and turns into the cuts."),
             Stop(5615,"Pale wash","Sediment spills across a sharp dip in the asphalt."),
             Stop(6977,"Palette turn","The painted folds hide behind a ridge on the side spur."),
             Stop(10250,"Lower cuts","The road slips between tight rock walls."),
             Stop(14194,"Salt flats","A final descent opens onto the floor of Death Valley.")]
        case .skyline:
            [Stop(0,"Thornton Gap","Climb south toward Marys Rock on the first long bend."),
             Stop(915,"Marys Rock Tunnel","The line runs through the mountain. Stay in the light between the stone curbs."),
             Stop(1275,"Tunnel Overlook","The trees open up just beyond the portal."),
             Stop(2073,"Buck Hollow","Look east over the ledge before the road turns inland."),
             Stop(2418,"Hazel Mountain","The granite shoulder gives way to a long wooded climb."),
             Stop(5716,"Pinnacles","Follow the wall along the crest."),
             Stop(6774,"Skyline saddle","Finish on the ridge. The next guided drive starts here in Explore.")]
        case .peaks:
            [Stop(0,"West meadow","One turn of the lake, starting on the meadow side. The race runs three laps."),
             Stop(261,"Sharp Top view","Look south. The summit appears twice when the water is still."),
             Stop(472,"Lodge plaza","Cross the wooden span between the lodge wings."),
             Stop(839,"Across the dam","Turn at the far end of the lake and follow the tree line."),
             Stop(1471,"Back to the meadow","The woods give way to the open bank at the end of the lap.")]
        case .linn:
            [Stop(0,"Rough Ridge","Take the southbound parkway along the face of Grandfather Mountain."),
             Stop(609,"Wilson Creek","The road bends back to the mountainside."),
             Stop(1486,"Grandfather Mountain","Climb through the trees toward the high point."),
             Stop(2110,"Linn Cove Viaduct","Follow the banked deck around the cliff. The valley floor lies below the piers."),
             Stop(2627,"South approach","Look back from the visitor center or take the path under the deck in Explore."),
             Stop(3755,"Southern bend","Finish beyond the creek on the far side of the crossing.")]
        case .falls:
            [Stop(0,"Fern hollow","Drop from the entrance into a tight turn beneath the ferns."),
             Stop(141,"Kahūnā","Look north through the break in the trees for the first cascade."),
             Stop(268,"Fern bridge","Straighten up before crossing the stream."),
             Stop(397,"ʻAkaka Falls","The gorge opens on the right. Take the balcony path in Explore to see the pool."),
             Stop(570,"Upper bridge","The last stream runs under the boards on the climb."),
             Stop(713,"Park entrance","Return to the start. The race runs three laps.")]
        case .bay:
            [Stop(0,"Banyan Drive","Leave the trees for the edge of the gardens."),
             Stop(231,"Lihiwai Street","Follow the turn between the pond and the seawall."),
             Stop(410,"Hilo Bay","Open water on the left. Look across the bay as the road bends east."),
             Stop(583,"Mokuʻola","Explore takes a rebuilt footbridge out to the island. The race stays on shore."),
             Stop(803,"Garden return","Follow the trees inland. The pond comes back into view."),
             Stop(1040,"Under the banyans","Complete a lap of Liliʻuokalani Gardens.")]
        case .summit:
            [Stop(0,"Uēkahuna","The stage starts near the high western rim."),
             Stop(480,"Kīlauea Overlook","The turnout leads back towards the caldera."),
             Stop(2579,"Steam Vents","Look for a wisp of steam in the grass."),
             Stop(4087,"Summit junction","Keep to Crater Rim Drive as it bends through the forest."),
             Stop(6043,"Kīlauea Iki","Take the overlook in Explore. The trail descends onto the cooled lava lake."),
             Stop(7757,"Cinder forest","The forest breaks around the cinders beneath Puʻupuaʻi."),
             Stop(8719,"Devastation","Finish near the junction with Chain of Craters Road.")]
        case .coast:
            [Stop(0,"High shelf","Start on the high road just above Kealakomo."),
             Stop(704,"Kealakomo","The lookout faces the coastal plain and the ocean beyond."),
             Stop(4408,"Hōlei Pali","Watch for the first long turn on the face of the escarpment."),
             Stop(7980,"Low switchback","A second turn takes the road out towards the plain."),
             Stop(10674,"Coastal plain","Look back inland at the wall of the pali."),
             Stop(12574,"Pacific shore","Follow the edge of the lava above the breaking waves."),
             Stop(14614,"Coastal finish","The timed stage ends before the turnaround. Continue to the bluff in Explore.")]
        case .boquillas:
            [Stop(0,"East road","Start just east of the Rio Grande Village junction."),
             Stop(960,"Low ridge","A run of shallow rises hides the next dip."),
             Stop(2850,"Limestone crest","The ledges across the river come into view."),
             Stop(3670,"Village overlook","Look for the short loop on the river side."),
             Stop(4153,"River bluff","In Explore, take the spur for a view toward the canyon."),
             Stop(5500,"Boquillas","The finish sits above the trailhead loop.")]
        case .chisos:
            [Stop(0,"Green Gulch","Start the long climb toward the trees."),
             Stop(2890,"Woodland","The road steepens as the hillside closes in."),
             Stop(4515,"First hairpin","Slow before the sharp bend beneath the pass."),
             Stop(4860,"Panther Pass","Find the Lost Mine path opposite Casa Grande."),
             Stop(5230,"Switchbacks","Brake early for two descending hairpins."),
             Stop(6280,"Basin rim","Explore the separate Window View loop below the finish.")]
        case .ross:
            [Stop(0,"High grass","Climb the last rise to Sotol Vista."),
             Stop(1961,"Sotol Vista","The canyon mouth lies almost fifteen miles west of the lookout."),
             Stop(3460,"First bend","Follow the first of two descending curves."),
             Stop(3875,"Double back","The turn opens into a long downhill straight."),
             Stop(7155,"Burro Mesa","The turnoff leads to a path into the box canyon."),
             Stop(7820,"Lower bench","Continue to Mule Ears and Castolon in Explore.")]
        case .elena:
            [Stop(0,"River terrace","Follow the floodplain west from Castolon."),
             Stop(458,"Dry crossing","A short bridge carries the road over the wash."),
             Stop(3623,"Dorgan–Sublett","A trail leaves the road here above the river."),
             Stop(5423,"River landing","In Explore, follow the gravel spur into the trees."),
             Stop(7205,"Canyon overlook","Look up to see where the river cuts through the escarpment."),
             Stop(7492,"Old Maverick","The gravel road circles back to the top of Ross Maxwell."),
             Stop(7950,"Santa Elena","Follow the footpath from the parking loop to the riverbank.")]
        case .walnut:
            [Stop(0,"Pines to the rim","Enter the forest on Walnut Canyon Road."),
             Stop(416,"Pine bend","Take the long curve under the branches."),
             Stop(1656,"The rise","Let the incline bring the speed down."),
             Stop(2170,"The clearing","The view opens for a moment in the pines."),
             Stop(3100,"Juniper bend","Follow the lower trees into the turn."),
             Stop(4210,"West turn","Set up for the final sweep."),
             Stop(4455,"Rim approach","The visitor loop and Rim Trail continue in Explore.")]
        case .sunset:
            [Stop(0,"Lava Flow Trail","The original circuit returns for a short lap."),
             Stop(270,"Dark ground","Look for the bend against the lava."),
             Stop(545,"On the flow","Settle the kart between turns."),
             Stop(966,"The climb","Keep momentum up the last pitch."),
             Stop(1028,"Western hairpin","Make room for the tight return."),
             Stop(1090,"The line","Drive to Cinder Hills in Explore.")]
        case .wupatki:
            [Stop(0,"Open grass","Start across the open valley."),
             Stop(790,"Red ground","The road turns across the low country."),
             Stop(1652,"Visitor turn","Stay on the main road past the public turn."),
             Stop(3005,"Grassland","Watch for Doney Mountain to the west."),
             Stop(4690,"Long grade","The road begins to climb."),
             Stop(6906,"The shelf","Carry speed into the steepest pitch."),
             Stop(8700,"Doney climb","Look back across the desert in Explore.")]
        case .grandview:
            [Stop(0,"Desert View Drive","Run east along the wooded rim."),
             Stop(1100,"Pine shade","Stay with the road through the trees."),
             Stop(2550,"The ridge","Climb toward the high country."),
             Stop(4342,"The rise","The road lifts through the pines."),
             Stop(6797,"Grandview turn","Brake for the sharp left off the main drive."),
             Stop(7370,"Last trees","Follow the spur down to the point."),
             Stop(7825,"Grandview Point","The canyon opens beyond the checkered line.")]
        case .grove:
            [Stop(0,"Lady Bird Johnson Grove","A lap among old-growth redwoods."),
             Stop(245,"The first rise","Ease into the bend under the canopy."),
             Stop(582,"Grove loop","Follow the outer edge of the grove."),
             Stop(935,"Back through the forest","The road folds back through the trees."),
             Stop(1386,"Grove entrance","Explore starts on Bald Hills Road below the footbridge.")]
        case .heeser:
            [Stop(0,"Heeser Drive","Head west from the edge of town."),
             Stop(304,"West bend","Turn south along the outer bluff."),
             Stop(765,"Goat Island","Look right across the water."),
             Stop(1025,"Little Lake","The road folds inland around the cove."),
             Stop(1470,"The village","Pass the first homes on the way back into town."),
             Stop(1899,"Lansing","Set up for the return along the north side."),
             Stop(2375,"North rise","Climb back toward the meadow."),
             Stop(2818,"Heeser Drive","Cross the line at the head of the straight.")]
        case .pointSur:
            [Stop(0,"Highway 1","Start south above the Pacific."),
             Stop(710,"Rocky Creek","Cross the first concrete arch."),
             Stop(1730,"Bixby Creek","The road straightens over the main span."),
             Stop(2750,"The climb","Climb along the exposed coast."),
             Stop(3710,"Hurricane Point","Look back towards Bixby in Explore."),
             Stop(5000,"Long descent","Leave room for the tightening bends."),
             Stop(7120,"Little Sur River","Cross the valley above the river mouth."),
             Stop(8140,"Sand hills","Follow the last long coastal curves."),
             Stop(9460,"Point Sur","Find the lightstation out on the rock."),
             Stop(10400,"The straight","The checkered line is on the highway before the gate.")]
        case .carrillo:
            [Stop(0,"Mulholland Highway","Follow the canyon toward the Pacific."),
             Stop(715,"Upper bends","Link the first pair of turns."),
             Stop(1750,"Canyon floor","Follow the long sweep beside the creek."),
             Stop(3100,"Sequit rise","Climb through the next set of curves."),
             Stop(4060,"The notch","Set up for the descent."),
             Stop(5110,"Lower bends","Watch for the tightening turns."),
             Stop(6708,"Pacific Coast Highway","Turn left and take the upper crossing."),
             Stop(6992,"Park entrance","Turn left again into the park."),
             Stop(7399,"Under the highway","Return under the same bridge at creek level."),
             Stop(8242,"North Beach","Finish at the west end of the beach road.")]
        case .bryce:
            [Stop(0,"Sunset Point","Start just below the rim."),
             Stop(207,"Thor’s Hammer","Look left across the gap below the cap."),
             Stop(678,"Two Bridges","The opening sits in a short gully."),
             Stop(917,"Queen’s Garden","Stay on the Navajo Loop at the low junction."),
             Stop(1424,"Wall Street","Take the turns under the tall fins."),
             Stop(1800,"The last climb","Come back into the light at Sunset Point.")]
        case .hogback:
            [Stop(0,"The descent","Drop from the shelf toward the river."),
             Stop(615,"Escalante River","Straighten the kart before the bridge."),
             Stop(2562,"Calf Creek","Pass the turn into the cottonwoods."),
             Stop(4610,"High shelf","Carry speed up the pale sandstone."),
             Stop(7980,"The domes","The road breaks clear of the canyon."),
             Stop(8218,"The Hogback","The ground falls away on both sides."),
             Stop(9990,"Last ridge","Stay with the byway over the crest.")]
        case .longCanyon:
            [Stop(0,"The Gulch","The road turns north toward the first wall."),
             Stop(835,"Inside wall","The next apex hides behind a buttress."),
             Stop(1505,"Singing Canyon","Walk in from the turnout in Explore."),
             Stop(4415,"Wingate","Look up at the pale lip of the red cliff."),
             Stop(5988,"The alcove","The darkest part of the wall is alongside the wash."),
             Stop(9425,"Exit towers","Carry speed through the last turn."),
             Stop(10780,"East gate","Follow the light out to the bench.")]
        case .switchbacks:
            [Stop(0,"Capitol Reef","Take the gravel east toward the Fold."),
             Stop(1798,"Upper Muley","Pass the wash on the left."),
             Stop(3690,"Waterpocket Fold","Watch for the road on the far slope."),
             Stop(4164,"First return","The lower traverse is just across the gap."),
             Stop(4848,"Two turns down","Look down the canyon for the leaders."),
             Stop(5630,"The narrows","Keep the kart inside the rock walls."),
             Stop(6230,"Strike Valley","Finish before the Notom junction.")]
        case .goosenecks:
            [Stop(0,"Utah 316","Follow the paved road south towards the state park."),
             Stop(310,"The elbow","Come out of the first turn on a short rise."),
             Stop(1275,"Alhambra Rock","Look south for the dark rock beyond the desert."),
             Stop(2719,"Last rise","The canyon opens below the road."),
             Stop(3020,"Overlook turn","The asphalt runs out at the hairpin."),
             Stop(3420,"Rim camp","Look for canvas along the edge of the gravel."),
             Stop(4255,"East rim","Finish on the high ground above the San Juan.")]
        case .valley:
            [Stop(0,"Castle Butte","Take the west half of Valley of the Gods Road."),
             Stop(860,"The notch","Follow the gravel close to the wall."),
             Stop(2980,"Red ramparts","A long bend looks back towards the high ground."),
             Stop(5330,"West of the wash","Look for a single pillar at the edge of the mesa."),
             Stop(8390,"Dry wash","A pale strip of sand crosses the road."),
             Stop(10210,"Open floor","Let the kart run out onto the flats."),
             Stop(13376,"The next climb","Find the line across the face of Cedar Mesa."),
             Stop(14785,"West entrance","The Dugway rises above the Utah 261 junction.")]
        case .moki:
            [Stop(0,"The foot","Head north from Valley of the Gods Road."),
             Stop(607,"End of the pavement","The gravel begins at the base of the climb."),
             Stop(1314,"First hairpin","Look through the turn to the lower shelf."),
             Stop(2455,"The trough","Two climbing turns double back above the valley."),
             Stop(3060,"The shelf","Find the road you just raced on the valley floor."),
             Stop(3988,"White cap","The wall changes from red to pale cream."),
             Stop(5140,"Cedar Mesa","The road levels out at the top.")]
        case .bridges:
            [Stop(0,"Bridge View Drive","Follow the one-way loop towards White Canyon."),
             Stop(955,"Sipapu","Leave the kart here in Explore for the first overlook."),
             Stop(1975,"Upper Sipapu Trail","The trail below leads towards the span."),
             Stop(2768,"White Canyon","Watch the road swing back through the junipers."),
             Stop(5615,"Kachina","Look beyond the turn into the bend of the creek."),
             Stop(7809,"Armstrong Canyon","The last wide sweep heads east."),
             Stop(8701,"Owachomo","A trail descends under the thinnest of the three bridges."),
             Stop(9100,"Juniper flats","A short climb ends the trip above the canyon.")]
        case .diablo:
            [Stop(0,"North Cascades Highway","Start on the shelf above Diablo Lake."),
             Stop(960,"Across the water","The shore curves east toward Thunder Arm."),
             Stop(1960,"Colonial Peak","Follow the trees south toward the high ridges."),
             Stop(3080,"The descent","Leave room for a long braking run."),
             Stop(4245,"Colonial Creek","The campground road splits off on the right."),
             Stop(4440,"Thunder Arm","Cross the low bridge just above the water."),
             Stop(6020,"The climb","Follow the eastern arm uphill."),
             Stop(6718,"Diablo Lake Overlook","Walk to the rock shelf from the turnout in Explore."),
             Stop(7139,"Upper bend","The finish sits beyond the overlook.")]
        case .deception:
            [Stop(0,"Fidalgo Island","Follow State Route 20 toward the crossing."),
             Stop(1124,"Pass Lake","The road runs beside the water."),
             Stop(2499,"Rosario Road","In Explore, take the turn down to Bowman Bay."),
             Stop(3565,"Canoe Pass","The short arch leads to Pass Island."),
             Stop(3750,"Pass Island","Hold the bend between the spans."),
             Stop(3900,"Deception Pass","Cross to Whidbey on the longer steel bridge."),
             Stop(4987,"West Beach turn","Turn right off the highway into the park."),
             Stop(5680,"Cranberry Lake","Keep the lake on the left."),
             Stop(6373,"West Beach","The race ends on the approach to the shore.")]
        case .sequoia:
            [Stop(0,"Generals Highway","Descend from the Wolverton junction into Giant Forest."),
             Stop(742,"General Sherman","The short path from the highway leads to the foot of the tree."),
             Stop(1605,"Giant Forest","Link the bends beneath the canopy."),
             Stop(3788,"Round Meadow","A clearing opens off the highway."),
             Stop(4200,"Giant Forest Museum","Leave the highway for the Crescent Meadow road."),
             Stop(5805,"Through the grove","Hold the inside of the narrow turns."),
             Stop(6355,"Moro Rock turn","The loop road leads to the summit steps in Explore."),
             Stop(6766,"Tunnel Log","Aim down the centre of the opening in the fallen tree."),
             Stop(8278,"Crescent Meadow","The path to Tharp’s Log starts beyond the finish.")]
        case .kings:
            [Stop(0,"Road’s End","Follow the river down the canyon."),
             Stop(1074,"Zumwalt Meadow","A footbridge crosses the South Fork here."),
             Stop(1633,"Granite Creek","The side stream cuts under the byway."),
             Stop(2827,"Grand Sentinel","Look back up the valley from the bend."),
             Stop(3589,"Roaring River Falls","A short path leads from the road to the pool."),
             Stop(7128,"Moraine","Pass the turn into the campground."),
             Stop(8435,"Cedar Grove","Take the turn off the byway for the lodge."),
             Stop(8720,"South Fork","Cross the river and turn west along the north bank."),
             Stop(11772,"Lewis Creek","The finish sits at the western end of North Side Road.")]
        case .tioga:
            [Stop(0,"Tioga Road","Start at the western end of the meadows."),
             Stop(522,"Pothole Dome","Look for the smooth granite above the road."),
             Stop(2215,"Tuolumne Meadows","Follow the long bend below Cathedral Peak."),
             Stop(3097,"Old Tioga Road","Cross the meadow on foot in Explore to find the stone lodge."),
             Stop(4610,"Tuolumne River","Cross the bridge below Lembert Dome."),
             Stop(5420,"Lembert Dome","The road begins the climb to the pass."),
             Stop(7838,"Dana Fork","Trace the river uphill through the pines."),
             Stop(13778,"Dana Meadows","The high slopes of Mount Dana rise above the grass."),
             Stop(15832,"Tioga Pass","Finish at the crest. In Explore the road drops east to Tioga Lake.")]
        case .ebeys:
            [Stop(0,"Engle Road","Start south across the open prairie."),
             Stop(1710,"Hill Road","Turn right for the coast. The ferry road goes straight."),
             Stop(2750,"Above the strait","The descent begins at the end of the fields."),
             Stop(3550,"Beach turn","Brake early and look up the returning lane."),
             Stop(3975,"The climb","Leave the water for the farm road."),
             Stop(5163,"Cook Road","The lane continues north past the junction."),
             Stop(5860,"Terry Road","A quick turn takes you back toward Coupeville."),
             Stop(6270,"South Main","Turn south to finish the loop."),
             Stop(6888,"Prairie straight","Cross the line in the direction you started.")]
        case .smokies:
            [Stop(0,"Fighting Creek","Follow the Explore loop at Sugarlands. Roaring Fork and Cades Cove have their own starts."),
             Stop(320,"Forest bend","The trail climbs gently into the hardwoods."),
             Stop(525,"John Ownby Cabin","Look for the timber porch beside the turn."),
             Stop(794,"Return through the trees","The high side of the loop turns back toward Sugarlands."),
             Stop(1312,"Cataract Falls turn","Take the spur in Explore to reach the signed junction."),
             Stop(1389,"Loop entrance","Back at the fork. Choose Quick Race for the Fighting Creek circuit.")]
        }
    }
}

@MainActor @Observable final class RoadSurvey {
    let terrain: RoadTerrain
    struct View: Equatable, Sendable { var wide=false, turn=0 }
    private(set) var lens=View()
    private(set) var frame:RoadTerrain.Frame?
    private(set) var displayed:View?
    private(set) var failed=false
    private(set) var index=0
    private(set) var stop=0
    let marks:[Int]

    init(_ terrain: RoadTerrain) {
        self.terrain=terrain
        let route=terrain.route
        marks=terrain.place.stops.map { place in
            route.indices.min { abs(route[$0].w-place.distance) < abs(route[$1].w-place.distance) } ?? 0
        }
    }

    var place:RoadStudy { terrain.place }
    var point:SIMD4<Float> { terrain.route[index] }
    var distance:Float { terrain.route.last?.w ?? 0 }
    var fraction:Double { Double(point.w/distance) }
    func select(_ i:Int) {
        index = min(max(0,i),terrain.route.count-1)
        stop = marks.lastIndex(where:{ $0 <= index }) ?? 0
    }
    func seek(_ fraction:Double) {
        guard fraction.isFinite else { return }
        let target=Float(min(max(0,fraction),1))*distance
        select(terrain.route.indices.min { abs(terrain.route[$0].w-target)<abs(terrain.route[$1].w-target) } ?? 0)
    }
    func step(_ delta:Int) {
        if delta < 0, index > marks[stop] { select(marks[stop]); return }
        select(marks[(stop+marks.count+delta)%marks.count])
    }
    func input(_ key: PadKey) {
        switch key {
        case .left,.lb: step(-1)
        case .right,.rb,.accept: step(1)
        case .west: lens.wide.toggle()
        case .north: lens.turn=(lens.turn+1)%4
        case .up: seek(fraction+0.02)
        case .down: seek(fraction-0.02)
        default: break
        }
    }

    // SwiftUI cancels the previous request when the lens changes. Publish
    // the map and its matching projection together, including after reentry.
    func load() async {
        let target=lens, source=terrain
        failed=false
        let job=Task.detached(priority:.userInitiated) { try source.render(wide:target.wide,turn:target.turn) }
        let result=await withTaskCancellationHandler { await job.result } onCancel: { job.cancel() }
        guard !Task.isCancelled, target==lens else { return }
        switch result {
        case .success(let value): frame=value; displayed=target
        case .failure: failed=true
        }
    }
    func renderForReview() throws {
        frame=try terrain.render(wide:lens.wide,turn:lens.turn)
        displayed=lens
    }
}
