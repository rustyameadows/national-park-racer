import {guideLink} from '../src/guide-maps.mjs';
import {cases,ridge,islands,texas,canyon,california,staircase,sierra,passage,mesa,picker} from '../src/game.mjs';
import {locationFor} from '../src/locations.mjs';
import {page,section as h,link,media,gallery,video,facts,table,fold,esc,p,columns} from '../src/blocks.mjs';

const session='apple/Parkbound/ExploreSession.swift', drive='apple/Parkbound/Drive.swift',
      tricks='apple/World/Freestyle.swift', camera='apple/Platform/VisitCamera.swift',
      book='apple/Platform/Fieldbook.swift', outings='apple/Platform/Outings.swift';

const hidingPlaces=series=>Object.values(series).reduce((sum,area)=>
  sum+area.outpost.sites.reduce((n,site)=>n+site.points.length,0),0);

function visitCount(areas){
  const atlases=Object.values(areas).map(a=>a.atlas);
  const drives=atlases.flatMap(a=>a.guides).length;
  const free=atlases.flatMap(a=>a.stops).length-drives;
  return free+' free starts and '+drives+' guides';
}

const mesaShortcut=picker[0]==='SKUL' && picker.at(-1)==='NABR' ?
  'In the Explore picker, move left once from Skull Rock to select Bridge View Drive. ':'';
const roam=page('explore/free-roam','Free roam & scenic drives',
  'Choose a trailhead and start behind the wheel, on foot or with a guide. You can change your mind at the next bend.',
  gallery([
    ['utah/00-hud','Moki Dugway · The view over the valley from a free drive.'],
    ['places/jumb-drive','Jumbo Rocks · Driving into the campground.'],
    ['flight/jotr-foot','Hidden Valley · Walking at ground level.'],
    ['flight/olym-ground','Hall of Mosses · The trail starts by the ranger station.'],
    ['flight/yose-ground','Cook’s Meadow · The boardwalk through the meadow.']
  ]),
  h('Three ways to travel',
    facts([
      ['Free drive','Hold the accelerator or boost from a standstill. Leave the road where the terrain allows it. On solid ground, V or a click of the left stick steps out.'],
      ['On foot','Move relative to the camera. Hold Shift or a trigger to run. Stop on a flat patch with space around you and use the same step-out button to get back in.'],
      ['Guided visit','Follow the route automatically. Look around at a stop to pause the countdown. Take over with movement or resume the guide with G or a tap of D-pad down.']
    ])),
  h('Off the road',
    'Try Heeser Drive at Mendocino Headlands. Hold boost, turn left for about half a second and straighten out across the grass. Hold a bumper or Space until the jump meter fills, then release. Keep the boost on and look for a clear landing beyond the next rise.',
    gallery([
      ['roam/mend-arrival','Heeser Drive · The ordinary Free drive start.'],
      ['roam/mend-jump-1','Across the shoulder · First landing in the grass.'],
      ['roam/mend-jump-2','Second landing · A clean link adds 250 points.'],
      ['roam/mend-jump-4','Fourth landing · The off-road bonus reaches 750.']
    ]),
    'The kart and driver can leave the road in every Explore area. Look for a low bank, a clearing or a break in the trees. Cliffs, deep water, solid objects and the edge of the survey still stop you. The map and free camera can place you on clear ground between roads.',
    facts([
      ['Back to road','Open Activities and press T or click the left stick. On foot and in trail areas the same shortcut reads Back to trail.'],
      ['Undo travel','In Activities, press U or click the right stick to return to the spot you left. It works after a map jump, a camera landing or a trip back to the road.'],
      ['8BitDo Zero 2','With Activities open, hold Select and tap A to rejoin or B to undo.']
    ])),
  h('Finding a route',
    `Browse ${link('world/areas','Explore areas by park and state')}. In the game, M or View opens the map. A pin gives a straight bearing to the destination. The path around a boulder is up to the driver. On a local trail map, red traces the guided loop and teal traces the way you came.`,
    gallery([
      ['menus/smky-visit','Great Smoky Mountains · Opening at Grotto Falls.'],
      ['ridge/linn-05-hud','Linn Cove · The lower trail beneath the Parkway.'],
      ['utah/00-atlas','Southern Utah · The atlas connects the road to the overlooks.'],
      ['places/jotr-map','Hidden Valley · Five numbered views along the loop.'],
      ['menus/amboy-crater-region','Amboy Crater · A regional survey from the road trip map.']
    ]),
    'At Joshua Tree the atlas connects 25 stops, nine regional drives and the Skull Rock loop. Zoom into a campground to pick a site. The pin marks a picnic table. Traveling there leaves the kart on the road, facing the table.',
    `The four stops on ${link('world/trips/blue-ridge-run','Blue Ridge Run')} have 38 starts and 12 guides between them. At the Smokies, use the atlas to switch between Sugarlands, Roaring Fork and Cades Cove.`,
    'Steer to take over a scenic drive. To rejoin, face along the route within 4.3 metres of its line and press G or tap D-pad down. U undoes the last trip.'),
  h('Island Time',
    `Choose any of the 53 starts on ${link('world/trips/island-time','Island Time')}. The sixteen guided drives range from the ${guideLink('HILO','Out to Mokuʻola','crossing to Mokuʻola')} to a run from the ${guideLink('HAVO','Summit to sea','summit to the coast')}.`,
    gallery([
      ['island/akak-01-hud','Kahūnā Falls · Back off the deck to rejoin the loop.'],
      ['island/hilo-00-atlas','Hilo Bay · Choose a start on the waterfront.'],
      ['island/hilo-tower','Mokuʻola · The tower on the far side of the footbridge.'],
      ['arrivals/HAVO-13','Summit to sea · The long drive starts here.'],
      ['menus/cocr-visit','Chain of Craters · Choose a starting point.'],
      ['island/cocr-00-hud','Kealakomo · Drive out to the end of the deck.']
    ])),
  h('High Sierra',
    `The three road areas on ${link('world/trips/high-sierra','High Sierra')} have ${visitCount(sierra)}. In Sequoia, take ${guideLink('SEQU','By the fallen giant')} to follow the road through Tunnel Log. Try the bypass on foot to see the width of the trunk.`,
    gallery([['sierra/sequ-00-atlas','Sequoia · Choose a starting point'],['sierra/sequ-15-guide','By the fallen giant · The road to the log'],['sierra/sequ-10-walk','Along the bypass']]),
    `In Kings Canyon, follow ${guideLink('KICA','Over the South Fork')} through Cedar Grove. The third stop is a walk around Cook’s Meadow in Yosemite Valley. Higher up, ${guideLink('TIOG','Down to Tioga Lake')} continues east of the pass to Inyo National Forest.`,
    gallery([['sierra/kica-16-guide','Kings Canyon · Over the South Fork'],['flight/yose-ground','Yosemite Valley · Cook’s Meadow'],['sierra/tiog-15-guide','Down to Tioga Lake'],['sierra/tiog-12-walk','Inyo National Forest · At the water']])),
  h('Pacific Passage',
    `On ${link('world/trips/pacific-passage','Pacific Passage')}, the three areas before Olympic have ${visitCount(passage)}. Try ${guideLink('DIAB','Water to sky')} to follow the climb from Thunder Arm. On the coast, ${guideLink('DECP','Island crossing')} takes in both bridges.`,
    gallery([['passage/diab-00-atlas','Diablo Lake · Trailheads and road starts'],['passage/diab-13-guide','Through the Cascades · The climb east'],['passage/diab-14-guide','Water to sky · Along the reservoir'],
      ['passage/decp-13-guide','Island crossing · Approaching the pass'],['passage/decp-16-guide','To the beach · The park road']]),
    `On Whidbey Island, take ${guideLink('EBEY','To the ferry')} to see the road from the fields to Keystone Harbor. Board the ferry from the race results during the trip. The last area, Hall of Mosses, has its own short walk.`,
    gallery([['passage/ebey-13-guide','Around the prairie · The circuit'],['passage/ebey-15-guide','Beach to town · Inland from the shore'],['passage/ebey-14-guide','To the ferry · South across the reserve'],['passage/ebey-12-walk','Keystone Harbor · The water’s edge'],['flight/olym-ground','Hall of Mosses · Ranger station']])),
  h('Canyon Country',
    `${mesaShortcut}The four stops on ${link('world/trips/canyon-country','Canyon Country')} have ${visitCount(mesa)}. Start on ${guideLink('GOOS','The rim road')} above the San Juan or take ${guideLink('GOOS','From rim to valley')} to the junction below Cedar Mesa.`,
    gallery([
      ['mesa/goos-00-atlas','Goosenecks · The rim and the approach road'],
      ['mesa/goos-13-guide','The rim road · East along the canyon'],
      ['mesa/goos-16-guide','From rim to valley · Back to Utah 261']
    ]),
    `In Valley of the Gods, take ${guideLink('VALL','Under the castle')} for a close look at the rock. ${guideLink('VALL','Valley to rim')} carries on past the end of the race and climbs the switchbacks. Choose ${guideLink('MOKI','From the top')} to drive back down.`,
    gallery([
      ['mesa/vall-14-guide','Under the castle · The bend below Castle Butte'],
      ['mesa/vall-16-guide','Valley to rim · Two roads in one drive'],
      ['mesa/moki-13-guide','Up the Dugway · All the switchbacks'],
      ['mesa/moki-00-walk','The shelf · Stepping out above the valley']
    ]),
    `Stay overnight at ${link('world/courses/goos#rim-camp','Rim camp')} or among the junipers at Natural Bridges. At the monument, ${guideLink('NABR','Two overlooks')} visits Sipapu and Kachina. Take the full ${guideLink('NABR','Bridge View loop')} to continue to Owachomo.`,
    gallery([
      ['mesa/goos-09-vista-golden','Rim camp · Before sunset'],
      ['mesa/nabr-03-vista-golden','Natural Bridges · The campground'],
      ['mesa/nabr-13-guide','Two overlooks · Above White Canyon'],
      ['mesa/nabr-15-guide','Bridge View loop · The full one-way road']
    ])),
  h('The Grand Staircase',
    `The four stops on ${link('world/trips/grand-staircase','The Grand Staircase')} have ${visitCount(staircase)}. Take ${guideLink('AMPH','The lodge loop')} behind the rim at Bryce. From the Escalante River, ${guideLink('HOGB','Across the Staircase')} runs 54.3 miles through Boulder and Long Canyon to the bottom of the Fold. Pick ${guideLink('BURR','Back across the Staircase')} to drive west over the same ground.`,
    gallery([
      ['staircase/amph-00-atlas','Bryce Amphitheater · Overlooks and walking paths'],
      ['staircase/amph-13-guide','To Bryce Point · The overlook road'],
      ['staircase/amph-15-guide','The lodge loop · Behind the rim'],
      ['staircase/hogb-13-guide','Over the crest · The ridge on Scenic Byway 12'],
      ['staircase/hogb-16-guide','Across the Staircase · Eastbound'],
      ['staircase/lcyn-13-guide','Through Long Canyon · Between the walls'],
      ['staircase/burr-14-guide','Up the switchbacks · The reverse climb'],
      ['staircase/burr-16-guide','Back across the Staircase · Westbound']
    ]),
    `To wake up at ${link('world/courses/lcyn#slickrock-camp','Slickrock camp')}, choose 09 in Long Canyon or follow ${guideLink('LCYN','Back to the tent')}. Open Activities at the tent and confirm Wake for sunrise. The view turns from the lantern to the eastern skyline, then you take over the camera. A photograph keeps the light and a return point on the map.`,
    gallery([
      ['staircase/lcyn-15-guide','The approach to camp'],
      ['staircase/lcyn-08-vista-golden','Slickrock camp · The tent and blanket'],
      ['staircase/lcyn-08-walk','On foot along the clearing'],
      ['staircase/dawn-pan','Wake for sunrise · Looking out from camp'],
      ['staircase/dawn-sunrise','The view at first light']
    ])),
  h('California Dreamin’',
    `The four stops on ${link('world/trips/california-dreamin','California Dreamin’')} have ${visitCount(california)}. The Redwood circuit stays inside the grove. In Explore, take ${guideLink('BALD','The ridge road')} down to the footbridge or follow Redwood Creek toward the water.`,
    gallery([
      ['menus/psur-explore','Highway 1 · The four California destinations'],
      ['california/bald-00-atlas','Redwood · The creek and the ridge'],
      ['california/bald-12-guide','Bald Hills Road · Down to the timber bridge'],
      ['california/mend-12-guide','Mendocino · Through the village'],
      ['california/psur-16-guide','Little Sur River · Along the shore to Point Sur'],
      ['california/leoc-15-guide','Leo Carrillo · Crossing the highway twice']
    ]),
    `Start on foot at The sea arch in Mendocino. Look down into the opening under the bluff. At Point Sur, take the Lightstation walk uphill for a view over the buildings. At Leo Carrillo, look through the opening at South cove and turn back toward the beach.`,
    gallery([
      ['california/mend-03-walk','Mendocino Headlands · At the edge of the cove'],
      ['california/psur-10-walk','Point Sur · On the way up'],
      ['california/leoc-10-walk','Leo Carrillo · South cove'],
      ['california/leoc-12-walk','Leo Carrillo · North Beach']
    ])),
  h('Grand Canyon Country',
    `The ${link('world/trips/grand-canyon-country','four Arizona parks')} have ${visitCount(canyon)}. Take ${guideLink('BONI','Volcano to grassland')} for the full drive to Wupatki. Follow ${guideLink('WUPA','Grassland to volcano')} to climb back through the cones.`,
    gallery([
      ['menus/wupa-explore','Wupatki · The four Arizona parks in the destination list'],
      ['canyon/waca-00-atlas','Walnut Canyon · Starts along the entrance road'],
      ['canyon/waca-11-guide','Walnut Canyon · Pines to the rim, about seven minutes'],
      ['canyon/boni-14-guide','Sunset Crater Volcano · North toward Wupatki'],
      ['canyon/wupa-14-guide','Wupatki · The return to the volcano'],
      ['canyon/grca-14-guide','Grand Canyon · The eastern drive to Desert View']
    ]),
    'For a shorter visit, start on foot. Walk to the canyon from the Walnut Canyon visitor loop, cross the black lava on the Bonito path or try the short approaches to Lipan and Desert View.',
    gallery([
      ['canyon/waca-09-walk','Walnut Canyon · Second overlook'],
      ['canyon/boni-04-walk','Sunset Crater Volcano · Bonito path'],
      ['canyon/grca-09-walk','Grand Canyon · Lipan Point'],
      ['canyon/grca-10-walk','Grand Canyon · Desert View']
    ])),
  h('Big Bend',
    `The ${link('world/trips/far-west-texas','four entrances')} put you on one continuous map. Choose from ${visitCount(texas)}. Follow ${guideLink('BOQU','Tunnel to the village')} for a short run or ${guideLink('BOQU','Canyon to canyon')} for the 66.38-mile drive. Take the same road east on ${guideLink('ELEN','Back to Boquillas')}.`,
    gallery([
      ['texas/boqu-00-atlas','Boquillas Canyon · The park map'],
      ['texas/boqu-11-guide','Over the ridge · The guide from the junction to the canyon'],
      ['texas/boqu-07-vista-golden','East tunnel · At the limestone portal'],
      ['arrivals/CHIS-8','Window View · The path out of the basin'],
      ['arrivals/ROSS-5','Mule Ears · Two spires above the lower road'],
      ['arrivals/ELEN-8','Old Maverick Road · The gravel return']
    ]),
    'In the park atlas, press ← or → on the keyboard or D-pad to see the route of each guide. Press G or the top face button to start. If you zoom in, the atlas keeps that scale until you return to the whole park with Home or R3.'),
  h('Off the route',
    `Open Activities with Y, or pause and press the top face button. From there, choose a ${link('explore/tricks','Freestyle')} line, replay the approach, look through postcards or pick up a ${link('explore/lost-and-found','ranger request')}. You can also start scoring by simply taking a jump.`),
  [session,camera,outings,'apple/Platform/RegionAtlas.swift','apple/World/SkullRockGround.swift','apple/World/RidgeGround.swift','apple/Parkbound/RoamVerification.swift','apple/README.md']);

const stunts=page('explore/tricks','Freestyle trick system',
  'Release a charged jump and tap again in the air. Steering and boost decide whether the driver salutes, rolls the kart or flips it backwards.',
  video('freestyle','freestyle/04-barrel-roll','Skull Rock Gap · First landing, rewind, camera orbit and a second run with a barrel roll. 4K at 60 fps'),
  h('The approach',
    'In Free drive, hold Space or either bumper to charge. Release to jump. The charge is full after 0.82 seconds. A natural drop also gives the driver a chance to perform.',
    'At Skull Rock, drive straight from the start. After about 1.2 seconds, hold jump for 0.9 seconds and let go. The gap asks for eight metres of travel and a landing on the high granite. To try a trick on the way across, tap again early.',
    `For a second approach, try ${link('world/courses/mend#free-roam','Headlands Hop')}. Open Activities → Freestyle and select the last stamp. Reveal the move, pin the run-up and confirm on the map. The kart arrives facing the jump. Boost straight ahead, charge and release.`),
  h('Salute',
    'Tap jump again with the wheels in the air. On an ordinary straight jump the driver salutes. A late tap also gives a salute when there is too little time to turn.',
    gallery([['tricks/salute-air','Salute · The kart stays upright.'],['tricks/salute-land','Salute · The landing card records the jump.']])),
  h('Barrel roll',
    'Steer left or right as you tap again. Hold the steering input through the tap to choose the side. The kart rotates around its length, then comes back to wheels down.',
    gallery([['tricks/roll-air','Barrel roll · The kart turns around the direction of travel.'],['tricks/roll-land','Barrel roll · Back on the rock.']])),
  h('Backflip',
    'Charge the jump, boost through takeoff and tap again with the steering centered. The nose comes up and the kart goes over backwards. Steering during the tap takes priority and asks for a roll instead.',
    gallery([['tricks/flip-air','West Entrance · The boost starts before the jump.'],['tricks/flip-land','Backflip · Touchdown after a full turn.']])),
  h('Room to finish',
    'A rotation needs more than 35 centimetres of clearance and over 0.64 seconds of predicted flight left. The steering threshold for a roll is 18%. A flip needs more than 55% jump power. A rising shelf can end the jump early. The kart starts to level out and loses the rotation bonus.',
    columns(media('tricks/short-air','Skull Rock · The live card shows Backflip at 0.58 seconds.'),media('tricks/short-land','At 0.72 seconds the shelf cuts the rotation short. The landing earns Salute and the gap stamp.')),
    `The driver responds at touchdown. A salute uses the lap gesture, a roll uses the passing gesture and a flip uses the lead gesture. A new stamp brings out the driver’s victory animation. See ${link('characters/overview','each character in motion')} or follow the ${link('explore/combos','score from takeoff to landing')}.`),
  [tricks,'apple/Core/Explore.cpp',drive,'apple/Renderer/DriverActing.swift','apple/Parkbound/FreestyleVerification.swift']);

const combos=page('explore/combos','Scoring & combos',
  'Every linked move adds points and raises the multiplier on the whole line. Bank the line to keep the score.',
  gallery([['freestyle/01-air','In flight · Distance and time climb together.'],['freestyle/02-skull-rock-gap','Touchdown · The new stamp takes the top line.'],['utah/rooster-roll','Rooster Butte · A new best and a stamp can appear together.']]),
  h('Building a line',
    table(['Move','What counts','Points'],[
      ['Drift','Every 4 m of charged sliding with strong steering above 4 m/s.','220'],
      ['Boost run','Travel 15 m above 8 m/s. Ease off boost for more than 0.32 s to start another.','340'],
      ['Close pass','Pass an obstacle at more than 5 m/s. Leave the close zone and wait 2.2 s before the next.','350'],
      ['Slalom','Make three alternating turns spanning more than 8 m at a slalom site such as Cholla.','620']
    ],'Linked ground moves'),
    'Each scoring event adds a link up to ×8. A drift earns 220. Follow with a boost run and the line becomes 560 × 2, or 1,120. Add a close pass and it becomes 910 × 3, or 2,730. Further moves still add points at ×8.'),
  h('What a jump is worth',
    'For a qualifying jump, add 310 points per second aloft, 34 per horizontal metre up to 40 metres and 92 per metre of peak clearance up to 12 metres. Drop the fraction. The landing pays at least 80 points.',
    facts([
      ['Salute','Add 375 for the second tap.'],
      ['Full turn','Add another 950 for completing a barrel roll or a backflip.'],
      ['Carve','Add 230 for changing heading by more than about 38° in the air.'],
      ['Precision','Add 240 for a soft, straight, clean landing after more than two metres.'],
      ['Off-road links','Take off and land on open ground, clear at least six metres and land cleanly. The second consecutive jump adds 250 points, the third 500 and the fourth and later jumps 750 each.'],
      ['Scrape','More than 0.22 seconds of obstruction in the air strips the landing bonuses.']
    ]),
    'The jump and its bonuses count as one link before the multiplier. Only deliberate jumps earn the off-road bonus. A bounce on the suspension gives no second landing.',
    media('roam/mend-jump-2','Heeser Drive · The off-road bonus, jump distance and multiplier at touchdown.')),
  h('Bank or break',
    'After 4.5 seconds of unobstructed ground time without a new link, the line banks automatically. K banks it immediately on the ground. On a controller, select Freestyle under Activities and press RB.',
    `A sustained obstruction can break the line when the kart slows below 1.2 m/s for a hit lasting over 0.32 seconds. The banked park best and earned ${link('progression/freestyle','passport stamps')} survive. A stamp records the score at discovery, so the best score for a stamp and the best banked line can differ.`),
  [tricks,'apple/World/FreestyleChallenges.swift',outings]);

const replay=page('explore/replay','Replay & rewind',
  'Freeze a jump, walk the camera around it and drive again from the approach. Replay keeps up to 30 seconds of recent driving in this visit.',
  gallery([['freestyle/03-freeze','Skull Rock · Replay paused with the camera beside the kart.'],['freestyle/01-air','The live approach from behind.'],['freestyle/04-barrel-roll','The second attempt from the moving retry mark.']]),
  h('Move through the run',
    facts([
      ['Rewind','Hold [ while driving, or open Replay from Activities. Scrub with the left and right arrows, the left stick or triggers. Space or Y plays and pauses.'],
      ['Orbit','Drag or move the right stick to circle the kart. Use the scroll wheel or D-pad up and down to change distance.'],
      ['Lock the camera','C or R3 leaves the camera at a fixed spot in the world. Move with WASD and Q or E for height, or the left stick and triggers. Press the same button again to follow the kart.'],
      ['Keep a frame','O or X saves a clean postcard of the displayed moment.']
    ])),
  h('Try a different line',
    'Stop a little before the jump. M or RB marks that frame, including the speed of the moving kart. Return or A drives from the frame on screen. Escape or B takes you back to the untouched live run. To repeat the marked approach, use ] or LB in replay.',
    `Rewinding restores the kart and the combo. Earned stamps, journal entries and ${link('explore/photography','saved photographs')} stay in the book. Replay and retry marks belong to this visit. Turning off Freestyle also turns off recording.`),
  [drive,outings,'apple/Parkbound/FreestyleVerification.swift','apple/README.md']);

const photography=page('explore/photography','Free camera & photography',
  'Park the kart and fly the camera anywhere the terrain allows. A photograph saves the viewpoint as well as the picture.',
  gallery([
    ['flight/skul-air','Skull Rock · Aerial view over the granite.'],
    ['flight/jumb-air','Jumbo Rocks · Looking down on the campground roads.'],
    ['flight/vogs-air','Moki Dugway · The road under the rim.'],
    ['flight/yose-air','Cook’s Meadow · The field and tree line from above.'],
    ['flight/olym-air','Hall of Mosses · Above the canopy.']
  ]),
  h('Leave the kart',
    'On firm ground, press Tab or hold D-pad up. Fly with WASD or the left stick. Raise and lower the camera with E and Q or RB and LB. Hold Shift or a trigger for speed. Scroll or tap D-pad up and down to change the lens.',
    'The center ring measures distance from the parked position. A gold dot means there is room to land at the target or within 4.32 metres. Space or Y pins it. Return or A lands in the current travel mode. Tab or B returns to the parked spot.'),
  h('Make a postcard',
    'O saves a clean image. On a controller, use X in flight, at a guided view or while paused. The picture goes to Pictures/PARKBOUND/Postcards. A small file beside it holds camera position, direction, lens, time, weather and the place name.',
    'Open the Fieldbook with J, or choose Photographs in Activities. Browse with up and down. Flip a print with X or favorite it with Y. On the photo map, select a shot and press Return or A to restore the view. The kart stays parked.'),
  h('Return to the same view',
    gallery([['study/day','Skull Rock · Day, from the saved viewpoint.'],['study/golden','The same lens and position at golden hour.'],['study/night','Night · The same composition after dark.']]),
    `Revisiting a picture recreates its camera and conditions. Passing karts and a jump frozen in midair stay in the original photograph. Change the time and take a second exposure here to complete ${link('progression/photographs','Same frame, different light')}.`),
  [camera,'apple/Parkbound/Overlook.swift',book,'apple/Platform/FieldbookPhoto.swift']);

const lost=page('explore/lost-and-found','Lost & Found',
  'A call on the radio gives you a lead. Find the object along the trail and carry it back to the ranger window.',
  gallery([
    ['places/jotr-find','Hidden Valley · Picking up the requested item.'],
    ['places/jotr-drive','Hidden Valley · Approaching a requested sun hat.'],
    ['places/jotr-journal','The field map · A journal entry points to the next search area.'],
    ['places/jotr-return','Ranger window · A return and its rewards.'],
    ['places/olym-find','Hall of Mosses · A find near the station.']
  ]),
  h('Following the radio',
    `Hidden Valley, Hall of Mosses and Cook’s Meadow share 594 hiding places. Blue Ridge Run adds ${hidingPlaces(ridge)}, Island Time adds ${hidingPlaces(islands)}, California Dreamin’ adds ${hidingPlaces(california)}, The Grand Staircase adds ${hidingPlaces(staircase)}, Canyon Country adds ${hidingPlaces(mesa)}, Pacific Passage adds ${hidingPlaces(passage)}, High Sierra adds ${hidingPlaces(sierra)}, Grand Canyon Country adds ${hidingPlaces(canyon)} and Far West Texas adds ${hidingPlaces(texas)}. Each stop has its own journal. L or the field radio opens Lost & Found. Step between hints with Q and E or the bumpers and press Return or A to track a lead.`,
    'Choose Start nearby with I or X to travel to the search area. Walk or drive the last few metres through the gold ring. Teal marks the ranger’s request. The bag travels with you until you reach the window. A requested item adds a bonus stamp.'),
  h('Letters from visitors',
    'Open Activities and choose Lost & Found to read a visitor’s letter. X reveals the clue, Return tracks it and Y takes you to the search area. The visitor letters below use the wording in the Fieldbook.',
    gallery([['study/cases','The Fieldbook · Visitor cases at Hidden Valley.'],
      ['ridge/smky-letter','Sugarlands · A letter about a lost backpack.'],
      ['ridge/smky-found','Grotto Falls · The backpack goes into the bag.'],
      ['ridge/smky-returned','Sugarlands · Handing it in at the window.']]),
    'Lani Kato lost her binoculars while watching Kahūnā Falls. The letter sends you back to the smaller of the two falls. Take the binoculars to the park entrance to earn Sharp eyes.',
    gallery([['island/akak-letter','Two white threads · Lani’s letter.'],['island/akak-found','Kahūnā Falls · Picking up the binoculars.'],['island/akak-returned','Park entrance · The return.']]),
    'Tom Reyes and his daughter took two pictures to fit General Sherman into a print. Look beside the path to the tree for their camera. Return it at Giant Forest Museum for the Double print patch.',
    gallery([['sierra/sequ-letter','Two frames left · Tom’s letter'],['sierra/sequ-found','General Sherman · Finding the camera'],['sierra/sequ-returned','Giant Forest Museum · The return']]),
    'Mara Feld set down her red camera to frame the peaks with her hands. Look along the road at Pyramid Peak. Bring the camera to Thunder Knob for the Ridge frame patch.',
    gallery([['passage/diab-letter','The last square · Mara’s letter'],['passage/diab-found','Pyramid Peak · The red camera'],['passage/diab-returned','Thunder Knob · Returning the camera']]),
    'Tess Lin drew the San Juan from both sides of a bend. Find her sketchbook at Far point in Goosenecks State Park. Bring it back to Rim entrance for the Double bend patch.',
    gallery([['mesa/goos-letter','Both sides of the river · Tess’s letter'],['mesa/goos-found','Far point · Finding the sketchbook'],['mesa/goos-returned','Rim entrance · Back at the ranger window']]),
    'Nell Hart filled a page with the changing shadow of Thor’s Hammer. Look for the sketchbook along the parking loop, then return to Sunset Point to collect the Capstone patch.',
    gallery([['staircase/amph-letter','Cap and stem · Nell’s letter'],['staircase/amph-found','Thor’s Hammer · Picking up the sketchbook'],['staircase/amph-returned','Sunset Point · Returning the book']]),
    'Robin Bell sketched both sides of the timber bridge. The clue sends you to the parking lot at Lady Bird Johnson Grove. Pick up the sketchbook and return it at Creek parking for the Bridge study patch.',
    gallery([['california/bald-letter','The long way round · Robin’s letter'],['california/bald-found','Lady Bird Johnson Grove · At the car park'],['california/bald-returned','Creek parking · Returning the book']]),
    'At Walnut Canyon, Mae lost her hat where she stepped into the shade. Try the bend at North forest. Take the hat back to the visitor loop for the Wide brim patch.',
    gallery([['canyon/waca-letter','Borrowed shade · Mae’s letter'],['canyon/waca-found','North forest · Finding the sun hat'],['canyon/waca-returned','Visitor loop · The return']]),
    'In Boquillas, Nora Ives saw a dark spot on the cliff spread its wings. Her binoculars are on the spur to the bluff. Return them to the trailhead for the Black wings patch.',
    gallery([['texas/boqu-letter','A moving speck · Nora’s letter'],['texas/boqu-found','River bluff · The binoculars'],['texas/boqu-returned','Boquillas trailhead · Returning the find']]),
    `<div class="folds">${cases.map(c=>fold(c.station+' · '+c.title+' · '+c.visitor,p('“'+esc(c.letter)+'”')+facts([['Clue',esc(c.clue)]]),false,undefined,locationFor(c.code))).join('')}</div>`),
  h('Back at the window',
    `The journal records the return. Each visitor story has its own ${link('progression/patches','patch and thank-you letter')}. The same bag holds ordinary finds and case objects, so you can finish several errands in one trip.`),
  [session,book,'apple/Platform/FieldbookView.swift','apple/README.md']);

export default [roam,stunts,combos,replay,photography,lost];
