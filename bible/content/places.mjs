import assert from 'node:assert/strict';
import {stops,otherRaces,routes,areas,mapRefs,tripRefs,courseKey,tripMap,credits,related,tripLinks,national} from '../src/atlas.mjs';
import {courses,read} from '../src/game.mjs';
import {page,section as h,media,gallery,link,esc,fold,tile,tiles,num,icon} from '../src/blocks.mjs';
import {routeView} from '../src/profile.mjs';
import {studyFor,seriesIntro,tripStudy,localStudy,researchRefs} from '../src/field.mjs';
import {fieldGuide,archive} from './field-guide.mjs';
import {lineNotes} from './course-notes.mjs';

// Read the same stop table as apple/Tools/stage_atlas.mjs. Only the five
// regions with a native ParkAtlas get the regional arrival list.
const itinerarySource='web/gpu/runtime/itineraries.js';
const {stopsFor}=await import('data:text/javascript;base64,'+Buffer.from(read(itinerarySource)).toString('base64'));
const atlasSources=[itinerarySource,'apple/Tools/stage_atlas.mjs','apple/World/ParkAtlas.swift'];
const atlasCodes=['JOTR','VOGS','AMBO','KELS','ARTD'];
const arrivals=Object.fromEntries(atlasCodes.map(code=>[code,stopsFor(code,{})]));
const areasKey=code=>'world/areas#'+areas.find(a=>a.explore===code).id;
const territory=(code)=>JSON.parse(read('web/gpu/bundles/'+code+'-region.json')).km2.toFixed(1);
const plans={
  'mendocino-headlands':'The first open stretch of coast follows the deep shade of Lady Bird Johnson Grove. The headlands introduce the ocean before the road reaches the cliffs at Big Sur.',
  'point-sur':'Point Sur’s lighthouse marks the high point of the coastal drive. The proposed race follows the cliff above the ocean, between the headlands and the beaches of Malibu.',
  'leo-carrillo':'The trip ends at the beach in Malibu. Bright sand and open water at Leo Carrillo would bookend a drive that began in fog under the redwoods.',
  goosenecks:'The proposed opening looks down on the bends of the San Juan River. The road trip then heads toward the red dirt road below Cedar Mesa.',
  'natural-bridges':'Natural Bridges is the proposed finish beyond the climb up Moki Dugway. The approach crosses the top of Cedar Mesa after two stops below the rim.',
  hogback:'The route leaves the hoodoos at Bryce for the exposed crest of Scenic Byway 12. The proposed crossing puts open space on both sides of the road.',
  'long-canyon':'An entire race would run between the sandstone walls on Burr Trail. The road opens back out before the descent through the Waterpocket Fold.',
  'burr-trail-switchbacks':'The proposed finish descends through the Waterpocket Fold. From an upper switchback the player could see the leaders several turns below.',
  'diablo-lake':'Pacific Passage opens on mountain water in the North Cascades. Diablo Lake sets up the change to saltwater at the next crossing.',
  'deception-pass':'The bridge carries the proposed race over saltwater onto Whidbey Island. The route then trades the narrow crossing for open fields.',
  'ebeys-landing':'The fields of Whidbey Island lead into a proposed ferry interlude. The karts would park on deck for the crossing to Port Townsend before the Olympic race.',
  'skyline-drive':studyFor('skyline-drive').focus,
  'peaks-of-otter':studyFor('peaks-of-otter').focus,
  'linn-cove-viaduct':studyFor('linn-cove-viaduct').focus,
  'akaka-falls':'Island Time begins in the spray of a waterfall under a wet green canopy. The proposed route comes down to Hilo Bay before climbing toward the volcano.',
  'hilo-bay':'The waterfront is the low point between the rainforest and the volcanic climb. All four stops on this trip are on Hawaiʻi Island.',
  'hawaii-volcanoes':'The proposed third race climbs from Hilo into volcanic terrain. The rainforest and black lava fields would share an Explore area with the following descent.',
  'chain-of-craters':'A long descent through lava fields would take the final race toward the Pacific. The proposed Explore area links this road to Hawaiʻi Volcanoes.',
  sequoia:'The opening race would stay close to the bases of giant sequoias. The route then moves out from beneath the trees into Kings Canyon.',
  'kings-canyon':'A descent into the canyon separates the giant trees at Sequoia from the granite walls of Yosemite Valley. It is the second of the four proposed races.',
  'tioga-pass':'The final stage of the itinerary leaves Yosemite Valley for the open high country. Tioga Pass is the proposed finish above the valley.',
  'walnut-canyon':'The opening in pine forest sets up the change to the black lava at Sunset Crater. The first two stops sit close together on the Arizona map.',
  wupatki:'The proposed road follows the grasslands with views toward the Painted Desert. The race stays on the road past Wupatki to leave ancestral sites undisturbed.',
  'grand-canyon-south-rim':'The proposed finale keeps the canyon hidden behind pines. On the last bend the trees fall away and the South Rim fills the view.',
  'boquillas-canyon':'The West Texas itinerary begins beside the Rio Grande at first light. The climb to the Chisos follows the opening race at Boquillas Canyon.',
  'chisos-basin':'The road climbs from the river into the mountains. Chisos Basin also anchors the proposed Big Bend Explore area, with a return to the lower desert after dark.',
  'ross-maxwell':'The proposed race crosses open desert. At Sotol Vista, the gap in the distant cliffs would show the player where the following race ends.',
  'santa-elena-canyon':'The trip finishes at sunset in the gap first visible from Sotol Vista. The Big Bend proposal would let the player stay after the finish and drive by starlight.'
};
assert.deepEqual(Object.keys(plans).sort(),stops.filter(s=>!s.race&&!s.explore).map(s=>s.id).sort());
const extras={
  YELL:'The Yellowstone Country idea connects this park with Grand Teton. The proposed Explore area would follow wildlife and steam across the geothermal landscape.',
  ROMO:'The Rocky Mountain High proposal continues into the Colorado high country from Bear Lake.',
  WHSA:'The Land of Enchantment proposal builds a southern New Mexico trip around the dunes.',
  ACAD:'The New England Autumn proposal links this stretch of Maine coast with the fall colors inland.',
  MORA:'The trip notes place Mount Rainier on a second Washington route or as an alternate stop on Pacific Passage.',
  LAVO:'A future volcanic route pairs Lassen with Crater Lake in the Cascades.'
};
const study={
  AMBO:['amboy','Amboy Crater','The timed line starts on Route 66. After the road turns toward the crater, the kart crosses the lava apron and climbs through the west breach to finish on the rim.'],
  KELS:['kelso','Kelso Dunes','The gravel approach reaches the trailhead and gives way to sand. The high shoulder hides the crest on the climb toward the saddle.'],
  ARTD:['artists','Artists Drive','The race follows the one-way main road through the cuts, across the wash and around the hairpin. The turn to the Artists Palette overlook is a side trip in Explore.']
};

function locationList(code){
  const entries=arrivals[code];
  const title=entries.length+' Explore starts';
  const list=entries.map(({name,sub})=>`<li><strong>${esc(name)}</strong><span>${esc(sub)}</span></li>`).join('');
  return `<div class="folds">${fold(title,`<ul class="arrivals">${list}</ul>`,false,'starts-'+code.toLowerCase())}</div>`;
}
const contextual=(t,s)=>`<nav class="place-path" aria-label="Itinerary">
  ${link('world/map','Road trips')} ${icon('next')} ${link(t.key,t.name)} ${icon('next')} <span>Stop ${s.n} of ${t.stops.length}</span>
  </nav>`;
function journey(t){
  const blue=t.id==='blue-ridge-run';
  const raceStops=t.stops.filter(s=>s.race);
  const active=t.stops.filter(s=>s.race || s.explore);
  const summary=active.length===4?'All four stops open both a race and an Explore drive. The four races launch separately.':
    active.length===0?'The game shows the four proposed stops in order. Each pin opens a map preview.':
    raceStops.length===0?'Valley of the Gods and Moki Dugway open the same Southern Utah Explore area from two different starts. All four races are proposals.':
    `${raceStops.map(s=>s.course.trail).join(' and ')} ${raceStops.length===1?'is the playable race':'are the playable races'} on this route. The other pins show the proposed stops.`;
  const visual=s=>s.course?'races/'+s.race.toLowerCase()+'-motion':s.id==='moki-dugway'?'field/moki':'utah/03-view';
  const content=page(t.key,t.name,t.note,
    `<div class="place-path">${link('world/map','Road trips')} ${icon('next')} ${num(t.n)} &nbsp; ${esc(t.region)}</div>`,
    blue?seriesIntro(t):'',
    tripMap(t),`<p>${summary}</p>`,
    blue?tripStudy():active.length?h('On the road',tiles(active.map(s=>tile(s.key,visual(s),s.course?.trail??s.name,`Stop ${s.n} · ${s.label}`)))):'',
    h('The itinerary in the game',media('menus/trip-'+num(t.n),t.name+' · Stop order on the regional map')),
    credits,[...tripRefs,...(blue?researchRefs():[])]);
  return {...content,kind:'Trip',nav:t.name,trip:t.id};
}
function place(s,t){
  const view=s.explore==='VOGS';
  const valley=s.id==='valley-of-the-gods';
  const lead=view?(valley?'The road crosses 26.3 km of red dirt below Cedar Mesa. The same cliffs come back into view from above at the next stop, Moki Dugway.':
    'The 4.35 km gravel climb folds back on itself on the face of Cedar Mesa. From the bends near the rim you can pick out the lower road.'):plans[s.id];
  const images=valley?
    [['utah/03-view','Castle Butte · The bend beneath the tower'],['utah/01-view','Valley of the Gods · The road on the valley floor'],['flight/vogs-air','Southern Utah · From the free camera']]:
    [['field/moki','Moki Dugway · The shelves of UT 261'],['utah/00-hud','Moki Dugway · Starting a free drive'],['utah/08-view','Moki Ascent · Looking back over the bends']];
  const relatedArea=['chisos-basin','boquillas-canyon','ross-maxwell','santa-elena-canyon'].includes(s.id)?'big-bend':
    ['chain-of-craters','hawaii-volcanoes'].includes(s.id)?'hawaii-volcanoes':null;
  const content=page(s.key,s.name,lead,contextual(t,s),
    studyFor(s.id)?localStudy(s.id):view?gallery(images):'',
    h(view?'Explore in Southern Utah':'Itinerary preview',
      view?`This stop opens ${link(areasKey('VOGS'),'Southern Utah')} in Explore. The proposed race remains a pin on the road trip map.`:
        `${esc(s.name)} appears as stop ${s.n} on the ${link(t.key,t.name)} map. The pin shows its position in the proposed cup. It has no playable race or Explore start.`,
      tripMap(t,s.n-1)),
    view?h('Cedar Mesa',`The atlas covers ${territory('VOGS')} km², with ten guided drives. The valley road and the paved return form one continuous loop.`,
      media('utah/00-atlas','Southern Utah · The playable roads and overlooks'),locationList('VOGS'),
      related('world/real-places#moki-dugway','Compare Moki Dugway with the photograph'),
      `<a class="forward" href="/world/archive/?find=VOGS#lookup">Park research ${icon('next')}</a>`):'',
    relatedArea?related('world/areas#'+relatedArea,'Explore area proposal'):'',
    credits,[...tripRefs,...(studyFor(s.id)?researchRefs(s.id):[]),...(view?[...atlasSources,'geography/fieldwork/cedar-mesa/README.md','web/gpu/bundles/VOGS-region.json']:[])]);
  return {...content,kind:view?'Explore':'Preview',trip:t.id,stop:s.n};
}
function racePage(c,s,t){
  const {code,region,trail,name,stage,miles}=c,short=code.toLowerCase();
  const title=stage?name:trail;
  const heading=stage?trail:name;
  const lead=stage?study[code][2]:lineNotes[code];
  const refs=['apple/Platform/Dashboard.swift','apple/World/RaceRoute.swift','apple/Parkbound/Conditions.swift','apple/Tools/stage_routes.py','web/gpu/bundles/'+code+'.json',...tripRefs];
  if(stage)refs.push('web/gpu/parks/mojave/lenses.json','geography/fieldwork/mojave/'+study[code][0]+'/README.md','web/gpu/bundles/'+code+'-region.json');
  else if(code==='JOTR')refs.push('geography/README.md','geography/line.csv');
  else if(code==='BRCA')refs.push('bryce/README.md','bryce/route.gd');
  else refs.push('geography/tour/charts/'+code+'-line.csv','geography/tour/terrain/'+code+'/info.json');
  if(code==='GRSM')refs.push(...researchRefs('great-smoky-mountains'));
  if(arrivals[code])refs.push(...atlasSources);
  const stageContent=stage?h('The field study',
    `This survey records the early ${esc(study[code][1])} proposal. The map above follows the timed ${miles}-mile stage as it plays today.`,
    media('/surveys/'+study[code][0]+'/fieldmap.webp',study[code][1]+' · Original route study and Explore boundary')):'';
  const exploreInfo={
    JOTR:'From Hidden Valley the park roads reach Skull Rock, the campgrounds, Keys View and the Cholla Cactus Garden.',
    YOSE:'The playable area follows the valley loop at Cook’s Meadow. Tioga Pass appears separately on the High Sierra itinerary.',
    OLYM:'The Hall of Mosses walking loop and ranger station are open in the Hoh Rain Forest.'
  };
  const extra=stage?`The ${territory(code)} km² Explore area has ${arrivals[code].length} starting points. ${code==='ARTD'?'Select Artists Palette for the end of the parking spur.':code==='KELS'?'Start at High Crest to look back across the saddle.':'North Rim looks down on the two pale patches on the crater floor.'}`:exploreInfo[code];
  const body=page(courseKey(code),title,lead,
    s?contextual(t,s):`<div class="place-path">${link('world/courses','Race courses')} ${icon('next')} Quick Race</div>`,
    media('races/'+short+'-motion',heading+' · '+title+' · '+region),
    h(stage?'Start to finish':'One lap',
      `${stage?'Point-to-point stage':'Three-lap circuit'} · ${miles} mi${stage?'':' per lap'} · Local weather — ${esc(c.forecast.toLowerCase())}.`,
      routeView(c),
      code==='JOTR'?related('world/real-places#from-a-trail-to-a-circuit','See both shortcuts on the original aerial'):'',
      code==='BRCA'?'The clockwise lap passes Thor’s Hammer, drops through the eastern switchbacks and climbs through Wall Street. The paths to Two Bridges and Queen’s Garden branch off the race route.':''),
    stageContent,
    code==='GRSM'?localStudy('great-smoky-mountains'):'',
    extra?h('Beyond the race',extra,
      code==='JOTR'?gallery([['places/jotr-drive','Hidden Valley · Free drive'],['field/face','Skull Rock · From the park road'],['places/jumb-drive','Jumbo Rocks · Campground approach']]):
        code==='YOSE'?media('flight/yose-ground','Cook’s Meadow · Along the boardwalk'):
        code==='OLYM'?media('flight/olym-ground','Hall of Mosses · The ranger station'):
        code==='AMBO'?gallery([['field/ambo','Amboy Crater · The two pale patches on the crater floor'],['menus/amboy-crater-region','Amboy Crater · Explore terrain'],['menus/amboy-crater-stage','The Crater · The stage in the terrain viewer']]):
      code==='KELS'?media('field/kels','Kelso Dunes · The high dune from the eastern crest'):
      code==='ARTD'?media('field/artd','Artists Palette · The view from the overlook spur'):'',
      arrivals[code]?locationList(code):'',related(areasKey(code),'Open the Explore area')):'',
    s?h(t.name,tripLinks(t),related(t.key,'Open the itinerary')):h('Quick Race',`${esc(name)} is a standalone race on the national map. ${esc(extras[code])}`),
    `<div class="world-links">${related('world/courses','All courses')}${related('racing/rules#'+short,'Race rules & setup')}<a class="forward" href="/world/archive/?find=${code}#lookup">Park research ${icon('next')}</a></div>`,refs);
  return {...body,kind:stage?'Stage':'Circuit',alias:name+' '+trail,nav:s?.name??c.name,stop:s?.n,trip:t?.id};
}

const courseList=page('world/courses','Race courses',
  `Quick Race opens ${courses.filter(c=>!c.stage).length} circuits and ${courses.filter(c=>c.stage).length} point-to-point stages. ${otherRaces.length} of these races have their own pins outside the ten road trips.`,
  national('courses'),
  ...[false,true].map(stage=>h(stage?'Point-to-point stages':'Three-lap circuits',
    tiles(courses.filter(c=>c.stage===stage).map(c=>tile(courseKey(c.code),'races/'+c.code.toLowerCase()+'-motion',stage?c.name:c.trail,
      `${stage?c.trail:c.name} · ${c.miles} mi${stage?'':' per lap'}`))))),
  h('Starting a race',`Choose ${link('racing/rules','Race, Watch or Time trial')} at the desk. Each course page follows the driving line from the grid, with the height at each turn.`,
    media('menus/quick-race','Quick Race · Every playable course on the national map')),credits,
  [...mapRefs,'apple/Platform/Dashboard.swift']);
const areaDescriptions={
  'joshua-tree':'Hidden Valley, Skull Rock and Jumbo Rocks share a park map with the entrance roads, overlooks and campground arrivals.',
  'southern-utah':'Valley of the Gods and Moki Dugway are separate starts in one area. Ten guided drives connect the towers, road cuts and overlooks of Cedar Mesa.',
  yosemite:'Cook’s Meadow is a playable valley loop with a ranger station and boardwalks beneath the granite walls.',
  olympic:'The playable trail follows the Hall of Mosses in the Hoh Rain Forest. Its ranger station anchors the Lost & Found cases.',
  yellowstone:'The proposed tour follows wildlife, steam and changing light. Mud Volcano Trail is already playable as a race.',
  'hawaii-volcanoes':'The proposed area connects rainforest and black lava to the descent toward the ocean. Both stops appear on Island Time.',
  'big-bend':'Big Bend is under consideration. The Far West Texas map sets up the climb to the Chisos and the view toward Santa Elena at dusk.',
  'amboy-crater':'Drive from Route 66 into the village, walk the basalt narrows or start above the breached cinder cone.',
  'kelso-dunes':'Leave the gravel at the trailhead, cross the ripple field and follow the saddle to the high crest.',
  'artists-drive':'From the south junction the road climbs above the fan. A separate spur reaches the Artists Palette overlook.'
};
const areaImages={JOTR:'places/skul-drive',VOGS:'utah/01-view',OLYM:'flight/olym-air',YOSE:'flight/yose-air',AMBO:'field/ambo',KELS:'field/kels',ARTD:'field/artd'};
const areaRows=items=>`<div class="area-rows">${items.map(({id,name,explore:code,n})=>{
  const stop=stops.find(s=>s.explore===code && code);
  const links=code==='VOGS'?[['world/stops/valley-of-the-gods','Valley of the Gods'],['world/stops/moki-dugway','Moki Dugway']]:
    stop?[[stop.key,stop.course.trail]]:id==='yellowstone'?[[courseKey('YELL'),'Mud Volcano Trail']]:
    id==='big-bend'?[['world/trips/far-west-texas','Far West Texas']]:[['world/trips/island-time','Island Time']];
  return `<div class="area-row" id="${id}" data-search="${esc(name)}">
    ${code?`<a href="/${links[0][0]}/"><img loading="lazy" src="/images/${areaImages[code]}.webp" width="3840" height="2160" alt="${esc(name)} · Explore"></a>`:''}
    <div><h3>${num(n)} &nbsp; ${esc(name)}</h3>
    <p>${areaDescriptions[id]}</p><div class="world-links">${links.map(([key,label])=>related(key,label)).join('')}</div></div>
  </div>`;
}).join('')}</div>`;
const areaList=page('world/areas','Explore areas',
  'Seven places open in Explore. The national map also holds two proposed areas and one more under consideration. A race can open at a place before it has a free drive.',
  national('areas'),h('Playable areas',areaRows(areas.filter(a=>a.explore))),
  h('On the map',areaRows(areas.filter(a=>!a.explore))),
  related('explore/free-roam','Free roam & scenic drives'),credits,[...tripRefs,...atlasSources]);
export const atlasPages=[
  {...courseList,kind:'Index'},{...areaList,kind:'Index'},fieldGuide,archive,
  ...routes.flatMap(t=>[journey(t),...t.stops.map(s=>s.course?racePage(s.course,s,t):place(s,t))]),
  ...otherRaces.map(c=>racePage(c))
];
