// Project the production road corrections, stops, campsite approaches and
// curated drives once. No Node binary or script is needed to read this map.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {mkdirSync,writeFileSync,readFileSync,existsSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {endianness} from 'node:os';

const [src,out] = process.argv.slice(2);
assert(src && out, 'Usage: node stage_atlas.mjs <repository> <staged bundles>');
const directory = resolve(out), root = resolve(src), gpu = join(root,'web/gpu');
assert(directory !== root && !directory.startsWith(join(root,'web')+'/'));
assert.equal(endianness(),'LE');
const source = path => import(pathToFileURL(join(gpu,path)));
const {world,atlas,load} = await source('build/world-sample.mjs');
mkdirSync(directory,{recursive:true});
function write(name,bytes){
 const file=join(directory,name);
 if(!existsSync(file)||!readFileSync(file).equals(bytes))writeFileSync(file,bytes);
}
function store({region,meta},record) {
 const {code,lines,stops,camps,guides} = record;
 assert.equal(stops.length,code==='VOGS'?10:25);
 assert.equal(camps.length,code==='VOGS'?0:517);
 if(code==='JOTR')assert.equal(lines.length,650);
 assert.equal(guides.length,10);
 assert.equal(new Set(camps.map(v=>v.camp+'/'+v.id)).size,camps.length);
 assert(stops.every((s,i)=>s.i===i && region.inside(s.x,s.z)));
 assert(camps.every(({arrival:[x,z,h]})=>Number.isFinite(h)&&region.inside(x,z)));
 const packed = [];
 let first = 0;
 for(const guide of guides){
  if(guide.catalogue){assert.equal(guide.catalogue,'JOTR-skull');continue;}
  const {triples,pace} = guide;
  assert.equal(triples.length,3*pace.length);
  const data = new Float32Array(pace.length*4);
  for(let i=0;i<pace.length;i++){
   const d=triples[3*i+2];
   assert(i===0?d===0:d>triples[3*i-1]);
   assert(pace[i]>0 && pace[i]<30);
   data[4*i]=triples[3*i];
   data[4*i+1]=triples[3*i+1];
   data[4*i+2]=d;
   data[4*i+3]=pace[i];
  }
  packed.push(Buffer.from(data.buffer));
  guide.first=first; guide.count=pace.length;
  first+=pace.length;
  delete guide.triples;
  delete guide.pace;
 }
 const buffer=Buffer.concat(packed);
 record.version=1;
 record.sha256=createHash('sha256').update(buffer).digest('hex');
 record.bounds=meta.bounds;
 record.utm=meta.utm;
 record.coarse=meta.coarse;
 record.ridges=meta.files.ridges;
 record.cells=meta.cells;
 write(code+'-guides.bin',buffer);
 write(code+'-atlas.json',Buffer.from(JSON.stringify(record,(_,v)=>{
  if(typeof v==='number')assert(Number.isFinite(v),'Non-finite atlas value');
  return v;
 })));
 console.log('PARKBOUND • '+code+' • '+stops.length+' stops, '+camps.length+' campsite arrivals, '+lines.length+' map lines, '+first+' guide samples');
}
const joshua=world('JOTR');
store(joshua,atlas(joshua));

// world-sample.world() expects an original Godot walking trail. VOGS is
// regional-only. Construct the same production District and excursion data
// as Region.beginRegion, with road grades instead of a local trail rim.
const code='VOGS';
const {District} = await source('runtime/land.js');
const {stopsFor,landmarks} = await source('runtime/itineraries.js');
const {excursion} = await source('runtime/drives.js');
const meta=JSON.parse(readFileSync(join(gpu,'bundles',code+'-region.json')));
assert(meta.regionOnly && meta.code===code);
// The journal is a separate scaled loop, not a guide or a race. Decode and
// verify its measured chain, then preserve its source length in the atlas.
const walk=JSON.parse(readFileSync(join(gpu,'bundles',code+'-walk.json')));
assert(walk.regionOnly && walk.origin===meta.utm[2] && walk.loopLength>0 && walk.scale>0);
const chain=new Float32Array(load(walk.files.journal).buffer);
assert(chain.length>6 && chain.length%3===0 && chain.every(Number.isFinite));
let distance=0;
for(let i=0;i<chain.length;i+=3){
 const j=(i+3)%chain.length;
 distance+=Math.hypot(chain[j]-chain[i],chain[j+2]-chain[i+2])/walk.scale;
}
assert(Math.abs(distance-walk.loopLength)<walk.loopLength*.001,'Journal loop length mismatch');
const journal={loopLength:walk.loopLength,samples:chain.length/3};
const region=new District(meta,...['ridges','lines','grades'].map(k=>load(meta.files[k])));
const stops=stopsFor(code,{});
const lines=region.roads.map(({kind,name,xy})=>({kind,name,xy:Array.from(xy)}));
const guides=stops.map(stop=>{
 const trip=excursion(region,stop);
 assert(trip && trip.span>0);
 return {stop:stop.i,title:trip.title,span:trip.span,heading:trip.heading,
         triples:new Float32Array(trip.tour.buffer),pace:new Float32Array(trip.pace.buffer)};
});
store({region,meta},{code,lines,names:meta.names,stops,camps:[],guides,landmarks:landmarks[code],journal});
