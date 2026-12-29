import {page,section as h,media,gallery,link,audio,fold,video} from '../src/blocks.mjs';

import {read} from '../src/game.mjs';

const approach=JSON.parse(read('game-guide/measurements/grandview-approach.json'));
const cueTime=seconds=>'0:'+(Number.isInteger(seconds)
  ? String(seconds).padStart(2,'0') : seconds.toFixed(2).padStart(5,'0'));
const byDistance=(metres,text)=>{
  const frame=approach.findIndex(m=>m<=metres);
  if(frame<0)throw new Error('Missing Grandview cue at '+metres+' m');
  return [frame/60,text];
};
const engine='apple/Platform/DriveAudio.swift',events='apple/Platform/Application.swift';
const guide='docs/research/PARKBOUND-Game-Concept-and-Play-Guide.md';
const sample=items=>audio(items.map(([file,...rest])=>[file+'.wav',...rest]));
const cues=moments=>`<div class="cue-list">${moments.map(([sec,desc])=>`<button type="button" data-cue="${sec}"><span>${cueTime(sec)}</span>${desc}</button>`).join('')}</div>`;
const moments=[
  [0,'Picked guitar and backbeat introduce the main figure.'],
  [8,'The answer moves down an octave. Organ joins the rhythm.'],
  [16,'Two guitar lines move together into the lift.'],
  [23.53,'The music slows like a tape machine winding down.'],
  [24,'The opening guitar runs backwards over a half-time beat.'],
  [28,'Snare and toms build into the return.'],
  [30,'The whole group comes back in.'],
  [38,'The last chord hangs under the cymbal wash.']
];
export default [
  page('sound/music','Music',
    'Parkbound’s musical direction pairs the sound of acoustic instruments with the pace of a race. A change of arrangement gives a place its own character.',
    h('Loose Gravel',
      'The Freestyle trailer has an original 40-second score. Picked strings, organ, drums and the sound of the room are all synthesized. This is the isolated trailer music, without the engine and landing sounds.',
      audio([['loose-gravel.m4a','Loose Gravel','Freestyle trailer score · 20 bars in 4/4 at 120 BPM']]),
      cues(moments)),
    h('Grandview in motion',
      `Watch Maple take the last ${Math.round(approach[0])} m of the ${link('world/courses/grca#across-the-line','South Rim stage')}. The kart changes speed. Each cue uses the distance to the flags on that exact frame.`,
      video('grandview','canyon/approach','Grand Canyon National Park, Arizona · Grandview Point','Isolated score'),
      cues([
        byDistance(695,'695 m. The strings come in under the pines.'),
        byDistance(515,'515 m. Bass and drums join as the trees thin out.'),
        byDistance(124,'124 m. The rhythm fades on the last turn.'),
        byDistance(32,'32 m. The final chord rings over the approach.'),
        byDistance(0,'At the flags. The camera rises above the road.')
      ])),
    h('Grandview',
      `The last turn of ${link('world/courses/grca#across-the-line','Grand Canyon South Rim')} leaves Desert View Drive. The music follows the distance to the line. This recording takes the spur at a steady 67 mph. Each cue jumps to a point on that drive.`,
      audio([['grandview.m4a','Grandview','South Rim · The approach and last chord, isolated from the engines']]),
      cues([
        [0,'695 m to go. The picked strings fade in.'],
        [6,'515 m. Listen for the bass and drums building under the strings.'],
        [19,'125 m. The rhythm starts to fall away. It drops out at 45 m.'],
        [22,'35 m. The last chord rings just before the flags.']
      ]),
      'The two parts share a pulse at 120 BPM. The nearer kart sets the mix in split screen. Only the first approach triggers the final chord.',
      `In Explore, the sound of the place comes from the ${link('sound/environment','air, weather and surface underfoot')}.`),
    [guide,'docs/Parkbound-Road-Trips-and-Destinations.md','apple/Tools/grandview/README.md','apple/Tools/grandview/score.py','apple/Tests/GrandviewMusicTests.swift','game-guide/tools/RidgeFilm.swift','game-guide/measurements/grandview-approach.json','apple/Platform/GrandviewMusic.swift','apple/Tools/freestyle/README.md','apple/Tools/freestyle/score.py','apple/Tools/freestyle/mix.py']),

  page('sound/karts','Kart & race sounds',
    'Speed changes the pitch of the motor. Throttle brings up the valves. The other sounds mark distinct events, from a change in drift charge to the instant a tire touches down.',
    h('Under power',
      'These are isolated game samples at their original pitch. In motion, the engine and intake loop together. The intake reacts to the pedal before the kart reaches its new speed. Airborne wheels let the engine pitch rise.',
      sample([
        ['engine','Engine','The motor loop follows road speed.'],
        ['valves','Intake and valves','The second layer rises with engine load.'],
        ['drift','Drift charge','A cue for moving up a drift stage.'],
        ['boost','Boost','The moment the kart starts boosting.']
      ])),
    h('Jump and landing',
      'A held jump in Explore has three charge cues. The first contact after a jump triggers the landing sound. Its level follows the force of the landing, and the spring settling under the kart stays quiet.',
      sample([
        ['charge1','First charge','10% of jump power.'],
        ['charge2','Second charge','55% of jump power.'],
        ['charge3','Full charge','99.5% of jump power.'],
        ['hop','Takeoff','The wheels leave the ground.'],
        ['land','Landing','The first contact after flight.']
      ])),
    h('Following the race',
      sample([
        ['tick','Countdown','A light changes before the start.'],
        ['go','Go','The start signal.'],
        ['clean_pass','Overtake','A gain in position after the opening two seconds.'],
        ['bump','Hit','Contact that registers a hit.'],
        ['lap','Lap','A change of lap.'],
        ['finish','Finish','A player crosses the finish line.']
      ])),
    h('Items',
      `A pin has a common pickup sound. Each of the ${link('racing/items','seven items')} has a separate cue when spent. A shield catching a hit makes another sound.`,
      sample([['pickup','Mystery pin','An item enters the slot.'],['block','Block','The shield absorbs a hit.']]),
      `<div class="folds">${fold('Seven item cues',sample([
        ['canopy','Canopy','Raise the shield.'],['firefly','Firefly Trail','Start the speed trail.'],
        ['gust','Gust','Push away nearby rivals.'],['stone','Stone Skipper','Send a stone ahead.'],
        ['weed','Tumbleweed','Drop a hazard behind.'],['aurora','Aurora Run','Enter the guided burst.'],
        ['sun','Sunburst','Refill the boost bank.']
      ]))}</div>`),
    [engine,events,'apple/Parkbound/RaceSession.swift','sounds/engine.wav','sounds/valves.wav']),

  page('sound/environment','Explore & environmental sound',
    'Stop the kart and the engine falls quiet. What remains depends on the park, the weather and the time of day.',
    h('Three layers of air',
      'Joshua Tree gives open air the most space. At Olympic the rustle of leaves is louder than the open air. A sun shower brings in less rain than a downpour. All three layers soften after dark.',
      audio([
        ['open_air.m4a','Open air','Rises with time in the air and the speed of a fall.'],
        ['leaf_air.m4a','Leaves','Strongest at the Hall of Mosses.'],
        ['soft_rain.m4a','Rain','Mixed into rain and local sun showers.']
      ])),
    h('Water and shelter',
      'Follow the shore at Abbott Lake, then take the summit start. The water falls away and the wind rises. The same change happens when the camera climbs. Inside Marys Rock Tunnel, rain and leaves fade behind the rock.',
      audio([
        ['ridge_shore.m4a','Abbott Lake','Small waves follow the bank and island.'],
        ['ridge_flow.m4a','Moving water','Streams, Grotto Falls, Cataract Falls and the wheel at Cable Mill.']
      ])),
    h('Island Time',
      'At ʻAkaka, both falls carry through the trees. Crossing a stream brings up a closer rush of water. On the volcano road, the hiss near the vents fades as the kart leaves the rim. Wind gives way to breaking waves on the low coast.',
      audio([
        ['island_vents.m4a','Steam vents','A short, low hiss near the summit vents.'],
        ['island_surf.m4a','Pacific surf','Waves below the road at the edge of the lava shelf.']
      ])),
    h('High Sierra',
      `At the start of ${link('world/trips/high-sierra#four-races-in-motion','Four races in motion')}, listen as the kart passes under Tunnel Log. Inside the cut the wind drops, the engine reflects off the wood and less rain reaches the kart in wet weather.`,
      'In Kings Canyon the South Fork is audible under the bridge. The pool at Roaring River Falls adds the rush of water near the rock face. Above Tuolumne Meadows the sound of the trees falls away as the road climbs.',
      gallery([['sierra/stages-sequ-trunk-drive','Tunnel Log · Under the trunk'],['sierra/stages-kica-fork-drive','South Fork · The bridge deck'],['sierra/stages-tiog-dana-drive','Dana Meadows · Open country']])),
    h('Pacific Passage',
      'On the road to Diablo Lake, the sound of the trees recedes at Thunder Arm. The game samples the distance to water beneath the deck even when the tyres are dry.',
      'At Deception Pass the current rises below the bridges. Beside Cranberry Lake the same stretch of asphalt carries the softer sound of fresh water. Listen for the surf again on the beach road at Ebey’s Landing.',
      gallery([['passage/stages-diab-arm-drive','Thunder Arm · Lake water'],['passage/stages-decp-long-drive','Deception Pass · Current below the deck'],['passage/stages-ebey-beach-drive','Ebey’s Landing · Surf beside the road']])),
    h('Canyon Country',
      `At ${link('world/courses/goos#rim-camp','Rim camp')} the river fills the view, but it’s too far below to hear. The wind rises as the camera clears the tent. Follow the bank close to the water with the free camera to pick up the current.`,
      `In ${link('world/trips/canyon-country#four-races-in-motion','Four races in motion')}, listen for the change to gravel at three seconds. The tires stay on gravel through the Moki hairpin. At nine seconds the road returns to pavement and the wind falls away. In Explore, set rain and walk under Owachomo. The drops soften and the sound of your steps comes back from the rock.`,
      gallery([['mesa/goos-09-walk','Rim camp · Open air above the river'],['mesa/moki-04-vista-golden','Moki Dugway · Wind on the open side of the road'],['mesa/nabr-11-vista-golden','Owachomo · Beneath the span']])),
    h('The Grand Staircase',
      `From the walking start at Lower Calf Creek Falls, move toward the pool. The spray comes up over the quieter stream. On ${link('world/courses/hogb','the crest')}, the wind takes over. Between the sandstone walls a short echo follows the engine and footsteps. The echo fades as the road opens up.`,
      `Listen to the cut from the Hogback into Long Canyon at six seconds in ${link('world/trips/grand-staircase#four-races-in-motion','Four races in motion')}. Three seconds later the tires change from pavement to gravel. At ${link('world/courses/lcyn#slickrock-camp','Slickrock camp')}, the engine falls quiet and you can hear the air pick up as the camera leaves the tent.`,
      gallery([['staircase/hogb-06-walk','Lower Calf Creek Falls · Beside the pool'],
        ['staircase/lcyn-04-vista-golden','The alcove · Sound returning from the wall'],
        ['staircase/dawn-above','The valley as the sun clears the ridge']])),
    h('California Dreamin’',
      `At Redwood, listen for the creek through the leaves. On the coast, leave the kart on the headland and fly the camera toward the water. The surf rises as the listener approaches the shore. At ${link('world/courses/leoc','Leo Carrillo')}, drive under the highway in a shower and listen to the wind and rain fall away under the deck.`,
      `Choose Mulholland to North Beach in ${link('world/trips/california-dreamin#four-races-in-motion','Four races in motion')} to hear the crossing in fair weather. The film uses the game’s engine, tires and environmental loops. The sound follows the kart even when the camera pulls back.`,
      audio([
        ['ridge_flow.m4a','Creek','Water near Prairie Creek and Redwood Creek.'],
        ['ridge_shore.m4a','Water’s edge','The quieter layer underneath the surf.'],
        ['island_surf.m4a','Ocean','Breaking waves along the three coastal drives.']
      ])),
    h('Grand Canyon Country',
      'At Walnut Canyon the canopy gives way to wind at the patio. On Loop Road, listen to the leaves thin out between Sunset Crater and Wupatki. At Grandview the gusts follow the camera out to the ledge, even when the kart stays in the pines.',
      media('arrivals/GRCA-6','Grandview Point · Beyond the last pines.')),
    h('Big Bend',
      'Inside the eastern tunnel, the wind, leaves and rain fall away. Up in the Chisos, the balance shifts from wind toward leaves. Along the Rio Grande, the game samples the water channel around the listener and brings up the current and the riverbank.'),
    h('Blue Ridge tires',
      'The mix follows the ground under each set of wheels. A jump cuts the rolling sound until the tires land.',
      sample([['road','Pavement','Parkway and timber surfaces.'],['sand','Loose ground','Gravel and trails.'],
        ['wash_run','Water','Rain, sun showers and wet ground.'],['snow_run','Snow','Powder under the tires.']])),
    h('Footsteps',
      'Walking alternates left and right recordings. Distance sets the cadence. A turn in place makes no step, and snow reduces the level. These are the left foot samples.',
      sample([
        ['sand_l','Sand','Joshua Tree, including Skull Rock and Jumbo Rocks.'],
        ['loam_l','Soil','Unboarded trail outside Joshua Tree.'],
        ['boards_l','Boards','Wooden sections of the trail.']
      ]),
      gallery([['flight/yose-ground','Cook’s Meadow · The path from the ranger station.'],['flight/jotr-foot','Hidden Valley · On foot in the sand.']])),
    h('The radio and the ranger window',
      `In ${link('explore/lost-and-found','Lost & Found')} the radio can go quiet while collection and delivery sounds stay active. Freestyle uses the same patch cue to announce a discovery.`,
      sample([
        ['dispatch','Dispatch','A new message on the field radio.'],
        ['stow','Stow','An object goes into the bag.'],
        ['return','Return','The ranger receives the bag.'],
        ['patch','Patch','A journal patch or a newly discovered Freestyle stamp.']
      ])),
    [engine,events,'apple/World/RidgeSound.swift','game-guide/measurements/sierra-sound.json','game-guide/measurements/passage-sound.json','game-guide/measurements/mesa-sound.json','game-guide/measurements/mesa-sunrise.json','game-guide/measurements/staircase-sound.json','game-guide/measurements/staircase-sunrise.json','apple/Tools/ridge_ambience.py','apple/Tools/island_ambience.py','explore/breeze.gd','apple/Audio/open_air.m4a','explore/boards_l.wav'])
];
