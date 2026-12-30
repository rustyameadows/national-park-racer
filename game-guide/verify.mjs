// Check the same output a reader receives, including fragments inside folded entries.
import {existsSync,statSync,openSync,readSync,closeSync,readFileSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join,resolve} from 'node:path';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
import './build.mjs';
import {icons,iconURL,faces,badges} from './src/icon-index.mjs';
import {editions,samples as typeSamples,studyURL,studyImage} from './content/type-study.mjs';
import {groups as screenGroups,screens as macScreens,views as macViews,screenURL} from './content/screens.mjs';
import {routes,areas,stops,courseKey,otherRaces} from './src/atlas.mjs';
import {locationFor} from './src/locations.mjs';
import {esc,locationLine,parkLine} from './src/blocks.mjs';
import {courses,route,read,ridge,islands,texas,canyon,california,californiaDisplay,staircase,staircaseDisplay,sierra,passage,mesa,mesaDisplay} from './src/game.mjs';
import {atlasFor} from './src/guide-maps.mjs';
import {raceViews as sceneReadings} from './src/race-views.mjs';
import {terrain,bendNames,bryceRelief,courseLayers} from './src/route-maps.mjs';
import {createHash} from 'node:crypto';

const base=fileURLToPath(new URL('./_site/',import.meta.url));
const host='http://127.0.0.1:'+(process.env.PORT||4178);
const from=p=>readFileSync(join(base,p),'utf8');
const docs=JSON.parse(from('index.js').slice('window.bookIndex='.length,-1));
const pages=new Map(),assets=new Set(),sourceLinks=new Map();
let links=0, photos=0, clips=0, sounds=0;
const articles=docs.filter(d=>d.number!==null);
assert.deepEqual(articles.map(d=>d.number),Array.from({length:60},(_,i)=>i+1));
const chapters=docs.filter(d=>d.overview);
assert.equal(chapters.length,12);
assert.equal(new Set(chapters.map(d=>d.chapter)).size,chapters.length);
const atlas=docs.filter(d=>d.kind),book=docs.filter(d=>!d.kind);
assert(docs.every(d=>d.number||d.overview||(d.kind && d.chapter==='The World' && d.number===null)));
assert.equal(atlas.length,routes.length+stops.filter(s=>!s.race).length+courses.length+4);
assert.equal(atlas.filter(d=>d.kind==='Trip').length,routes.length);
assert.equal(atlas.filter(d=>d.kind==='Preview').length,stops.filter(s=>!s.race&&!s.explore).length);
assert.equal(atlas.filter(d=>d.kind==='Explore').length,stops.filter(s=>!s.race&&s.explore).length);
for(const path of ['/','/characters/overview/','/driving/karts/']){
  assert(chapters.some(ch=>ch.path===path && ch.number),path+' must reuse the existing overview');
}
assert.equal(new Set(docs.map(d=>d.path)).size,docs.length);
assert.equal(docs.find(d=>d.path==='/progression/freestyle/').title,'Earn all Freestyle stamps');
for(const [i,{path,chapter,overview,subjects}] of docs.entries()){
  const html=from(path+'index.html');
  assert(html.includes(' · Parkbound Game Guide</title>') && html.includes('placeholder="Search the Game Guide"'),path+' guide title and search');
  assert.equal(html.match(/<em>Game Guide<\/em>/g)?.length,2,path+' desktop and compact titles');
  const home=chapters.find(d=>d.chapter===chapter);
  assert.equal(home.title,chapter);
  assert.equal(html.match(/<a href="([^"]+)" class="trail"/)?.[1],home.path,path);
  if(overview){
    const body=html.split('<div class="story">')[1].split('<nav aria-label="Turn page"')[0];
    for(const item of docs.filter(d=>d.chapter===chapter&&!d.overview&&(!d.kind||d.kind==='Index'||d.kind==='Trip'||d.kind==='Stage'||d.kind==='Circuit'))){
      assert(body.includes('href="'+item.path+'"'),path+' missing '+item.path);
    }
  }
  assert(!/\b(?:undefined|NaN|FIXME|TODO|TBD)\b/.test(html),path);
  assert(!/<[^>]+\sstyle\s*=/i.test(html),path+' has inline styles blocked by the local server');
  const ids=Array.from(html.matchAll(/\bid="([^"]+)"/g),m=>m[1]);
  assert.equal(new Set(ids).size,ids.length,'Duplicate id in '+path);
  for(const {id} of subjects)assert(ids.includes(id),path+'#'+id);
  assert.equal(html.match(/<h1\b/g)?.length,1,path);
  const current=Array.from(html.matchAll(/<a href="([^"]+)" aria-current="page"/g),m=>m[1]);
  assert.deepEqual(current,[path],path);
  const nav=html.split('<nav aria-label="Chapters">')[1].split('</nav>')[0];
  assert.deepEqual([...nav.matchAll(/<a href="([^"]+)"/g)].map(m=>m[1]),docs.map(d=>d.path),path);
  const heads=[...nav.matchAll(/<a href="([^"]+)"[^>]* class="chapter-link">.*?<\/a>\s*<details name="chapters"( open)?>\s*<summary aria-label="Pages in /g)];
  assert.deepEqual(heads.map(m=>m[1]),chapters.map(ch=>ch.path),path);
  assert.deepEqual(heads.filter(m=>m[2]).map(m=>m[1]),[home.path],path);
  const series=docs[i].kind?atlas:book;
  const position=series.indexOf(docs[i]);
  for(const [rel,j] of [['prev',position-1],['next',position+1]]){
    const expected=series[j]?.path??(series===atlas?'/world/':undefined);
    assert.equal(html.match(new RegExp('rel="'+rel+'" href="([^"]+)"'))?.[1],expected,path);
  }
  pages.set(path,{html,ids:new Set(ids)});
}
const redirects=stops.filter(s=>s.course).map(s=>{
  const path='/world/stops/'+s.id+'/';
  const text=from(path+'index.html');
  assert(text.includes('href="/'+s.key+'/"')&&text.includes('src="/course-link.js"'),path);
  return path;
});
const bodyOf=key=>pages.get('/'+key+'/').html.split('<div class="story">')[1].split('<nav aria-label="Turn page"')[0];
for(const [path,ids] of [['/world/map/',['itineraries','from-a-route-to-the-road']],['/world/real-places/',['from-a-trail-to-a-circuit','what-each-source-contributes','the-road-under-the-wheels','shaping-the-face','moki-dugway']]]){
  for(const id of ids)assert(pages.get(path).ids.has(id),path+'#'+id);
}
assert(pages.get('/progression/records/').ids.has('full-trip-bests'));
for(const image of ['bests','solo-best','split-best']){
  assert(bodyOf('progression/records').includes('/images/records/canyon-country-'+image+'.webp'),image);
}
assert(bodyOf('playing-together/split-screen').includes('/progression/records/#full-trip-bests'));
function checkHeading(key,location){
  const path='/'+key+'/',doc=docs.find(d=>d.path===path);
  assert.equal(doc.location,location,path+' search');
  const lead='<div class="park-line">'+esc(locationLine(location,doc.title))+'</div><h1';
  assert(pages.get(path).html.includes(lead),path+' park above the name');
}
function checkSheet(html,t){
  const map=html.split('src="/atlas/'+t.id+'-base.webp"')[1]?.split('</svg>')[0];
  assert(map,t.id+' relief sheet');
  const labels=map.split('class="map-caption"').slice(1).map(g=>g.split('</g>')[0]);
  assert.equal(labels.length,t.stops.length,t.id+' labels');
  for(const [i,s] of t.stops.entries()){
    const text=Array.from(labels[i].matchAll(/<text [^>]+>([^<]+)<\/text>/g),m=>m[1]);
    assert.deepEqual(text,[s.mapLocation,s.compact,s.mapName].map(esc),s.id+' park, state and stop');
  }
}
// A valid file link can still be the wrong source for a particular park.
function checkDecision(html,slug){
  const brief='https://github.com/rustyameadows/national-park-racer/blob/main/docs/road-trips/research/'+slug+'/brief.md';
  const targets=Array.from(html.matchAll(/<a href="([^"]+)"[^>]*>Route decisions\b/g),m=>m[1]);
  assert.deepEqual(targets,[brief],slug+' route decisions');
}
for(const t of routes){
  const html=bodyOf(t.key),directory=bodyOf('world/map');
  const strip=html.match(/<nav class="field-itinerary"[^>]*>([\s\S]*?)<\/nav>/)?.[1];
  assert(strip&&html.indexOf(strip)<html.indexOf('id="stops"'),t.id+' strip above map');
  assert.deepEqual([...strip.matchAll(/<a href="([^"]+)"/g)].map(m=>m[1]),t.stops.map(s=>'/'+s.key+'/'),t.id+' strip order');
  for(const s of t.stops)assert(strip.includes(parkLine(s.location,s.name)),s.id+' strip park label');
  checkSheet(html,t);
  checkSheet(directory,t);
  assert(html.includes('href="/atlas/'+t.id+'.webp"'),t.id+' original sheet');
  const lists=html.split('<ol class="pin-list">').slice(1).map(list=>list.split('</ol>')[0]);
  assert.equal(lists.length,3,t.id+' map keys');
  checkDecision(html,'trip/'+t.id);
  for(const s of t.stops){
    const link='href="/'+s.key+'/"',line=parkLine(s.location,s.name);
    const [x,y,w]=s.captionBox;
    assert.deepEqual(s.box,[x,y,w,48],s.id+' · refresh the Mac and book atlas together');
    assert(x>0&&x+w<754&&y>0&&y+48<486,s.id+' caption outside sheet');
    for(const other of t.stops){
      const [a,b]=other.center,[l,u,width]=other.captionBox;
      assert(Math.hypot(Math.max(0,x-a,a-x-w),Math.max(0,y-b,b-y-48))>=21,s.id+' covers '+other.id);
      if(s!==other)assert(x+w<l||l+width<x||y+48<u||u+48<y,s.id+' overlaps '+other.id);
    }
    for(const list of lists)assert(list.includes(link)&&list.includes(line+'<strong>'+esc(s.name)+'</strong>'),s.id+' stop list');
    assert(directory.includes(link)&&directory.includes(line+esc(s.name)),s.id+' directory');
    checkHeading(s.key,s.location);
    checkDecision(bodyOf(s.key),s.id);
    assert(bodyOf(s.key).includes('href="/'+t.key+'/"'),s.key+' back to trip');
    if(!s.race)checkSheet(bodyOf(s.key),t);
  }
}
const abbott=pages.get('/world/courses/abbt/').html;
assert.match(abbott,/Blue Ridge Parkway · Virginia<\/div><h1\b[^>]*>Abbott Lake<\/h1>/);
assert(abbott.includes('Peaks of Otter · Stop 2 of 4'));
for(const [name,record] of Object.entries(courseLayers)){
  assert(record.source.tiles.length&&record.source.tiles.every(tile=>tile.url.startsWith('https://imagery.nationalmap.gov/')&&tile.tiff.length===64),name+' NAIP map source');
}
const referencePhotos=JSON.parse(read('game-guide/measurements/course-photos.json'));
const soloStudyURLs=otherRaces.map(({code})=>JSON.parse(read('geography/tour/routes/'+code+'.json')).url);
const newFilmNames=new Set(['mojave-madness',...otherRaces.map(c=>c.code.toLowerCase())]);
const {stations:filmFrames,quality}=JSON.parse(read('game-guide/measurements/course-films.json'));
assert.deepEqual(new Set(Object.keys(quality)),newFilmNames);
for(const [name,metric] of Object.entries(quality)){
  const movie=readFileSync(new URL('./movies/'+name+'.mp4',import.meta.url));
  assert.equal(createHash('sha256').update(movie).digest('hex'),metric.sha256,name+' review this encode');
  assert.equal(metric.frames,filmFrames[name==='mojave-madness'?'Mojave':name.toUpperCase()].length,name+' measured frame count');
  assert(metric.minPSNR_Y>=38&&metric.minSSIM>=.96,name+' compare with the native master');
}
const distances=html=>html.match(/data-film-stations="([,\d.]+)"/)[1].split(',').map(Number);
const archives=JSON.parse(read('game-guide/measurements/course-archive.json')).reels;
for(const [slug,record] of Object.entries(archives)){
  const movie=readFileSync(new URL('./movies/'+slug+'.mp4',import.meta.url));
  assert.equal(record.sha256,createHash('sha256').update(movie).digest('hex'),slug+' check the Watch timeline');
}
for(const trip of routes.filter(t=>t.stops.every(s=>s.race))){
  const html=bodyOf(trip.key);
  const ids=trip.stops.map(s=>s.race),data=distances(html);
  const file=html.match(/<source src="\/movies\/([a-z-]+)\.mp4"/)[1];
  const archive=archives[file];
  assert(html.includes('data-filmed="'+ids.join(',')+'"'),file+' races');
  assert(html.includes('class="frame-link"')&&html.includes('data-frame>1</span> / '+data.length),file+' seek controls');
  const cuts=[...html.matchAll(/data-cue="([\d.]+)"/g)].map(m=>+m[1]*60);
  assert.equal(cuts.length,ids.length,file+' number of clips');
  if(archive)assert.deepEqual(archive.cuts.map(c=>c.code),ids,file+' original shots');
  let start=0;
  for(const [index,s] of trip.stops.entries()){
    assert.equal(start,cuts[index],s.race+' film cue');
    const course=bodyOf(s.key),shot=data.slice(start,cuts[index+1]??data.length);
    assert(course.includes('href="/'+trip.key+'/?frame='+(start+1)+'#four-races-in-motion"'),s.race+' link to correct shot');
    assert.equal(shot.length,archive?.cuts[index].metres.length??180,s.race+' frame count');
    const length=JSON.parse(course.match(/data-samples="([^"]+)"/)[1]).at(-1)[4];
    assert(shot[0]>=0&&shot.at(-1)<=length&&shot.every((value,f)=>!f||(value>=shot[f-1]&&value-shot[f-1]<1)),s.race+' on map');
    start+=shot.length;
  }
}
// These two older mixes measured the road in three dimensions. Convert
// each new map position back to a road distance independently.
function verifyRoadLog(html,mix){
  const codes=html.match(/data-filmed="([A-Z,]+)"/)[1].split(',');
  const tracks=codes.map(c=>route(c));
  const metres=distances(html);
  assert.equal(metres.length,mix.length);
  for(const [i,d] of metres.entries()){
    const {samples,scale}=tracks[Math.floor(i/180)];
    const j=samples.findIndex(s=>s.metres>=d);
    const a=samples[j-1],b=samples[j];
    const station=a.station+(b.station-a.station)*(d-a.metres)/(b.metres-a.metres);
    assert(Math.abs(mix[i][0]-station/scale)<.01,codes.join(',')+' distance at '+i);
  }
}
const courseRecords=JSON.parse(read('game-guide/measurements/course-frames.json')).views;
const desk=bodyOf('world/courses');
assert(desk.includes('id="standalone-courses"'));
function verifyFilm(html,id,codes){
  const values=filmFrames[id];
  assert.equal(values.length,codes.length*180);
  assert(html.includes('data-filmed="'+codes.join(',')+'"')&&html.includes('data-film-stations="'+values.join(',')+'"'),id+' film positions');
  assert.equal((html.match(/data-cue="/g)??[]).length,codes.length,id+' film cuts');
  assert(html.includes('class="frame-link"')&&html.includes('data-frame>1</span> / '+values.length));
}
verifyFilm(bodyOf('world/trips/mojave-madness'),'Mojave',['JOTR','AMBO','KELS','ARTD']);
for(const c of courses){
  const html=bodyOf(courseKey(c.code));
  checkHeading(courseKey(c.code),locationFor(c.code));
  for(const index of ['world/courses','racing/rules','progression/records']){
    assert(bodyOf(index).includes(parkLine(locationFor(c.code))),index+' '+c.code);
  }
  const map=terrain(c.code);
  assert(html.includes('/'+(map.folder??'references')+'/'+map.file)&&html.includes('data-samples='),c.code);
  const rows=JSON.parse(html.match(/data-samples="([^"]+)"/)[1]);
  assert(rows.length>400&&rows[0][4]===0&&rows.every((r,i)=>!i||r[4]>rows[i-1][4]),c.code);
  assert.equal((rows.at(-1)[4]/1609.344).toFixed(2),c.miles);
  assert.equal(rows[0][0]===rows.at(-1)[0]&&rows[0][1]===rows.at(-1)[1],!c.stage);
  assert(bodyOf('racing/rules').includes('/'+courseKey(c.code)+'/'));
  const code=c.code,short=code.toLowerCase();
  const positions=JSON.parse(html.match(/data-stations="([^"]+)"/)[1]);
  const jumps=[...html.matchAll(/data-sample="(\d+)"/g)].map(m=>+m[1]);
  assert.equal(new Set(jumps).size,jumps.length,code+' duplicate profile button');
  assert(jumps.every((n,i)=>rows[n]&&(!i||jumps[i-1]<n)),code+' profile order');
  assert(html.includes('data-overhead=""')&&html.includes('data-course-layer="satellite"')&&html.includes('data-course-layer="game"'),code+' both map layers');
  assert(html.includes('id="grid-weather"')&&html.includes('/'+short+'-grid.webp')&&html.includes('/'+short+'-grid-local.webp'),code+' weather comparison');
  assert.equal(positions.length,sceneReadings[code].length,code+' readings');
  assert.equal((html.match(/data-caption="Race view · /g)??[]).length,positions.length,code+' race gallery');
  assert(positions.every((p,i)=>rows[p]&&(!i||p>positions[i-1])&&html.includes('>'+esc(sceneReadings[code][i])+'</span>')),code+' gallery captions');
  const show=courseRecords[code];
  if(show){
    assert.equal(positions.length,show.frames.length);
    for(const [i,[key]] of show.frames.entries()){
      assert(html.includes('src="/images/courses/stages-'+key.toLowerCase()+'.webp"')&&
             html.includes('data-caption="Race view · '+(rows[positions[i]][4]/1609.344).toFixed(2)+' mi"'),key);
    }
  }
  if(otherRaces.includes(c)){
    assert(!html.includes('id="explore-paths"')&&!html.includes('data-guide-stop='),code+' race only');
    assert(html.includes('id="park-and-course"')&&html.includes('/references/trails/'+referencePhotos[code].file));
    assert.equal(html.match(/class="trail-map"/g)?.length,2,code+' complete trail and detail');
    assert(html.includes('id="trail-detail"')&&html.includes('href="?metres=')&&
           html.includes('src="/movies/'+short+'.mp4"')&&html.includes('id="on-the-course"'),code+' standalone page');
    verifyFilm(html,code,[code,code]);
  }
}
for(const code of ['JOTR','AMBO','KELS','ARTD','SHEN','ABBT','LINN','SMKY']){
  const {key}=stops.find(s=>s.explore===code);
  const html=bodyOf(key),chart=atlasFor(code),id=code.toLowerCase();
  const material=JSON.parse(read('game-guide/.work/paths/'+code+'.json'));
  assert(pages.get('/'+key+'/').html.includes('src="/field.js"'),code+' Explore controls');
  assert(html.includes('id="explore-paths"')&&html.includes('/references/courses/'+id+'-area.webp')&&
         html.includes('/references/courses/'+id+'-map.webp'),code+' Explore layers');
  assert(html.includes('id="park-and-course"'),code+' site and gameplay');
  if(code==='JOTR')assert(html.includes('/jotr-skull.webp')&&html.includes('/jotr-valley-map.webp'));
  assert.equal(chart.sha256,material.digest);
  const items=[...html.matchAll(/data-guide-stop="(\d+)"[^>]*data-samples="([^"]+)"/g)];
  assert.equal(items.length,chart.guides.length,code+' guide count');
  for(const [i,g] of chart.guides.entries()){
    const p=JSON.parse(items[i][2]),origin=chart.stops[g.stop];
    assert.equal(+items[i][1],g.stop);
    assert.deepEqual(p,material.paths[i]);
    assert(p[0][2]===0&&Math.abs(p.at(-1)[2]-g.span)<.01&&p.every((q,k)=>!k||p[k-1][2]<q[2]),g.title);
    assert(Math.hypot(p[0][0]-origin.x,p[0][1]-origin.z)<(ridge[code]?0.012:1.52),code+' guide origin');
  }
  for(const {i} of chart.stops){
    assert(html.includes('id="image-'+id+'-'+i+'"'),code+' start '+i);
    if(!ridge[code])assert(html.includes('src="/images/courses/'+id+'-'+i+'.webp"'),code+' native start '+i);
  }
}
console.log('Checked all race profiles, weather pairs, standalone trails and Explore controls.');
const areaDirectory=docs.find(d=>d.path==='/world/areas/');
for(const a of areas){
  assert(pages.get('/world/areas/').ids.has(a.id));
  assert.equal(areaDirectory.subjects.find(s=>s.id===a.id).location,a.location,a.id);
  assert(bodyOf('world/areas').includes(parkLine(a.location)+'<h3>'),a.id);
}
const dugway=bodyOf('world/courses/moki');
const muley=locationFor('muley-point');
assert(dugway.includes('aria-haspopup="dialog">'+parkLine(muley)+'<strong>12 &nbsp; Muley Point'));
for(const view of ['image-moki-11','image-moki-11-walk']){
  const tag=dugway.split('id="'+view+'"')[1].split('>')[0];
  assert(tag.includes('data-location="'+muley+'"'),view+' park');
}
console.log(`Checked park and state labels for ${routes.length} itineraries, ${stops.length} stops, ${courses.length} courses and ${areas.length} Explore areas.`);
const real=bodyOf('world/real-places');
assert.equal((real.match(/class="match"/g)??[]).length,3);
assert(!real.includes('<video'));
assert(real.includes('data-carving="/stone.bin"'));
const mesh=readFileSync(join(base,'stone.bin'));
assert.equal(mesh.subarray(0,4).toString(),'PB01');
let offset=4;
for(let stage=0;stage<2;stage++){
  const vertices=mesh.readUInt32LE(offset),indexCount=mesh.readUInt32LE(offset+4);
  assert(vertices>1000 && indexCount%3===0 && indexCount>=vertices);
  offset=(offset+8+vertices*10+3)&~3;
  for(let k=0;k<indexCount;k++,offset+=4)assert(mesh.readUInt32LE(offset)<vertices);
}
assert.equal(offset,mesh.length);
// Read the generated viewer with the same names, profiles and original
// raster fingerprints as the deposited studies.
const registerFile=from('registers.js');
const registers=JSON.parse(JSON.parse(registerFile.slice('window.parkRegisters=JSON.parse('.length,-2)));
const research=p=>JSON.parse(read('geography/fieldwork/blue-ridge/'+p));
const {stops:cases,lines}=research('fieldbook.json');
const plates=research('data/photos.json').photos;
const {aerial}=research('data/rasters.json');
const {grids}=research('terrain/grids.json');
const archive=bodyOf('world/archive');
assert(registers.sources.length>=11000 && registers.places.JOTR && registers.camps.length>500);
assert(archive.includes(registers.sources.length.toLocaleString('en-US')));
assert(registers.places.JOTR.guide.includes('game-guide/WORLD.md'),'Game Guide in the park archive');
for(const [key,sections] of Object.entries(registers.places)){
  assert(archive.includes('data-entry="'+key+'"'));
  for(const file of Object.values(sections).flat())assert(existsSync(join('..',file)),file);
}
for(const [path] of registers.sources)assert(existsSync(join('..',path)),path);
for(const id of Object.keys(cases)){
  const {key,race,explore}=stops.find(s=>s.id===id);
  const page=bodyOf(key), atlas=ridge[explore].atlas;
  // The course camera and the arrival gallery can have different codes.
  // In particular the Fighting Creek race and the new Smokies survey do.
  assert.equal(key,courseKey(race));
  assert(page.includes('src="/images/ridge/stages-'+race.toLowerCase()+'-'),id);
  assert(bodyOf('world/trips/blue-ridge-run').includes('src="/images/parks/'+explore+'.webp"'),id);
  assert(page.includes(atlas.stops.length+' Explore starts · '+atlas.guides.length+' guides'),id);
  assert(page.includes('id="park-and-course"'),id+' photograph and game');
  const pictures=Array.from(page.split('id="park-and-course"')[0].matchAll(/src="\/images\/arrivals\/([^"]+)"/g),m=>m[1]);
  assert.deepEqual(pictures,atlas.stops.map(a=>explore+'-'+a.i+'.webp'),id);
  for(const shot of pictures){
    assert(readFileSync(join(base,'images/arrivals',shot)).equals(readFileSync(join('../web/ui/art/places',shot))),shot);
  }
  assert(page.includes('id="explore-study"'));
  const choices=research('fieldbook.json').visits[id];
  assert.equal(page.match(/data-visit=/g)?.length,choices.length);
  for(const [key,,photo] of choices)assert(page.includes('data-scene="'+key+'"')&&page.includes('/field/orthos/'+photo+'.jpg'));
  if(id==='great-smoky-mountains')assert(page.includes('id="valley"')&&page.includes('data-valley='));
  assert.equal(page.match(/data-choice=/g)?.length,2);
  for(const name of cases[id].pair){
    const match=page.split('id="option-'+name+'"')[1];
    const rows=JSON.parse(match.match(/data-series="([^"]+)"/)[1].replaceAll('&quot;','"'));
    const line=lines[name];
    assert(rows.length>200&&rows.every(([d,x,y],i)=>(i?d>=rows[i-1][0]:d===0)&&x>=0&&y>=0),name);
    for(const m of line.moments)assert(rows.some(r=>r[5]===m.at)&&match.includes(escTitle(m.title)),name+' '+m.title);
    assert(match.includes('/field/orthos/'+line.aerial+'.jpg'));
    assert(match.includes('/field/terrain/'+line.terrain+'.webp'));
  }
}
function escTitle(title){return title.replaceAll('&','&amp;');}
assert(bodyOf('world/field-guide').includes('id="deck-study"'));
assert(bodyOf('world/trips/blue-ridge-run').includes('class="field-itinerary"'));
assert(bodyOf('world/trips/blue-ridge-run').includes('src="/movies/blue-ridge.mp4"'));
assert(bodyOf('graphics/quality').includes('id="guided-timing"'));
const sources=Object.values(JSON.parse(read('game-guide/measurements/sources.json')));
const island=p=>JSON.parse(read('geography/fieldwork/island-time/'+p));
const photosByName=island('data/photos.json').photos;
const islandSheets={...island('maps/sheets.json'),island:island('maps/island.json')},plans=island('profiles/options.json');
const observed=JSON.parse(read('game-guide/measurements/island-lines.json')).courses;
const overhead=JSON.parse(read('game-guide/measurements/island-plans.json'));
const tour=JSON.parse(read('game-guide/measurements/island-frames.json'));
assert.equal(tour.revision,JSON.parse(read('game-guide/measurements/island-time-gpu.json')).revision);
assert.deepEqual(Object.keys(tour.views),Object.keys(islands));
assert.deepEqual(Object.keys(overhead),Object.keys(islands));
const roam=bodyOf('explore/free-roam');
for(const [code,guide] of [['HILO','Out to Mokuʻola'],['HAVO','Summit to sea']]){
  const {stop}=islands[code].atlas.guides.find(g=>g.title===guide);
  assert(roam.includes('/world/courses/'+code.toLowerCase()+'/?guide='+stop+'&amp;distance=0&amp;focus=guide#explore-paths'));
}
const itinerary=bodyOf('world/trips/island-time');
assert(itinerary.includes('src="/movies/island-time.mp4"'));
assert(bodyOf('graphics/quality').includes('id="island-time-at-4k"'));
assert.equal(Object.keys(photosByName).length,21);
for(const layer of ['game','color','relief']){
  assert(itinerary.includes(`aria-controls="island-${layer}"`)&&itinerary.includes(`id="island-${layer}"`));
  if(layer!=='game')assert(itinerary.includes('/island/maps/island-'+layer+'.webp'));
}
assert(itinerary.includes('Mauna Kea')&&itinerary.includes('Mauna Loa')&&itinerary.includes('dashed line'));
assert.deepEqual(Object.keys(islands),['AKAK','HILO','HAVO','COCR']);
const bend=p=>JSON.parse(read('geography/fieldwork/big-bend/'+p));
const bendPhotos=bend('data/photos.json').photos;
const sheets=bend('imagery/register.json').sheets;
const bendMaps=bend('maps/layers.json');
const bendPlans=bend('profiles/options.json');
const bendTrip=bodyOf('world/trips/far-west-texas');
const bendTour=JSON.parse(read('game-guide/measurements/bend-frames.json'));
const bendLines=JSON.parse(read('game-guide/measurements/bend-lines.json')).courses;
const bendOverhead=JSON.parse(read('game-guide/measurements/bend-plans.json'));
const bendGPU=JSON.parse(read('game-guide/measurements/far-west-texas-gpu.json'));
assert.equal(bendTour.revision,bendGPU.revision);
assert.deepEqual(Object.keys(texas),['BOQU','CHIS','ROSS','ELEN']);
for(const dataset of [bendTour.views,bendPlans,bendLines,bendOverhead])assert.deepEqual(Object.keys(dataset),Object.keys(texas));
assert.equal(Object.keys(bendPhotos).length,20);
assert(bendTrip.includes('src="/movies/far-west-texas.mp4"'));
assert(bodyOf('graphics/quality').includes('id="big-bend-at-4k"'));
assert(bodyOf('world/courses/ross').includes('class="bend-horizon"'));
assert.equal(bendGPU.sweeps.length,64);
for(const layer of ['game','aerial','relief']){
  assert(bendTrip.includes(`aria-controls="bend-${layer}"`)&&bendTrip.includes(`id="bend-${layer}"`));
  if(layer!=='game')assert(bendTrip.includes('/bend/maps/'+layer+'.webp'));
}

// Validate both directions at every vertex where either simplified path
// changes slope. Between them the two interpolations are linear in distance.
function sameDrive(a,b){
  const total=a.at(-1)[2];
  assert.equal(total,b.at(-1)[2]);
  let i=b.length-1;
  for(const [x,z,d] of a){
    const k=total-d;
    while(i>1&&k<b[i-1][2])--i;
    const [ox,oz,s]=b[i-1],[ex,ez,t]=b[i],f=(k-s)/(t-s);
    assert(Math.hypot(x-ox-(ex-ox)*f,z-oz-(ez-oz)*f)<.72,'Return guide drift at '+d);
  }
}

function bendOptions(code,html){
  for(const [i,plan] of bendPlans[code].entries()){
    const key=code.toLowerCase()+'-'+(i+1);
    const part=html.split('id="option-'+key+'"')[1].split('</figure>')[0];
    const values=JSON.parse(part.match(/data-series="([^"]+)"/)[1].replaceAll('&quot;','"'));
    const detail=bendMaps[key]??bendMaps['edge-'+bendNames[code]],sheet=detail??sheets[bendNames[code]];
    const [west,south,east,north]=sheet.bounds;
    assert(part.includes('/bend/'+(detail?'maps/':'imagery/')+sheet.file)&&part.includes('/bend/maps/relief.webp'),key);
    assert.equal(values.length,plan.profile.length);
    for(const [j,[d,x,y,h,r,s]] of values.entries()){
      const [distance,e,n,ground,fit]=plan.profile[j];
      assert(x>=0&&x<=east-west&&y>=0&&y<=north-south&&Math.abs(e-west-x)<=.0051&&Math.abs(north-n-y)<=.0051,key+' map');
      assert(d===distance&&s===plan.start+d&&h===ground,key+' survey '+j);
      assert.equal(r,!i?bendLines[code].heights_m[j]:plan.key==='village'?fit:null,key+' road '+j);
    }
  }
}

// The grove race has a different origin from the wider Bald Hills drive.
// Every inset must be in its own local survey, with its own park and scale.
const ca=p=>JSON.parse(read('geography/fieldwork/california-dreamin/'+p));
const coastTrip=bodyOf('world/trips/california-dreamin');
const coastPhotos=ca('data/photos.json').photos,coastMaps=ca('maps/layers.json');
const coastPlans=ca('profiles/options.json'),coastSheets=ca('imagery/register.json').sheets;
const coastTimed=JSON.parse(read('game-guide/measurements/california-frames.json'));
const coastLines=JSON.parse(read('game-guide/measurements/california-lines.json')).courses;
const coastOverhead=JSON.parse(read('game-guide/measurements/california-plans.json'));
const coastGPU=JSON.parse(read('game-guide/measurements/california-dreamin-gpu.json'));
assert.equal(coastTimed.revision,coastGPU.revision);
assert.deepEqual(Object.keys(california),['BALD','MEND','PSUR','LEOC']);
assert.deepEqual(Object.keys(coastPlans),Object.keys(california));
for(const source of [coastTimed.views,coastLines,coastOverhead])
  assert.deepEqual(Object.keys(source),['REDW','MEND','PSUR','LEOC']);
assert.equal(Object.keys(coastPhotos).length,27);
assert.equal(coastGPU.sweeps.length,70);
assert(coastTrip.includes('src="/movies/california-dreamin.mp4"'));
const coastMix=JSON.parse(read('game-guide/measurements/california-sound.json'));
assert.equal(coastMix.length,60*12);
assert.deepEqual([...coastTrip.matchAll(/data-cue="(\d+)"/g)].map(m=>+m[1]),[0,3,6,9]);
verifyRoadLog(coastTrip,coastMix);
for(const [i,row] of coastMix.entries()){
  assert(row.length===6&&row.every(v=>Number.isFinite(v)&&v>=0),'California sound frame '+i);
  assert(row[1]>0&&row[2]>0&&row[3]>0,'engine, tires and air at '+i);
  if(i%180)assert(row[0]>coastMix[i-1][0]&&row[0]-coastMix[i-1][0]<1,'continuous shot '+i);
}
const crossing=coastMix.slice(540),shade=crossing.reduce((a,b)=>a[3]<b[3]?a:b);
assert(shade[0]>7400&&shade[0]<7430&&shade[3]<.8*crossing[0][3]&&shade[4]>.1);
assert(crossing.at(-1)[3]>shade[3]&&crossing.at(-1)[5]>crossing[0][5]+.2);
assert(coastTrip.includes('/sound/environment/#california-dreamin'));
assert(bodyOf('sound/environment').includes('/world/trips/california-dreamin/#four-races-in-motion'));
assert(bodyOf('graphics/quality').includes('id="california-dreamin-at-4k"'));
const ut=p=>JSON.parse(read('geography/fieldwork/grand-staircase/'+p));
const stairTrip=bodyOf('world/trips/grand-staircase');
const stairPhotos=ut('data/photos.json').photos,stairMaps=ut('maps/layers.json');
const stairPlans=ut('profiles/options.json'),stairSheets=ut('imagery/register.json').sheets;
const stairTimed=JSON.parse(read('game-guide/measurements/staircase-frames.json'));
const stairLines=JSON.parse(read('game-guide/measurements/staircase-lines.json')).courses;
const stairOverhead=JSON.parse(read('game-guide/measurements/staircase-plans.json'));
const stairGPU=JSON.parse(read('game-guide/measurements/grand-staircase-gpu.json'));
const fold=JSON.parse(read('game-guide/measurements/staircase-fold.json'));
for(const data of [stairTimed,fold])assert.equal(data.revision,stairGPU.revision);
assert.deepEqual(Object.keys(staircase),['AMPH','HOGB','LCYN','BURR']);
assert.deepEqual(Object.keys(stairPlans),Object.keys(staircase));
for(const source of [stairTimed.views,stairLines,stairOverhead])
  assert.deepEqual(Object.keys(source),['BRCA','HOGB','LCYN','BURR']);
assert.equal(Object.keys(stairPhotos).length,32);
assert.equal(stairGPU.sweeps.length,72);
assert.equal(fold.rivals.length,6);
const burrPage=bodyOf('world/courses/burr');
assert.equal(burrPage.match(/data-focus-at=/g).length,fold.rivals.length);
for(const {x,y,range,drop,changed} of fold.rivals){
  assert(range>145&&drop>45&&changed>0);
  assert(burrPage.includes('data-focus-at="'+x+' '+y+'"')&&burrPage.includes(range+' m away, '+drop+' m below'));
}
assert(stairTrip.includes('src="/movies/grand-staircase.mp4"'));
assert(bodyOf('world/courses/lcyn').includes('src="/movies/slickrock-sunrise.mp4"'));
const stairMix=JSON.parse(read('game-guide/measurements/staircase-sound.json'));
const morningMix=JSON.parse(read('game-guide/measurements/staircase-sunrise.json'));
assert.equal(stairMix.length,60*12);
assert.equal(morningMix.length,60*16);
assert.deepEqual([...stairTrip.matchAll(/data-cue="(\d+)"/g)].map(m=>+m[1]),[0,3,6,9]);
verifyRoadLog(stairTrip,stairMix);
for(const [i,row] of stairMix.entries()){
  assert(row.length===7&&row.every(v=>Number.isFinite(v)&&v>=0)&&row[1]>0,'Staircase sound frame '+i);
  if(i%180)assert(row[0]>stairMix[i-1][0]&&row[0]-stairMix[i-1][0]<1,'continuous shot '+i);
}
assert(stairMix[540][2]>stairMix[539][2]&&stairMix[180][3]>stairMix[360][3],'gravel and crest wind');
assert(stairMix.slice(360,540).some(row=>row[6]>.05),'Long Canyon echo');
assert(morningMix.every(row=>row.length===3&&row.every(v=>Number.isFinite(v)&&v>=0)));
assert(morningMix[0][0]===0&&morningMix.at(-1)[0]===1);
assert(stairTrip.includes('/sound/environment/#the-grand-staircase'));
assert(bodyOf('sound/environment').includes('/world/trips/grand-staircase/#four-races-in-motion'));
assert(bodyOf('graphics/quality').includes('id="the-grand-staircase-at-4k"'));
// Road trips which include an existing walking circuit use the same
// survey controls at every stop but only the new roads have guide data.
const localStudies=[
  {districts:sierra,folder:'sierra',slug:'high-sierra',classic:'YOSE',
   charts:{SEQU:'seq-forest',KICA:'kin-valley',YOSE:['val-cooks','val-merced','val-merced'],TIOG:'tio-crest'},
   photos:{SEQU:4,KICA:3,TIOG:4},counts:{SEQU:25,KICA:27,YOSE:17,TIOG:29},pans:60},
  {districts:passage,folder:'passage',slug:'pacific-passage',classic:'OLYM',
   charts:{DIAB:'dia-basin',DECP:'pas-sound',EBEY:'pra-reserve',OLYM:['hoh-mosses','hoh-river','hoh-river']},
   photos:{DIAB:3,DECP:4,EBEY:4},counts:{DIAB:19,DECP:23,EBEY:17,OLYM:17},pans:57}
];
for(const local of localStudies){
  const {districts,folder,slug,classic,charts,counts,pans}=local;
  const file=p=>JSON.parse(read('geography/fieldwork/'+slug+'/'+p+'.json'));
  const metric=k=>JSON.parse(read('game-guide/measurements/'+k+'.json'));
  const plan=file('profiles/options'),images=file('data/photos').photos,layers=file('maps/layers'),sheets=file('imagery/register').sheets;
  const frames=metric(folder+'-frames'),lines=metric(folder+'-lines').courses,overhead=metric(folder+'-plans');
  const gpu=metric(slug+'-gpu'),mix=metric(folder+'-sound'),trip=bodyOf('world/trips/'+slug);
  const list=routes.find(t=>t.id===slug).stops.map(s=>s.race);
  assert.deepEqual(Object.keys(charts),list);
  assert.deepEqual(Object.keys(lines),list.filter(k=>k!==classic));
  assert.deepEqual(Object.keys(districts),Object.keys(lines));
  for(const thing of [frames.views,plan,overhead])assert.deepEqual(Object.keys(thing),list);
  assert.equal(frames.revision,gpu.revision);
  assert.equal(gpu.sweeps.length,pans);
  assert.equal(gpu.guides.length,12);
  if(gpu.soloMotion){
    assert.deepEqual(gpu.soloMotion.map(w=>w.code),list);
    for(const [i,w] of gpu.soloMotion.entries()){
      assert(w.driver&&w.runs.length===7);
      for(const run of w.runs)assert(run.length===120&&run.every(us=>Number.isInteger(us)&&us>0));
      // The recorded first window must agree with the existing single-pass table.
      const first=w.runs[0].slice().sort((a,b)=>a-b);
      for(const [key,k] of [['p50',59],['p90',107],['p95',113],['p99',118]]){
        assert(Math.abs(first[k]/1000-gpu.races[i].solo[key])<0.006,w.code+' original '+key);
      }
    }
    assert(bodyOf('graphics/quality').includes('id="'+folder+'-solo-motion"'));
  }
  if(folder==='sierra'){
    assert(gpu.soloMotion,'High Sierra needs the repeat passes');
    const report=JSON.parse(readFileSync(new URL('./measurements/sierra-camera.json',import.meta.url)));
    assert.equal(report.sha256,createHash('sha256').update(readFileSync(new URL('./movies/high-sierra.mp4',import.meta.url))).digest('hex'),'Remeasure the current High Sierra film');
    assert(bodyOf('graphics/quality').includes('id="sierra-camera-motion"'));
    assert(trip.includes('class="film-frames"')&&trip.includes('data-step="-1"')&&trip.includes('data-step="1"'));
    for(const {frame} of report.shots){
      assert(bodyOf('graphics/quality').includes('/world/trips/high-sierra/?frame='+(frame+1)+'#four-races-in-motion'));
    }
  }
  assert.equal(gpu.splitMotion.length,16);
  for(const [i,w] of gpu.splitMotion.entries()){
    assert.equal(w.code,list[Math.floor(i/4)]);
    assert.equal(w.name,['Grid','Lead','Separated','FirstFinish'][i%4]);
    assert(w.gpuUs.length===120&&w.gpuUs.every(n=>Number.isInteger(n)&&n>0));
    if(folder==='sierra'){
      assert.equal(w.repeats.length,6);
      for(const run of w.repeats)assert(run.length===120&&run.every(us=>Number.isInteger(us)&&us>0));
    }
  }
  assert(bodyOf('graphics/quality').includes('id="'+folder+'-split-motion"'));
  assert.equal(mix.length,720);
  assert.deepEqual(distances(trip),mix.map(([d])=>+d.toFixed(2)));
  for(const [i,row] of mix.entries()){
    assert(row.length===7&&row.every(n=>Number.isFinite(n)&&n>=0)&&row[1]>0,slug+' sound '+i);
    if(i%180)assert(row[0]>mix[i-1][0]&&row[0]-mix[i-1][0]<1,slug+' film '+i);
  }
  for(const code of list){
    const {key}=stops.find(s=>s.race===code),html=bodyOf(key),sheet=charts[code];
    assert.equal(frames.views[code].frames.length,counts[code]);
    const names=Array.isArray(sheet)?sheet:[sheet,sheet,sheet];
    const line=code===classic?{[code]:{heights_m:plan[code][0].profile.map(r=>r[4])}}:lines;
    checkSurvey(code,code,html,names,names[0].slice(0,3),folder,plan,layers,sheets,line);
    if(code===classic){
      assert(trip.includes('flight/'+code.toLowerCase()+'-air.webp'));
      assert(html.includes('data-overhead="" href="/images/'+folder+'/'+code.toLowerCase()+'-plan.webp"'));
      assert.equal(html.match(/data-stations="([^"]+)"/)[1].split(',').length,counts[code]);
      assert(html.includes('/'+folder+'/plates/'));
      if(code==='YOSE'){
        for(const [plate,frame] of [['yf4','stages-yose-05-middle'],['yf3','yose-view-421'],['yf2','yose-view-1007']]){
          const pair=Array.from(html.matchAll(/<figure [^>]*data-gallery[^>]*>[\s\S]*?<\/figure>/g),m=>m[0])
            .find(g=>g.includes('/sierra/plates/'+plate+'.webp'));
          assert(pair&&pair.includes('/images/sierra/'+frame+'.webp'),plate+' and '+frame);
        }
      }
    }
  }
  Object.assign(local,{images,sheets,layers,trip,frames,lines,overhead});
}

// Canyon Country uses separate race clocks and a common coordinate frame.
// The two drives that join the valley and the shelf share only part of a road.
const mesaFile=p=>JSON.parse(read('geography/fieldwork/canyon-country/'+p));
const mesaTrip=bodyOf('world/trips/canyon-country');
const mesaPhotos=mesaFile('data/photos.json').photos,mesaMaps=mesaFile('maps/layers.json');
const mesaPlans=mesaFile('profiles/options.json'),mesaSheets=mesaFile('imagery/register.json').sheets;
const mesaTimed=JSON.parse(read('game-guide/measurements/mesa-frames.json'));
const mesaLines=JSON.parse(read('game-guide/measurements/country-lines.json')).courses;
const mesaOverhead=JSON.parse(read('game-guide/measurements/mesa-plans.json'));
const mesaGPU=JSON.parse(read('game-guide/measurements/canyon-country-gpu.json'));
const mesaCodes=['GOOS','VALL','MOKI','NABR'];
assert.equal(mesaTimed.revision,mesaGPU.revision);
for(const data of [mesa,mesaPlans,mesaTimed.views,mesaLines,mesaOverhead])
  assert.deepEqual(Object.keys(data),mesaCodes);
assert.equal(Object.keys(mesaPhotos).length,34);
assert.equal(mesaGPU.sweeps.length,77);
assert.equal(mesaGPU.guides.length,16);
assert.equal(mesaGPU.splitMotion.length,16);
for(const [i,w] of mesaGPU.splitMotion.entries()){
  assert.equal(w.code,mesaCodes[Math.floor(i/4)]);
  assert.equal(w.name,['Grid','Lead','Separated','FirstFinish'][i%4]);
  assert.equal(w.endTick-w.startTick,119);
  assert(w.gpuUs.length===120&&w.gpuUs.every(d=>Number.isInteger(d)&&d>0));
  assert(w.endMetres.some((m,j)=>Math.abs(m-w.startMetres[j])>1));
}
assert(bodyOf('graphics/quality').includes('id="mesa-split-motion"'));
for(const m of mesaGPU.sweeps){
  assert(m.width===3840&&m.height===2160&&m.pairs===32&&m.sceneryPercent>=10&&m.sceneryEdgeAt900>=1,m.code);
  assert(m.over12<=3&&m.over32<=1&&m.p99<=30&&m.rms<=6&&m.gpu.frames===64,m.code);
}
assert(mesaTrip.includes('src="/movies/canyon-country.mp4"'));
assert(bodyOf('world/courses/goos').includes('src="/movies/rim-sunrise.mp4"'));
const mesaMix=JSON.parse(read('game-guide/measurements/mesa-sound.json'));
const rimMix=JSON.parse(read('game-guide/measurements/mesa-sunrise.json'));
assert.equal(mesaMix.length,60*12);
assert.equal(rimMix.length,60*16);
assert.deepEqual([...mesaTrip.matchAll(/data-cue="(\d+)"/g)].map(m=>+m[1]),[0,3,6,9]);
assert.deepEqual(distances(mesaTrip),mesaMix.map(([d])=>+d.toFixed(2)));
for(const [i,row] of mesaMix.entries()){
  assert(row.length===7&&row.every(v=>Number.isFinite(v)&&v>=0)&&row[1]>0,'Canyon Country sound frame '+i);
  if(i%180)assert(row[0]>mesaMix[i-1][0]&&row[0]-mesaMix[i-1][0]<1,'Canyon Country shot '+i);
}
assert(mesaMix[180][2]>mesaMix[179][2]&&mesaMix[539][2]>mesaMix[540][2],'gravel between the two paved roads');
assert(mesaMix[539][3]>mesaMix[540][3],'wind change at Natural Bridges');
assert(rimMix.at(-1)[1]>rimMix[59][1],'rising wind above camp');
assert(rimMix.every(row=>row.length===3&&row.every(v=>Number.isFinite(v)&&v>=0)));
assert(rimMix[0][0]===0&&rimMix.at(-1)[0]===1);
for(const [code,stop,arrival] of [['VALL',16,11],['MOKI',14,0]]){
  const base='/world/courses/'+code.toLowerCase()+'/';
  for(const page of [mesaTrip,bodyOf('world/courses/vall'),bodyOf('world/courses/moki')]){
    assert(page.includes(base+'#image-'+code.toLowerCase()+'-'+arrival),code+' opposite view');
    assert(page.includes('1.89 km')&&page.includes('/images/arrivals/'+code+'-'+arrival+'.webp'));
  }
  const link=base+'?guide='+stop+'&amp;distance=0&amp;focus=guide#explore-paths';
  assert(mesaTrip.includes(link)&&roam.includes(link),code+' connecting guide');
}
const spans=bodyOf('world/courses/nabr');
for(const [key,scene] of [['sipapu','br152'],['kachina','br11'],['owachomo','br128']]){
  const {span,thickness}=mesaFile('data/openings.json').bridges[key].nps;
  assert(spans.includes('?point='+scene+'#explore-views')&&spans.includes('data-scene="'+scene+'"'),key+' comparison');
  assert(spans.includes(span+' m span · '+thickness+' m thick at center'),key+' cross section');
}
assert(bodyOf('sound/environment').includes('/world/trips/canyon-country/#four-races-in-motion'));
assert(bodyOf('graphics/quality').includes('id="canyon-country-at-4k"'));
for(const [slug,folder,trip] of [...localStudies.map(s=>[s.slug,s.folder,s.trip]),['canyon-country','mesa',mesaTrip],['california-dreamin','california',coastTrip],['grand-staircase','staircase',stairTrip]]){
  assert.equal((trip.match(/class="coast-window"/g)||[]).length,8);
  for(const s of routes.find(t=>t.id===slug).stops){
    const courseGrid=bodyOf(s.key).split('id="grid-weather"')[1]?.split('</details>')[0];
    assert(courseGrid?.includes('data-base="fair"')&&courseGrid.includes('data-other="'+s.course.forecast.toLowerCase()+'"'),s.id+' weather');
    for(const suffix of ['-grid','-grid-local'])
      assert(courseGrid.includes('/images/'+folder+'/'+s.race.toLowerCase()+suffix+'.webp'),s.id+suffix);
    const tiles=trip.split('<a class="coast-window" href="/'+s.key+'/"').slice(1).map(v=>v.split('</a>')[0]);
    assert.equal(tiles.length,2);
    const map=terrain(s.race,{itinerary:true});
    if(s.race==='YOSE'){
      assert(tiles[0].includes('/sierra/imagery/val-cooks.webp'));
      assert.equal(terrain(s.race).step,0.6);
    }
    if(s.race==='KICA'){
      assert(tiles[0].includes('/sierra/maps/kin-cedar.webp'));
      assert.equal(terrain(s.race).file,'kin-valley.webp');
    }
    assert(tiles[0].includes('/'+map.folder+'/'+map.file)&&tiles[1].includes(s.course.stage||localStudies.some(d=>d.slug===slug)?'-relief.webp':'-circuit.webp'));
    for(const tile of tiles){
      assert(tile.includes(esc(s.compact))&&tile.includes(esc(s.location))&&tile.includes(esc(s.course.trail)));
      const [x,y,w,h]=tile.match(/<image href="[^"]+" x="([^"]+)" y="([^"]+)" width="([^"]+)" height="([^"]+)"/).slice(1).map(Number);
      assert(x<=.01&&y<=.01&&x+w>=519.99&&y+h>=519.99,s.id+' inset coverage');
      const line=tile.match(/<polyline points="([^"]+)"/)[1].split(' ').map(p=>p.split(',').map(Number));
      assert(line.length>100&&line.every(point=>point.length===2&&point.every(n=>n>=11&&n<=509)),s.id+' complete race line');
      assert.equal(tile.includes('<rect '),Boolean(s.course.stage));
      assert(/>\d+(?:\.\d+)? (?:m|km)<\/text>/.test(tile),s.id+' scale');
    }
  }
}

const az=p=>JSON.parse(read('geography/fieldwork/grand-canyon-country/'+p));
const canyonTrip=bodyOf('world/trips/grand-canyon-country');
const tripLayers=az('maps/trip.json');
const canyonPhotos=az('data/photos.json'),canyonMaps={...az('maps/layers.json'),
  'trip-satellite':tripLayers.satellite,'trip-relief':tripLayers.relief};
for(const key of ['satellite','relief']){
  const layer=tripLayers[key];
  assert.equal(layer.pitch,30);
  assert.deepEqual(layer.shape,[4000,4000]);
  const sheet=canyonTrip.split('id="canyon-'+key+'"')[1].split('</svg>')[0];
  assert(sheet.includes('/canyon/maps/'+layer.file));
  assert.equal((sheet.match(/class="route-ink"/g)??[]).length,4);
  assert.equal((sheet.match(/class="approach"/g)??[]).length,2);
  for(const s of routes.find(t=>t.id==='grand-canyon-country').stops){
    assert(sheet.includes('href="/'+s.key+'/"')&&sheet.includes(esc(s.location))&&sheet.includes(esc(s.compact)));
  }
}
const canyonSheets=az('imagery/register.json').sheets,canyonPlans=az('profiles/options.json');
const canyonTimed=JSON.parse(read('game-guide/measurements/canyon-frames.json'));
const canyonLines=JSON.parse(read('game-guide/measurements/canyon-lines.json')).courses;
const canyonOverhead=JSON.parse(read('game-guide/measurements/canyon-plans.json'));
const canyonGPU=JSON.parse(read('game-guide/measurements/grand-canyon-country-gpu.json'));
assert.equal(canyonTimed.revision,canyonGPU.revision);
assert.deepEqual(Object.keys(canyon),['WACA','BONI','WUPA','GRCA']);
assert.deepEqual(Object.keys(canyonPlans),Object.keys(canyon));
for(const source of [canyonTimed.views,canyonLines,canyonOverhead])
  assert.deepEqual(Object.keys(source),['WACA','SUCR','WUPA','GRCA']);
assert.equal(Object.keys(canyonPhotos.photos).length,24);
assert.equal(canyonGPU.sweeps.length,64);
const canyonLive=JSON.parse(read('game-guide/measurements/grand-canyon-country-4k.json'));
function checkLive(live,record,trip,anchor){
  const livePanel=bodyOf('graphics/quality').split('id="'+anchor+'"')[1].split('</details>')[0];
  assert.equal((livePanel.match(/<th scope="row">/g)||[]).length,24);
  if(live.revision!==record.revision){
    assert(['canyon-live','mesa-live'].includes(anchor));
    assert.equal(live.revision,anchor==='mesa-live'?'ecca6f6dbffe17f004018858fbf787dd4b8b2be5':'e0c0724bd4d2fc702430f4cdaa1f1cc2576ed48e');
    assert(livePanel.includes('earlier build')&&[live,record].every(x=>livePanel.includes(x.revision.slice(0,8))));
  }
  assert.equal(live.guides.length,16);
  assert.equal((livePanel.match(/class="frame-strip"/g)||[]).length,24);
  assert(trip.includes('/graphics/quality/#'+anchor));
  for(const g of live.guides){
    assert(g.metres>=48&&livePanel.includes('#image-'+g.code.toLowerCase()+'-'+g.stop+'"'));
  }
  for(const m of [...live.guides,...live.races.flatMap(r=>[r.solo,r.split])]){
    assert.equal(m.displayUs.length,m.frames-1);
    assert.equal(m.simulationUs.length,m.frames-1);
    assert(m.displayUs.every(us=>Number.isSafeInteger(us)&&us>0));
    assert(m.simulationUs.every(us=>Number.isSafeInteger(us)&&us>=0));
    const gap=m.displayUs.slice().sort((a,b)=>a-b);
    const error=m.displayUs.map((d,i)=>Math.abs(d-m.simulationUs[i])).sort((a,b)=>a-b);
    const close=(us,ms)=>assert(Math.abs(us/1000-ms)<.007,'Display trace '+us+' µs vs '+ms+' ms');
    for(const p of [50,95,99])close(gap[Math.floor((gap.length-1)*(p/100))],m['p'+p]);
    close(gap.at(-1),m.max);
    close(error[Math.floor(error.length*95/100)],m.motionP95);
    const duration=gap.reduce((total,t)=>total+t,0);
    assert(Math.abs(gap.length*1e6/duration-m.fps)<.0501);
    assert(m.frames>=60&&m.p50>0&&m.p50<=m.p95&&m.p95<=m.p99&&m.p99<=m.max);
    assert((m.frames-1)/(m.fps-0.05)>15.5&&(m.frames-1)/(m.fps+0.05)<18);
    assert(livePanel.includes([m.fps,m.p50,m.p95,m.max].map(v=>'<td>'+v.toFixed(1)+'</td>').join('')));
  }
}
checkLive(canyonLive,canyonGPU,canyonTrip,'canyon-live');
if(mesaDisplay){
  checkLive(JSON.parse(read('game-guide/measurements/canyon-country-4k.json')),mesaGPU,mesaTrip,'mesa-live');
}else{
  assert(mesaTrip.includes('/graphics/quality/#canyon-country-at-4k'));
  assert(!bodyOf('graphics/quality').includes('id="mesa-live"'));
}
if(staircaseDisplay){
  checkLive(JSON.parse(read('game-guide/measurements/grand-staircase-4k.json')),stairGPU,stairTrip,'staircase-live');
}else{
  assert(stairTrip.includes('/graphics/quality/#the-grand-staircase-at-4k'));
  assert(!bodyOf('graphics/quality').includes('id="staircase-live"'));
}
if(californiaDisplay){
  checkLive(JSON.parse(read('game-guide/measurements/california-dreamin-4k.json')),coastGPU,coastTrip,'california-live');
}else{
  assert(coastTrip.includes('/graphics/quality/#california-dreamin-at-4k'));
  assert(!bodyOf('graphics/quality').includes('id="california-live"'));
}
for(const s of routes.find(t=>t.id==='grand-canyon-country').stops){
  const distance=s.course.miles+' mi'+(s.course.stage?'':' × 3');
  assert(canyonTrip.includes(distance+' · '+esc(s.course.trail)),s.race+' itinerary');
}
const sunsetArt=bodyOf('art/landscapes');
for(const shot of ['grid','02-middle'])assert(sunsetArt.includes('/canyon/stages-sucr-'+shot+'.webp'));
const lift=JSON.parse(read('game-guide/measurements/grandview-lift.json'));
assert.deepEqual([lift.width,lift.height,lift.fps,lift.minimumMetres,lift.riseFrames,lift.pairs.length],[3840,2160,60,500,159,183]);
for(const [i,s] of lift.pairs.entries()){
  assert.equal(s.frame,i+1);
  assert(Number.isInteger(s.points)&&s.points>=lift.width*lift.height/10&&s.points<=lift.width*lift.height);
  assert(s.over12<=3&&s.over32<=1&&s.over12>=s.over32&&s.over32>=0&&s.p99<=30&&s.p99>=0);
  assert(s.rms>0&&s.rms<=6&&s.offsetRMS>s.rms*1.2);
}
assert(bodyOf('graphics/quality').includes('id="grandview-rise"'));
assert(bodyOf('graphics/quality').includes(lift.pairs.reduce((n,s)=>n+s.points,0).toLocaleString('en-US')));
assert(canyonTrip.includes('src="/movies/grand-canyon-country.mp4"'));
assert(bodyOf('graphics/quality').includes('id="grand-canyon-country-at-4k"'));
const grandviewAudio=bodyOf('sound/music').split('id="grandview"')[1].split('</section>')[0];
assert(grandviewAudio.includes('/sound/grandview.m4a'));
assert.deepEqual([...grandviewAudio.matchAll(/data-cue="([\d.]+)"/g)].map(m=>+m[1]),[0,6,19,22]);
for(const sec of [0,6,19,22])assert(grandviewAudio.includes((695-30*sec)+' m'));
const played=JSON.parse(read('game-guide/measurements/grandview-approach.json'));
const motion=bodyOf('sound/music').split('id="grandview-in-motion"')[1].split('</section>')[0];
assert(played.length>600&&played[0]>695&&played[0]<720);
assert(played.every((m,i)=>Number.isFinite(m)&&m>=0&&(!i||m<=played[i-1])));
assert.equal(played.length-played.indexOf(0),186);
assert(motion.includes('src="/movies/grandview.mp4"')&&motion.includes('canyon/approach.webp'));
assert(motion.includes('Isolated score')&&!motion.includes('Silent'));
assert.deepEqual([...motion.matchAll(/data-cue="([\d.]+)"/g)].map(m=>Math.round(+m[1]*60)),
  [695,515,124,32,0].map(m=>played.findIndex(x=>x<=m)));
assert(bodyOf('world/courses/grca').includes('href="/sound/music/#grandview-in-motion"'));
assert(bodyOf('world/courses/grca').includes('id="across-the-line"'));
for(const name of ['flag','climb','rim'])assert(bodyOf('world/courses/grca').includes('stages-grca-'+name+'.webp'));
function mesaOptions(code,race,html){
  const sheet={GOOS:'mes-san-juan',VALL:'mes-gods',MOKI:'mes-cedar',NABR:'mes-bridges'}[code];
  const names=[sheet,sheet,code==='MOKI'?'mes-desert':sheet];
  checkSurvey(code,race,html,names,'mes','mesa',mesaPlans,mesaMaps,mesaSheets,mesaLines);
  if(code==='MOKI'){
    const spur=html.split('id="option-moki-3"')[1];
    for(const name of ['mes-muley','mes-cedar','mes-panorama']){
      assert(spur.includes((mesaMaps[name]??mesaSheets[name]).file),'Muley Point inset '+name);
    }
  }
}
function stairOptions(code,race,html){
  if(code==='AMPH'){
    assert(html.includes('/references/brca.webp'));
    for(const layer of ['both','lap','walk','land'])assert(html.includes('aria-controls="rim-'+layer+'"'));
  }
  const sheets={
    AMPH:['bry-sunset','bry-amphitheater','bry-rim'],
    HOGB:['ctr-byway','ctr-byway','ctr-byway'],
    LCYN:['ctr-long','ctr-approach','ctr-long','ctr-cliffs'],
    BURR:['ctr-fold','ctr-fold','ctr-bend']
  };
  const relief=code==='AMPH'?'bry':'ctr';
  checkSurvey(code,race,html,sheets[code],relief,'staircase',stairPlans,stairMaps,stairSheets,stairLines);
}
function coastOptions(code,race,html){
  if(race==='REDW'){
    assert(html.includes('/references/redw.webp'));
    for(const layer of ['both','lap','visit','air'])assert(html.includes('aria-controls="grove-'+layer+'"'));
  }
  const sheets={BALD:['red-grove','red-hills','red-hills'],MEND:['men-bluffs','men-outer','men-bluffs'],
    PSUR:['sur-highway','sur-north','sur-highway','sur-south'],LEOC:['leo-canyon','leo-canyon','leo-sequit']};
  const relief=sheets[code][0].split('-')[0];
  checkSurvey(code,race,html,sheets[code],relief,'coast',coastPlans,coastMaps,coastSheets,coastLines);
}
function canyonOptions(code,race,html){
  if(race==='SUCR'){
    assert(html.includes('/references/sucr.webp'));
    for(const layer of ['both','lap','drive','air'])assert(html.includes('aria-controls="bonito-'+layer+'"'));
  }
  const sheets={WACA:['pine','pine','pine'],BONI:['bonito','lava','cinders'],
    WUPA:['doney-drive','painted-drive','grass-drive'],GRCA:['grapevine','moran-drive','lipan-drive','moran-drive']};
  const relief={WACA:'flagstaff',BONI:'north',WUPA:'north',GRCA:'south'}[code];
  checkSurvey(code,race,html,sheets[code],relief,'canyon',canyonPlans,canyonMaps,canyonSheets,canyonLines);
}
function checkSurvey(code,race,html,sheets,relief,folder,options,details,imagery,lines){
  for(const [i,plan] of options[code].entries()){
    const key=code.toLowerCase()+'-'+(i+1);
    const part=html.split('id="option-'+key+'"')[1].split('</div>\n    <div class="survey-help">')[0].split('id="option-')[0];
    const data=attr=>JSON.parse(part.match(new RegExp('data-'+attr+'="([^"]+)"'))[1].replaceAll('&quot;','"'));
    const values=data('series'),moments=data('moments'),name=sheets[i];
    const detail=details[name],sheet=detail??imagery[name];
    assert(part.includes('/'+folder+'/'+(detail?'maps/':'imagery/')+sheet.file)&&part.includes('/'+folder+'/maps/'+relief+(code==='AMPH'&&i===0?'-circuit.webp':'-relief.webp')),key);
    assert.equal(values.length,plan.profile.length,key);
    assert(moments.length>=3&&moments.every(({i})=>values[i]),key+' stories');
    const [west,south,east,north]=sheet.bounds;
    for(const [j,[d,x,y,h,r]] of values.entries()){
      const [s,e,n,z]=plan.profile[j];
      assert(x>=0&&x<=east-west&&y>=0&&y<=north-south&&Math.abs(e-west-x)<=.0051&&Math.abs(north-n-y)<=.0051,key+' map');
      assert.equal(s,d,key+' position');assert.equal(h,z,key+' ground');
      assert.equal(r,i?null:lines[race].heights_m[j],key+' centre height');
    }
  }
}

// Use each collection's own evidence to check the common atlas controls.
const collections=[
  [islands,'island','island',itinerary,photosByName,tour,null,overhead],
  [texas,'texas','bend',bendTrip,bendPhotos,bendTour,bendLines,bendOverhead],
  [canyon,'canyon','canyon',canyonTrip,canyonPhotos.photos,canyonTimed,canyonLines,canyonOverhead],
  [california,'california','coast',coastTrip,coastPhotos,coastTimed,coastLines,coastOverhead],
  [staircase,'staircase','staircase',stairTrip,stairPhotos,stairTimed,stairLines,stairOverhead],
  ...localStudies.map(s=>[s.districts,s.folder,s.folder,s.trip,s.images,s.frames,s.lines,s.overhead]),
  [mesa,'mesa','mesa',mesaTrip,mesaPhotos,mesaTimed,mesaLines,mesaOverhead]
];
for(const [collection,folder,region,series,library,views,lines,plansForRace] of collections)
for(const [code,{atlas}] of Object.entries(collection)){
  const local=localStudies.find(s=>s.districts===collection);
  const isBend=collection===texas,isCanyon=collection===canyon,isCoast=collection===california,isStair=collection===staircase,isMesa=collection===mesa;
  const images='/images/'+folder+'/';
  const {key,id,race}=stops.find(s=>s.explore===code);
  const raceViews=views.views[race];
  assert.equal(race,code==='AMPH'?'BRCA':code==='BALD'?'REDW':code==='BONI'?'SUCR':code);
  const html=bodyOf(key);
  assert(series.includes('src="/images/parks/'+code+'.webp"'),code);
  assert(readFileSync(join(base,'images/parks',code+'.webp')).equals(readFileSync(join('../web/ui/art',code+'.webp'))),code);
  assert(html.includes('src="'+images+'stages-'+race.toLowerCase()+'-'),code);
  if(lines){
    assert.equal(raceViews.trace,lines[race].trace_sha256);
    assert.equal(atlas.stops.length,isStair||isMesa||local?17:['PSUR','LEOC'].includes(code)?18:15);
    assert.equal(atlas.guides.length,4);
    assert(html.includes('/'+region+'/maps/'+id+'.webp'));
  }
  assert(html.includes(atlas.stops.length+' Explore starts · '+atlas.guides.length+' guides'),code);
  assert(html.includes('id="explore-paths" data-search="Explore paths"')&&html.includes('data-focus="close"'),code);
  const timed=JSON.parse(html.match(/data-samples="([^"]+)"/)[1]);
  const indices=JSON.parse(html.match(/data-stations="([^"]+)"/)[1]);
  const shots=raceViews.frames;
  assert.equal(shots.length,local?local.counts[code]:isMesa?(code==='GOOS'?17:21):isStair?(race==='BRCA'?17:19):isCoast?({REDW:17,MEND:17,PSUR:21,LEOC:23})[race]:isCanyon?(race==='SUCR'?17:15):isBend?(code==='ROSS'?13:15):(courses.find(c=>c.code===code).stage?13:17));
  assert.equal(indices.length,shots.length);
  for(const [n,k] of indices.entries()){
    assert(k>0&&k<timed.length-1&&(!n||indices[n-1]<k),code+' race frame order');
    const name='stages-'+shots[n][0].toLowerCase();
    assert(html.includes('id="image-'+name+'"')&&html.includes('src="'+images+name+'.webp"'),name);
    const dist=(timed[k][4]/1609.344).toFixed(2);
    assert(html.includes('data-caption="Race view · '+dist+' mi"'),name+' distance');
  }
  if(plansForRace[race]){
    const image=html.match(/<image data-overhead="" href="([^"]+)" x="([^"]+)" y="([^"]+)" width="([^"]+)" height="([^"]+)"/);
    assert(image&&image[1]===images+race.toLowerCase()+'-plan.webp',code+' overhead');
    const [l,t,w,h]=image.slice(2).map(Number);
    const [viewW,viewH]=html.match(/<svg class="course-plan"[^>]+viewBox="0 0 ([\d.]+) ([\d.]+)"/).slice(1).map(Number);
    // A short aerial or wide overhead can limit chart height. Check coverage against
    // the chart itself and every timed sample at the rendered scale.
    const expectedSize=({KICA:[800,432.4],TIOG:[800,430.52],HOGB:[661.92,625],PSUR:[617.68,625],BOQU:[800,591.55],WACA:[503.44,625],WUPA:[744.41,625],GRCA:[800,498.62]})[code]??[800,625];
    assert.deepEqual([viewW,viewH],expectedSize,code+' chart size');
    assert(l<=0&&t<=0&&l+w>=viewW&&t+h>=viewH&&Math.abs(w/h-16/9)<.0001,code+' full race window');
    assert(timed.every(([x,y])=>x>=0&&y>=0&&x<=viewW&&y<=viewH),code+' clipped timing sample');
    assert(html.includes('data-course-layer="game"')&&html.includes('data-course-layer="satellite"'));
  }
  const through=g=>g.span>(isCanyon?50000:isBend?100000:30000);
  for(const g of atlas.guides.filter(through)){
    const entry='/'+key+'/?guide='+g.stop+'&amp;distance=0&amp;focus=guide#explore-paths';
    assert(series.includes(entry)&&(!(isBend||isCanyon||isStair)||roam.includes(entry)),code+' through drive');
  }
  const map=JSON.parse(read('game-guide/.work/paths/'+code+'.json'));
  assert.equal(map.digest,atlas.sha256);
  assert(html.includes('href="/paths/'+map.sheet+'.png"'));
  const paths=[...html.matchAll(/data-guide-stop="(\d+)"[^>]+data-samples="([^"]+)"/g)];
  assert.deepEqual(paths.map(p=>+p[1]),atlas.guides.map(g=>g.stop));
  const startPins=[...html.matchAll(/class="guide-pin" href="#image-[a-z]+-(\d+)"/g)].map(p=>+p[1]);
  assert.deepEqual(startPins,atlas.stops.map(s=>s.i).filter(i=>!atlas.guides.some(g=>g.stop===i)));
  for(const [j,entry] of paths.entries()){
    const points=JSON.parse(entry[2]),guide=atlas.guides[j],start=atlas.stops[guide.stop];
    assert.deepEqual(points,map.paths[j]);
    assert(Math.hypot(points[0][0]-start.x,points[0][1]-start.z)<.012);
    assert(points[0][2]===0&&Math.abs(points.at(-1)[2]-guide.span)<.01);
    const [l,t,w,h]=atlas.bounds;
    assert(points.every(([x,z,d],i)=>x>=l&&x<=l+w&&z>=t&&z<=t+h&&(!i||d>points[i-1][2])),guide.title);
    if(through(guide)){
      const opposite=({HOGB:'BURR',BURR:'HOGB',HAVO:'COCR',COCR:'HAVO',BOQU:'ELEN',ELEN:'BOQU',BONI:'WUPA',WUPA:'BONI'})[code];
      const other=collection[opposite].atlas;
      const back=other.guides.find(through);
      if(isCanyon||isBend||isStair){
        assert.equal(guide.stop,isStair?16:14);
        assert.equal(map.sheet,isStair?'HOGB':isCanyon?'BONI':'BOQU');
        if(isCanyon)assert(html.includes('href="/world/courses/'+(code==='WUPA'?'sucr':'wupa')+'/#explore-paths"'));
        const reverse=JSON.parse(read('game-guide/.work/paths/'+opposite+'.json'));
        const returning=reverse.paths[other.guides.indexOf(back)];
        sameDrive(points,returning);
        if(isCanyon){
          const end=points.at(-1)[2];
          assert.deepEqual(returning,points.slice().reverse().map(([x,z,d])=>[x,z,+(end-d).toFixed(2)]));
        }
      }
      assert(Math.abs(guide.span-back.span)<.01);
      assert(html.includes('data-from="'+guide.stop+'" data-to="'+back.stop+'"'));
    }
  }
  const rendered=new Set([...html.matchAll(/src="\/images\/arrivals\/([^"]+)"/g)].map(m=>m[1]));
  // Sotol Vista pairs its own view with the reverse angle from Santa Elena.
  if(code==='ROSS')assert(rendered.delete('ELEN-4.webp'),'Missing reverse angle');
  if(code==='VALL')assert(rendered.delete('MOKI-0.webp'),'Missing shelf view');
  if(code==='MOKI')assert(rendered.delete('VALL-11.webp'),'Missing valley view');
  assert.equal(rendered.size,atlas.stops.length,code);
  for(const stop of atlas.stops){
    const name=code+'-'+stop.i+'.webp';
    assert(rendered.has(name),name);
    assert(readFileSync(join(base,'images/arrivals',name)).equals(readFileSync(join('../web/ui/art/places',name))),name);
  }
  const pairs=Object.entries(library).filter(([k,r])=>isCanyon||isCoast||isStair||isMesa||local?r.code===code&&html.includes('data-scene="'+k+'"'):r.stop===id);
  if(local)assert.equal(pairs.length,local.photos[code],code+' photo pairs');
  if(isMesa)assert.equal(pairs.length,{GOOS:4,VALL:4,MOKI:5,NABR:6}[code],code+' photo pairs');
  if(isStair)assert.equal(pairs.length,5,code+' photo pairs');
  if(isCoast)assert.equal(pairs.length,code==='PSUR'?6:5,code+' photo pairs');
  if(isCanyon)assert.equal(pairs.length,{WACA:3,BONI:4,WUPA:3,GRCA:5}[code]);
  assert.equal(html.match(/data-scene=/g)?.length,pairs.length,code);
  const cameras=[...html.matchAll(/<details class="game-camera" data-camera="([^"]+)" data-heading="([^"]+)">([\s\S]*?)<\/details>/g)];
  assert.equal(cameras.length,pairs.length,code+' camera positions');
  for(const [,k,angle,chart] of cameras){
    assert(k===code&&+angle>=0&&+angle<360);
    assert(lines?new RegExp('href="/'+region+'/(?:imagery|maps)/[^"]+\\.webp"').test(chart):chart.includes('href="/island/maps/'+code+'-color.webp"'));
    const start=chart.match(/href="#image-([a-z]+)-(\d+)" data-arrival/);
    assert(start&&start[1]===code.toLowerCase()&&atlas.stops[+start[2]],code+' nearest start');
  }
  for(const [name,{credit}] of pairs){
    assert(html.includes('data-scene="'+name+'"')&&html.includes('/'+region+'/plates/'+name+'.webp'),code+' '+name);
    assert(credit&&html.includes(escTitle(credit)),code+' photo credit '+name);
  }
  assert.equal(html.match(/data-choice=/g)?.length,code==='GRCA'||code==='PSUR'||code==='LCYN'?4:3,code);
  if(local)continue;
  if(isMesa){mesaOptions(code,race,html);continue;}
  if(isStair){stairOptions(code,race,html);continue;}
  if(isCoast){coastOptions(code,race,html);continue;}
  if(isCanyon){canyonOptions(code,race,html);continue;}
  if(isBend){bendOptions(code,html);continue;}
  for(const [i,plan] of plans[code].entries()){
    const part=html.split('id="option-'+code.toLowerCase()+'-'+(i+1)+'"')[1].split('</figure>')[0];
    const values=JSON.parse(part.match(/data-series="([^"]+)"/)[1].replaceAll('&quot;','"'));
    assert.equal(values.length,plan.profile.length);
    const [west,south,east,north]=islandSheets[code].bounds;
    const heights=observed[code].heights_m;
    assert(values.every(([d,x,y,h,r,s],j)=>d>=0&&x>=0&&y>=0&&x<=east-west&&y<=north-south&&
      plan.profile[j][0]===s&&h===plan.profile[j][3]&&r===(i?null:heights[j])),plan.title);
    assert(part.includes('/island/maps/'+code+'-color.webp')&&part.includes('/island/maps/'+code+'-relief.webp'));
  }
}
const allowedLinks=new Set([...soloStudyURLs,...Object.values(referencePhotos).flatMap(p=>[p.page,p.license]),...localStudies.flatMap(s=>Object.values(s.images).flatMap(p=>[p.page,p.terms])),'https://gis.utah.gov/products/sgid/transportation/road-centerlines/',...Object.values(mesaPhotos).flatMap(p=>[p.page,p.terms]),'https://gis.utah.gov/documentation/policy/license/#disclaimer','https://creativecommons.org/licenses/by/4.0/',...Object.values(stairPhotos).flatMap(p=>[p.page,p.terms]),...Object.values(coastPhotos).flatMap(p=>[p.page,p.terms]),canyonPhotos.policy,...Object.values(canyonPhotos.photos).map(p=>p.page),...[...Object.values(photosByName),...Object.values(bendPhotos)].flatMap(p=>[p.page,p.license]),...Object.values(plates).map(p=>p.page),...sources.map(p=>p.source),read('geography/README.md').match(/\[National Park Service trail record for Hidden Valley Nature\]\((https:[^)]+)\)/)[1]]);
// Screen states have their own static URLs, separate from chapter pagination.
// Run the normal link, native-image and HTTP checks on every state as well.
const directory=pages.get('/interface/').html;
const screenSubjects=docs.find(d=>d.path==='/interface/').subjects.filter(s=>s.path);
assert.deepEqual(screenSubjects.map(s=>s.path),macViews.map(v=>screenURL(v.key)));
assert.deepEqual([...directory.matchAll(/class="screen-card"[^>]* href="([^"]+)"/g)].map(m=>m[1]),
  macScreens.map(s=>screenURL(s.id)));
assert.equal(new Set(macViews.map(v=>v.image)).size,macViews.length,'Duplicate Mac screen plate');
for(const group of screenGroups){
  assert(directory.includes('id="mac-'+group.id+'"') && directory.includes('data-category="'+group.id+'"'));
}
for(const [i,screen] of macScreens.entries()){
  assert.equal(screen.views[0].key,screen.id);
  assert(directory.includes('src="/previews/'+screen.id+'.webp"'));
  const adjacent=d=>screenURL(macScreens[(i+d+macScreens.length)%macScreens.length].id);
  for(const view of screen.views){
    const path=screenURL(view.key),html=from(path+'index.html');
    assert(!pages.has(path),path);
    assert(html.includes('href="/interface/#screen-'+screen.id+'"'),path);
    assert(html.includes('src="/images/'+view.image+'.webp"') && html.includes('href="/images/'+view.image+'.webp"'),path);
    assert(html.includes('src="/screens.js"')&&html.includes('href="/screens.css"'),path);
    assert.equal(html.match(/<img\b/g)?.length,1,path);
    assert(!/<[^>]+\sstyle\s*=/i.test(html) && !/\b(?:undefined|NaN|FIXME|TBD)\b/.test(html),path);
    assert(html.includes('<h1>'+esc(screen.name)+'</h1>') && html.includes(esc(view.entry)) && html.includes(esc(view.note)),path);
    assert(html.includes('/apple/Platform/'+view.source+'.swift"'),path);
    for(const [relation,delta] of [['prev',-1],['next',1]]){
      assert(html.includes('rel="'+relation+'"') && html.includes('href="'+adjacent(delta)+'"'),path);
    }
    const ids=Array.from(html.matchAll(/\bid="([^"]+)"/g),m=>m[1]);
    assert.equal(ids.length,new Set(ids).size,path);
    if(screen.views.length>1){
      for(const v of screen.views)assert(html.includes('href="'+screenURL(v.key)+'"'),v.key);
      assert(html.includes('href="'+path+'" aria-current="page"'),path);
      assert.equal(html.match(/aria-current="page"/g)?.length,1,path);
    }
    pages.set(path,{html,ids:new Set(ids)});
  }
}
console.log(`Checked ${macScreens.length} Mac screens and ${macViews.length} full-resolution views.`);
// Comparison sets are separate from the released UI and reuse its pixel space.
assert(directory.includes('href="'+studyURL(typeSamples[0])+'"'));
const studyPlates=new Set();
for(const sample of typeSamples){
  const path=studyURL(sample),html=from(path+'index.html');
  assert(!pages.has(path)&&macViews.some(v=>v.key===sample.key),path);
  assert(pages.get(screenURL(sample.key)).html.includes('href="'+path+'"'),path);
  assert(html.includes('href="'+screenURL(sample.key)+'"'),path);
  assert(html.includes('src="/type-study.js"')&&html.includes('src="/screens.js"'),path);
  assert(!/<[^>]+\sstyle\s*=/i.test(html)&&!/\b(?:undefined|NaN|FIXME|TBD)\b/.test(html),path);
  const ids=Array.from(html.matchAll(/\bid="([^"]+)"/g),m=>m[1]);
  assert.equal(new Set(ids).size,ids.length,path);
  for(const k of Object.keys(editions)){
    const image='/images/'+studyImage(sample,k)+'.webp';
    assert(!studyPlates.has(image),image);
    studyPlates.add(image);
    assert(html.includes('src="'+image+'"')&&html.includes('<image href="'+image+'"'),image);
    assert(html.includes('data-look="'+k+'"')&&html.includes('data-version="'+k+'"'),path);
  }
  assert.equal(sample.details.length,new Set(sample.details.map(d=>d.id)).size);
  for(const {role,rect} of sample.details){
    const [x,y,w,h]=rect;
    assert(x>=0&&y>=0&&w>0&&h>0&&x+w<=3840&&y+h<=2160,path+' '+role);
    assert(editions.a.cuts[role]&&editions.b.cuts[role]&&html.includes('data-rect="'+rect.join(' ')+'"'),role);
  }
  pages.set(path,{html,ids:new Set(ids)});
}
console.log(`Checked ${studyPlates.size} type comparisons across ${typeSamples.length} screens.`);
// Icon references share the release captures, stamp sheets and game art.
{
  const html=from(iconURL+'index.html');
  const ids=[...html.matchAll(/\bid="([^"]+)"/g)].map(m=>m[1]);
  assert(!pages.has(iconURL)&&directory.includes('href="'+iconURL+'"'));
  for(const sample of typeSamples)assert(pages.get(studyURL(sample)).html.includes('href="'+iconURL+'"'));
  assert.equal(ids.length,new Set(ids).size);
  assert(!/<[^>]+\sstyle\s*=/i.test(html)&&!/\b(?:undefined|NaN|FIXME|TBD)\b/.test(html));
  assert.deepEqual([...html.matchAll(/data-key="([^"]+)"/g)].map(m=>m[1]),icons.map(i=>i.id));
  for(const item of icons){
    assert(ids.includes('icon-'+item.id)&&html.includes(esc(item.name)),item.id);
    const example=item.example;
    if(example?.view.key)assert(html.includes(screenURL(example.view.key)+'#pin='+example.coords.join(',')),item.name);
  }
  assert.equal(faces.length,12);
  assert.equal(badges.length,8);
  assert(html.includes('href="/game/icons.png"'));
  assert(html.includes('href="/icons/parkbound.png"'));
  assert(html.includes('src="/icons.js"')&&html.includes('href="/icons.css"'));
  pages.set(iconURL,{html,ids:new Set(ids)});
  console.log(`Checked ${icons.length} icon references and ${icons.filter(i=>i.example).length} in-game details.`);
}
for(const [path,{html,ids}] of pages){
  for(const [,attribute,uri] of html.matchAll(/\b(href|poster|src|data-carving)="([^"]+)"/g)){
    const u=new URL(uri,host+path);
    if(u.origin!==host){
      assert.equal(attribute,'href','Remote dependency '+uri);
      const origin=u.pathname.match(/^\/rustyameadows\/national-park-racer\/blob\/([a-z0-9]+)\/(.+)$/);
      if(u.hostname==='github.com'&&origin){
        const [,rev,source]=origin;
        if(!sourceLinks.has(rev))sourceLinks.set(rev,new Set());
        sourceLinks.get(rev).add(decodeURIComponent(source));
      }
      assert(u.hostname==='github.com'||allowedLinks.has(uri.replaceAll('&amp;','&')),uri);
      continue;
    }
    const key=decodeURIComponent(u.pathname);
    if(key.endsWith('/')){
      ++links;
      assert(pages.has(key),path+' → '+uri);
      if(u.hash&&key.startsWith('/interface/screens/')&&/^#pin=\d+,\d+$/.test(u.hash)){
        const [x,y]=u.hash.slice(5).split(',').map(Number);
        assert(x<3840&&y<2160,path+' → '+uri);
      }else if(u.hash)assert(pages.get(key).ids.has(decodeURIComponent(u.hash.slice(1))),path+' → '+uri);
    }else assets.add(key);
  }
  for(const [,id] of html.matchAll(/aria-(?:labelledby|controls)="([^"]+)"/g))assert(ids.has(id),path+' '+id);
}
// A release can link the game build and the current research separately.
// Run this after staging the book, including new measurements in main.
if(process.argv.includes('--sources')){
  for(const [rev,refs] of sourceLinks){
    const args=rev==='main'?['ls-files','-z']:['ls-tree','-rz','--name-only',rev];
    const files=new Set(execFileSync('git',args,{cwd:'..',encoding:'utf8',maxBuffer:32*1024*1024}).split('\0'));
    for(const file of refs)assert(files.has(file),'Missing at '+rev+' · '+file);
    console.log('Checked '+refs.size+' source links at '+rev);
  }
}
for(const [,path] of from('book.css').matchAll(/url\("([^"]+)"\)/g))assets.add(path);
function bytes(file,length){
  const buf=Buffer.alloc(length), fd=openSync(file,'r');
  try{readSync(fd,buf,0,length,0)}finally{closeSync(fd)}
  return buf;
}
function webp(b){
  assert.equal(b.toString('ascii',8,12),'WEBP');
  switch(b.toString('ascii',12,16)){
    case 'VP8X':return [1+b.readUIntLE(24,3),1+b.readUIntLE(27,3)];
    case 'VP8 ':return [b.readUInt16LE(26)&16383,b.readUInt16LE(28)&16383];
    case 'VP8L':return [1+(b.readUInt32LE(21)&16383),1+((b.readUInt32LE(21)>>14)&16383)];
    default:throw new Error('Unknown WebP chunk');
  }
}
for(const key of assets){
  const file=resolve(base,'.'+key);
  assert(file.startsWith(base)&&existsSync(file)&&statSync(file).isFile()&&statSync(file).size>0,key);
  if(key.startsWith('/images/')){
    assert.deepEqual(webp(bytes(file,64)),[3840,2160],key); photos++;
  }else if(key.startsWith('/icons/')&&key.endsWith('.webp')){
    assert.deepEqual(webp(bytes(file,64)),[416,416],key);
  }else if(key.startsWith('/previews/')){
    assert.deepEqual(webp(bytes(file,64)),[800,450],key);
  }else if(key.startsWith('/paths/')){
    const code=key.slice('/paths/'.length,-4);
    const {atlas}=islands[code]??texas[code]??canyon[code]??california[code]??staircase[code]??sierra[code]??passage[code]??mesa[code],buf=bytes(file,30);
    const step=atlas.paper.step;
    assert.deepEqual([buf.readUInt32BE(16),buf.readUInt32BE(20),buf[25]],
      [atlas.bounds[2]/step,atlas.bounds[3]/step,3]);
    assert(readFileSync(file).equals(readFileSync(join('.work',key))));
  }else if(localStudies.some(s=>key.startsWith('/'+s.folder+'/'))||key.startsWith('/mesa/')||key.startsWith('/staircase/')||key.startsWith('/bend/')||key.startsWith('/canyon/')||key.startsWith('/coast/')){
    const data=localStudies.find(s=>key.startsWith('/'+s.folder+'/'));
    const isMesa=key.startsWith('/mesa/'),isStair=key.startsWith('/staircase/'),isCanyon=key.startsWith('/canyon/'),isCoast=key.startsWith('/coast/');
    const [,,kind,name]=key.split('/'),tag=name.slice(0,-5);
    const [plates,source,layers]=data?[data.images,data.sheets,data.layers]:isMesa?[mesaPhotos,mesaSheets,mesaMaps]:isStair?[stairPhotos,stairSheets,stairMaps]:isCoast?[coastPhotos,coastSheets,coastMaps]:
      isCanyon?[canyonPhotos.photos,canyonSheets,canyonMaps]:[bendPhotos,sheets,bendMaps];
    const record=(kind==='plates'?plates:kind==='imagery'?source:layers)[tag];
    if(record){
      const digest=kind==='plates'?record.webp_sha256:record.sha256;
      assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),digest,key);
      assert.deepEqual(webp(bytes(file,64)),kind==='plates'?record.webp_size:[...record.shape].reverse(),key);
    }else{
      assert(kind==='maps'&&stops.some(s=>s.id===tag&&(data?data.charts[s.race]:isMesa?mesa[s.explore]:isStair?staircase[s.explore]:isCoast?california[s.explore]:isCanyon?canyon[s.explore]:texas[s.race])),key);
      assert.deepEqual(webp(bytes(file,64)),[3840,isCanyon||isCoast||isStair||isMesa||data?2304:2880],key);
    }
  }else if(key.startsWith('/island/')){
    const [,,kind,name]=key.split('/');
    const [tag,type]=name.split('.')[0].split('-');
    const record=kind==='plates'?photosByName[tag]:islandSheets[tag];
    assert(record,key);
    const sha=kind==='plates'?record.webp_sha256:record[type==='color'?'aerial':'relief'];
    assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),sha,key);
    assert.deepEqual(webp(bytes(file,64)),kind==='plates'?record.webp_size:[record.width,record.height],key);
  }else if(key.startsWith('/field/')){
    const [, ,kind,name]=key.split('/');
    const id=name.split('.')[0];
    const record={plates,terrain:grids,orthos:aerial}[kind][id];
    assert(record,key);
    const sha=kind==='orthos'?record.sha256:record.webp_sha256;
    assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),sha,key);
    if(kind==='plates')assert.deepEqual(webp(bytes(file,64)),[record.width,record.height],key);
  }else if(key.startsWith('/atlas/')){
    assert.deepEqual(webp(bytes(file,64)),[4524,2916],key);
  }else if(key.startsWith('/references/trails/')){
    const p=Object.values(referencePhotos).find(p=>'/references/trails/'+p.file===key);
    assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),p.sha256,key);
    if(p.fieldKey)assert(read('geography/fieldwork/mojave/photo-register.csv').includes('\n'+p.fieldKey+','),key+' in photo register');
  }else if(key.startsWith('/references/')){
    const sheet=Object.values(courseLayers).find(s=>'/'+s.folder+'/'+s.file===key);
    const plate=key.match(/^\/references\/courses\/([a-z-]+)-map\.webp$/);
    if(sheet||plate){
      const entry=sheet??courseLayers[plate[1]==='jotr-valley'?plate[1]:plate[1]+'-area'];
      assert.deepEqual(webp(bytes(file,64)),[...entry.shape].reverse(),key);
      if(sheet)assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),entry.sha256,key);
      continue;
    }
    const record=sources.find(p=>key==='/references/'+p.file);
    if(record){
      assert(real.includes(key));
      if(key.endsWith('.jpg'))assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),record.originalSha256);
      else assert.deepEqual(webp(bytes(file,64)),[record.width,record.height],key);
    }else{
      const code=key.split('/').at(-1).split('.')[0].toUpperCase();
      const raster=code==='BRCA'?bryceRelief:code==='SUCR'||code==='REDW'||localStudies.some(s=>s.classic===code)?JSON.parse(read('geography/tour/terrain/'+code+'/info.json')).rgb:terrain(code,{relief:true});
      assert.deepEqual(webp(bytes(file,64)),[raster.width,raster.height],key);
    }
  }else if(key.startsWith('/movies/')){
    const buf=bytes(file,65536);
    const pos=buf.indexOf('avc1',64);
    assert(pos!==-1&&buf.indexOf('moov')<buf.indexOf('mdat'),key+' needs a streamable H.264 movie');
    assert.deepEqual([buf.readUInt16BE(pos+28),buf.readUInt16BE(pos+30)],[3840,2160],key);
    if(newFilmNames.has(key.slice(8,-4))||localStudies.some(s=>key==='/movies/'+s.slug+'.mp4')||key==='/movies/canyon-country.mp4'||key==='/movies/rim-sunrise.mp4'||key==='/movies/grand-staircase.mp4'||key==='/movies/slickrock-sunrise.mp4'||key==='/movies/california-dreamin.mp4'||key==='/movies/grandview.mp4'||key==='/movies/grand-canyon-country.mp4'){
      assert(statSync(file).size<100_000_000,key+' file size');
      const audio=buf.indexOf('mp4a',64),hasMix=key!=='/movies/grand-canyon-country.mp4';
      assert.equal(audio!==-1,hasMix,key+' soundtrack');
      if(hasMix)assert.deepEqual([buf.readUInt16BE(audio+20),buf.readUInt16BE(audio+28)],[2,48000],key+' stereo AAC');
    }
    clips++;
  }else if(key.startsWith('/sound/')){
    assert(bytes(file,12).includes(key.endsWith('.m4a')?'ftyp':'RIFF'),key);
    sounds++;
  }
}
function verifyUsage(dir,stem){
  for(const e of readdirSync(dir,{withFileTypes:true})){
    const key=stem+'/'+e.name;
    if(e.isDirectory()) verifyUsage(join(dir,e.name),key);
    else assert(assets.has(key),'Unused published asset '+key);
  }
}
verifyUsage('assets','/images');
verifyUsage('previews','/previews');
verifyUsage('atlas','/atlas');
verifyUsage('references','/references');
verifyUsage('movies','/movies');
verifyUsage('music','/sound');
execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/races-4k.json','--4k','--all-courses'],{stdio:'inherit'});
for(const s of localStudies)for(const code of Object.keys(s.districts)){
  execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/'+s.folder+'-explore-motion.json','--4k','--district',code],{stdio:'inherit'});
}
for(const code of Object.keys(mesa)){
  execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/mesa-explore-motion.json','--4k','--district',code],{stdio:'inherit'});
}
for(const code of Object.keys(staircase)){
  execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/staircase-explore-motion.json','--4k','--district',code],{stdio:'inherit'});
}
for(const code of Object.keys(california)){
  execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/california-explore-motion.json','--4k','--district',code],{stdio:'inherit'});
}
for(const code of Object.keys(canyon)){
  execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/canyon-explore-motion.json','--4k','--district',code],{stdio:'inherit'});
}
for(const code of Object.keys(texas)){
  execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/bend-explore-motion.json','--4k','--district',code],{stdio:'inherit'});
}
for(const code of Object.keys(islands)){
  execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/island-explore-motion.json','--4k','--district',code],{stdio:'inherit'});
}
console.log(`Checked ${articles.length} numbered pages, ${atlas.length} atlas pages and ${chapters.length} overviews, ${links} internal links, ${photos} 4K stills, ${clips} 4K clips and ${sounds} audio samples.`);
if(process.argv.includes('--live')){
  const requests=[...pages.keys(),...redirects,'/course-link.js',...assets];
  const total=requests.length;
  async function worker(){
    while(requests.length){
      const path=requests.pop(),response=await fetch(host+path,{method:'HEAD'});
      assert.equal(response.status,200,path);
      assert(Number(response.headers.get('Content-Length'))>0,path);
    }
  }
  await Promise.all(Array.from({length:6},worker));
  for(const key of assets){
    if(!/^\/(movies|sound)\//.test(key))continue;
    const response=await fetch(host+key,{headers:{Range:'bytes=8-71'}});
    assert.equal(response.status,206,key);
    assert.equal((await response.arrayBuffer()).byteLength,64,key);
  }
  for(const path of ['/.work/','/../.git/config','/build.mjs','/apple/README.md']){
    assert.equal((await fetch(host+path,{method:'HEAD'})).status,404,path);
  }
  console.log(`Verified ${total} live URLs and seeking in all audio and video files.`);
}
