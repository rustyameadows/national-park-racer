import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import {courses,trips,ridge} from '../src/game.mjs';
import {courseKey} from '../src/atlas.mjs';
import {page,section as h,link,esc,media,gallery,video,facts,columns,table,fold} from '../src/blocks.mjs';

const live=JSON.parse(readFileSync(new URL('../measurements/blue-ridge-4k.json',import.meta.url)));
const run=trips.find(t=>t.id==='blue-ridge-run');
assert.deepEqual(live.races.map(a=>a.code),run.stops.map(s=>s.race));
assert.deepEqual(live.guides.map(g=>[g.code,g.stop,g.name]),run.stops.flatMap(({explore:code})=>{
  const {atlas}=ridge[code];
  return atlas.guides.map(({stop})=>[code,stop,atlas.stops[stop].name]);
}));
assert(live.width===3840&&live.height===2160&&live.seconds===16);
function liveRow(place,m){
  assert(m.frames>1&&m.fps>0&&m.p50>0&&m.p95>=m.p50);
  return [place,m.fps.toFixed(1),m.p50.toFixed(1),m.p95.toFixed(1)];
}
function liveTiming(){
  const raceRows=live.races.flatMap(({code,solo,split})=>{
    const title=courses.find(c=>c.code===code).name;
    return [liveRow(link(courseKey(code),title),solo),liveRow(title+' · Split',split)];
  });
  const drives=live.guides.map(g=>{
    const {race}=run.stops.find(s=>s.explore===g.code);
    return liveRow(link(courseKey(race)+'#image-'+g.code.toLowerCase()+'-'+g.stop,g.name),g);
  });
  const headers=['Run','FPS','Median (ms)','95th (ms)'];
  return h('Blue Ridge at 4K',
    `The ${link('world/trips/blue-ridge-run','four races')} ran in a native 3840 × 2160 window on ${esc(live.device)}. Each reading covers about ${live.seconds} seconds of live play near the start. Split screen renders both views in one frame.`,
    'FPS counts the frames displayed per second. The next two columns show how long the screen held each frame. At a steady 30 fps that would be 33.3 ms. The 95th percentile shows the wait near the slow end, with about one in twenty frames taking longer.',
    table(headers,raceRows,'Live 4K races on Blue Ridge Run','numbers'),
    `<div class="folds">${fold('Guided drives · '+drives.length+' starts',
      '<p>Each drive starts at the named arrival in Explore. Select a name to see that place in the game.</p>'+
      table(headers,drives,'Live 4K guided drives','numbers'),false,'guided-timing')}</div>`);
}

const r='apple/Renderer/';
const samples=JSON.parse(readFileSync(new URL('../measurements/races-4k.json',import.meta.url)));
function measurement(course,test){
  const v=samples.filter(s=>s.code===course.code&&s.test===test);
  assert.equal(v.length,1,course.code);
  const [m]=v;
  assert(m.width===3840&&m.height===2160&&m.pairs===(test==='fixed'?16:32));
  return m;
}
function row(c){
  const a=measurement(c,'fixed'),b=measurement(c,'moving');
  return [link('racing/rules#'+c.code.toLowerCase(),c.name),a.over12.toFixed(3)+'%',b.over12.toFixed(3)+'%',b.over32.toFixed(3)+'%'];
}
const worst=samples.filter(v=>v.test==='moving').sort((a,b)=>b.over12-a.over12)[0];
const comparison=`<figure class="comparison"><div class="wipe">
  <img src="/images/study/night.webp" width="3840" height="2160" alt="Skull Rock at night" loading="lazy">
  <img src="/images/study/day.webp" width="3840" height="2160" alt="The identical view during the day" loading="lazy">
  <span aria-hidden="true">↔</span>
  <input type="range" aria-label="Compare the day and night lighting" min="0" max="100" value="50" aria-valuetext="50% day, 50% night">
</div><figcaption><strong>Day</strong><span>Skull Rock · Drag to compare</span><strong>Night</strong></figcaption></figure>`;

export default [
  page('graphics/terrain','Terrain, foliage & draw distance',
    'The tires need the slope directly underneath them. From the same spot the player can see cliffs across the valley. The game draws those distances at different levels of detail.',
    gallery([
      ['utah/08-view','Moki Ascent · The road cuts into the near slope above a much wider valley.'],
      ['utah/00-view','Moki Dugway · Rocks beside the road and the eroded rim beyond.'],
      ['utah/01-view','Valley of the Gods · Shrubs, a rock tower and more distant walls.'],
      ['utah/03-view','Castle Butte · The broken base of the tower.']
    ]),
    h('Under the wheels',
      `A section of regional terrain arrives with its ground surface, objects, road paint and collision data. They change together so the kart stays on the visible road. The underlying surveys are described in ${link('world/real-places','the world chapter')}.`,
      'The simulation keeps track of distances in regional metres. Drawing close to a local origin keeps small changes in the camera and tires precise even after a long trip.'),
    h('Plants at the edge of the road',
      'Standing plants have more than one model. The game chooses a shape by distance. Around Utah the two shapes overlap during a transition, and their roots move with the slope as ground detail changes. The same placement feeds the color and shadow views.',
      columns(media('flight/jumb-ground','Jumbo Rocks · Low shrubs against granite.'),media('races/romo-motion','Rocky Mountain · Tree trunks against the bright shore.'))),
    h('The far side of the valley',
      'The Joshua Tree horizon uses an elevation grid sampled every 128 metres across a region about 123 kilometres wide. That grid supplies distant silhouettes. The wheels still use the detailed ground nearby.',
      'In southern Utah, separate rock formations rise above the terrain. From the road the outline matters first. The cuts and fallen rock at the base become visible as the camera closes in.',
      media('utah/02-view','Muley Point · Looking across several layers of terrain.')),
    [r+'RegionStream.swift',r+'RegionDraws.swift',r+'RegionTowers.swift',r+'Horizon.swift',r+'CedarMesa.h']),

  page('graphics/light','Lighting, shadows & weather',
    'Day, golden hour and night shift the direction and color of the light. Weather changes what the player can see beyond the kart and how the road responds.',
    comparison,
    h('One camera, three times',
      'In daylight the trail sign casts a short shadow and the surface texture is easy to see. Golden hour lowers the sun along the same bearing. At night the headlights pick out a patch of trail while the boulders remain visible against the sky.',
      gallery([
        ['study/golden','Golden hour · Longer shadows across the trail.'],
        ['study/day','Day · The same camera and lens.'],
        ['study/night','Night · Headlamps and cool ambient light.']
      ])),
    h('The local forecast',
      'Fair, Rain and Snow work across locations. Local selects a condition for the place. On wet ground, puddles catch the sky at shallow angles. In fog the nearest lamps can remain visible after the next bend has disappeared.',
      gallery([
        ['weather/olym-motion','Olympic · Rain and wet ground.'],
        ['weather/acad-motion','Acadia · Sea fog.'],
        ['weather/mora-motion','Mount Rainier · Snow.'],
        ['ridge/shen-02-road-local','Buck Hollow · Ridge mist.'],
        ['ridge/abbt-01-road-golden','Abbott Lake · Golden hour and shoreline reflections.'],
        ['ridge/linn-00-road-rain','Linn Cove · Rain over the Parkway.'],
        ['ridge/smky-09-road-local','Grotto Falls · Leaf fall beside the water.'],
        ['weather/grsm-motion','Great Smoky Mountains · Leaf fall.'],
        ['weather/jotr-motion','Joshua Tree · Sand gusts.'],
        ['weather/whsa-motion','White Sands · Gypsum drift.']
      ]),
      `Each entry in the ${link('racing/rules#course-guide','course guide')} includes its local forecast. Yosemite gets a sun shower, Yellowstone gets steam and Sunset Crater gets cinder gusts.`),
    h('Mist below Pinnacles',
      media('ridge/shen-04-view','Skyline Drive · Looking out from Pinnacles.'),
      'The near slope drops away into mist. The next ridge rises clear of it. The game uses the height of the surveyed terrain and the camera to work out how much mist lies between you and each hillside. Fly down into the valley and the same layer closes around you.'),
    h('Shadows in motion',
      'A shadow map describes the ground and objects visible from the light. The race camera snaps the light’s sampling grid to the scene to reduce crawling edges as it moves. Near the wheels, contact shading keeps the kart visually attached to the road.',
      columns(media('split/split-golden','Bryce Canyon · Split screen at golden hour.'),media('split/split-rain','Yosemite · Twin views in rain.'))),
    ['apple/Parkbound/Conditions.swift',r+'Climate.h',r+'BlueRidge.h',r+'Renderer.swift',r+'Film.metal',r+'Forecast.metal']),

  page('graphics/quality','Image quality & performance',
    'The race camera follows a moving kart while the road, trees and distant ridges move at different speeds across the image. Fine edges are easiest to judge in motion.',
    video('race','racefilm/jotr','Joshua Tree and Yosemite · Native 3840 × 2160 gameplay. Six seconds of the 60 fps capture'),
    h('At race speed',
      'In Joshua Tree, follow the gaps between branches against the sky. In Yosemite, watch the grass and the bright granite between trunks. Enlarge either still and choose 1:1 to see individual pixels.',
      gallery([['racefilm/jotr','Joshua Tree · Maple coming through the field.'],['racefilm/yose','Yosemite · Fern using Firefly Trail.']]),
      'The renderer tracks the kart and landscape separately across frames. When a tree moves out of view, the newly visible road has a different depth. The game can reject the old tree color instead of leaving a trail across the road. Each split-screen camera keeps its own history.'),
    h('How stable is the background?',
      `The 4K check compares the top 45% of the frame. For each course it checks 16 pairs with the camera parked, then 32 pairs from two identical drives rendered with different subpixel sampling. That keeps intentional camera movement out of the difference.`,
      `All ${courses.length} courses passed the game’s stability test on an Apple M1 Pro. The largest moving share above 12 brightness levels was ${worst.over12.toFixed(3)}% at ${courses.find(c=>c.code===worst.code).name}. The test limit is 3%. A jump at a particular bend or an uneven pause between displayed frames can still be visible in play.`,
      `<div class="folds">${fold('4K measurements by course',
        '<p>Share of the sampled pixels that changed by more than 12 or 32 levels on a 0–255 brightness scale. The figures come from the renderer before video compression.</p>'+
        table(['Course','Still >12','Moving >12','Moving >32'],courses.map(row),'Native 4K background differences','numbers'))}</div>`),
    liveTiming(),
    h('Resolution and timing',
      'The rendering option caps scene width in pixels. The interface draws at window resolution. The split-screen column covers both views together.',
      table(['Rendering','Race','Split','Explore'],[
        ['Performance','1,120','1,120','1,440'],['Balanced','1,440','1,440','2,048'],
        ['High detail','2,304','1,920','2,880'],['Native up to 4K','3,840','3,840','3,840']
      ],'Maximum render widths','numbers'),
      'Native keeps the window’s shape up to 3840 × 2160. It starts at 30 fps for five million pixels or more, and at 60 fps below that. The game measures groups of 30 frames and steps up after two groups with enough room. Compatible high-refresh screens also offer 40 fps.',
      'The video plays on a fixed 60 fps timeline. Live frame rate depends on the scene and display. Race simulation runs at 60 updates a second and Explore driving at 120.',
      media('menus/4k-settings','Trip settings · A 3840 × 2160 window with Native up to 4K selected.')),
    ['apple/Tests/BlueRidge4K.sh','apple/Platform/DisplayCadence.swift','apple/Platform/Application.swift',r+'Film.metal','apple/Parkbound/RaceVerification.swift','apple/Tests/test-stability.py','apple/Parkbound/RaceMovie.swift','apple/README.md'])
];
