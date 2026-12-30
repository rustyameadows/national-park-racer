import assert from 'node:assert/strict';
import {stops,otherRaces,routes,areas,mapRefs,tripRefs,courseKey,tripMap,credits,mapCredits,related,tripLinks,national,href as atlasHref} from '../src/atlas.mjs';
import {islandTrip,islandIntro,islandMap,islandLead,islandVisits,islandStudy,islandRefs} from '../src/island.mjs';
import {sierraTrip,sierraIntro,sierraMap,sierraLead,sierraVisits,sierraStudy,sierraRefs} from '../src/sierra.mjs';
import {passageTrip,passageIntro,passageMap,passageLead,passageVisits,passageStudy,passageRefs} from '../src/passage.mjs';
import {mesaTrip,mesaIntro,mesaMap,mesaLead,mesaVisits,mesaStudy,mesaRefs} from '../src/mesa.mjs';
import {staircaseTrip,staircaseIntro,staircaseMap,staircaseLead,staircaseVisits,staircaseStudy,staircaseRefs} from '../src/staircase.mjs';
import {californiaTrip,californiaIntro,californiaMap,californiaLead,californiaVisits,californiaStudy,californiaRefs} from '../src/california.mjs';
import {canyonTrip,canyonIntro,canyonMap,canyonLead,canyonVisits,canyonStudy,canyonRefs} from '../src/canyon.mjs';
import {texasTrip,texasIntro,texasMap,texasLead,texasVisits,texasStudy,texasRefs} from '../src/texas.mjs';
import {courses,passports,terrainGaps,jumpFrame,read,islands,regions,texas,canyon,california,staircase,sierra,passage,mesa} from '../src/game.mjs';
import {locationFor} from '../src/locations.mjs';
import {page,section as h,media,gallery,link,esc,fold,slug,p,tile,tiles,num,icon,parkLine,comparison} from '../src/blocks.mjs';
import {courseMap,mapRegister} from '../src/course-sheets.mjs';
import {guideMap,atlasFor} from '../src/guide-maps.mjs';
import {routeView,plateFolder} from '../src/profile.mjs';
import {file,studyFor,seriesIntro,tripStudy,localStudy,researchRefs} from '../src/field.mjs';
import {fieldGuide,archive,parkAliases,coastAliases,stairAliases,sierraAliases,passageAliases,mesaAliases} from './field-guide.mjs';
import {desertPair} from '../src/park-view.mjs';
import {filmLink,tripFilm} from '../src/course-film.mjs';
import {raceCard,raceFilm,trailStudy,parkComparison,trial,trailRefs} from '../src/quick-race.mjs';
import {lineNotes} from './course-notes.mjs';

// Both native ParkAtlas sources retain the same arrival names as the game.
const itinerarySource='web/gpu/runtime/itineraries.js';
const {stopsFor}=await import('data:text/javascript;base64,'+Buffer.from(read(itinerarySource)).toString('base64'));
const atlasSources=[itinerarySource,'apple/Tools/stage_atlas.mjs','apple/World/ParkAtlas.swift'];
const atlasCodes=['JOTR','VOGS','AMBO','KELS','ARTD'];
const arrivals=Object.fromEntries(atlasCodes.map(code=>[code,stopsFor(code,{})]));
for(const code of atlasCodes)if(atlasFor(code))arrivals[code]=atlasFor(code).stops;
for(const [code,pack] of Object.entries(regions))arrivals[code]=pack.atlas.stops;
const areasKey=code=>'world/areas#'+areas.find(a=>a.explore===code).id;
const territory=(code)=>JSON.parse(read('web/gpu/bundles/'+code+'-region.json')).km2.toFixed(1);
const plans={};
assert.deepEqual(Object.keys(plans).sort(),stops.filter(s=>!s.race&&!s.explore).map(s=>s.id).sort());
const study={
  AMBO:['amboy','Amboy Crater','The timed line starts on Route 66. After the road turns toward the crater, the kart crosses the lava apron and climbs through the west breach to finish on the rim.'],
  KELS:['kelso','Kelso Dunes','The gravel approach reaches the trailhead and gives way to sand. The high shoulder hides the crest on the climb toward the saddle.'],
  ARTD:['artists','Artists Drive','The race follows the one-way main road through the cuts, across the wash and around the hairpin. The turn to the Artists Palette overlook is a side trip in Explore.']
};

const ridgeVisits={
  SHEN:'At Buck Hollow, turn toward the valley and try the local mist. Skyline link and High crest carry on from the race finish toward Thorofare and Skyland. The ranger window is at Buck Hollow.',
  ABBT:'Follow the lake past the lodge, walk the Johnson Farm path under the Parkway or take the descent from Fallingwater. Start separately on Sharp Top to see the lake from above. Return finds at West meadow.',
  LINN:'Pilot Ridge approaches from the north. Start at Below the deck for the lower trail under the viaduct, then switch to the Parkway for the same bend from above. The ranger window is at South approach.',
  SMKY:'Choose one of three areas. Look for the Ownby cabin at Sugarlands, follow the eight crossings of Roaring Fork or start at Grotto Falls on the Trillium Gap trail. The Cades Cove loop reaches John Oliver access and the Cable Mill path. Take finds back to Sugarlands.'
};
function locationList(code){
  const entries=arrivals[code];
  const title=entries.length+' Explore starts';
  if(atlasFor(code)){
    const guides=atlasFor(code).guides;
    const photos=entries.map(a=>[regions[code]?`arrivals/${code}-${a.i}`:`courses/${code.toLowerCase()}-${a.i}`,`${num(a.i+1)}  ${a.name} · ${a.sub}`]);
    const items=entries.map(a=>{
      const guide=guides.find(g=>g.stop===a.i);
      const mode=guide?`Guide · ${(guide.span/1609.344).toFixed(2)} mi`:'Free start';
      return `<li><a data-arrival href="#image-${code.toLowerCase()}-${a.i}" aria-haspopup="dialog">${code==='MOKI'&&a.i===11?parkLine(locationFor('muley-point')):code==='TIOG'&&a.i===12?parkLine(locationFor('tioga-lake')):''}<strong>${num(a.i+1)} &nbsp; ${esc(a.name)} ${icon('expand')}</strong><span>${esc(a.sub)} · ${mode}</span></a></li>`;
    });
    return guideMap(code)+gallery(photos)+`<div class="folds">${fold(title+' · '+guides.length+' guides',`<ul class="arrivals">${items.join('')}</ul>`,false,'starts-'+code.toLowerCase())}</div>`;
  }
  const list=entries.map(({name,sub})=>`<li>${code==='VOGS'&&name==='Muley Point'?parkLine(locationFor('muley-point')):''}<strong>${esc(name)}</strong><span>${esc(sub)}</span></li>`).join('');
  return `<div class="folds">${fold(title,`<ul class="arrivals">${list}</ul>`,false,'starts-'+code.toLowerCase())}</div>`;
}
const contextual=(t,s,showStop=false)=>`<nav class="place-path" aria-label="Itinerary">
  ${link('world/map','Road trips')} ${icon('next')} ${link(t.key,t.name)} ${icon('next')} <span>${showStop?esc(s.name)+' · ':''}Stop ${s.n} of ${t.stops.length}</span>
  </nav>`;
function journey(t){
  const high=t.id==='high-sierra';
  const wa=t.id==='pacific-passage';
  const desert=t.id==='mojave-madness';
  const blue=t.id==='blue-ridge-run',island=t.id==='island-time',bend=t.id==='far-west-texas',az=t.id==='grand-canyon-country',coast=t.id==='california-dreamin',stairs=t.id==='grand-staircase',county=t.id==='canyon-country';
  const raceStops=t.stops.filter(s=>s.race);
  const active=t.stops.filter(s=>s.race || s.explore);
  const summary=high?'At the desk, press M or Select on an 8BitDo Zero 2. Open 08 · High Sierra. Press X to race or Y to explore. Start at Sequoia to race all four in order.':wa?"Press M at the desk, or Select on an 8BitDo Zero 2. Open 05 · Pacific Passage. Choose a stop and press X to race or Y to explore. Start at Diablo Lake for the full trip, including the ferry to the Olympic Peninsula.":county?'Press M at the desk, or Select on an 8BitDo Zero 2. Choose 03 · Canyon Country. Press X to race or Y to explore. Start at Goosenecks State Park to run all four stages in order.':stairs?'At the desk, press M or Select on an 8BitDo Zero 2. Open 04 · The Grand Staircase. Choose a stop and press X to race or Y to explore. Start at Bryce Canyon to play all four in order.':coast?'Press M at the desk, or Select on an 8BitDo Zero 2. Open 02 · California Dreamin’. Choose a park and press X to race or Y to explore. Start at Redwood to run both circuits and both stages in order.':az?'Press M at the desk, or Select on the 8BitDo Zero 2. Open 09 · Grand Canyon Country. X starts a race. Y opens Explore. Start at Walnut Canyon to play all four races in order.':bend?'Press M at the desk, or Select on the 8BitDo Zero 2. Choose 10 · Far West Texas. X starts the race. Y opens Explore. Start at Boquillas Canyon to run the four stages in order.':island?'Press M at the desk, or Select on the Zero 2. Choose 07 · Island Time. X opens a race, Y opens Explore. Begin at ʻAkaka Falls to run the four races in order.':blue?'At the desk press M, or Select on an 8BitDo Zero 2. Open 06 · Blue Ridge Run and choose a stop. X starts the race. Y opens Explore. Start at Skyline Drive to run all four races in order.':t.id==='mojave-madness'?'Press M at the desk, or Select on an 8BitDo Zero 2. Open 01 · Mojave Madness. Press X at Joshua Tree for three laps of Hidden Valley. Choose Next at each finish to continue through Amboy, Kelso and Death Valley.':
    active.length===0?'The game shows the four proposed stops in order. Each pin opens a map preview.':
    `${raceStops.map(s=>s.course.trail).join(' and ')} ${raceStops.length===1?'is the playable race':'are the playable races'} on this route. The other pins show the proposed stops.`;
  const visual=s=>'races/'+s.race.toLowerCase()+'-motion';
  const content=page(t.key,t.name,t.note,
    `<div class="place-path">${link('world/map','Road trips')} ${icon('next')} ${num(t.n)} &nbsp; ${esc(t.region)}</div>`,
    high?sierraIntro(t):wa?passageIntro(t):county?mesaIntro(t):stairs?staircaseIntro(t):coast?californiaIntro(t):az?canyonIntro(t):bend?texasIntro(t):island?islandIntro(t):blue?seriesIntro(t):desert?seriesIntro(t,Object.fromEntries(t.stops.map(s=>[s.explore,s.course.miles+(s.course.stage?' mi · '+s.course.name:' mi × 3 · '+s.course.trail)])),arrivals):'',
    high?sierraMap(t,tripMap(t)):wa?passageMap(t,tripMap(t)):county?mesaMap(t,tripMap(t)):stairs?staircaseMap(t,tripMap(t)):coast?californiaMap(t,tripMap(t)):az?canyonMap(t,tripMap(t)):bend?texasMap(t,tripMap(t)):island?islandMap(t,tripMap(t)):blue||desert?courseMap(t,tripMap(t)):tripMap(t),`<p>${summary}</p>`,
    desert?h('Four races in motion',tripFilm(t,'courses/stages-jotr-01-middle-hud',t.name+' · 12 seconds at 4K60'),
      'Choose a stop to jump to its race. Pause and select View on map to find the bend on the course.'):island?h('Four races in motion',
      tripFilm(t,'island/stages-akak-05-middle-hud',t.name+' · 10 seconds at 4K60'),
      `The Watch camera follows Maple through the field. The clip records 60 steps a second. See ${link('graphics/quality#island-time-at-4k','timings for one and two players')}.`):blue?h('Four races in motion',
      tripFilm(t,'ridge/stages-shen-02-middle-hud',t.name+' · 10 seconds at 4K60'),
      `The Watch camera follows Maple in a field of twelve. The recording uses a 60 fps timeline. See ${link('graphics/quality#blue-ridge-at-4k','4K timings')} for solo, split screen and guided drives.`):'',
    high?sierraTrip(t):wa?passageTrip(t):county?mesaTrip(t):stairs?staircaseTrip(t):coast?californiaTrip(t):az?canyonTrip(t):bend?texasTrip(t):island?islandTrip():blue?tripStudy():active.length?h('On the road',tiles(active.map(s=>tile(s.key,visual(s),s.course?.trail??s.name,`Stop ${s.n} · ${s.label}`,s.location)))):'',
    t.id==='mojave-madness'?h('From granite to the painted hills',
      'Only the races count toward your time. Start at a later stop for a shorter trip. In solo play, Explore here opens the local map after a race.',
      gallery([['menus/jotr-record','Hidden Valley · Next opens The Crater'],['menus/ambo-arrival','Mojave Trails National Monument · The second starting line']]),
      media('menus/artd-split-record','Artists Drive · Separate totals for both drivers after four races'),
      `<div class="world-links">${file('docs/road-trips/research/trip/'+t.id+'/brief.md','Route decisions')}${related('world/field-guide','How we research a place')}</div>`):'',
    h('The itinerary in the game',media('menus/trip-'+num(t.n),t.name+' · Stop order on the regional map')),
    mapCredits(t),[...tripRefs,...(desert||blue?[mapRegister]:[]),...(t.id==='mojave-madness'?['apple/Platform/Dashboard.swift','apple/Platform/RaceOverlay.swift','apple/Platform/Overlay.swift']:[]),...(blue||island||bend||az||coast||stairs||high||wa||county?[...(high?sierraRefs():wa?passageRefs():county?mesaRefs():stairs?staircaseRefs():coast?californiaRefs():az?canyonRefs():bend?texasRefs():blue?researchRefs():islandRefs()),'apple/Platform/Dashboard.swift','apple/Platform/RaceOverlay.swift','apple/Platform/Overlay.swift']:[])]);
  return {...content,kind:'Trip',nav:t.name,trip:t.id,alias:high||county||stairs||wa?[...(high?sierraAliases:wa?passageAliases:county?mesaAliases:stairAliases),[t.region,...t.parks].join(' · ')]:[t.region,...t.parks,...(coast?coastAliases:[])].join(' · '),searchPlace:t.location};
}
function place(s,t){
  const content=page(s.key,s.name,plans[s.id],contextual(t,s),
    h('Itinerary preview',
      `${esc(s.name)} appears as stop ${s.n} on the ${link(t.key,t.name)} map. The pin shows its position in the proposed cup. It has no playable race or Explore start.`,
      tripMap(t,s.n-1)),credits,tripRefs);
  return {...content,location:s.location,kind:'Preview',trip:t.id,stop:s.n};
}
// Camera on the racing line, distinct from the wide Explore views.
const ridgeRaces={
  JOTR:['courses/stages-jotr-01-middle-hud','The field climbs out between the boulders at Hidden Valley'],
  AMBO:['courses/stages-ambo-04-middle-hud','Amboy Crater fills the skyline beyond the basalt'],
  KELS:['courses/stages-kels-06-middle-hud','Working up the high shoulder toward the saddle'],
  ARTD:['courses/stages-artd-08-middle-hud','The walls close in at Knife Cut'],
  SEQU:['sierra/stages-sequ-01-middle-hud','Under the trees on the Generals Highway'],
  KICA:['sierra/stages-kica-03-middle-hud','Kings Canyon · Down the South Fork'],
  YOSE:['sierra/stages-yose-05-middle-hud','Cook’s Meadow · Across the grass'],
  TIOG:['sierra/stages-tiog-04-middle-hud','Tuolumne Meadows · Tioga Road'],
  DIAB:["passage/stages-diab-01-middle-hud","The shelf above Diablo Dam"],
  DECP:["passage/stages-decp-07-middle-hud","Whidbey Island · The approach to West Beach"],
  EBEY:["passage/stages-ebey-04-middle-hud","The turn below the bluff"],
  OLYM:["passage/stages-olym-01-middle-hud","Hall of Mosses · First bend in the woods"],
  GOOS:['mesa/stages-goos-01-middle-hud','Utah 316 · Running with the pack before the elbow'],
  VALL:['mesa/stages-vall-01-middle-hud','The first bend below Castle Butte'],
  MOKI:['mesa/stages-moki-08-middle-hud','Utah 261 · The lower road comes back into view'],
  NABR:['mesa/stages-nabr-02-middle-hud','Bridge View Drive · Passing the turn for Sipapu'],
  BRCA:['staircase/stages-brca-01-middle-hud','Navajo Loop · The first descent from Sunset Point.'],
  HOGB:['staircase/stages-hogb-08-middle-hud','Scenic Byway 12 · The high road between two drops.'],
  LCYN:['staircase/stages-lcyn-02-middle-hud','Burr Trail Road · Entering the shade.'],
  BURR:['staircase/stages-burr-06-middle-hud','Waterpocket Fold · Braking for the first return.'],
  REDW:['california/stages-redw-01-middle-hud','Lady Bird Johnson Grove · A line of lamps between the trees.'],
  MEND:['california/stages-mend-02-middle-hud','Heeser Drive · On the way to the western bluff.'],
  PSUR:['california/stages-psur-06-middle-hud','Highway 1 · The long descent toward Little Sur River.'],
  LEOC:['california/stages-leoc-10-middle-hud','Leo Carrillo · The approach to the beach.'],
  WACA:['canyon/stages-waca-01-middle-hud','Walnut Canyon · The field heads into the forest.'],
  SUCR:['canyon/stages-sucr-04-middle-hud','Lava Flow Trail · The downhill lamps.'],
  WUPA:['canyon/stages-wupa-06-middle-hud','Wupatki · Climbing through the red cut near Doney.'],
  GRCA:['canyon/stages-grca-07-middle-hud','Grandview Point · The last bend on the spur.'],
  BOQU:['texas/stages-boqu-01-middle-hud','Boquillas Canyon · The pack on the opening straight.'],
  CHIS:['texas/stages-chis-05-middle-hud','Chisos Basin · Near the crest at Panther Pass.'],
  ROSS:['texas/stages-ross-04-middle-hud','Ross Maxwell Scenic Drive · The double back below Sotol.'],
  ELEN:['texas/stages-elen-03-middle-hud','Santa Elena Canyon · Below the wall on the floodplain.'],
  AKAK:['island/stages-akak-05-middle-hud','ʻAkaka Falls · The clearing beyond Kahūnā.'],
  HILO:['island/stages-hilo-03-middle-hud','Hilo Bay · The seawall and the red bridge.'],
  HAVO:['island/stages-havo-05-middle-hud','Crater Rim Drive · Passing Kīlauea Iki.'],
  COCR:['island/stages-cocr-03-middle-hud','Hōlei Pali · The lower bends below the pack.'],
  SHEN:['ridge/stages-shen-02-middle-hud','Skyline Drive · Leaving Marys Rock Tunnel.'],
  ABBT:['ridge/stages-abbt-02-middle-hud','Abbott Lake · The lodge turn on the first lap.'],
  LINN:['ridge/stages-linn-04-entry','Linn Cove · Entering the viaduct above the trail.'],
  GRSM:['ridge/stages-grsm-01-middle-hud','Fighting Creek · The first row of pickups under the trees.']
};
const jumpSources=['apple/World/FreestyleChallenges.swift','apple/Parkbound/RoamVerification.swift'];
const jumpFor=code=>code==='JOTR'?passports.find(p=>p.code===code).goals.find(g=>g.id==='gap'):terrainGaps.get(code);
function freeRoam(code){
  const {name}=passports.find(p=>p.code===code);
  const jump=jumpFor(code);
  const image=code==='JOTR'?'freestyle/02-skull-rock-gap':'roam/'+code.toLowerCase()+'-'+jumpFrame(code);
  const target='progression/freestyle#'+slug(name)+'-'+jump.id;
  const approach=code==='JOTR'?'Start a Free drive at Skull Rock.':'Choose the last stamp in Activities → Freestyle and pin the run-up. Confirm on the map to face the jump.';
  return fold('Freestyle · '+jump.title,
    media(image,jump.title+' · '+jump.hint)+p(approach+' '+esc(jump.detail))+
    related(target,'Find '+jump.title+' in the passport'),false,'free-roam');
}

function racePage(c,s,t){
  const {code,region,trail,name,stage,miles}=c,short=code.toLowerCase();
  const location=locationFor(code);
  const title=stage?name:trail;
  const heading=stage?trail:name;
  const district=s?.explore;
  const filmFolder=plateFolder(code);
  const weather=['island','texas','canyon'].includes(filmFolder)?'courses':filmFolder;
  const high=sierra[district]||code==='YOSE';
  const wa=passage[district]||code==='OLYM';
  const mountain=regions[district],island=islands[district],bend=texas[district],az=canyon[district],coast=california[district],stairs=staircase[district],county=mesa[district];
  const lead=high?sierraLead[code]:wa?passageLead[code]:county?mesaLead[code]:stairs?staircaseLead[code]:coast?californiaLead[code]:az?canyonLead[code]:bend?texasLead[code]:island?islandLead[code]:mountain?({
    ABBT:'Race clockwise from the west meadow. Brake before the lodge, straighten out for the arched bridge and hold the line across the dam. The last crossing leads back onto the boardwalk.',
    GRSM:'The Fighting Creek lap climbs under the canopy. The turn near the cabin brings the pack back toward the creek. Three laps close the trip in Tennessee.'
  }[code]??studyFor(s.id).focus):stage?study[code][2]:lineNotes[code];
  const refs=['apple/Platform/Dashboard.swift','apple/World/RaceRoute.swift','apple/Parkbound/Conditions.swift','apple/Tools/stage_routes.py',...tripRefs];
  if(filmFolder==='courses')refs.push(mapRegister,'game-guide/measurements/course-frames.json','game-guide/tools/course_layers.py');
  if(!s)refs.push(...trailRefs(code));
  if(t?.id==='mojave-madness'){
    refs.push('game-guide/measurements/course-films.json',...(code==='JOTR'?
      ['geography/fieldwork/joshua-tree/skull-rock/views.csv','game-guide/measurements/sources.json']:
      ['geography/fieldwork/mojave/photo-register.csv','game-guide/measurements/course-photos.json']));
  }
  if(s&&(island||az||bend||t.id==='blue-ridge-run'))refs.push('game-guide/measurements/course-archive.json');
  if(!mountain && high)refs.push(...sierraRefs(s.id));
  if(!mountain && wa)refs.push(...passageRefs(s.id));
  if(mountain)refs.push(...(high?sierraRefs(s.id):wa?passageRefs(s.id):county?mesaRefs(s.id):stairs?staircaseRefs(s.id):coast?californiaRefs(s.id):az?canyonRefs(s.id):bend?texasRefs(s.id):island?islandRefs(s.id):[...researchRefs(s.id),'web/gpu/parks/blue_ridge/README.md']),'web/gpu/bundles/'+district+'-ridge.json','apple/World/RidgeGround.swift','apple/Platform/FieldbookPhoto.swift');
  if(!mountain||code==='BRCA'||code==='REDW'||code==='GRSM'||code==='SUCR')refs.push('web/gpu/bundles/'+code+'.json');
  if(mountain && code!=='BRCA' && code!=='REDW' && code!=='GRSM' && code!=='SUCR')refs.push('apple/Tools/stage_ridge.py');
  else if(stage)refs.push('web/gpu/parks/mojave/lenses.json','geography/fieldwork/mojave/'+study[code][0]+'/README.md','web/gpu/bundles/'+code+'-region.json');
  else if(code==='JOTR')refs.push('geography/README.md','geography/line.csv','geography/dem/hidden.json','geography/terrain.py','elevation.dat');
  else if(code==='BRCA')refs.push('bryce/README.md','bryce/route.gd');
  else refs.push('geography/tour/charts/'+code+'-line.csv','geography/tour/terrain/'+code+'/info.json');
  if(!mountain && arrivals[code])refs.push(...atlasSources);
  const stageContent=stage&&!mountain?h('The field study',
    `This survey records the early ${esc(study[code][1])} proposal. The map above follows the timed ${miles}-mile stage as it plays today.`,
    media('/surveys/'+study[code][0]+'/fieldmap.webp',study[code][1]+' · Original route study and Explore boundary')):'';
  const exploreInfo={
    JOTR:'From Hidden Valley the park roads reach Skull Rock, the campgrounds, Keys View and the Cholla Cactus Garden.',
    OLYM:'The Hall of Mosses walking loop and ranger station are open in the Hoh Rain Forest.'
  };
  const extra=high?sierraVisits[code]:wa?passageVisits[code]:county?mesaVisits[district]:stairs?staircaseVisits[district]:coast?californiaVisits[district]:az?canyonVisits[district]:bend?texasVisits[district]:island?islandVisits[district]:mountain?ridgeVisits[district]:stage?`The ${territory(code)} km² Explore area has ${arrivals[code].length} starting points. ${code==='ARTD'?'Select Artists Palette for the end of the parking spur.':code==='KELS'?'Start at High Crest to look back across the saddle.':'North Rim looks down on the two pale patches on the crater floor.'}`:exploreInfo[code];
  if(extra)refs.push(...jumpSources);
  const body=page(courseKey(code),title,lead,
    s?contextual(t,s,s.name!==title):`<div class="place-path">${link('world/courses#standalone-courses','Standalone courses')} ${icon('next')} Quick Race</div>`,
    !s?raceFilm(c):gallery([ridgeRaces[code]??['races/'+short+'-motion',heading+' · '+title+' · '+region]],'race-hero',location,filmLink(t,code)),
    h(stage?'Start to finish':'One lap',
      `${stage?'Point-to-point stage':'Three-lap circuit'} · ${miles} mi${stage?'':' per lap'} · Local weather — ${esc(c.forecast.toLowerCase())}.`,
      routeView(c),
      fold('Weather on the grid · '+c.forecast,
        comparison(c.trail,weather+'/'+short+'-grid',weather+'/'+short+'-grid-local',c.forecast,'Fair'),
        false,'grid-weather'),
      code==='JOTR'?related('world/real-places#from-a-trail-to-a-circuit','See both shortcuts on the original aerial'):'',
      code==='BRCA'?'The lap runs clockwise. The paths to Two Bridges and Queen’s Garden branch off the race route.':''),
    !s?parkComparison(c)+trailStudy(c):t.id==='mojave-madness'?desertPair(code)+stageContent:'',
    extra?h('Beyond the race',extra,
      mountain?locationList(district):code==='JOTR'?gallery([['places/jotr-drive','Hidden Valley · Free drive'],['places/jumb-drive','Jumbo Rocks · Campground approach']]):
        code==='YOSE'?media('flight/yose-ground','Cook’s Meadow · Along the boardwalk'):
        code==='OLYM'?media('flight/olym-ground','Hall of Mosses · The ranger station'):
        code==='AMBO'?gallery([['menus/amboy-crater-region','Amboy Crater · Explore terrain'],['menus/amboy-crater-stage','The Crater · The stage in the terrain viewer']]):
      '',
      !mountain&&arrivals[code]?locationList(code):'',freeRoam(district??code),
      related(areasKey(district??code),'Open the Explore area')):'',
    s&&t.id==='mojave-madness'?`<div class="world-links">${file('docs/road-trips/research/'+s.id+'/brief.md','Route decisions')}${related('world/field-guide','How we research a place')}</div>`:'',
    mountain?h('In the terrain viewer',gallery([
      ['menus/'+s.id+'-stage',s.name+' · Local route in the trip menu'],
      ['menus/'+s.id+'-region',s.name+' · Surrounding terrain']
    ])):'',
    high?sierraStudy(code):wa?passageStudy(code):county?mesaStudy(code):stairs?staircaseStudy(code):coast?californiaStudy(code):az?canyonStudy(code):bend?texasStudy(code):island?islandStudy(code):mountain?localStudy(s.id):'',
    s?h(t.name,tripLinks(t),related(t.key,'Open the itinerary')):h('Quick Race',`Choose ${esc(name)} on the Quick Race map for three laps of ${esc(trail)}. ${esc(trial(code))}`,related('world/courses#standalone-courses','All standalone courses')),
    `<div class="world-links">${related('world/courses','All courses')}${related('racing/rules#'+short,'Race rules & setup')}<a class="forward" href="/world/archive/?find=${code}#lookup">Park research ${icon('next')}</a></div>`,refs);
  // Prefer the dedicated section when a landmark has its own heading.
  const aliases=coast||stairs||high||wa||county?parkAliases(code).filter(a=>!body.html.includes('data-search="'+esc(a)+'"')):[];
  return {...body,location,kind:stage?'Stage':'Circuit',alias:[...new Set([name,trail,s?.name,code,...aliases])].filter(Boolean),nav:s?.name??c.trail,stop:s?.n,trip:t?.id};
}

const courseList=page('world/courses','Race courses',
  `Quick Race opens ${courses.filter(c=>!c.stage).length} circuits and ${courses.filter(c=>c.stage).length} point-to-point stages. ${otherRaces.length} of these races have their own pins outside the ten road trips.`,
  national('courses'),
  h('Standalone courses',tiles(otherRaces.map(c=>tile(courseKey(c.code),raceCard(c.code),c.trail,
    `Three laps · ${c.miles} mi per lap`,locationFor(c.code))))),
  ...[false,true].map(stage=>h(stage?'Point-to-point stages':'Road trip circuits',
    tiles(courses.filter(c=>c.stage===stage&&!otherRaces.includes(c)).map(c=>tile(courseKey(c.code),'races/'+c.code.toLowerCase()+'-motion',stage?c.name:c.trail,
      `${stage?c.trail:c.name} · ${c.miles} mi${stage?'':' per lap'}`,locationFor(c.code)))))),
  h('Starting a race',`Choose ${link('racing/rules','Race, Watch or Time trial')} at the desk. Each course page follows the driving line from the grid, with the height at each turn.`,
    media('menus/quick-race','Quick Race · Every playable course on the national map')),credits,
  [...mapRefs,'apple/Platform/Dashboard.swift']);
const areaDescriptions={
  ...Object.fromEntries(areas.filter(a=>sierra[a.explore]).map(a=>[a.id,sierraVisits[a.explore]])),
  ...Object.fromEntries(areas.filter(a=>passage[a.explore]).map(a=>[a.id,passageVisits[a.explore]])),
  ...Object.fromEntries(areas.filter(a=>mesa[a.explore]).map(a=>[a.id,mesaVisits[a.explore]])),
  ...Object.fromEntries(areas.filter(a=>staircase[a.explore]).map(a=>[a.id,staircaseVisits[a.explore]])),
  redwood:californiaVisits.BALD,'mendocino-headlands':californiaVisits.MEND,
  'point-sur':californiaVisits.PSUR,'leo-carrillo':californiaVisits.LEOC,
  'walnut-canyon':canyonVisits.WACA,'sunset-crater':canyonVisits.BONI,
  wupatki:canyonVisits.WUPA,'grand-canyon-south-rim':canyonVisits.GRCA,
  'skyline-drive':ridgeVisits.SHEN,'peaks-of-otter':ridgeVisits.ABBT,
  'linn-cove-viaduct':ridgeVisits.LINN,'great-smoky-mountains':ridgeVisits.SMKY,
  'joshua-tree':'Hidden Valley, Skull Rock and Jumbo Rocks share a park map with the entrance roads, overlooks and campground arrivals.',
  'southern-utah':'Valley of the Gods and Moki Dugway are separate starts in one area. Ten guided drives connect the towers, road cuts and overlooks of Cedar Mesa. The spur to Muley Point reaches Glen Canyon National Recreation Area.',
  yosemite:'Cook’s Meadow is a playable valley loop with a ranger station and boardwalks beneath the granite walls.',
  olympic:'The playable trail follows the Hall of Mosses in the Hoh Rain Forest. Its ranger station anchors the Lost & Found cases.',
  yellowstone:'The proposed tour follows wildlife, steam and changing light. Mud Volcano Trail is already playable as a race.',
  'hawaii-volcanoes':islandVisits.HAVO,'chain-of-craters':islandVisits.COCR,
  'akaka-falls':islandVisits.AKAK,'hilo-bay':islandVisits.HILO,
  'big-bend':texasVisits.CHIS,'boquillas-canyon':texasVisits.BOQU,
  'ross-maxwell':texasVisits.ROSS,'santa-elena-canyon':texasVisits.ELEN,
  'amboy-crater':'Drive from Route 66 into the village, walk the basalt narrows or start above the breached cinder cone.',
  'kelso-dunes':'Leave the gravel at the trailhead, cross the ripple field and follow the saddle to the high crest.',
  'artists-drive':'From the south junction the road climbs above the fan. A separate spur reaches the Artists Palette overlook.'
};
const areaImages={...Object.fromEntries(Object.keys(regions).map(k=>[k,'parks/'+k])),JOTR:'places/skul-drive',VOGS:'utah/01-view',OLYM:'flight/olym-air',YOSE:'flight/yose-air',AMBO:'field/ambo',KELS:'field/kels',ARTD:'field/artd'};
const areaRows=items=>`<div class="area-rows">${items.map(({id,name,explore:code,n,location})=>{
  const stop=stops.find(s=>s.explore===code && code);
  const links=code==='VOGS'?[['world/areas#cedar-mesa','Ten drives'],['world/courses/vall','Valley of the Gods'],['world/courses/moki','Moki Dugway']]:
    sierra[code]||code==='YOSE'?[[stop.key,stop.course.trail],['world/trips/high-sierra','High Sierra']]:
    passage[code]||code==='OLYM'?[[stop.key,stop.course.trail],['world/trips/pacific-passage',"Pacific Passage"]]:
    mesa[code]?[[stop.key,stop.course.trail],['world/trips/canyon-country','Canyon Country']]:
    staircase[code]?[[stop.key,stop.course.trail],['world/trips/grand-staircase','The Grand Staircase']]:
    california[code]?[[stop.key,stop.course.trail],['world/trips/california-dreamin','California Dreamin’']]:
    canyon[code]?[[stop.key,stop.course.trail],['world/trips/grand-canyon-country','Grand Canyon Country']]:
    texas[code]?[[stop.key,stop.name],['world/trips/far-west-texas','Far West Texas']]:
    stop?[[stop.key,stop.course.trail]]:id==='yellowstone'?[[courseKey('YELL'),'Mud Volcano Trail']]:[['world/trips/island-time','Island Time']];
  if(code)links.push([(stop?.key??'world/areas')+'#free-roam',jumpFor(code).title]);
  return `<div class="area-row" id="${id}" data-search="${esc(name)}" data-location="${esc(location)}">
    ${code?`<a href="${atlasHref(links[0][0])}"><img loading="lazy" src="/images/${areaImages[code]}.webp" width="3840" height="2160" alt="${esc(name)} · Explore"></a>`:''}
    <div><small class="park-line">${esc(location)}</small><h3>${num(n)} &nbsp; ${esc(name)}</h3>
    <p>${areaDescriptions[id]}</p><div class="world-links">${links.map(([key,label])=>related(key,label)).join('')}</div></div>
  </div>`;
}).join('')}</div>`;
const areaList=page('world/areas','Explore areas',
  `${areas.filter(a=>a.explore).length} places open in Explore. Sunset Crater and Wupatki share Loop Road. The four Canyon Country stops share one landscape from the San Juan River to Natural Bridges. Four entries cover Big Bend. Yellowstone has a race and a map pin.`,
  national('areas'),h('Playable areas',areaRows(areas.filter(a=>a.explore))),
  h('Cedar Mesa',`The Southern Utah atlas covers ${territory('VOGS')} km². Ten guided drives follow the valley loop, the Dugway and Muley Point Road. The four entrances on ${link('world/trips/canyon-country','Canyon Country')} have their own guides, photographs and stamps.`,
    gallery([['utah/00-atlas','Southern Utah · The roads and overlooks'],['utah/03-view','Castle Butte · The bend beneath the tower'],['utah/01-view','Valley of the Gods · The road on the valley floor'],['flight/vogs-air','Southern Utah · From the free camera'],['utah/00-hud','Moki Dugway · Starting a free drive'],['utah/08-view','Moki Ascent · Looking back over the bends']]),locationList('VOGS'),
    freeRoam('VOGS'),
    related('world/real-places#moki-dugway','Compare Moki Dugway with the photograph'),
    `<a class="forward" href="/world/archive/?find=VOGS#lookup">Park research ${icon('next')}</a>`),
  h('On the map',areaRows(areas.filter(a=>!a.explore))),
  media('menus/explore-areas','Explore · The areas on the national map'),
  related('explore/free-roam','Free roam & scenic drives'),credits,[...tripRefs,...atlasSources,...jumpSources,'geography/fieldwork/cedar-mesa/README.md','web/gpu/bundles/VOGS-region.json']);
export const atlasPages=[
  {...courseList,kind:'Index'},{...areaList,kind:'Index'},fieldGuide,archive,
  ...routes.flatMap(t=>[journey(t),...t.stops.map(s=>s.course?racePage(s.course,s,t):place(s,t))]),
  ...otherRaces.map(c=>racePage(c))
];
