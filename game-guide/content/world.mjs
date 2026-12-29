import assert from 'node:assert/strict';
import {read,courses} from '../src/game.mjs';
import {page,section as h,media,gallery,link,columns,icon,esc,fold,viewLink,parkLine} from '../src/blocks.mjs';
import {locationFor} from '../src/locations.mjs';
import {trace,rawDistance,raceDistance} from '../src/trace.mjs';
import {routes,stops,available,tripRefs,national,tripCard,related,credits} from '../src/atlas.mjs';

const photos=JSON.parse(read('game-guide/measurements/sources.json'));
const skull='geography/fieldwork/joshua-tree/skull-rock/',cedar='geography/fieldwork/cedar-mesa/';
const views=read(skull+'views.csv');
for(const name of ['face','fork']){
  const photo=photos[name];
  assert(views.split('\n').some(r=>r.startsWith(name+',')&&r.includes(photo.photo)));
  assert(read(skull+'context.csv').includes(photo.source));
  assert(read(skull+'album.csv').includes(photo.photo+','+photo.title));
}
assert(JSON.parse(read(cedar+'views.json')).some(v=>v.id===photos.moki.record&&v.source===photos.moki.source));
const sculpt='web/gpu/parks/skull/art/skull.cpp';
const sections=read(sculpt).split('Ring rings[]={')[1].split('};')[0].match(/{/g).length;
const cite=(p,label)=>`<a href="${esc(p.source)}" target="_blank" rel="noreferrer">${esc(label??p.credit)} ${icon('out')}</a>`;
const nps=read('geography/README.md').match(/\[National Park Service trail record for Hidden Valley Nature\]\((https:[^)]+)\)/)[1];
function comparison(name,title,real,game){
  const p=photos[name];
  const location=locationFor(name==='moki'?'VOGS':'JOTR');
  const frame=(url,caption,alt,w,h)=>`<a href="${url}" class="frame" data-location="${esc(location)}" data-caption="${esc(caption)}" aria-label="Enlarge · ${esc(caption)}">
    <img src="${url}" alt="${esc(alt)}" width="${w}" height="${h}" ${name==='face'?'loading="eager" fetchpriority="high" decoding="sync"':'loading="lazy" decoding="async"'}>
    <span class="photo-label">${url.startsWith('/images')?'In game':'Photograph'}</span><span class="expand">${icon('expand')}</span></a>`;
  return `<figure class="match" id="view-${name}" data-search="${esc(title)}" data-layout="pair" data-gallery>
    ${parkLine(location)}
    <div class="match-nav"><strong>${title} ${viewLink('this comparison')}</strong><div class="switch" role="group" aria-label="View ${title}">
      ${[['pair','Pair'],['slide','Slide'],['photo','Photo'],['game','Game']].map(([key,label])=>`<button type="button" data-layout-choice="${key}" aria-pressed="${key==='pair'}">${label}</button>`).join('')}
    </div></div>
    <div class="matched-views">
      ${frame('/references/'+p.file,p.title+' · '+p.credit,real,p.width,p.height)}
      ${frame('/images/field/'+name+'.webp',title+' · Parkbound in Explore',game,3840,2160)}
      <div class="match-handle" aria-hidden="true">↔</div>
      <input type="range" min="0" max="100" value="50" aria-label="Compare ${title}, photograph on the left and game on the right">
    </div>
    <figcaption><span>Photograph by ${cite(p)} · ${p.rights}</span><span class="match-tip">Select a view to enlarge</span></figcaption>
  </figure>`;
}
export const worldLead=`${routes.length} road trips connect ${stops.length} stops. Choose a trip to follow its itinerary, a race to see the course, or an Explore area to find a starting point.`;
export const worldGuide=`<div class="world-start">
  <nav class="chapter-shortcuts" aria-label="In this chapter">${related('world/real-places','Reconstructing real places from public data')}</nav>
  ${national()}
  </div>
  <nav class="directory-links" aria-label="World directories">
    ${related('world/map','All '+routes.length+' itineraries')}${related('world/courses',courses.length+' race courses')}${related('world/areas',available.length+' playable Explore areas')}
  </nav>
  <a class="place-teaser" href="/world/real-places/">
    <div><img src="/references/face.webp" width="5865" height="3910" alt="Skull Rock in the park photograph" loading="lazy"><img src="/images/field/face.webp" width="3840" height="2160" alt="The Skull Rock model in the game" loading="lazy"></div>
    <h2>Reconstructing real places from public data ${icon('next')}</h2>
    <p>Compare the park photographs with Skull Rock, follow a trail over an aerial view of Hidden Valley and look down the switchbacks of Moki Dugway.</p>
  </a><nav class="world-links" aria-label="Park research">${related('world/field-guide','Researching a place')}${related('world/archive','Park research archive')}</nav>${credits}`;

const possible=JSON.parse(read('docs/road-trips/leads.json'));
const regions={
  'yellowstone-country':'Yellowstone and Grand Teton, with a separate Idaho detour to Craters of the Moon.',
  'rocky-mountain-high':'The Colorado high country around Rocky Mountain. Glacier and Going-to-the-Sun Road belong to a separate northern idea.',
  'utah-extensions':'Zion, Arches and Canyonlands, including a possible series around Moab.',
  'route-66':'A connection from Amboy to the roadside stops of Route 66 and Petrified Forest in Arizona.',
  'land-of-enchantment':'White Sands and southern New Mexico. Saguaro appears separately in southern Arizona.',
  'northern-plains':'Badlands and Devils Tower, with Theodore Roosevelt on a possible separate route.',
  'oregon-cascades':'A historic westward route and a separate volcanic drive between Lassen and Crater Lake.',
  alaska:'The Kenai Peninsula and Kenai Fjords. Denali, Glacier Bay and Wrangell-St. Elias appear as separate possibilities.',
  'new-england':'Acadia and the Maine coast, turning inland for autumn color.',
  appalachia:'New River Gorge and a possible Kentucky detour to Mammoth Cave.',
  'florida-gulf':'Everglades, Biscayne and the overseas highway through the Keys. The Gulf Coast could have a trip of its own.',
  'great-lakes':'Indiana Dunes and a longer drive along the lakeshore.',
  maui:'Maui and Haleakalā on a second island trip.',
  shiprock:'A distant view from public roads. The notes call for Diné guidance before any closer study and exclude racing, stunts and power-ups on the formation.'
};
assert.equal(possible.length,Object.keys(regions).length);
const distant=possible.map(({name,id})=>`<li><strong>${esc(name)}</strong><span>${esc(regions[id])}</span></li>`).join('');
const map=page('world/map','National map, road trips & itineraries',
  'A road trip puts four places in order. Each playable stop opens on its own. The lines between pins show the order of the trip, and the game takes you directly to the place you choose.',
  national('trips'),
  h('Itineraries',
    stops.every(s=>s.race&&s.explore)
      ? `All ${routes.length} trips have four races. At each of the ${stops.length} stops you can start the race or head out in Explore.`
      : `Of the ten itineraries, ${routes.filter(t=>t.stops.every(s=>s.race)).length} can be raced from start to finish. ${stops.filter(s=>s.race).length} stops open a race. The other ${stops.filter(s=>!s.race&&!s.explore).length} pins are previews.`,
    `<div class="trip-cards">${routes.map(tripCard).join('')}</div>`),
  h('From a route to the road',
    `At the desk, open Road trips and choose ${link('world/trips/mojave-madness','Mojave Madness')}. A flag marks a race. X opens the race, Y opens Explore and A shows the terrain at a surveyed stop. The ${link('explore/photography','Fieldbook photo map')} takes you back to the camera position of a saved picture.`,
    gallery([['menus/united-states','Road trips · The national map at the desk'],['menus/trip-01','Mojave Madness · The stops in order'],['menus/amboy-crater-region','Amboy Crater · The surrounding terrain'],['menus/amboy-crater-stage','The Crater · Point-to-point stage'],['utah/00-atlas','Southern Utah · The local atlas']])),
  h('Other regions in the trip notes','These places appear in the road trip document as ideas for other routes or extensions. They have no four-stop itinerary on the national map.',
    `<div class="folds">${fold('Regional ideas',`<ul class="arrivals">${distant}</ul>`)}</div>`),
  credits,[...tripRefs,'docs/road-trips/leads.json','apple/Platform/RoadSurveyView.swift','apple/Platform/ExploreMap.swift']);
map.nav='Road trips & itineraries';

const real=page('world/real-places','Reconstructing real places from public data',
  'At Skull Rock, the first question was what the driver should see from the trail. Two National Park Service photographs set the viewing angles for the rock and the turn toward it.',
  comparison('face','Skull Rock',
    'A crowd below the leaning granite brow at Skull Rock. Two uneven hollows open just above the trail.',
    'The playable Skull Rock face has a broad left hollow and a rounder opening at the right.'),
  h('Shaping the face',
    'Start at the small knob above the brow. Follow the slope down to the hollows. The one on the left stretches into a shelf, while the rounder opening on the right turns away from the camera.',
    `The sculpture begins with ${sections} horizontal sections. Each has its own left, right, front and back edge. They narrow toward the crown and shift it to one side. The artist then shaped the brow, recessed the two hollows and cut the smaller notches below them from photographs. The elevation grid supplies the surrounding ground.`,
    `<figure class="sculpt" id="sculpture" data-carving="/stone.bin">
       <div class="clay"><canvas width="1400" height="805" role="img" aria-label="The same Skull Rock sculpture before and after carving the hollows. Both turn together."></canvas>
         <span class="loading" role="status">Loading the sculpture…</span>
         <div class="clay-labels"><strong>Base shape</strong><strong>Carved face</strong></div>
       </div>
       <fieldset disabled><legend>Turn both shapes</legend>
         <div class="switch"><button data-angle="-48" type="button">Left</button><button data-angle="0" type="button">Front</button><button data-angle="48" type="button">Right</button></div>
         <input aria-label="Rotate both stages of the sculpture" type="range" min="-180" max="180" value="0">
         <output>0°</output>${viewLink('this angle')}
       </fieldset>
       <figcaption>Drag either shape to turn them together. These views use the game’s sculpture before the final rock texture and surface detail.</figcaption>
     </figure>`),
  h('The trail fork',
    comparison('fork','The turn toward Skull Rock',
      'A wooden arrow sign stands left of two sandy paths, with the side of the formation behind brush on the right.',
      'The game keeps the arrow at the left and opens the sandy trail to the rock on the right.'),
    'Look at the arrow first, then at the space between the sign and the rock. In the photograph a shrub divides the paths. The game leaves a wider turn for a kart and exposes more of the face above the trail.',
    `The two game views use the positions, directions and lenses recorded in the Skull Rock study. The camera sits 1.6 metres above the ground. These are estimates made from the photographs. Open either frame for the full view, or choose Slide to compare the same part of each frame.`,
    related('world/courses/jotr','Joshua Tree · Hidden Valley')),
  h('From a trail to a circuit',
    `The ${cite({source:nps},'Park Service record for Hidden Valley')} includes a parking approach. The circuit starts at the fork and follows the closed nature loop. Its ${Math.round(rawDistance).toLocaleString('en-US')} metres of trail become ${Math.round(raceDistance).toLocaleString('en-US')} metres of graded racing line.`,
    trace(),
    `<div class="map-note">Aerial photograph · ${cite(photos.valley)} · 640 × 480 m</div>`,
    'On average the main line sits just 44 centimetres from the trail. At the tightest edits, the two lines separate by about four metres. The difference is much clearer at the two alternate lanes. The sand lane goes around a group of rocks. The wind lane takes the kart over a bend.',
    columns(gallery([['field/sand-road','Sand lane · The fork from the track'],['field/sand-above','Sand lane · The two routes around the rocks']]),
      gallery([['field/jump-road','Wind lane · The ramp on the left'],['field/jump-above','Wind lane · The jump across the bend']])),
    `<p id="what-each-source-contributes">The survey includes visible and near-infrared light. Comparing the two helps locate patches of vegetation. Bare ground in the photograph and the slope of the terrain help place the larger piles of granite. The race adds a road 7.93 metres wide including the shoulders, with banking, barriers and takeoff ramps.</p>`,
    related('world/courses/jotr','Follow the lap and its elevation profile')),
  h('Moki Dugway',
    comparison('moki','The bends of UT 261',
      'The Moki Dugway gravel road doubles back on shelves cut into a red cliff.',
      'The game looks down on two stacked switchbacks, with the valley floor at the left.'),
    'Follow the long diagonal stretch between the two turns. The upper road runs along the edge of the shelf, then doubles back under it. These two views look down the same section of UT 261 from slightly different positions.',
    'State road records locate the bends. Nine one-metre USGS elevation tiles give the nearby cliff its shape. Four coarser tiles carry the view across the valley. Where the mapped line crossed the cliff face, the team moved the apex onto the visible shelf and smoothed the grade through the turn.',
    related('world/courses/moki','Moki Dugway · Canyon Country')),
  h('The road under the wheels',
    'The visible road and the surface under the tires follow the same grade. The one-metre contact grid can hold just one height at each point, so it cannot describe every overhang.',
    gallery([['utah/00-hud','Moki Dugway · Looking across the road from a kart'],['utah/00-view','Moki Dugway · The line at the edge of the shelf'],['utah/08-view','Moki Ascent · The turn from above']]),
    `Twelve rock towers have their own models. The narrow tops would disappear into the coarser elevation grid. At Castle Butte, the shape of the tower tells the driver where the road turns. From Muley Point, the edge of the mesa frames the more distant terrain.`,
    columns(media('utah/03-view','Castle Butte · Road and tower'),media('utah/02-view','Muley Point · The view beyond the rim')),
    `<div class="world-links">${related('graphics/terrain','How the game draws near and distant terrain')}${related('world/field-guide','Researching a place')}${related('world/archive','Park research archive')}</div>`),
  ['docs/park-terrain.md','geography/fieldwork/README.md',skull+'album.csv',skull+'views.csv',skull+'context.csv',sculpt,'web/gpu/parks/skull/src/form.py',
    'geography/README.md','geography/hidden-valley.geojson','geography/line.csv','geography/sand.csv','geography/jump.csv',
    'geography/ortho/naip.json',cedar+'README.md',cedar+'views.json',cedar+'cameras.json','web/gpu/parks/sources.md']);
real.nav='Reconstructing real places';
export default [map,real];
