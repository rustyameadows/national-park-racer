import {section as h,gallery} from './blocks.mjs';
import {localTrip,trailPairs} from './local-trip.mjs';
import {passageOrigin as origin,passageWindows as windows,passageSheets as sheets,passageLayers as layers,passageCredit as credit} from './route-maps.mjs';

export const passageLead={
  DIAB:'Start above Diablo Dam on the North Cascades Highway. The road drops through the trees at Colonial Creek, crosses Thunder Arm just above the water and climbs back into full view of Diablo Lake.',
  DECP:'Race south from Pass Lake on Fidalgo Island. Two bridges and the rock of Pass Island separate the approach from the turn for West Beach on Whidbey Island.',
  EBEY:'Three laps from the farms outside Coupeville to the beach below the bluff. The sharpest change in speed comes where the descent meets the shore road.',
  OLYM:'After the open fields and long straights on Whidbey Island, the Hall of Mosses turns between old trees in the Hoh Rain Forest. A lap here is just under a kilometre.'
};
export const passageVisits={
  DIAB:'Follow the crest of Diablo Dam, walk out towards Thunder Arm or start above the lake and trace the highway back to Colonial Creek.',
  DECP:'From the headlands you can see both bridges. Drop to North Beach for the underside of the long span or head north to Bowman Bay.',
  EBEY:'Walk the bluff above the circuit, take the farm roads into Coupeville or head past Admiralty Head Lighthouse to the ferry landing at Keystone Harbor.',
  OLYM:'Explore the Hall of Mosses on foot. The short loop keeps the visitor area, the creek and the forest close together.'
};

const studies={
  DIAB:[
    ['Eastbound','dia-basin','The long climb comes after the low crossing of Thunder Arm.',[
      [180,'Diablo Dam','Look left along the crest. The first rise takes the road away from the water.'],
      [4460,'Thunder Arm','The two banks narrow around a low deck. The grey trace dips to the valley floor.'],
      [6690,'Diablo Lake overlook','The water that filled the view at the bridge is now far below the road.']]],
    ['Uphill','dia-basin','This start moves down the valley. The rise to the reservoir takes up most of the first half.',[
      [120,'Low start','The run begins below the level of the reservoir.'],
      [1240,'Dam road','The road passes the same spur as the opening of the race.'],
      [3900,'Upper bend','This line ends before the crossing at Thunder Arm.']]],
    ['Westbound','dia-basin','The upper road becomes a long braking section in this direction.',[
      [200,'High approach','A short rise holds the road near its highest point.'],
      [1660,'Overlook','The outside of the bend faces the reservoir.'],
      [3880,'Thunder Arm','After the descent the far bank bends out of sight.']]]
  ],
  DECP:[
    ['Southbound','pas-sound','The small arch, Pass Island and the long span come in quick succession. The turn for the beach comes later.',[
      [3600,'Canoe Pass','The first crossing reaches Pass Island.'],
      [3930,'Deception Pass','Follow the long deck over the channel to Whidbey Island.'],
      [5770,'Cranberry Lake','The lake stays close to the lane on the run to West Beach.']]],
    ['Northbound','pas-sound','Starting on Whidbey reverses the order of the bridges.',[
      [360,'Whidbey Island','A wooded approach leads away from the lake.'],
      [2420,'Main channel','The long span comes first.'],
      [2740,'Canoe Pass','The smaller arch returns the line to Fidalgo Island.']]],
    ['Southbound','pas-sound','This line keeps to the through road and misses the turn to West Beach.',[
      [140,'Pass Lake','A rise separates the lake from the sound.'],
      [3660,'Pass Island','The route shares both bridges with the race.'],
      [6540,'South of the pass','Trees replace the open water of the crossing.']]]
  ],
  EBEY:[
    ['Three laps','pra-reserve','The bluff interrupts the long farm straights. Each lap touches the beach before climbing back inland.',[
      [1050,'Upper fields','The first turn points across the prairie.'],
      [2960,'Below the bluff','The road drops to a narrow strip above the beach.'],
      [6140,'Farm bend','Rails and barns mark the return to the timing line.']]],
    ['Southbound','pra-reserve','A one-way run crosses the fields and drops towards the harbour.',[
      [560,'Open ground','The first road runs between fields.'],
      [1980,'Ridge','The higher ground breaks the view towards the water.'],
      [4780,'Shore road','The last turns are nearly level.']]],
    ['Inland','pra-reserve','This short climb starts on the coast and finishes on the prairie.',[
      [0,'Beach','Start where the circuit runs closest to sea level.'],
      [540,'Bluff','Most of the climb happens in the opening bends.'],
      [2380,'Upper farms','The return across the fields is much flatter.']]]
  ],
  OLYM:[
    ['Three laps','hoh-mosses','The original lap follows the Hall of Mosses loop. Its small rise halfway around stands out on the profile.',[
      [80,'Under the trees','The first bends are almost level.'],
      [500,'High ground','The short climb crests among the trunks.'],
      [860,'Return','The trail drops close to the height of the start.']]],
    ['Loop','hoh-river','A longer circuit follows the valley floor on the river side of the visitor area.',[
      [100,'Trail junction','The two walks part near the visitor area.'],
      [900,'Outer loop','The route turns in the flat ground beside the river.'],
      [1700,'Return path','The path leads back under the trees.']]],
    ['Up the valley','hoh-river','The approach road shows how much of the lower Hoh remains level before the last rise.',[
      [80,'Lower road','The road follows the direction of the valley.'],
      [920,'Rise','The higher side of the valley comes close to the lane.'],
      [1400,'Approach','The ground falls away again near the visitor area.']]]
  ]
};

const comparisons={
  DIAB:[
    ['evd1','Thunder Arm','passage/angles-diab-17-view','Follow the narrowing arm of the lake between the two forested slopes. The road bends across the foreground in the game.'],
    ['arch332-5','Diablo Dam','passage/angles-diab-18-view','The archival camera looks down the crest. The game camera backs away to show its curved face and the height of the reservoir.'],
    ['evd10','Diablo Lake overlook',10,'The turn above the lake puts the near shoulder of the mountain between the road and the far peaks.']
  ],
  DECP:[
    ['arch460-2','Canoe Pass',5,'The short steel arch lands on Pass Island. Its abutments sit high on the rock faces.'],
    ['arch458-0','Deception Pass','passage/angles-decp-17-view','Compare the long truss and the opening beneath it. The smaller crossing continues behind the trees on Pass Island.'],
    ['arch460-3','Lighthouse Point',4,'From the point the headlands overlap. Follow the channel between the dark slopes towards the bridges.'],
    ['evp8','North Beach Trail',9,'The route to the water passes through a narrow band of trees on the Whidbey side.']
  ],
  EBEY:[
    ['eve3','Ebey’s Landing',3,'At the top of the bluff the fields reach the edge. The circuit turns down towards the beach below.'],
    ['eve12','Shore road','passage/angles-ebey-17-view','Trace the arc of the beach from the bluff, then follow the same arc from the pavement.'],
    ['eve1','Ebey’s Prairie',0,'The low skyline leaves the fields visible from one farm road to the next.'],
    ['evt8','Admiralty Head Lighthouse','passage/angles-ebey-18-view','The white tower stands beside the red roof of the keeper’s house. In the game the view looks back across the batteries at Fort Casey.']
  ]
};
const cuts={
  DIAB:[['Dam','Above Diablo Dam'],['Arm','Across Thunder Arm'],['Overlook','The upper bend']],
  DECP:[['Canoe','Canoe Pass'],['Long','The long span'],['Lake','Beside Cranberry Lake']],
  EBEY:[['Bluff','Down from the fields'],['Beach','The beach road'],['Farm','The farm turn']]
};
function local(code,plates){
  if(code==='OLYM')return trailPairs('passage',code,plates,[
    ['evh4','Beneath the canopy','passage/stages-olym-05-middle','Hall of Mosses · The shaded straight'],
    ['evh13','The forest floor','passage/stages-olym-02-middle','Hall of Mosses · The low edge of the trail']
  ]);
  if(code==='DIAB')return h('On foot at the lake',gallery([
    ['passage/diab-03-walk','Thunder Knob · At the trailhead'],
    ['passage/diab-04-walk','Colonial Creek · The path through the trees'],
    ['passage/diab-10-walk','On foot at the overlook']
  ]));
  if(code==='DECP')return h('From the shore',gallery([
    ['passage/decp-02-walk','Bowman Bay · The shore path'],['passage/decp-03-walk','Rosario Head · On the point'],
    ['passage/decp-09-walk','North Beach · The channel beside the trail'],
    ['passage/decp-05-vista-golden','Canoe Pass in low sun'],
    ['passage/decp-07-vista-golden','Along the long span']
  ]));
  return h('From the bluff to the landing',gallery([
    ['passage/ebey-04-walk','Ebey’s Landing · Beside the water'],['passage/ebey-06-walk','The trail above the shore'],
    ['passage/ebey-11-walk','Admiralty Head · On foot at the lighthouse'],['passage/ebey-11-vista-night','Admiralty Head after dark'],
    ['passage/ebey-12-walk','On foot near the terminal']
  ]));
}
function story(){
  return h('Between races',
    'Next keeps both drivers and the current rules. Each start has a separate clock. In a solo trip you can also choose Explore here from the results.',
    gallery([['menus/diab-record','Diablo Lake · Stage result'],['menus/decp-arrival','Deception Pass · Second stop'],['menus/ebey-visit','Ebey’s Landing · Explore here'],['menus/olym-arrival','Olympic · The last race']]))+
    h('Crossing Admiralty Inlet',
    'Choose the ferry on the results screen after Ebey’s Landing. A minute on the water takes both karts from Coupeville to Port Townsend. The crossing is untimed. Continue takes you straight to Olympic.',
    gallery([['passage/crossing-solo-00-hud','Coupeville · Leaving the slip'],['passage/crossing-solo-05','Past the fields on Whidbey Island'],
      ['passage/crossing-solo-09','Admiralty Inlet · The open crossing'],['passage/crossing-solo-14-hud','Port Townsend · Arrival']]),
    'Use left or right to switch between the tour, the deck, the bow, a side view and a view from above. Up hides the controls.',
    gallery([['passage/crossing-pair-01','Two players · Parked on the car deck'],['passage/crossing-pair-04-hud','Two players · A shared view of the crossing']]));
}

export const {intro:passageIntro,trip:passageTrip,map:passageMap,study:passageStudy,refs:passageRefs}=localTrip({
  id:'pacific-passage',prefix:'passage',classic:'OLYM',zone:10,flag:'passage',origin,sheets,layers,windows,credit,
  studies,comparisons,widthMetres:{DIAB:550,DECP:530,EBEY:350},cuts,local,story,poster:'stages-decp-long',
  archive:['apple/World/Passage.swift','apple/Renderer/Passage.h','web/gpu/parks/pacific_passage/crossing.py'],
  insets:{'hoh-river':['hoh-mosses']}
});
