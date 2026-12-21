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
 const counts={JOTR:[25,517,650,10],VOGS:[10,0,11,10],AMBO:[12,0,13,4],KELS:[11,0,5,3],ARTD:[10,0,9,8]};
 assert.deepEqual([stops.length,camps.length,lines.length,guides.length],counts[code]);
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
const {landmarks}=await source('runtime/itineraries.js');
for (const code of ['JOTR','VOGS','AMBO','KELS','ARTD']) {
 const w=world(code), record=atlas(w);
 if(w.meta.regionOnly) {
  const {walk,meta}=w, chain=new Float32Array(load(walk.files.journal).buffer);
  assert(walk.regionOnly && walk.origin===meta.utm[2] && walk.loopLength>0 && walk.scale>0);
  assert(chain.length>6 && chain.length%3===0 && chain.every(Number.isFinite));
  let distance=0;
  for(let i=0;i<chain.length-(walk.openJournal?3:0);i+=3) {
   const j=(i+3)%chain.length;
   distance+=Math.hypot(chain[j]-chain[i],chain[j+2]-chain[i+2])/walk.scale;
  }
  assert(Math.abs(distance-walk.loopLength)<walk.loopLength*.001,code+' journal length mismatch');
  record.journal={loopLength:walk.loopLength,samples:chain.length/3,open:!!walk.openJournal};
  record.landmarks=landmarks[code];
 }
 store(w,record);
}
