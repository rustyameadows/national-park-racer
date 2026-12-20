// Run on the shipped WebGPU cast. Check the animated join and every
// individual shape key after page decompression and normal packing.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {gunzipSync} from 'node:zlib';
import {unpack as unpackPage} from '../runtime/unpack.js';
const dir=process.argv[2],cast=JSON.parse(readFileSync(join(dir,'cast.json')));

function unpack(pack){
 const data=Buffer.alloc(pack.size);
 let chunk=0;
 for(const [name,offset,count,width] of pack.chunks){
  const src=gunzipSync(readFileSync(join(dir,name)));
  assert.equal(src.length,count*width);
  unpackPage(src,data,offset,count,width,pack.steps?.[chunk]);
  chunk++;
 }
 return data;
}
const scarf=new Map();
let joins=0,keys=0,blinks=0,jaws=0,horns=0,grips=0,bends=0;
for(const driver of cast.drivers){
 const vb=unpack(driver.files.vb),ib=unpack(driver.files.ib),d=unpack(driver.files.morph);
 const actor=i=>vb.readUInt16LE(i*32+30)-driver.start;
 const xyz=i=>vb.toString('hex',i*32,i*32+12);
 const faces=new Map(),seam=new Map(),sets=new Map(),feathers=new Set();
 const surfaces=Array.from({length:driver.head},()=>new Set());
 for(const [part,first,n] of driver.shapes){
  sets.set(part,{first,n,max:Array(n).fill(0),parts:new Set(),fixed:0});
  if(n===2)blinks++;
  keys+=n;
 }
 for(let i=0;i<vb.length/32;i++){
  const type=vb.readUInt16LE(i*32+28);
  assert(type>=16&&(type<=32||type===64),'cast overlapped world vertex formats');
  if(type===64){
   const x=vb.readFloatLE(i*32+20),t=-vb.readFloatLE(i*32+24);
   assert(Math.abs(x)<=1&&t>=0&&t<=1,driver.name+' plume UV read as a morph');
   if(t>.9)feathers.add(actor(i));
  }
  if(actor(i)<driver.head)surfaces[actor(i)].add(vb.readUInt16LE(i*32+28));
  if(actor(i)===0)faces.set(xyz(i),i);
  if(vb.readUInt16LE(i*32+28)===20){
   assert.equal(driver.name,'Vega');
   const side=vb.readFloatLE(i*32+20);
   assert.equal(vb.readFloatLE(i*32+24),0);
   const part=actor(i);
   if(scarf.has(side))assert.equal(scarf.get(side),part);
   scarf.set(side,part);
  }
  const part=sets.get(actor(i));
  if(!part)continue;
  const {first,n,max}=part;
  const offset=vb.readFloatLE(i*32+20);
  part.parts.add(vb.readUInt16LE(i*32+28));
  let fixed=true;
  assert.equal(vb.readFloatLE(i*32+24),16*first+n);
  assert(Number.isInteger(offset)&&offset>=0&&32*(offset+n)<=d.length);
  // The same three floats on each side, no tolerance or raster tricks.
  const base=n===8?faces.get(xyz(i)):undefined;
  if(base!==undefined){
   seam.set(xyz(i),base);
   for(let c=12;c<15;c++)assert(Math.abs(vb.readInt8(i*32+c)-vb.readInt8(base*32+c))<=1);
  }
  for(let j=0;j<n;j++){
   let span=0,size=0;
   for(let c=0;c<3;c++){
    const k=(offset+j)*32+c*4;
    const dp=d.readFloatLE(k),dn=d.readFloatLE(k+16);
    // The neutral normals made a round trip through Godot’s octahedral encoding.
    if(base!==undefined)assert(dp===0&&Math.abs(dn)<.0002);
    span+=dp*dp;
    size+=(vb.readInt8(i*32+12+c)/127+dn)**2;
   }
   assert(Number.isFinite(size+span)&&span<.4&&size<1.06);
   max[j]=Math.max(max[j],Math.sqrt(span));
   if(span>0)fixed=false;
  }
  if(fixed)part.fixed++;
 }
 for(const {max} of sets.values())assert(Math.min(...max)>.0001,driver.name+' has an inert shape');
 assert.equal(feathers.size,driver.name==='Vega'?6:driver.name==='Rio'?17:0,driver.name+' detached plume');
 const flex=[...sets.values()].filter(v=>v.n===3);
 assert.equal(flex.length,driver.name==='June'?2:['Pip','Riff','Fern','Kip','Gus'].includes(driver.name)?1:0);
 for(const fold of flex){
  assert(fold.fixed>=8,driver.name+' bend opens a root');
  if(driver.name==='Gus'||driver.name==='Kip'){
   assert(fold.parts.has(21),'beard material');
   assert(fold.max[0]>.028&&fold.max[1]>.028&&fold.max[2]>.009,driver.name+' immobile beard '+fold.max);
  }else assert(fold.max[0]>.14&&fold.max[1]>.14&&fold.max[2]>.012,driver.name+' weak flex');
  bends++;
 }
 if(driver.name==='Mica'){
  const brim=[...sets.values()].find(v=>v.n===4);
  assert.deepEqual([...brim.parts],[19]);
  assert(brim.fixed>=800,'hat crown buckled');
  assert(brim.max.every(m=>m>.142&&m<.34),'brim folded too far');
 }
 const hands=[...sets.values()].filter(v=>v.n===1);
 assert.equal(hands.length,2,driver.name+' has no hand release');
 for(const hand of hands){
  assert(hand.max[0]>.013,driver.name+' fingers barely clear the wheel');
  assert(hand.fixed>10,driver.name+' displaced wrist');
  grips++;
 }
 if(driver.name==='Vega'||driver.name==='Rio'){
  const bill=[...sets.values()].find(v=>v.n===4);
  assert.deepEqual([...bill.parts],[30,31]);
  assert(bill.fixed>=33,driver.name+' palate detached');
  assert(bill.max[0]>.09&&bill.max[3]>.09);
  assert(bill.max[1]<bill.max[0]&&bill.max[2]<bill.max[3]);
  jaws++;
  continue;
 }
 assert(surfaces[0].has(32),driver.name+' missing nose or skin finish');
 if(['Gus','Kip','Dash'].includes(driver.name)){
  // Keratin is excluded from fur scattering. A growth-ring mesh placed
  // in a groomed group once caused guard hairs to grow on the horns.
  const pair=surfaces.filter(s=>s.has(31));
  assert.equal(pair.length,2,driver.name+' missing horn material');
  for(const s of pair)assert(!s.has(21),driver.name+' horn shares a groom');
  horns+=pair.length;
 }
 assert.equal(seam.size,80,driver.name+' rim');
 const counts=new Map();
 for(let j=0;j<driver.opaque*4;j+=12){
  const a=ib.readUInt32LE(j);
  if(actor(a)>1)continue;
  const b=ib.readUInt32LE(j+4),c=ib.readUInt32LE(j+8);
  const ids=[a,b,c].map(xyz);
  for(let k=0;k<3;k++){
   const x=ids[k],y=ids[(k+1)%3];
   if(seam.has(x)&&seam.has(y)&&x!==y){
    const edge=x<y?x+y:y+x;
    const pair=counts.get(edge)??[0,0];
    pair[actor(a)]++;counts.set(edge,pair);
   }
  }
 }
 assert.equal(counts.size,seam.size,driver.name+' skipped an edge');
 for(const pair of counts.values())assert.deepEqual(pair,[1,1]);
 joins+=seam.size;
}
assert.equal(keys,cast.weights);
assert.equal(joins,800);
assert.equal(blinks,24);
assert.equal(jaws,2);
assert.equal(horns,6);
assert.equal(grips,24);
assert.deepEqual([...scarf.keys()],[0,1]);
assert.notEqual(scarf.get(0),scarf.get(1));
console.log({keys,blinks,joins,jaws,horns,grips,bends});
