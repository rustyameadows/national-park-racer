import {cast} from '../src/game.mjs';
import {page,section as h,link,media,gallery,table,tiles,tile,facts,columns,sub} from '../src/blocks.mjs';
import {notes} from './roster.mjs';

const race='apple/Parkbound/RaceSession.swift',rover='apple/Core/Explore.cpp';
const handling=page('driving/handling','Kart handling & physics',
  'Steer, accelerate and brake with the same inputs in a race and on a free drive. What changes is the ground beneath the kart and how much of it you can use.',
  gallery([
    ['cover/yose-314-1','Yosemite · Maple turns away from the start beside Gus.'],
    ['cover/jotr-435-0','Joshua Tree · A corner exit in open space.'],
    ['flight/jumb-ground','Jumbo Rocks · Free driving between campsites.'],
    ['flight/jotr-cockpit','Hidden Valley · The view over the steering wheel.']
  ]),
  h('Learning the pedals',
    'Hold the accelerator to move forward. Let go and brake to slow down. Holding the brake after stopping selects reverse. Hold both pedals together to stop and stay put. With auto gas on in a race, releasing the brake feeds the throttle back in.',
    `The ${link('interface/controls','controller guide')} shows the same actions for a full-size pad, keyboard and D-pad-only controller.`),
  h('Following a course',
    'A race kart travels along the course and moves across its width. Steering changes the line through each bend. Road curvature, surface grip and the kart’s steering response determine how quickly it moves across the track.',
    'A late entry can send the kart onto loose ground. Steering back toward the racing line restores grip. In a pack, contact can also change the kart’s position and interrupt a drift.'),
  h('Driving off the course',
    'Explore uses the terrain under the wheels to tilt the body and redirect the kart on a slope. Uphill travel costs speed. A cross-slope can pull the kart downhill. When the wheels clear a ledge, the kart follows its own arc until the ground catches up.',
    facts([
      ['Level ground','The basic forward speed targets on a neutral surface are about 21 mph under throttle and 35 mph under boost. Ground type and grade modify both.'],
      ['A shallow wash','The water surface halves the speed target and reduces grip.'],
      ['Tight turns','Boost acceleration eases as steering input rises, so a straight approach builds speed faster.']
    ])),
  [rover,race,'apple/Parkbound/KartControls.swift']);

const drift=page('driving/drift','Drifting & boost',
  'A drift can pay out twice. Let go at the right moment for an immediate kick, and carry the charge you earned into a later straight.',
  gallery([
    ['cover/acad-720-1','Acadia · Maple accelerates away from the pack.'],
    ['races/olym-motion','Olympic · The approach to a wooded bend.'],
    ['split/split-day','Joshua Tree · The two players have separate boost banks.']
  ]),
  h('Through a bend',
    facts([
      ['Enter','Carry speed into the bend. Hold Space or the right bumper while steering. The kart hops, settles and starts to slide.'],
      ['Hold','Steer with the curve. The game builds charge from the speed, bend and kart tuning. Staying straight for more than 0.34 seconds clears the charge stage.'],
      ['Release','Come off the drift with the wheels down and the brake free. The stage determines the length of the kick. Braking cancels it.']
    ])),
  h('The three stages',
    'A charge threshold measures accumulated work, so the same stage can take different amounts of time in different bends.',
    table(['Stage','Charge threshold','Exit kick'],[['First','0.29','0.36 s'],['Second','0.69','0.68 s'],['Third','1.16','1.06 s']],'Drift charge and kick duration','numbers')),
  h('The boost bank',
    'Spend one of three charges with Shift, a trigger or Y for 1.38 seconds of boost. A clean run at full throttle, drafting behind another kart and holding a good drift all help refill the bank. Later charges fill more slowly.',
    `In ${link('racing/rules','Driving only')} the kart can still slide and draft. Boosts and exit kicks are off. In Explore, the boost button can be held and a charged slide feeds a ${link('explore/combos','Freestyle line')}.`),
  [race,rover,'apple/Parkbound/KartControls.swift']);

const landing=page('driving/landing','Jumping & landing',
  'In Explore, hold jump to load the suspension. Release it as the ground rises. The slope, speed and time on the button all affect where the kart lands.',
  gallery([['freestyle/01-air','Skull Rock · Airtime above the granite.'],['freestyle/02-skull-rock-gap','The landing on the upper shelf registers Skull Rock Gap.']]),
  h('The approach',
    'Hold Space or a shoulder button. Charge starts building after 0.16 seconds and tops out at 0.82 seconds. A boosted approach adds lift as well as distance. A release on a rising surface carries some of that upward motion into the jump.'),
  h('Leaving the ground',
    'A crest or a drop can launch the kart without a button press. For the first 0.105 seconds after rolling off an edge, a jump can still push off. Later in the air a second press cues a gesture. It adds no extra lift.',
    `Once airborne, steering and the timing of the next press select a ${link('explore/tricks','Freestyle trick')}. A race hop is a shorter move used to enter a slide.`),
  h('Touchdown',
    'A landing depends on how quickly the kart closes on the ground beneath it. An uphill shelf meets the kart earlier. A steep drop leaves room for a rotation but can produce a hard landing and a short rebound. The scoring system counts the original jump once.'),
  [rover,'apple/World/Freestyle.swift',race]);

const labels=['Top speed','Acceleration','Steering','Drift charge'];
const factor=n=>n.toFixed(3)+'×';
const tuning='The figures are multipliers from race tuning. Maple’s kart sets the reference at 1.000×. A larger value raises that setting. Actual speed and cornering still depend on the course, steering and traction.';
const karts=page('driving/karts','Kart overview & differences',
  'Steer through a bend, hold a slide and release it for a burst of speed. In Explore, the same stretch of rising ground can launch the kart into a jump.',
  tiles([
    tile('driving/handling','cover/yose-314-1','Kart handling & physics','Steering, grip and terrain'),
    tile('driving/drift','cover/acad-720-1','Drifting & boost','Charging and releasing a slide'),
    tile('driving/landing','freestyle/01-air','Jumping & landing','Takeoff, flight and touchdown')
  ]),
  h('The karts',
    'Choosing a driver also selects a kart. Four settings distinguish the pairings in a race, from the first push off the grid to the way a drift charges.',
    tiles(cast.map(d=>tile('driving/'+d.key,'studio/'+d.id+'-side',d.kart+' #'+d.number,d.name)))),
  h('Comparing the field',tuning,
    table(['Kart',...labels],cast.map(d=>[link('driving/'+d.key,d.kart),...d.stats.map(factor)]),'All race kart multipliers','numbers tuning')),
  h('Where the difference shows',
    columns(sub('Straight-line speed','Dash has the highest top-speed multiplier. June picks up speed quickest. The winner of a short run out of a bend can change on a long straight.'),
      sub('A run of corners','Fern gets the sharpest steering response. Riff charges a drift fastest, so the same length of slide can produce a longer kick.')),
    'These four settings apply in races. Free driving in Explore uses a shared terrain model for the cast.'),
  [race,rover,'art/README.md']);

function kart(d){
  const [,,,identity,body,handling]=notes[d.id];
  const at='studio/'+d.id+'-';
  const record=page('driving/'+d.key,d.kart+' #'+d.number,identity,
    gallery([['side','Profile'],['front','Front'],['rear','Rear three-quarter'],['hero','Driver’s side']]
      .map(([id,label])=>[at+id,d.name+' · '+d.kart+' · '+label])),
    h('In a race',handling,
      table(['Setting','Multiplier','Relative to Maple'],labels.map((title,i)=>{
        const delta=(d.stats[i]-1)*100;
        return [title,factor(d.stats[i]),delta===0?'Reference':(delta>0?'+':'−')+Math.abs(delta).toFixed(1)+'%'];
      }),d.kart+' race settings','numbers'),
      `These are input values for the race simulation. ${link('driving/karts#comparing-the-field','Compare the full field')}.`),
    h('Construction',body,
      columns(media(at+'cab',d.kart+' · Empty cockpit'),media(at+'rear',d.kart+' · Rear fittings'))),
    h('Driver and design study',
      `${link('characters/'+d.id,d.name)} drives the ${d.kart.toLowerCase()}. The angle study below explores the shape from several sides. The views above come from Model Studio.`,
      media('/art/studies/'+d.study,d.kart+' · Original angle study')),
    ['art/README.md','art/studies/'+d.study,'apple/Geometry/ParkGeometry.swift',race]);
  record.group='Individual karts';
  return record;
}
export default [handling,drift,landing,karts,...cast.map(kart)];
