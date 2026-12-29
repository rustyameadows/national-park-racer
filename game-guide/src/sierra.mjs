import {section as h,gallery} from './blocks.mjs';
import {guideLink} from './guide-maps.mjs';
import {localTrip,trailPairs} from './local-trip.mjs';
import {sierraOrigin as origin,sierraWindows as windows,sierraSheets as sheets,sierraLayers as layers,sierraCredit as credit} from './route-maps.mjs';

export const sierraLead={
  SEQU:'Start on the Generals Highway above the General Sherman Tree. The descent ends at Round Meadow. Turn up the narrower road past the museum, line up with the opening in Tunnel Log and climb on to Crescent Meadow.',
  KICA:'Race west from Road’s End, following the South Fork of the Kings River. The walls open out at Zumwalt Meadow. At Cedar Grove the road turns across the river before the last run to Lewis Creek.',
  YOSE:'Three laps of the original Cook’s Meadow Loop. The open grass lets you see across the circuit, but the path changes direction as soon as it reaches the trees.',
  TIOG:'Leave Pothole Dome on Tioga Road. Beyond the Tuolumne River the road climbs more than 400 metres to the pass. The finish is at the eastern entrance to Yosemite.'
};
export const sierraVisits={
  SEQU:'Look up from the base of General Sherman, climb the steps on Moro Rock or take the bypass for a side view of the opening through Tunnel Log.',
  KICA:'Leave the kart at the river, walk to the pool below Roaring River Falls or follow the north bank back towards Cedar Grove.',
  YOSE:'Explore Cook’s Meadow on foot. Follow the boardwalk out into the grass for a view back to the valley walls.',
  TIOG:'Walk out to Parsons Memorial Lodge, head up to Gaylor Lakes or take the road over the pass to Tioga Lake in Inyo National Forest.'
};

const studies={
  SEQU:[
    ['Southbound','seq-forest','The descent and the climb meet at Round Meadow. The road narrows on the way to Tunnel Log.',[
      [759,'General Sherman','The highway runs above the path to the tree.'],
      [3880,'Round Meadow','The bends flatten out at the low point of the race.'],
      [6762,'Tunnel Log','Set up for the opening before the road reaches the trunk.']]],
    ['Long climb','seq-forest','The southern approach gains more than a kilometre in height before it reaches Giant Forest.',[
      [620,'Lower road','The switchbacks begin far below the grove.'],
      [7500,'Amphitheater Point','Look back across the turns that stack up on the slope.'],
      [16260,'Beetle Rock','The line ends on the museum side of the forest.']]],
    ['Northbound','seq-forest','A shorter run climbs the first part of the race in reverse.',[
      [320,'Round Meadow','The lowest bend comes almost immediately.'],
      [2180,'The grade','The long climb now fills the middle of the run.'],
      [3360,'Sherman trail','The last few bends climb past the path to the tree.']]]
  ],
  KICA:[
    ['Westbound','kin-valley','The road follows the river downstream. A turn through Cedar Grove brings the race across the South Fork.',[
      [1055,'Zumwalt Meadow','The trees give way to a long view of the walls.'],
      [3586,'Roaring River','The trail to the falls leaves the canyon road here.'],
      [8720,'Across the river','The course changes banks on the bridge.']]],
    ['Eastbound','kin-valley','This approach stays on the main road through Cedar Grove and climbs all the way to Road’s End.',[
      [640,'Low bend','The road dips below the height of the start.'],
      [3860,'Moraine','The climb eases beside the campground.'],
      [9940,'Zumwalt Meadow','The clearing comes just before the finish.']]],
    ['North bank','kin-valley','This shorter descent follows the other side of the river.',[
      [460,'North Side Road','The line passes opposite the path to the falls.'],
      [3600,'Middle reach','The road keeps losing height along the wall.'],
      [5300,'Sentinel','The campground lies across the river.']]]
  ],
  YOSE:[
    ['Three laps','val-cooks','The path rises less than five metres from its lowest bend to the high side of the loop.',[
      [80,'Opening turns','The path winds between the trees.'],
      [320,'Low side','The meadow opens out along the straight.'],
      [881,'High side','The path turns back towards the start.']]],
    ['Southside','val-merced','Follow the Merced into Yosemite Valley on Southside Drive.',[
      [0,'Western approach','This line begins downstream from the loop.'],
      [3280,'Highest bend','A short rise interrupts the otherwise gentle grade.'],
      [8150,'Sentinel Bridge','The route turns towards the meadow.']]],
    ['Downstream','val-merced','The western road leads away from Cook’s Meadow along the valley floor.',[
      [120,'Junction','The route leaves the central valley.'],
      [8140,'Low point','The last kilometre begins with a turn away from the river.'],
      [9280,'Upper road','The final climb brings the road above the level of the start.']]]
  ],
  TIOG:[
    ['Eastbound','tio-crest','The course crosses Tuolumne Meadows before the sustained climb to Tioga Pass.',[
      [2222,'Tuolumne Meadows','The first straightaways follow the grass.'],
      [4609,'Tuolumne River','Watch for Lembert Dome beyond the bridge.'],
      [13778,'Dana Meadows','There are still two kilometres to climb.']]],
    ['Meadows','tio-crest','A shorter line keeps the river crossing and ends just as the climb begins.',[
      [260,'Pothole Dome','The road skirts the low granite shoulder.'],
      [2380,'Open meadow','The grade here is almost flat.'],
      [4770,'River bridge','The road leaves the open grass and starts uphill.']]],
    ['Westbound','tio-crest','The pass becomes the start of a descent towards Lembert Dome.',[
      [60,'Tioga Pass','Start at the highest point of the road.'],
      [2040,'Dana Meadows','The first long bend leads out of the high basin.'],
      [7980,'Dana Fork','The last section follows the stream down towards Tuolumne Meadows.']]]
  ]
};

const comparisons={
  SEQU:[
    ['sq29','General Sherman','sierra/angles-sequ-18-view','The flared base takes up most of the near view. Follow the trunk up to where the first branches spread over the surrounding trees.'],
    ['sq14','Moro Rock',7,'The steps follow the narrow spine of the rock. The photograph looks back towards the forest and the game view faces the summit.'],
    ['sq7','Tunnel Log','sierra/angles-sequ-17-view','The road passes through the fallen trunk. Look for the root end on the left and the flat crown of the opening above the lane.'],
    ['sq24','Crescent Meadow',11,'The road reaches the forest edge. The clearing stretches away between two rows of trees.']
  ],
  KICA:[
    ['kg0','Roaring River Falls','sierra/angles-kica-18-view','The water squeezes through a notch in the rock and fans out into the shaded pool.'],
    ['kg9','Grand Sentinel',5,'The photograph isolates one face. The game pulls back to show how high the walls rise over the meadow.'],
    ['kr0','North Dome',2,'The archival view follows the granite up from the treetops. The game camera starts on the bank, across the South Fork.']
  ],
  TIOG:[
    ['tg24','Lembert Dome','sierra/angles-tiog-17-view','Find the blunt end of the dome above the trees, then trace its long slope down towards the meadow.'],
    ['tg20','Parsons Memorial Lodge',2,'A low roof covers thick stone walls. The game camera faces the door from the meadow path.'],
    ['tg14','Gaylor Lakes',10,'The photograph shows snow in the basin. The summer view looks across the water to the exposed ridge.'],
    ['tg55','Tioga Lake',12,'The road carries on beyond the race finish. This view looks down from the road to the shoreline in Inyo National Forest.']
  ]
};
const cuts={
  SEQU:[['Grove','The Sherman trail'],['Meadow','Round Meadow'],['Approach','Lining up for Tunnel Log'],['Trunk','Under the trunk'],['Cleared','Back into the light']],
  KICA:[['Zumwalt','Zumwalt Meadow'],['Sentinel','Grand Sentinel'],['Fork','The South Fork crossing']],
  TIOG:[['Grass','Tuolumne Meadows'],['River','The river bridge'],['Dana','Dana Meadows']]
};

function local(code,plates){
  if(code==='YOSE')return trailPairs('sierra',code,plates,[
    ['yf4','The edge of Cook’s Meadow','sierra/stages-yose-05-middle','Race · The raised path curves towards the trees at the foot of the valley wall.'],
    ['yf3','East to Half Dome','sierra/yose-view-421','Explore · 421 m along the meadow loop. The camera looks east over the grass between the trees.'],
    ['yf2','Yosemite Falls','sierra/yose-view-1007','Explore · 1,007 m along the loop. Look for the upper fall above the ledge and the lower fall through the trees.']
  ]);
  if(code==='SEQU')return h('Off the highway',
    `For the switchbacks, take ${guideLink(code,'Below the big trees')} uphill to the museum. ${guideLink(code,'Through Giant Forest')} follows the upper road to Crescent Meadow.`,
    gallery([
    ['sierra/sequ-00-vista-golden','Generals Highway · Golden hour'],
    ['sierra/sequ-01-walk','At the base of General Sherman'],['sierra/sequ-04-walk','Giant Forest Museum'],
    ['sierra/sequ-07-walk','Moro Rock · The stone steps'],['sierra/sequ-10-walk','Tunnel Log · The bypass'],
    ['sierra/sequ-14-guide','Below the big trees · Uphill to the museum'],['sierra/sequ-13-guide','Through Giant Forest · Towards Crescent Meadow']
  ]));
  if(code==='KICA')return h('Along the South Fork',
    `${guideLink(code,'Into Kings Canyon')} follows the river upstream to Road’s End. For the view downstream, start ${guideLink(code,'From the high walls')} at Zumwalt Meadow.`,
    gallery([
    ['sierra/kica-01-walk','Muir Rock · The river bank'],['sierra/kica-03-walk','Zumwalt Meadow'],
    ['sierra/kica-06-walk','Roaring River Falls · The pool'],['sierra/kica-09-walk','The South Fork crossing'],
    ['sierra/kica-13-guide','Into Kings Canyon · East to Road’s End'],['sierra/kica-14-guide','From the high walls · West to the lodge crossing']
  ]));
  return h('From the meadow to the lakes',
    `${guideLink(code,'Over the meadows')} crosses the open ground between Pothole Dome and Lembert Dome. ${guideLink(code,'Climb to the pass')} follows Dana Fork uphill to the park boundary.`,
    gallery([
    ['sierra/tiog-02-walk','Parsons Memorial Lodge'],['sierra/tiog-05-walk','Lembert Dome'],
    ['sierra/tiog-10-walk','Gaylor Lakes · Above the pass'],['sierra/tiog-12-walk','Inyo National Forest · Tioga Lake'],
    ['sierra/tiog-13-guide','Over the meadows · Towards Lembert Dome'],['sierra/tiog-14-guide','Climb to the pass · Dana Fork']
  ]));
}
function story(){
  return h('Between races',
    'Each race has its own start and finish. Next carries both drivers to the next start. Only the four races count towards the trip time. In solo play, choose Explore here to stay in the park.',
    gallery([['menus/sequ-record','Sequoia · Stage result'],['menus/kica-arrival','Kings Canyon · Road’s End'],['menus/yose-visit','Yosemite Valley · Explore here'],['menus/tiog-arrival','Tioga Pass · The last climb']]));
}

export const {intro:sierraIntro,trip:sierraTrip,map:sierraMap,study:sierraStudy,refs:sierraRefs}=localTrip({
  id:'high-sierra',prefix:'sierra',classic:'YOSE',zone:11,flag:'sierra',origin,sheets,layers,windows,credit,
  studies,comparisons,widthMetres:{SEQU:370,KICA:440,TIOG:540},cuts,local,story,poster:'stages-sequ-approach',
  archive:['geography/tour/charts/YOSE-line.csv','game-guide/tools/Studio.swift','apple/Renderer/Sierra.h','web/gpu/parks/high_sierra/redwood.py','web/gpu/parks/high_sierra/waters.py'],
  insets:{'val-cooks':[]}
});
