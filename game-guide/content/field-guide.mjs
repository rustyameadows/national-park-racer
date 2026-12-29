import {execFileSync} from 'node:child_process';
import {repo,read} from '../src/game.mjs';
import {page,section as h,esc,icon,viewLink,link,media,parkLine} from '../src/blocks.mjs';
import {locationFor} from '../src/locations.mjs';
import {courseKey,related,routes} from '../src/atlas.mjs';
import {file,bridgeStudy,studyFor} from '../src/field.mjs';

const home='geography/fieldwork/';
const method='docs/road-trips/field-guide.md';
const directory=home+'index/README.md';
const joshua=home+'index/joshua-tree.md';
const ridge=home+'blue-ridge/';
const island=home+'island-time/';
const sierra=home+'high-sierra/';
const sierraTrip=routes.find(t=>t.id==='high-sierra');
export const sierraAliases=JSON.parse(read(sierra+'study.json')).tripAliases;
const passage=home+'pacific-passage/';
const passageTrip=routes.find(t=>t.id==='pacific-passage');
export const passageAliases=JSON.parse(read(passage+'study.json')).tripAliases;
const county=home+'canyon-country/';
const mesaTrip=routes.find(t=>t.id==='canyon-country');
export const mesaAliases=JSON.parse(read(county+'study.json')).tripAliases;
const stairs=home+'grand-staircase/';
const stairTrip=routes.find(t=>t.id==='grand-staircase');
export const stairAliases=JSON.parse(read(stairs+'study.json')).tripAliases;
const coast=home+'california-dreamin/';
const coastTrip=routes.find(t=>t.id==='california-dreamin');
export const coastAliases=JSON.parse(read(coast+'study.json')).tripAliases;
const arizona=home+'grand-canyon-country/';
const canyonTrip=routes.find(t=>t.id==='grand-canyon-country');
const bend=home+'big-bend/';
const west=routes.find(t=>t.id==='far-west-texas');
const islandTrip=routes.find(t=>t.id==='island-time');
const trip=routes.find(t=>t.id==='blue-ridge-run');
const {units,aliases}=JSON.parse(read(ridge+'study.json'));
const {parks,topics}=JSON.parse(read(home+'index/catalog.json'));
export const parkAliases=code=>parks[code].aliases;
export const registers=JSON.parse(execFileSync('python3',['-B','game-guide/tools/research_index.py'],
  {cwd:repo,encoding:'utf8',maxBuffer:64*1024*1024}));
const count=n=>n.toLocaleString('en-US');
const nSites=registers.camps.length;
const nCamps=new Set(registers.camps.map(r=>r[0])).size;
const nPlaces=Object.keys(parks).length;
const group=(...links)=>`<div class="world-links">${links.join('')}</div>`;
const section=(key,name,terms,label,links,location)=>`<details class="archive-place" data-entry="${esc(key)}" data-terms="${esc([key,name,location,...terms].filter(Boolean).join(' | '))}">
  <summary><div>${parkLine(location,name)}<strong>${esc(name)}</strong></div><span>${esc(label)}</span></summary>
  ${group(...links)}
  <div class="archive-files"></div></details>`;
const directoryLinks=[
  related('world/field-guide','Researching a place'),file(directory,'Archive on GitHub'),
  file(joshua,'Joshua Tree · complete guide')];
function park([code,p]){
  const place=p.race?courseKey(code):'world/areas#southern-utah';
  return section(code,p.name,[p.race,p.explore,...p.aliases],
    code+' · '+[p.race,p.explore?'Explore':''].filter(Boolean).join(' · '),
    [related(place,p.race?'Open course':'Open area'),file(p.evidence,'Source'),file(p.detail,code==='JOTR'?'Full park guide':'Study')],locationFor(code));
}
function landmark([id,p]){
  const match={skull:'skull-rock',hidden:'hidden-valley',region:'regional-terrain',finds:'hidden-valley'};
  const anchor=match[id]??(p.camp||id==='camps'?'campgrounds':'gates-and-drives');
  const links=[file(joshua+'#'+anchor,'Park guide')];
  if(id==='skull')links.push(related('world/real-places#shaping-the-face','Compare the rock'));
  if(id==='hidden')links.push(related('world/real-places#from-a-trail-to-a-circuit','Compare the trail'));
  if(id==='finds')links.push(file(p.read[0],'Lost & Found cases'));
  const sites=registers.camps.filter(r=>r[0]===id).length;
  return section(id,p.name,['Joshua Tree','JOTR',...p.aliases],sites?count(sites)+' campsite labels':'',links,locationFor('JOTR'));
}
function stop(s){
  const unit=units.find(u=>u.stops.includes(s.id));
  const p=studyFor(s.id);
  return section(s.id,s.name,[unit.code,unit.name,trip.name,...aliases[s.id]],
    unit.code+' · Stop '+s.n,[related(s.key+'#local-race-options','Compare routes'),
      file(ridge+p.study,'Study'),file(ridge+'maps/'+s.id+'.geojson','Map'),file('docs/road-trips/research/'+s.id+'/brief.md','Brief')],s.location);
}
const browse=(title,items)=>`<section class="archive-group"><h2>${title}</h2>${items.join('')}</section>`;
const examples=['Skull Rock','Jumbo Rocks 14','Abbott Lake','Kahūnā','Puhimau','Bixby Creek','Sotol Vista','5140182P0000000'];
const inputs=`<figure class="archive-lookup" id="lookup">
  <label for="find-record">Search places and ${count(registers.sources.length)} records</label>
  <div class="archive-input">${icon('search')}<input id="find-record" type="search" placeholder="Place, campsite, credit or source ID" autocapitalize="off" autocomplete="off" spellcheck="false">${viewLink('this search')}</div>
  <div class="archive-examples">Try ${examples.map(s=>`<button type="button" data-example>${esc(s)}</button>`).join('')}</div>
  <div class="archive-total" role="status"></div>
  <div class="archive-results">
    <div class="archive-sites" hidden></div>
    ${browse('Parks & landscapes',Object.entries(parks).filter(([key])=>![...islandTrip.stops,...west.stops,...coastTrip.stops,...stairTrip.stops,...sierraTrip.stops,...passageTrip.stops,...mesaTrip.stops,...canyonTrip.stops].some(s=>s.race===key)).sort((a,b)=>a[1].name.localeCompare(b[1].name,'en')).map(park))}
    ${browse('Inside Joshua Tree',Object.entries(topics).map(landmark))}
    ${browse('Blue Ridge Run',trip.stops.map(stop))}
    ${browse('Island Time',islandTrip.stops.map(s=>{
      const code=s.explore,p=parks[code];
      return section(code,s.name,[p.name,...p.aliases,'Island Time','Hawaiʻi','Hawaii',p.race,p.explore],
        code+' · Stop '+s.n,[related(s.key,'Open course'),related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs'),
          related(s.key+'#route-study','Compare routes'),file(island+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    ${browse('California Dreamin’',coastTrip.stops.map(s=>{
      const code=s.race,p=parks[code];
      return section(code,s.name,[...p.aliases,coastTrip.name,...coastAliases,'California',p.race,p.explore,s.explore,s.location],
        code+' · Stop '+s.n,[related(s.key,'Open course'),related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs'),
          related(s.key+'#route-study','Compare routes'),file(coast+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    ${browse(sierraTrip.name,sierraTrip.stops.map(s=>{
      const code=s.race,p=parks[code];
      return section(code,s.name,[...p.aliases,sierraTrip.name,...sierraAliases,"California",p.race,p.explore,s.explore,s.location],
        code+' · Stop '+s.n,[related(s.key,'Open course'),...(code==='YOSE'?[]:[related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs')]),
          related(s.key+'#route-study','Compare routes'),file(sierra+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    ${browse(passageTrip.name,passageTrip.stops.map(s=>{
      const code=s.race,p=parks[code];
      return section(code,s.name,[...p.aliases,passageTrip.name,...passageAliases,"Washington",p.race,p.explore,s.explore,s.location],
        code+' · Stop '+s.n,[related(s.key,'Open course'),...(code==='OLYM'?[]:[related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs')]),
          related(s.key+'#route-study','Compare routes'),file(passage+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    ${browse(mesaTrip.name,mesaTrip.stops.map(s=>{
      const code=s.race,p=parks[code];
      return section(code,s.name,[...p.aliases,mesaTrip.name,...mesaAliases,'Utah',p.race,p.explore,s.explore,s.location],
        code+' · Stop '+s.n,[related(s.key,'Open course'),related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs'),
          related(s.key+'#route-study','Compare routes'),file(county+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    ${browse(stairTrip.name,stairTrip.stops.map(s=>{
      const code=s.race,p=parks[code];
      return section(code,s.name,[...p.aliases,stairTrip.name,...stairAliases,'Utah',p.race,p.explore,s.explore,s.location],
        code+' · Stop '+s.n,[related(s.key,'Open course'),related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs'),
          related(s.key+'#route-study','Compare routes'),file(stairs+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    ${browse('Grand Canyon Country',canyonTrip.stops.map(s=>{
      const code=s.race,p=parks[code];
      return section(code,s.name,[...p.aliases,canyonTrip.name,'Arizona',p.race,p.explore,s.explore,s.location],
        code+' · Stop '+s.n,[related(s.key,'Open course'),related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs'),
          related(s.key+'#route-study','Compare routes'),file(arizona+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    ${browse('Far West Texas',west.stops.map(s=>{
      const code=s.explore,p=parks[code];
      return section(code,s.name,[...p.aliases,west.name,'BIBE','Big Bend National Park','Texas',p.race,p.explore],
        code+' · Stop '+s.n,[related(s.key,'Open course'),related(s.key+'#explore-paths','Explore paths'),related(s.key+'#explore-views','Photographs'),
          related(s.key+'#route-study','Compare routes'),file(bend+'maps/'+s.id+'.geojson','Map'),
          file('docs/road-trips/research/'+s.id+'/brief.md','Study')],s.location);
    }))}
    <section class="archive-records" hidden><h2>Source records</h2><div></div><button type="button" class="archive-more">Show more records</button></section>
  </div>
</figure>`;
export const archive={...page('world/archive','Park research archive',
  `${nPlaces} places in the game. Open a place to see its references, tools and game files.`,
  inputs,
  h('Tracing a park',
    `${link('world/courses/jotr','Joshua Tree')} has one race and ${registers.starts.length} Explore starts. Its ${nSites} campsite labels belong to ${nCamps} campgrounds. Each map label has a separate arrival on the road.`,
    media('places/skul-drive','Skull Rock · The road approach in the Mac game'),
    'A record can identify a file that lived in a survey cache. The published source, date, credit and fingerprint are the way back to that file. Some collections allow study only. The archive keeps their references.',
    group(...directoryLinks)),
  [directory,joshua,sierra+'README.md',sierra+'study.json',passage+'README.md',passage+'study.json',county+'README.md',county+'study.json',stairs+'README.md',stairs+'study.json',arizona+'README.md',arizona+'study.json',bend+'README.md',bend+'imagery/overview.json',island+'README.md',island+'data/register.json',home+'index/catalog.json',home+'index/lookup.py',ridge+'study.json',home+'README.md',method]),kind:'Index'};

export const fieldGuide={...page('world/field-guide','Researching a place',
  'A park study follows a road or trail from its first survey to the view behind the kart. It also records where a player can stop, get out and find a different view.',
  group(related('world/archive','Search the park archive'),file(method,'Agent field guide'),related(trip.key,'Blue Ridge Run'),related(islandTrip.key,'Island Time'),related(coastTrip.key,coastTrip.name),related(canyonTrip.key,'Grand Canyon Country'),related(west.key,west.name)),
  h('Define the visit',
    `“Research [place] for inclusion in Parkbound.” Start with the park boundary, local names and what the game already opens. Identify the landscapes that need separate surveys. A road trip sets the order. Each race stays in one place.`,
    `${link(trip.key,'Blue Ridge Run')} crosses three park units in four stops. Shenandoah opens with a tunnel climb. The Parkway supplies a lake circuit and a banked viaduct. The Smokies already have a short trail race. Travel between stops is untimed.`,
    media('races/grsm-motion','Fighting Creek · The existing race at the fourth stop')),
  h('Save the evidence',
    'Keep the original road and trail features in order. Record agency, feature ID, survey date, resolution, coordinates, height reference and permission for each source. Include the exact request, selected measurements and a way to verify them.',
    `At ${link('world/courses/abbt#local-race-options','Abbott Lake')}, four segments with the same misspelled name nearly form a loop. A 29 cm piece of Johnson Farm Loop closes it. Another segment repeats seven metres of the trail. Looking at the forks explains which pieces belong.`,
    group(file(ridge+'data/assembly.json','Feature order'),file(ridge+'data/rasters.json','Source windows'),file(ridge+'data/photos.json','Photo credits'))),
  h('Compare two ways to race',
    `Trace each line over the aerial. Measure grade, tight turns, passing space and both shoulders. Identify the turn that makes each line worth racing. Keep every change to the source visible. At ${link('world/real-places#from-a-trail-to-a-circuit','Hidden Valley')}, a 1,367 m trail became a 1,316 m racing line with two shortcuts. The walk keeps its own paths.`,
    `On ${link('world/courses/grsm#local-race-options','Fighting Creek')}, switch the original trail on and off. Compare the existing lap with Roaring Fork, where the longest descent leads toward a close pair of bridges. Three joins reverse direction within 43 cm. A new line needs to account for them before smoothing.`),
  bridgeStudy(),
  `<p>The bare-earth model would pull the road down by as much as 23.21 m. Laser returns from the bridge give the pavement its own height and bank. The difference measures pavement to ground. Bridge depth and clearance need separate evidence.</p>`,
  h('Check the view twice',
    'Aim a low camera and a chase camera down the driving line. Repeat along the approach. Test the terrain first, then the trees and walls. Compare the same view from a turnout.',
    `On ${link('world/courses/shen#local-race-options','Skyline Drive')}, the ground clears toward Old Rag. Laser returns show trees crossing the sightline as the kart approaches. The tunnel exit is the stronger cue at speed. The overlooks belong in Explore.`,
    group(file(ridge+'skyline/README.md','Skyline views'),file(ridge+'skyline/approach.csv','Moving observations'))),
  h('Compare the build with the survey',
    `At ${link('world/courses/akak#route-study','ʻAkaka Falls')}, follow the two height lines to the edge of the gorge. A terrain sample there sits 43 metres below the playable trail. The circuit uses a designed shelf. The line through the park is an interpretation of the walking loop.`,
    `The ${link('world/courses/hilo#explore-views','Hilo photographs')} separate two crossings. The short red bridge is in the garden. The longer pale bridge reaches Mokuʻola. The game shows it restored.`,
    `On the volcano, the ${link('world/courses/havo#explore-views','summit')} and ${link('world/courses/cocr#explore-views','coast')} share ground. Follow the long drive from one end and reverse it from the other. The release check compares every guide point in both directions, as well as all four racing lines against the plans.`,
    group(file(island+'README.md','Surveys'),file(island+'data/photos.json','Photo credits'),
      file('web/gpu/parks/island_time/verify.py','Release check'),file('game-guide/measurements/island-lines.json','Track heights'))),
  h('Check the view from both ends',
    `The ${link('world/courses/ross#the-far-rim','Sotol Vista survey')} samples the skyline every 0.05°. A ridge hides the floor at Santa Elena. Compare the visible notch with the ${link('world/courses/elen#explore-views','view from below')}. Check the same bearing at eye height and from the chase camera.`,
    media('arrivals/ROSS-1','Sotol Vista · The break in the limestone rim beyond Kit Mountain'),
    `For a crossing, compare the ground model with laser returns from the driving surface. The ${link('world/courses/elen#route-study','bridge at Santa Elena')} sits above a dry wash. At the ${link('world/courses/boqu#route-study','tunnel near Boquillas')}, the road runs below the surveyed surface. The bridge carries a race. The tunnel belongs to a scenic drive.`,
    group(file(bend+'README.md','Big Bend survey'),file(bend+'data/laser.json','Laser measurements'),file(bend+'profiles/sotol.json','Skyline'),file(bend+'maps/layers.json','Aerial and relief grids'))),
  h('Separate the two roads',
    `At ${link('world/courses/leoc#route-study','Arroyo Sequit')} the race crosses a creek on Pacific Coast Highway, turns off the highway and passes back under the deck. A single ground height at the crossing would send the kart to the wrong road.`,
    media('california/stages-leoc-underpass','Leo Carrillo State Park · The return under Pacific Coast Highway.'),
    `Read the ground and bridge returns separately. Compare the deck against the bank on each end, then take the chase camera through on both levels. At ${link('world/courses/redw#route-study','Lady Bird Johnson Grove')} the laser survey gives the two banks but leaves the footbridge unlabelled. The span between them is an interpretation. The walk crosses above Bald Hills Road.`,
    group(file(coast+'README.md','California survey'),file(coast+'data/spans.json','Bridge profiles'),file(coast+'plates/red10.webp','Footbridge study'),file('web/gpu/parks/california/verify.py','Road and walkway checks'))),
  h('Check the last bend',
    `At ${link('world/courses/grca#route-study','Grandview Point')} the road crests on a short spur. Compare the ground profile with the trees above it. At the height of the chase camera, the forest blocks much of the view the bare ground predicts.`,
    media('canyon/stages-grca-climb','Grand Canyon · The camera clears the foreground on the way up.'),
    `Three sweeps along the road compare ground and laser returns. The ${link('world/courses/grca#across-the-line','three frames from the finish')} show where the camera actually clears the rim. The game keeps the last stretch of the walk in Explore.`,
    group(file(arizona+'README.md','Northern Arizona survey'),file(arizona+'profiles/reveal.json','Horizon sweeps'),file(arizona+'data/outcrop.json','Duck on a Rock'),file('web/gpu/parks/grand_canyon/verify.py','Track and guide checks'))),
  h('Look down two turns',
    `On ${link('world/courses/hogb#route-study','Scenic Byway 12')}, the ground model follows the Escalante River under the highway. Fit the road to laser returns from the bridge deck. Check the fit against points left out of the calculation. At this crossing, 95% of 223 withheld points fall within seven centimetres of the fitted deck.`,
    media('staircase/stages-hogb-river','Grand Staircase–Escalante National Monument · The bridge over the Escalante River'),
    `At Capitol Reef, trace sightlines between pairs of bends down the Waterpocket Fold. The bare terrain gives possible openings. To test one, render the same moment twice, once with the distant karts and once without them. Compare the changed pixels to each kart’s position. In ${link('world/courses/burr#two-turns-below','this chase view')}, six racers are visible on the shelf 46 to 51 metres below.`,
    group(file(stairs+'data/laser.json','Laser surveys'),file(stairs+'bridges.py','Bridge fits'),file(stairs+'profiles/reveal.json','Sightlines'),file('game-guide/measurements/staircase-fold.json','Karts in frame'))),
  h('Check above and below the rock',
    `At ${link('world/courses/nabr#three-spans-at-the-same-scale','Natural Bridges')} a single height per map cell gives the creek bed at Sipapu and the rock above the creek at Kachina and Owachomo. Locate each opening in the laser returns. Check the top and bottom against photographs from both heights.`,
    media('mesa/angles-nabr-18-view','Natural Bridges National Monument · Below the roof at Sipapu'),
    'The elevation survey can miss the underside. Use the measured crown, published dimensions and photographs to fit a separate roof. Test the walk underneath, the view from above and the return to a saved postcard.',
    group(file(county+'data/laser.json','Laser surveys'),file(county+'data/openings.json','Crown profiles'),file('web/gpu/parks/canyon_country/stone.py','Rock surfaces'),file('game-guide/tools/mesa_sections.py','Game sections'))),
  h('Plan a return',
    'Choose an arrival, a place to leave the kart, a walk and a way back. Keep the edges of the survey visible. Record the time of day, the season and anything the player should only see from a distance.',
    `At ${link('world/courses/linn#explore-study','Rough Ridge')}, the walking route looks back toward the deck. That angle explains how the viaduct wraps the slope. At the wheel the same bend hides the exit.`,
    group(file(ridge+'maps/explore.geojson','Explore observations'),file(ridge+'parkway/linn-cove-viaduct.md','Linn Cove study'))),
  h('Hand off the study',
    'Preserve the survey beside the route choices, alternatives and camera positions. Mark what was observed, measured, estimated or proposed. Have a second reader rebuild a sample and challenge a decision. Only the game can confirm a playable start.',
    group(file('docs/road-trips/research/trip/blue-ridge-run/brief.md','Series brief'),file(ridge+'METHOD.md','Reproduce the measurements'),related('world/archive','Park research archive'))),
  [method,home+'README.md',joshua,county+'README.md',county+'study.json',stairs+'README.md',stairs+'study.json','web/gpu/parks/staircase/verify.py',arizona+'README.md',arizona+'study.json',bend+'README.md',bend+'study.json',island+'README.md','web/gpu/parks/island_time/verify.py',ridge+'README.md',ridge+'METHOD.md',ridge+'deck/README.md',ridge+'deck/sections.csv',
    ridge+'skyline/README.md','docs/road-trips/research/trip/blue-ridge-run/brief.md']),kind:'Index'};
