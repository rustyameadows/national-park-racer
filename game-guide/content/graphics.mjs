import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {courses,trips,ridge,islands,texas,canyon,california,californiaDisplay,staircase,staircaseDisplay,sierra,passage,mesa,mesaDisplay} from '../src/game.mjs';
import {courseKey} from '../src/atlas.mjs';
import {angles,cameraHash} from '../src/island-angles.mjs';
import {page,section as h,link,esc,media,gallery,video,facts,columns,table,fold,parkLine,comparison} from '../src/blocks.mjs';
import {locationFor} from '../src/locations.mjs';

const gpu=JSON.parse(readFileSync(new URL('../measurements/blue-ridge-gpu.json',import.meta.url)));
const live=JSON.parse(readFileSync(new URL('../measurements/blue-ridge-4k.json',import.meta.url)));
const run=trips.find(t=>t.id==='blue-ridge-run');
assert.deepEqual(gpu.races.map(a=>a.code),run.stops.map(s=>s.race));
assert(gpu.width===3840&&gpu.height===2160&&[gpu,live].every(s=>/^[a-f0-9]{40}$/.test(s.revision)));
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
    return [liveRow(parkLine(locationFor(code))+link(courseKey(code),title),solo),liveRow(title+' · Split',split)];
  });
  const drives=live.guides.map(g=>{
    const {race}=run.stops.find(s=>s.explore===g.code);
    return liveRow(parkLine(locationFor(g.code))+link(courseKey(race)+'#image-'+g.code.toLowerCase()+'-'+g.stop,g.name),g);
  });
  function cost(place,m) {
    assert(m.frames>=45 && m.p50>0 && m.p50<=m.p90);
    return [place,m.frames,m.p50.toFixed(1),m.p90.toFixed(1)];
  }
  const costs=gpu.races.flatMap(({code,solo,split})=>{
    const title=courses.find(c=>c.code===code).name;
    assert(solo.frames===120 && solo.p90<=solo.p95 && solo.p95<=solo.p99);
    return [cost(parkLine(locationFor(code))+link(courseKey(code),title),solo),cost(title+' · Split',split)];
  });
  const headers=['Run','FPS','Median (ms)','95th (ms)'];
  const prior=live.revision!==gpu.revision;
  const when=prior?' · '+live.revision.slice(0,8):'';
  const age=prior?'These readings predate the changes to kart and forest shading. ':'';
  return h('Blue Ridge at 4K',
    `The ${link('world/trips/blue-ridge-run','four races')} render at 3840 × 2160 on ${esc(gpu.device)}. The table measures the time Metal took to draw each frame. At 30 fps the whole game has 33.3 ms for a frame. One frame in ten took longer to draw than the last column shows.`,
    'Solo samples 120 consecutive frames near the start. Split screen draws both cameras and samples different scenes from the grid through the finish. The samples exclude the interface and the wait for the display.',
    table(['Run','Frames','Median (ms)','90th (ms)'],costs,'GPU time per frame at native 4K','numbers'),
    '<div class="folds">'+fold('Live races'+when,
      `<p>${age}Each reading covers about ${live.seconds} seconds in a 4K window on ${esc(live.device)}. FPS counts frames displayed per second. The last two columns show how long the screen held each frame, including the slower frames at the 95th percentile.</p>`+
      table(headers,raceRows,'Live 4K races on Blue Ridge Run','numbers'),false,'live-races')+
    fold('Guided drives · '+drives.length+' starts',
      `<p>Each drive starts at the named arrival in Explore. These are live measurements over about ${live.seconds} seconds in a 4K window on ${esc(live.device)}. Select a name to see that place in the game.</p>`+
      table(headers,drives,'Live 4K guided drives','numbers'),false,'guided-timing')+'</div>');
}

function grandviewTiming(read){
  const {riseFrames,pairs,fps,minimumMetres}=read('grandview-lift');
  const total=pairs.reduce((sum,s)=>sum+s.points,0).toLocaleString('en-US');
  const stats=(name,group)=>{
    const largest=key=>Math.max(...group.map(s=>s[key]));
    return [name,group.length,largest('p99'),largest('over12').toFixed(3)+'%',largest('over32').toFixed(3)+'%'];
  };
  const ratio=Math.min(...pairs.map(s=>s.offsetRMS/s.rms));
  return fold('Camera rise at Grandview',
    `<p>At the ${link('world/courses/grca#across-the-line','finish line')} the camera lifts above the trees for ${(riseFrames/fps).toFixed(2)} seconds. Watch the far wall as it comes into view. A flicker lasting one frame can disappear in an average, so each column below shows its worst frame pair.</p>`+
    table(['Camera','Pairs','99th','Over 12','Over 32'],[stats('Rising',pairs.slice(0,riseFrames)),stats('Holding',pairs.slice(riseFrames))],
      'Changes in brightness at Grandview','numbers')+
    `<p>The 99th percentile gives the change in brightness that 99% of the samples stayed within, on a scale of 0 to 255. The last two columns give the share that changed by more than 12 or 32 levels.</p>`+
    `<p>The test follows terrain more than ${minimumMetres} m away, matching ${total} points by depth and camera position before the interface appears. It skips newly visible surfaces. Shifting the match by two pixels raised the root mean square error by at least ${(Math.floor(ratio*10)/10).toFixed(1)}× in every pair. The camera advances in steps of 1/${fps} second, independent of display speed.</p>`,
    false,'grandview-rise');
}

// Every run shares one vertical scale. Mark each slice's longest displayed
// frame so a single pause is still visible in the compact table.
function frameStrip({displayUs},ceiling){
  const duration=displayUs.reduce((sum,t)=>sum+t,0);
  const buckets=Array(64).fill(0);
  let elapsed=0, peak=0, at=0;
  for(const us of displayUs){
    const bin=Math.min(63,Math.floor(64*elapsed/duration));
    buckets[bin]=Math.max(buckets[bin],us);
    if(us>peak){ peak=us; at=elapsed }
    elapsed+=us;
  }
  const y=us=>(24-24*us/ceiling).toFixed(2);
  const path=buckets.map((us,i)=>'M'+(i*2+1)+' 24V'+y(us)).join('');
  const title='Longest frame · '+(peak/1000).toFixed(1)+' ms at '+(at/1e6).toFixed(2)+' s';
  return `<svg class="frame-strip" viewBox="0 0 128 24" role="img" aria-label="${title}"><title>${title}</title>
    <path stroke="currentColor" stroke-width="1.45" fill="none" d="${path}"/>
    <path stroke="#999" stroke-width="1" d="M0 ${y(1e6/30)}H128"/></svg>`;
}

function sierraCamera(data){
  const report=JSON.parse(readFileSync(new URL('../measurements/sierra-camera.json',import.meta.url)));
  assert.deepEqual([report.width,report.height,report.fps,report.frames],[3840,2160,60,720]);
  assert.deepEqual(report.shots.map(r=>r.code),data.races.map(r=>r.code));
  const rows=report.shots.map(({code,samples,median,p95,peak,frame,control},i)=>{
    assert(samples===178&&median>=0&&median<=p95&&p95<=peak&&Math.abs(control-4)<=0.25);
    assert(Number.isInteger(frame)&&frame>i*180&&frame<(i+1)*180-1);
    return [parkLine(locationFor(code))+link(courseKey(code),courses.find(c=>c.code===code).trail),
      median.toFixed(2),p95.toFixed(2),peak.toFixed(2),
      `<a href="/world/trips/high-sierra/?frame=${frame+1}#four-races-in-motion" aria-label="Open frame ${frame+1} at ${(frame/60).toFixed(2)} seconds">${(frame/60).toFixed(2)}&nbsp;s</a>`];
  });
  return fold('Camera movement in the film',
    `<p>Choose Cook’s Meadow in ${link('world/trips/high-sierra#four-races-in-motion','Four races in motion')}. Watch the trees as the kart boosts into the turn. Speed and boost change the angle of view gradually. Each driver has a separate lens in split screen.</p>`+
    '<p>Follow a point in the scenery across three frames. If it moves evenly across the screen, its position in the middle frame falls halfway between the other two. The table measures the difference in pixels. A bend in the road, a passing branch or a camera jolt can raise the reading.</p>'+
    table(['Course','Median','95th','Peak','Film time'],rows,'Scenery movement in the 4K film, in pixels','numbers')+
    '<p>Each shot gives 178 readings. Each reading is the median across tracked points in the top 45% of the picture, with the two interface corners masked. Select a time to open that frame, then use the arrows to step through the turn. The link button copies the frame address. Cuts between parks are excluded.</p>',
    false,'sierra-camera-motion');
}

function movingSolo(data,prefix){
  const rows=data.soloMotion.map(({code,runs},i)=>{
    assert.equal(code,data.races[i].code);
    assert(runs.length===7&&runs.every(t=>t.length===120&&t.every(u=>Number.isInteger(u)&&u>0)));
    const over=u=>u>1e6/30;
    const frames=runs.flat().sort((a,b)=>a-b);
    const ms=u=>(u/1000).toFixed(1);
    return [parkLine(locationFor(code))+link(courseKey(code),courses.find(c=>c.code===code).trail),
      ms(frames[frames.length/2-1]),ms(frames.at(-1)),frames.filter(over).length+' / '+frames.length,
      runs.filter(t=>t.some(over)).length+' / '+runs.length];
  });
  return fold('Solo races in motion',
    '<p>Each race starts seven times with the same driver and camera. The game records 120 consecutive frames on each run. The table includes the first run and all six repeats.</p>'+
    '<p>At 30 fps a frame has 33.3 ms. The last two columns count individual frames over that budget and the runs in which they occurred. These times cover GPU work offscreen. They exclude display timing.</p>'+
    table(['Course','Median','Peak','Frames over','Runs over'],rows,'Solo GPU time in milliseconds','numbers'),
    false,prefix+'-solo-motion');
}

function movingSplit(data,prefix){
  const keys=['Grid','Lead','Separated','FirstFinish'];
  const names=['Start','Second start','Both driving','First finish'];
  const cells=data.splitMotion;
  assert.equal(cells.length,16);
  const repeated=Array.isArray(cells[0].repeats);
  const rows=cells.map(({code,name,gpuUs,repeats=[]},i)=>{
    assert.equal(data.races[Math.floor(i/4)].code,code);
    assert.equal(name,keys[i%4]);
    const runs=[gpuUs,...repeats];
    assert.equal(runs.length,repeated?7:1);
    assert(runs.every(run=>run.length===120&&run.every(us=>Number.isInteger(us)&&us>0)));
    const ordered=runs.flat().sort((a,b)=>a-b);
    const cost=p=>(ordered[Math.ceil(ordered.length*p/100)-1]/1000).toFixed(1);
    return [parkLine(locationFor(code))+link(courseKey(code),names[i%4]),
      cost(50),cost(95),cost(100),ordered.filter(us=>us>1e6/30).length+' / '+ordered.length];
  });
  return fold('Split screen in motion',
    '<p>The first driver starts with the pack. The second waits 15 seconds on a circuit or one minute on a stage. The next two views follow both drivers on different sections of the road, then one driver on the road while the other waits at the finish.</p>'+
    '<p>Each row covers '+(repeated?'seven runs of ':'')+'120 consecutive frames of both cameras together. The last column counts frames where drawing alone took longer than the 33.3 ms available at 30 fps. This pass runs offscreen with Metal validation off.</p>'+
    table(['Scene','Median','95th','Peak','Over 33.3 ms'],rows,'Split-screen GPU time in milliseconds','numbers'),
    false,prefix+'-split-motion');
}

function regionalTimings(prefix){
  const extended={
    sierra:{places:sierra,trip:'high-sierra',extra:{SEQU:['General Sherman','Moro Rock summit'],KICA:['Roaring River Falls','South Fork bridge'],TIOG:['Lembert Dome from the river','The granite shoulder']}},
    passage:{places:passage,trip:'pacific-passage',extra:{DIAB:['Diablo Dam'],DECP:['North Beach camp'],EBEY:['Admiralty Head']}}
  }[prefix];
  const county=prefix==='mesa',stairs=prefix==='staircase',coast=prefix==='california',arizona=prefix==='canyon',bend=prefix==='bend',regional=!!extended||arizona||bend||coast||stairs||county;
  const places=extended?.places??(county?mesa:stairs?staircase:coast?california:arizona?canyon:bend?texas:islands),trip=extended?.trip??(county?'canyon-country':stairs?'grand-staircase':coast?'california-dreamin':arizona?'grand-canyon-country':bend?'far-west-texas':'island-time');
  const series=trips.find(t=>t.id===trip),toRace=code=>series.stops.find(s=>s.explore===code).race;
  const cameraFile=extended?trip.replaceAll('-','_'):county?'canyon_country':stairs?'staircase':coast?'california':arizona?'grand_canyon':'big_bend';
  const proxies=regional&&readFileSync(new URL('../../web/gpu/parks/'+cameraFile+'/cameras.json',import.meta.url));
  const cameras=regional?Object.entries(JSON.parse(proxies)).flatMap(([code,shots])=>{
    const {atlas,name}=places[code];
    const additional=extended?extended.extra[code]:county?({GOOS:['Above the bend'],VALL:['Facing the Dugway'],MOKI:['The full climb'],NABR:['Below Sipapu','Below Kachina']})[code]:[];
    assert.equal(shots.length,atlas.stops.length+1+additional.length);
    return shots.map((a,i)=>{
      const key=code+'-'+String(i).padStart(2,'0');
      if(i>atlas.stops.length)return {key,frame:prefix+'/angles-'+key.toLowerCase()+'-view',name:additional[i-atlas.stops.length-1]};
      return {key,frame:extended&&i===atlas.stops.length?prefix+'/angles-'+key.toLowerCase()+'-view':atlas.stops[i]?'arrivals/'+code+'-'+i:'parks/'+code,name:atlas.stops[i]?.name??name};
    });
  }):angles.map(a=>({...a,frame:'island/'+a.frame}));
  const read=name=>JSON.parse(readFileSync(new URL('../measurements/'+name+'.json',import.meta.url)));
  const data=read(trip+'-gpu'),motion=read(prefix+'-explore-motion');
  assert.deepEqual(data.races.map(s=>s.code),series.stops.map(s=>s.race));
  assert(data.width===3840&&data.height===2160&&/^[a-f0-9]{40}$/.test(data.revision));
  const departure=(code,i,name)=>parkLine(locationFor(code))+link(courseKey(toRace(code))+'#image-'+code.toLowerCase()+'-'+i,name);
  const racing=data.races.map(({code,solo,split})=>[
    parkLine(locationFor(code))+link(courseKey(code),series.stops.find(s=>s.race===code).name),solo.p50.toFixed(1),solo.p90.toFixed(1),
    split.p50.toFixed(1),split.p90.toFixed(1)
  ]);
  const tours=data.guides.map(({code,stop,name,frames,p50,p95,p99})=>{
    assert.equal(frames,120);
    assert(places[code].atlas.guides.some(g=>g.stop===stop&&g.title===name));
    return [departure(code,stop,name),p50.toFixed(1),p95.toFixed(1),p99.toFixed(1)];
  });
  const still=Object.entries(places).flatMap(([code,{atlas}])=>atlas.stops.map(({name,i})=>{
    const key=code+'-'+String(i).padStart(2,'0');
    const measure=test=>motion.find(m=>m.code===key&&m.test===test);
    const a=measure('fixed'),b=measure('moving');
    assert(a?.pairs===16&&b?.pairs===32,key);
    return [departure(code,i,name),a.over12.toFixed(3)+'%',b.over12.toFixed(3)+'%',b.over32.toFixed(3)+'%'];
  }));
  assert(tours.length===Object.values(places).reduce((n,p)=>n+p.atlas.guides.length,0)&&still.length===Object.values(places).reduce((n,p)=>n+p.atlas.stops.length,0)&&motion.length===still.length*2);
  assert.equal(data.cameraHash,regional?createHash('sha256').update(proxies).digest('hex'):cameraHash);
  assert.deepEqual(data.sweeps.map(s=>s.code),cameras.map(a=>a.key));
  const frames=cameras.map(({frame,name},i)=>{
    const m=data.sweeps[i];
    assert(m.width===3840&&m.height===2160&&m.pairs===32&&m.test==='panorama');
    return [frame,`${name} · ${m.over12.toFixed(3)}% over 12 levels · ${m.over32.toFixed(3)}% over 32 · ${m.gpu.p50.toFixed(1)} ms median · ${m.gpu.p95.toFixed(1)} ms 95th percentile`];
  });
  let display='';
  if(arizona||(county&&mesaDisplay)||(coast&&californiaDisplay)||(stairs&&staircaseDisplay)){
    const live=read(trip+'-4k');
    assert(live.width===3840 && live.height===2160 && live.seconds===16 && live.device===data.device);
    const previous=live.revision!==data.revision;
    // Only show an older display pass when we can identify both sources.
    if(previous){
      assert(county||arizona);
      assert.equal(live.revision,county?'ecca6f6dbffe17f004018858fbf787dd4b8b2be5':'e0c0724bd4d2fc702430f4cdaa1f1cc2576ed48e');
    }
    const note=previous
      ? '<p>These display measurements are from build '+esc(live.revision.slice(0,8))+
        (county?', before the plant detail and gravel changes.':', before the juniper and Duck on a Rock changes.')+
        ' The offscreen measurements and images are from build '+esc(data.revision.slice(0,8))+'.</p>'
      : '';
    assert.deepEqual(live.races.map(r=>r.code),data.races.map(r=>r.code));
    assert.deepEqual(live.guides.map(g=>[g.code,g.stop,g.name]),data.guides.map(g=>[g.code,g.stop,g.name]));
    const all=[...live.guides,...live.races.flatMap(r=>[r.solo,r.split])];
    const ceiling=Math.max(100,Math.ceil(Math.max(...all.map(a=>a.max))/25)*25);
    const sample=(place,m)=>[...liveRow(place+frameStrip(m,ceiling*1000),m),m.max.toFixed(1)];
    const liveRaces=live.races.flatMap(({code,solo,split})=>{
      const title=courses.find(c=>c.code===code).name;
      return [sample(parkLine(locationFor(code))+link(courseKey(code),title),solo),sample(parkLine(locationFor(code))+title+' · Split',split)];
    });
    const paths=live.guides.map(g=>sample(departure(g.code,g.stop,g.name),g));
    const hds=['Run','FPS','Median (ms)','95th (ms)','Longest (ms)'];
    display=fold('Live races and guided drives'+(previous?' · earlier build':''),note+
      '<p>Each 16-second sample starts early in a race or guided drive. The game draws the scene and interface together at 3840 × 2160. FPS counts frames shown per second. The times show how long each frame stayed on screen. About one in twenty lasted as long as the 95th percentile or longer. The last column gives the longest pause between frames in that sample.</p>'+
      `<p>Read each strip from left to right. Each bar shows the longest frame in about a quarter second. Taller bars mean longer waits. The line marks 33.3 ms (30 fps). All strips run from 0 to ${ceiling} ms.</p>`+
      table(hds,liveRaces,series.name+' · Live races at 4K','numbers')+
      table(hds,paths,series.name+' · Live guided drives at 4K','numbers'),false,prefix+'-live');
  }
  return h((bend?'Big Bend':series.name)+' at 4K',
    `Each of the ${link('world/trips/'+trip,'four races')} was measured on ${esc(data.device)} at 3840 × 2160. Lower times leave more of the 33.3 ms frame budget at 30 fps for other work. These timings cover Metal drawing offscreen. They exclude the interface and display.`,
    'Solo covers 120 frames near the start. Split covers both cameras together, sampled from the grid to the finish with Metal validation enabled. The 90th percentile is the time that nine frames in ten stayed within.',
    table(['Course','Solo median','Solo 90th','Split median','Split 90th'],racing,'GPU time per frame in milliseconds','numbers'),
    '<div class="folds">'+display+(data.soloMotion?movingSolo(data,prefix):'')+(county||extended?movingSplit(data,prefix):'')+(prefix==='sierra'?sierraCamera(data):'')+(arizona?grandviewTiming(read):'')+fold('Guided drives · '+tours.length,
      '<p>GPU time in milliseconds for the first 120 frames of each guide. Follow the name to the starting view.</p>'+
      table(['Guide','Median','95th','99th'],tours,'Guided starts at 4K','numbers'),false,prefix+'-guide-timing')+
    fold('Background stability · '+still.length+' starts',
      '<p>Share of sampled pixels changing by more than 12 or 32 brightness levels in the same test used for races. Select a start to view its location.</p>'+
      table(['Location','Still >12','Moving >12','Moving >32'],still,'Explore background differences at 4K','numbers'),false,prefix+'-stability')+
    fold('Full-frame pans · '+frames.length+' views',
      '<p>These cameras pan across the same scene twice. The clock and the camera path match exactly. Only the sampling pattern changes. Each caption gives the share of pixels that differ across 32 pairs of full frames, including the water and the foreground. The gallery shows one still from each camera and the GPU time across the 64 frames.</p>'+
      gallery(frames),false,prefix+'-pans')+'</div>');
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
      `The ponderosas along ${link('world/courses/waca','Walnut Canyon Road')} keep the same branch tips as the kart approaches. At the visitor center the forest continues across the ravine. The distant trees follow the pattern of vegetation in aerial and satellite imagery.`,
      media('canyon/approach','Grand Canyon National Park, Arizona · The forked juniper on the right shoulder.'),
      `At the start of the ${link('sound/music#grandview-in-motion','Grandview approach')}, watch the juniper to the right of Maple. Seven branches carry fans of small leaves. The game draws the branch outlines farther down the road and adds the individual shoots up close.`,
      `Viewed from 16 directions, about a tenth of the juniper silhouette changes each time the game steps down a level of detail. Look for a little shimmer where the shoots cross bright sky. In the ${link('graphics/quality#how-stable-is-the-background','South Rim race test')}, ${measurement({code:'GRCA'},'moving').over12.toFixed(3)}% of the background pixels changed by more than 12 brightness levels across two runs of the same drive.`,
      columns(media('flight/jumb-ground','Jumbo Rocks · Low shrubs against granite.'),media('races/romo-motion','Rocky Mountain · Tree trunks against the bright shore.'))),
    h('Two roads in the same view',
      `At ${link('world/courses/burr#two-turns-below','Burr Trail')}, watch the gap along the left shoulder. The lower shelf is nearly 200 metres away. A kart there can occupy just a few pixels. The game keeps the field visible across the slope and lets the intervening rock hide it as the road turns.`,
      columns(media('staircase/stages-burr-return-drive','Chase · On the upper deck'),
              media('staircase/stages-burr-fold','Watch · The layers of the Fold')),
      'To check which karts are visible, the game draws the same view twice. The second pass removes distant racers. A patch around each projected driver position shows how much of the kart made it into the image. The two passes use the same camera, lighting and sampling pattern.'),
    h('Rock over water',
      `On the ${link('world/courses/mend#explore-views','Mendocino Headlands')} the bluff casts a shadow over an opening below. The ground survey records the top of the rock. A separate surface forms its underside. At ${link('world/courses/leoc#explore-views','Sequit Point')}, stand on South cove and look through both openings toward the Pacific.`,
      columns(media('california/mend-03-walk','Mendocino · Above the arch'),
              media('california/leoc-10-vista-golden','Leo Carrillo · From the waterline'))),
    h('The two canyon walls',
      `At ${link('world/courses/waca#explore-views','Walnut Canyon')} the limestone ledges sit just across the trees. At ${link('world/courses/grca#explore-views','Grandview Point')} the far rim is kilometres away. Up close, individual shelves cast shadows. At a distance, long bands of color carry the shape of the cliffs across the view.`,
      gallery([
        ['arrivals/WACA-8','Walnut Canyon · The wooded spur between two bends'],
        ['canyon/waca-09-vista-golden','Walnut Canyon · Limestone steps across the ravine'],
        ['arrivals/GRCA-6','Grand Canyon · Looking past Horseshoe Mesa'],
        ['arrivals/GRCA-1','Duck on a Rock · The pale lip and a juniper on the west shelf'],
        ['canyon/grca-10-vista-night','Desert View · The Watchtower after dark']
      ])),
    h('From the Chisos to the river',
      `A single ground survey carries all four Big Bend entrances. The road uses a 2 m grid near the kart. A 16 m grid covers the wider landscape and 32 m samples extend the skyline. From ${link('world/courses/ross#the-far-rim','Sotol Vista')}, look over the nearer ridges for a notch 23.51 km away.`,
      gallery([
        ['texas/chis-03-vista-golden','Panther Pass · The wooded slopes below Casa Grande'],
        ['texas/ross-01-vista-golden','Sotol Vista · The notch above Kit Mountain'],
        ['texas/elen-06-vista-golden','Terlingua Creek · The river below the notch'],
        ['texas/elen-04-vista-night','Santa Elena · The two shoulders at night']
      ])),
    h('The far side of the valley',
      'The Joshua Tree horizon uses an elevation grid sampled every 128 metres across a region about 123 kilometres wide. That grid supplies distant silhouettes. The wheels still use the detailed ground nearby.',
      'In southern Utah, separate rock formations rise above the terrain. From the road the outline matters first. The cuts and fallen rock at the base become visible as the camera closes in.',
      media('utah/02-view','Muley Point · Looking across several layers of terrain.')),
    [r+'RegionStream.swift',r+'RegionDraws.swift',r+'RegionTowers.swift',r+'Horizon.swift',r+'CedarMesa.h',r+'Staircase.h',r+'CanyonCountry.h','apple/Parkbound/RaceVerification.swift','game-guide/measurements/staircase-fold.json',r+'California.h','web/gpu/parks/california/windows.py','web/gpu/parks/california/tidewater.py',r+'Arizona.h','web/gpu/parks/grand_canyon/botany.py','web/gpu/parks/grand_canyon/scatter.py','web/gpu/parks/grand_canyon/limestone.py','web/gpu/parks/grand_canyon/verify.py']),

  page('graphics/light','Lighting, shadows & weather',
    'Day, golden hour and night shift the direction and color of the light. Weather changes what the player can see beyond the kart and how the road responds.',
    comparison('Skull Rock','study/day','study/night','Night'),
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
    h('Island forecasts',
      'The road through the ginger and the path beside Waihonu Pond both catch passing rain. At the rim, mist softens the far wall of the crater. Below the switchbacks the wet road reflects the sky.',
      gallery([
        ['island/akak-04-road-local','Ginger bend · Passing rain.'],
        ['island/hilo-00-road-local','Waihonu Pond · Bay shower.'],
        ['island/havo-03-road-local','Steam Vents · Crater mist.'],
        ['island/cocr-07-road-local','Looking inland · Trade shower.']
      ])),
    h('Weather in Big Bend',
      'The dust stays on the low roads at Boquillas and Ross Maxwell. The Chisos have their own mountain shower. On the riverbank at Santa Elena, mist softens the base of the wall.',
      gallery([
        ['texas/boqu-04-road-local','Canyon floor · Dust along the bank'],
        ['texas/chis-01-road-local','Oak woodland · Mountain shower'],
        ['texas/ross-03-road-local','Double back · Dust above the road cut'],
        ['texas/elen-06-road-local','Terlingua Creek · River mist']
      ])),
    h('High Sierra',
      'Mist softens the far trees on the Generals Highway. A sun shower wets the road through Kings Canyon. On Tioga Road, snow shortens the view across the meadow.',
      gallery([['sierra/sequ-00-road-local','Giant Forest · Grove mist'],['sierra/kica-00-road-local','Kings Canyon · Sun shower'],['sierra/tiog-00-road-local','Tioga Pass · Pass snow']]),
      'At Moro Rock the rails cast long shadows across the steps at golden hour. After dark the granite still catches enough light to follow the path up to the summit.',
      comparison('Moro Rock','sierra/sequ-07-vista-golden','sierra/sequ-07-vista-night','Night','Golden hour')),
    h('Pacific Passage',
      'The slope on the far side of Diablo Lake fades into mist. The rain at Deception Pass leaves the bridge deck glossy. At Ebey’s Landing, sea fog can hide the next barn.',
      gallery([['passage/diab-00-road-local','Diablo Lake · Mountain mist'],['passage/decp-00-road-local','Deception Pass · Channel rain'],['passage/ebey-00-road-local','Ebey’s Prairie · Sea fog']])),
    h('Canyon Country',
      'Wind moves across the exposed rim at Goosenecks. Dust cuts the contrast between the nearer towers and the far cliffs in the valley. At Natural Bridges, look for the wet road under a bright sky.',
      gallery([
        ['mesa/goos-00-road-local','San Juan overlook · Rim wind'],
        ['mesa/vall-00-road-local','Castle Butte · Dust gusts'],
        ['mesa/moki-00-road-local','The shelf · High wind'],
        ['mesa/nabr-00-road-local','Owachomo Bridge · Sun shower']
      ]),
      comparison('Under Owachomo','mesa/nabr-11-vista-golden','mesa/nabr-11-vista-night','Night','Golden hour')),
    h('The Grand Staircase',
      'The Bryce rim gets snow. On the high road above Calf Creek, wind blows across the double yellow line. Long Canyon gets passing sun showers, and gusts lift sand on the way down Burr Trail.',
      gallery([
        ['staircase/amph-06-road-local','Inspiration Point · Snow on the high rim'],
        ['staircase/hogb-08-road-local','Pale domes · High wind'],
        ['staircase/lcyn-00-road-local','Long Canyon · Sun shower'],
        ['staircase/burr-06-road-local','Two turns down · Sand gusts']
      ]),
      `At ${link('world/courses/lcyn#slickrock-camp','Slickrock camp')} the lantern stays near the tent. The sky brightens behind the peaks, then the light reaches the ground. The photograph saves the moment in the sequence along with the lens and position.`,
      comparison('Slickrock camp','staircase/lcyn-08-vista-golden','staircase/lcyn-08-vista-night','Night','Golden hour')),
    h('California coast',
      'In the redwoods, mist softens the second row of trunks. At Mendocino it settles over the village. Farther south, a shower at Leo Carrillo catches the sun on the pavement.',
      gallery([
        ['california/bald-04-road-local','Redwood · Grove mist in the old growth'],
        ['california/mend-05-road-local','Mendocino · Sea fog on Main Street'],
        ['california/psur-09-road-local','Point Sur · Coast mist'],
        ['california/leoc-08-road-local','Arroyo Sequit · Sun shower below the highway']
      ]),
      'From the same camera at Point Sur, watch the change in the lantern glass and the light that reaches the gallery rail after dark.',
      comparison('Point Sur','arrivals/PSUR-11','california/psur-11-vista-night','Night')),
    h('Northern Arizona',
      'A pine shower crosses the clearing on Walnut Canyon Road. Cinder gusts at Sunset Crater give way to blowing dust at Wupatki. The local forecast on the South Rim brings snow.',
      gallery([
        ['canyon/waca-04-road-local','Walnut Canyon · Pine shower in the clearing'],
        ['canyon/boni-09-road-local','Sunset Crater Volcano · Cinder gusts at Lenox view'],
        ['canyon/wupa-05-road-local','Wupatki · Dust gusts at Doney view'],
        ['canyon/grca-03-road-local','Grand Canyon · Snow at the Grandview turn']
      ])),
    h('Cinder Hills',
      `Look halfway up the slope at ${link('world/courses/sucr#explore-views','Sunset Crater Volcano National Monument')}. The cinders turn red as the sun drops. Across the valley, soft shadows anchor the pines and junipers to the hillside.`,
      comparison('Cinder Hills','arrivals/BONI-7','canyon/boni-07-vista-golden','Golden hour')),
    h('Mist below Pinnacles',
      media('ridge/shen-04-view','Skyline Drive · Looking out from Pinnacles.'),
      'The near slope drops away into mist. The next ridge rises clear of it. The game uses the height of the surveyed terrain and the camera to work out how much mist lies between you and each hillside. Fly down into the valley and the same layer closes around you.'),
    h('Shadows in motion',
      'A shadow map describes the ground and objects visible from the light. The race camera snaps the light’s sampling grid to the scene to reduce crawling edges as it moves. At Cook’s Meadow the game draws the tree shadows on every frame and holds their grid in place for up to 14 metres. Near the wheels, contact shading keeps the kart visually attached to the road.',
      columns(media('split/split-golden','Bryce Canyon · Split screen at golden hour.'),media('split/split-rain','Yosemite · Twin views in rain.'))),
    ['apple/Parkbound/Conditions.swift',r+'Climate.h',r+'California.h',r+'Arizona.h',r+'CinderShade.swift',r+'BlueRidge.h',r+'Renderer.swift',r+'Film.metal',r+'Forecast.metal']),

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
    regionalTimings('sierra'),
    regionalTimings('passage'),
    regionalTimings('mesa'),
    regionalTimings('staircase'),
    regionalTimings('california'),
    regionalTimings('canyon'),
    regionalTimings('bend'),
    regionalTimings('island'),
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
    ['apple/Tests/HighSierra4K.sh','game-guide/measurements/high-sierra-gpu.json','game-guide/measurements/sierra-explore-motion.json','game-guide/measurements/sierra-camera.json','game-guide/tools/check_sierra_motion.py','apple/Parkbound/RaceSession.swift','apple/Tests/PacificPassage4K.sh','game-guide/measurements/pacific-passage-gpu.json','game-guide/measurements/passage-explore-motion.json','apple/Tests/CanyonCountry4K.sh','game-guide/measurements/canyon-country-gpu.json','game-guide/measurements/mesa-explore-motion.json',...(mesaDisplay?['game-guide/measurements/canyon-country-4k.json']:[]),
      'apple/Tests/GrandStaircase4K.sh','game-guide/measurements/grand-staircase-gpu.json','game-guide/measurements/staircase-explore-motion.json',...(staircaseDisplay?['game-guide/measurements/grand-staircase-4k.json']:[]),'apple/Tests/California4K.sh','game-guide/measurements/california-dreamin-gpu.json',...(californiaDisplay?['game-guide/measurements/california-dreamin-4k.json']:[]),'game-guide/measurements/california-explore-motion.json','apple/Tests/GrandCanyon4K.sh','game-guide/measurements/grand-canyon-country-gpu.json','game-guide/measurements/grand-canyon-country-4k.json','game-guide/tools/measure-ridge.mjs','game-guide/measurements/canyon-explore-motion.json','game-guide/tools/GrandviewReview.swift','game-guide/measurements/grandview-lift.json','apple/Tests/BigBend4K.sh','game-guide/measurements/far-west-texas-gpu.json','game-guide/measurements/bend-explore-motion.json','apple/Tests/BlueRidge4K.sh','apple/Tests/IslandTime4K.sh','game-guide/measurements/island-time-gpu.json','game-guide/measurements/island-views.json','game-guide/measurements/island-explore-motion.json','apple/Platform/DisplayCadence.swift','apple/Platform/Application.swift',r+'Film.metal','apple/Parkbound/RaceVerification.swift','apple/Tests/test-stability.py','apple/Parkbound/RaceMovie.swift','apple/README.md'])
];
