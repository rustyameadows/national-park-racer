// Check the same output a reader receives, including fragments inside folded entries.
import {existsSync,statSync,openSync,readSync,closeSync,readFileSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join,resolve} from 'node:path';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
import './build.mjs';
import {routes,areas,stops,courseKey} from './src/atlas.mjs';
import {courses,read,ridge} from './src/game.mjs';
import {terrain} from './src/route-maps.mjs';
import {createHash} from 'node:crypto';

const base=fileURLToPath(new URL('./_site/',import.meta.url));
const host='http://127.0.0.1:'+(process.env.PORT||4178);
const from=p=>readFileSync(join(base,p),'utf8');
const docs=JSON.parse(from('index.js').slice('window.bookIndex='.length,-1));
const pages=new Map(),assets=new Set();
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
for(const t of routes){
  const html=bodyOf(t.key);
  assert(html.includes('src="/atlas/'+t.id+'.webp"'));
  for(const s of t.stops){
    assert(html.includes('href="/'+s.key+'/"'),s.key);
    assert(bodyOf(s.key).includes('href="/'+t.key+'/"'),s.key+' back to trip');
  }
}
for(const c of courses){
  const html=bodyOf(courseKey(c.code));
  const map=terrain(c.code);
  assert(html.includes('/'+(map.folder??'references')+'/'+map.file)&&html.includes('data-samples='),c.code);
  const rows=JSON.parse(html.match(/data-samples="([^"]+)"/)[1]);
  assert(rows.length>400&&rows[0][4]===0&&rows.every((r,i)=>!i||r[4]>rows[i-1][4]),c.code);
  assert.equal((rows.at(-1)[4]/1609.344).toFixed(2),c.miles);
  assert.equal(rows[0][0]===rows.at(-1)[0]&&rows[0][1]===rows.at(-1)[1],!c.stage);
  assert(bodyOf('racing/rules').includes('/'+courseKey(c.code)+'/'));
}
for(const a of areas)assert(pages.get('/world/areas/').ids.has(a.id));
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
  const pictures=Array.from(page.matchAll(/src="\/images\/arrivals\/([^"]+)"/g),m=>m[1]);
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
const sources=Object.values(JSON.parse(read('bible/measurements/sources.json')));
const allowedLinks=new Set([...Object.values(plates).map(p=>p.page),...sources.map(p=>p.source),read('geography/README.md').match(/\[National Park Service trail record for Hidden Valley Nature\]\((https:[^)]+)\)/)[1]]);
for(const [path,{html,ids}] of pages){
  for(const [,attribute,uri] of html.matchAll(/\b(href|poster|src|data-carving)="([^"]+)"/g)){
    const u=new URL(uri,host+path);
    if(u.origin!==host){
      assert.equal(attribute,'href','Remote dependency '+uri);
      assert(u.hostname==='github.com'||allowedLinks.has(uri.replaceAll('&amp;','&')),uri);
      continue;
    }
    const key=decodeURIComponent(u.pathname);
    if(key.endsWith('/')){
      ++links;
      assert(pages.has(key),path+' → '+uri);
      if(u.hash)assert(pages.get(key).ids.has(decodeURIComponent(u.hash.slice(1))),path+' → '+uri);
    }else assets.add(key);
  }
  for(const [,id] of html.matchAll(/aria-(?:labelledby|controls)="([^"]+)"/g))assert(ids.has(id),path+' '+id);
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
  }else if(key.startsWith('/references/')){
    const record=sources.find(p=>key==='/references/'+p.file);
    if(record){
      assert(real.includes(key));
      if(key.endsWith('.jpg'))assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),record.originalSha256);
      else assert.deepEqual(webp(bytes(file,64)),[record.width,record.height],key);
    }else{
      const raster=terrain(key.split('/').at(-1).split('.')[0].toUpperCase());
      assert.deepEqual(webp(bytes(file,64)),[raster.width,raster.height],key);
    }
  }else if(key.startsWith('/movies/')){
    const buf=bytes(file,65536);
    const pos=buf.indexOf('avc1',64);
    assert(pos!==-1&&buf.indexOf('moov')<buf.indexOf('mdat'),key+' needs a streamable H.264 movie');
    assert.deepEqual([buf.readUInt16BE(pos+28),buf.readUInt16BE(pos+30)],[3840,2160],key);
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
verifyUsage('atlas','/atlas');
verifyUsage('references','/references');
verifyUsage('movies','/movies');
verifyUsage('music','/sound');
execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/races-4k.json','--4k','--all-courses'],{stdio:'inherit'});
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
