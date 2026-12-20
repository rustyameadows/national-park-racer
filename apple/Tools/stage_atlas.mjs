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
const directory = resolve(out), root = resolve(src);
assert(directory !== root && !directory.startsWith(join(root,'web')+'/'));
assert.equal(endianness(),'LE');
const {world,atlas} = await import(pathToFileURL(join(root,'web/gpu/build/world-sample.mjs')));
const w = world('JOTR'), record = atlas(w);
const {lines,stops,camps,guides} = record;
assert.equal(stops.length,25);
assert.equal(camps.length,517);
assert.equal(lines.length,650);
assert.equal(guides.length,10);
assert.equal(new Set(camps.map(v=>v.camp+'/'+v.id)).size,camps.length);
assert(stops.every((s,i)=>s.i===i && w.region.inside(s.x,s.z)));
assert(camps.every(({arrival:[x,z,h]})=>Number.isFinite(h)&&w.region.inside(x,z)));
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
record.bounds=w.meta.bounds;
record.utm=w.meta.utm;
record.coarse=w.meta.coarse;
record.ridges=w.meta.files.ridges;
record.cells=w.meta.cells;
mkdirSync(directory,{recursive:true});
function write(name,bytes){
 const file=join(directory,name);
 if(!existsSync(file)||!readFileSync(file).equals(bytes))writeFileSync(file,bytes);
}
write('JOTR-guides.bin',buffer);
write('JOTR-atlas.json',Buffer.from(JSON.stringify(record,(_,v)=>{
 if(typeof v==='number')assert(Number.isFinite(v),'Non-finite atlas value');
 return v;
})));
console.log('PARKBOUND • '+stops.length+' stops, '+camps.length+' roadside arrivals, '+lines.length+' map lines, '+first+' guide samples, plus Skull Rock');
