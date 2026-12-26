import {courses} from '../src/game.mjs';
import {page,section as h,media,gallery,link,facts,esc,columns,sub,slug} from '../src/blocks.mjs';
const race='apple/Parkbound/RaceSession.swift';

const lineNotes={
  JOTR:'Granite and Joshua trees frame Hidden Valley. The main road has two alternate lines, one across sand and one over a jump.',
  OLYM:'Low lamps mark the bends through the moss. The gaps between trunks give a better preview of the next turn than the horizon.',
  YOSE:'Light cuts across the meadow through the trees. The granite walls stay above the canopy as the racing line changes direction.',
  BRCA:'The road runs against a high wall on one side and an exposed rim on the other. Look down the rail to see the approaching arc.',
  ROMO:'A quick change from open lakeshore to mountain woods. The shoreline stays visible through the first sweep.',
  WHSA:'Pale dunes and a light track have very little contrast. The posts and the red rail are the clearest guide to the road edge.',
  GRSM:'The canopy closes over the road. Warm track lights space out the turns while the local forecast fills the air with leaves.',
  YELL:'The road crosses open geothermal ground beside pools and scattered bare trees. Steam can interrupt a long view of the track.',
  ACAD:'The road climbs above the shore and turns back through the trees. Sea fog shortens the ocean view.',
  REDW:'Tall trunks rise directly beside the track. The light pools around the lamps, leaving the upper canopy in shadow.',
  MORA:'The starting straight opens onto a green slope. A low rail separates the road from the wildflowers and conifers.',
  LAVO:'The opening bend keeps the lake beside the road. The change from shoreline to trees closes the view ahead.',
  SUCR:'The dark lava field sets off the orange lamps and the cone beyond the course. The local forecast carries cinders across the track.',
  AMBO:'An open road approaches the dark basalt of Amboy Crater. The end of the route is the finish, with no return lap.',
  KELS:'The shortest desert stage runs toward the dunes. The long view across the wash gives the pack room to spread out.',
  ARTD:'The longest stage crosses open desert before the road bends through the hills of Artists Drive in Death Valley.'
};
function guide(c){
  const code=c.code.toLowerCase();
  const pin=([x,y],end)=>`<circle cx="${x}" cy="${y}" r="4.2" stroke="currentColor" stroke-width="1.8" fill="${end?'white':'currentColor'}"/>`;
  const svg=`<svg viewBox="0 0 168 104" role="img" aria-label="${c.name} course shape"><path d="${c.path}" stroke="currentColor" stroke-width="2.7" stroke-linejoin="round" fill="none"/>${pin(c.first,false)}${c.stage?pin(c.last,true):''}</svg>`;
  return `<details class="fold course-entry" id="${code}" data-search="${esc(c.name+' · '+c.trail)}"><summary>${svg}<span>${esc(c.name)}<small>${esc(c.trail)} · ${c.region}</small></span><span>${c.miles} mi<small>${c.stage?'Stage':'Per lap'}</small></span></summary>
  ${media('races/'+code+'-motion',c.name+' · '+c.trail)}<p>${lineNotes[c.code]}</p>
  <p class="locator">Local weather · ${c.forecast}<a href="#${code}">Link to course</a></p></details>`;
}

const items=[
  ['Canopy','Block the next incoming hit and soften contact. The shield lasts up to 4.1 seconds.'],
  ['Firefly Trail','Accelerate for 2.35 seconds, leaving a glowing speed trail behind the kart.'],
  ['Gust','Surge forward for 0.67 seconds. The burst shoves nearby rivals out of the way.'],
  ['Stone Skipper','Send a skipping stone down the road to spin out a kart ahead. Launch it with the wheels on the ground.'],
  ['Tumbleweed','Drop a rolling hazard behind you. It starts just aft of the kart and drifts across the line.'],
  ['Aurora Run','A protected, guided burst for the back half of the field. It helps a racer in seventh through twelfth close the gap.'],
  ['Sunburst','Refill up to two boost charges. Spend a charge first if the bank is full.']
];

export default [
  page('racing/rules','Race formats & rules',
    `Quick Race has ${courses.filter(c=>!c.stage).length} three-lap circuits and ${courses.filter(c=>c.stage).length} point-to-point stages. Each route can be driven against the field, watched or timed solo.`,
    gallery([['races/jotr-grid','Joshua Tree · Twelve karts on the grid.'],['menus/race-setup','Race setup · Course, driver, mode, rivals, start, rules and conditions.'],['menus/quick-race','Quick Race · The course list on the national map.']]),
    h('Course guide',
      'The lines below follow the actual routes. A filled dot marks the start. On a stage, the open dot marks the finish. Expand a course for the in-game view and local weather.',
      `<div class="folds">${courses.map(guide).join('')}</div>`),
    h('How a run starts',facts([
      ['Race','Join a twelve-kart field. Set the rivals, starting position, rules, light and weather. The solo grid offers fifth or twelfth.'],
      ['Watch','The automatic driver starts the race. Take over in place with Return or D-pad down. The run stays out of the record book.'],
      ['Time trial','Race alone with boosts. The goal is the quickest lap on a circuit or the best total time on an open stage.']
    ])),
    h('What is on the road',
      `Full race includes mystery pins and ${link('racing/items','seven items')}. Boosts only removes the pins. Driving only keeps slides and drafting while removing stored boosts and drift kicks.`,
      'A circuit records a lap as the nose of the kart crosses the line after the checkpoints. A stage counts down the distance to the finish, switching from miles to feet on the final approach.'),
    [race,'apple/World/RaceRoute.swift','apple/Tools/stage_routes.py','apple/Platform/Dashboard.swift','apple/Parkbound/Conditions.swift']),
  page('racing/rivals','Rivals & difficulty',
    'The rival setting changes how drivers approach a bend, where they steer and how soon they react to the pack. The same racer and kart pairings return at every level.',
    gallery([['cover/brca-1-0','Bryce Canyon · The field waiting on the rim.'],['cover/mora-314-0','Mount Rainier · Drawing level just off the grid.'],['races/romo-motion','Rocky Mountain · The pack stretches out beside Bear Lake.']]),
    h('Three levels',facts([
      ['Friendly','Rivals lift earlier for bends, take a more cautious line and react later. Tight turns give a new driver room to recover.'],
      ['Rally','The field mixes several pace settings. Some drivers carry more speed into a bend and look for room to pass.'],
      ['Expert','Rivals stay closer to full throttle, commit to a line sooner and begin spending boosts earlier in the race.']
    ])),
    h('Reading the pack','Each rival samples the road near the kart and farther ahead. As speed increases, the driver looks farther down the line. Traffic can move the target away from that preferred line.',
      'Drafting puts the following kart in position for a pass. Contact can break a drift or send a kart toward the shoulder. Keep an exit open before committing to a narrow gap.'),
    h('Separating pace from traffic',
      `Start the same course in fifth and then twelfth. A back-row start adds passing decisions before the first bend. A ${link('progression/records','solo time trial')} isolates the line through that bend.`),
    [race,'apple/Platform/Dashboard.swift','apple/World/RaceRoute.swift']),
  page('racing/items','Items & pickups',
    'Drive through a mystery pin to collect an item. The badge in the HUD identifies what you’re carrying. Press E or the left bumper to use it.',
    gallery([['races/jotr-pins','Approach · Mystery pins span the road.'],['races/jotr-catch','Pickup · An item replaces the question mark.'],['races/jotr-power','Use · Canopy shields the kart.'],['menus/items','The in-game item guide']]),
    h('Seven trail items',`<div class="item-list">${items.map(([title,desc],i)=>`<div id="${slug(title)}" data-search="${esc(title)}"><div class="badge"><img src="/game/icons.png" width="2048" height="256" alt="" loading="lazy" class="badge-${i}"></div>${sub(title,desc)}</div>`).join('')}</div>`),
    h('When to use one','Look back with X before dropping a Tumbleweed. A Stone Skipper needs a target ahead. Canopy is most useful just before contact, while a full boost bank leaves no room for Sunburst.',
      `Item effects have their own ${link('sound/karts','sound cues')}. On a shared screen each player sees their own item and charge bank.`),
    [race,'apple/Platform/ItemGuide.swift','web/gpu/bundles/icons.png'])
];
