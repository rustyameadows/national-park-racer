// Pure checks of the renderer using actual wheel sections. Run against a
// staged /gpu directory. Browser coverage in rubber.cjs exercises the poses.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {gunzipSync} from 'node:zlib';
import {unpack as unpackPage} from '../runtime/unpack.js';
import {globalFloats,stainOffset,supportOffset,coating,supports} from '../runtime/rolling.js';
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
let wheels=0;
for(const driver of cast.drivers){
 const vb=unpack(driver.files.vb);
 assert.equal(driver.contact.length,4);
 for(const [j,actor] of driver.tires.entries()){
  const [r,w]=driver.contact[j];let outside=0,width=0;
  for(let i=0;i<vb.length;i+=32)if(vb.readUInt16LE(i+30)===actor){
   const y=vb.readFloatLE(i+4),z=vb.readFloatLE(i+8),radial=Math.hypot(y,z);
   outside=Math.max(outside,radial);
   if(radial>.967*r)width=Math.max(width,Math.abs(vb.readFloatLE(i)));
  }
  assert(Math.abs(outside-r)<1e-6&&Math.abs(w-width)<1e-6);
  wheels++;
 }
}
assert.equal(wheels,48);

// Give all four wheels different orientations and hub heights. Rotate and
// scale the chassis and apply the same small shift to all actors.
function transformed(scale){
 const out=new Float32Array(globalFloats),f=new Float32Array(220+cast.actors*12);
 for(const [slot,driver] of cast.drivers.entries()){
  f.set([0,0,scale,441,0,scale,0,213,-scale,0,0,-224],32+slot*16);
  for(const [j,actor] of driver.tires.entries()){
   const t=j*.923,c=Math.cos(t),s=Math.sin(t);
   const x=j%2?1:-1,z=j<2?.75:-.78,y=.017*j+driver.contact[j][0];
   f.set([0,s*scale,c*scale,441+z*scale,0,c*scale,-s*scale,213+y*scale,-scale,0,0,-224-x*scale],220+actor*12);
  }
  supports(out,f,slot,driver);
  for(let j=0;j<4;j++){
   const at=supportOffset+16*slot+j*4;
   const expect=[j%2?1:-1,.017*j,j<2?.75:-.78,driver.contact[j][1]];
   for(let k=0;k<4;k++)assert(Math.abs(out[at+k]-expect[k])<.0001);
  }
 }
 return out;
}
for(const scale of [.62,1,1.65])transformed(scale);

function sample(fps){
 const v=new Float32Array(globalFloats),i=stainOffset;
 const drive=(speed,kind,air=0,rain=0,snow=0,ford=0)=>{
  for(let j=0;j<fps;j++)coating(v,0,1/fps,speed,kind,air,rain,snow,ford,false);
  return [...v.slice(i,i+3)];
 };
 const stopped=drive(0,0);
 assert.equal(stopped[0],0);
 const loose=drive(12,1);
 assert(loose[0]>.8);
 assert.equal(drive(16,5,.48)[0],loose[0]);
 const dry=drive(12,5);
 assert(dry[0]<loose[0]&&dry[0]>.38);
 const ford=drive(10,4);
 assert(ford[0]<.001&&ford[1]>.95);
 const sun=drive(28,5);
 assert(sun[1]<.21);
 const snow=drive(8,6,0,0,1);
 assert(snow[2]>.8);
 const rain=drive(14,5,0,1);
 assert(rain[2]<.02&&rain[1]>.98);
 assert(v.slice(i+4).every(n=>n===0));
 return [...loose,...dry,...ford,...sun,...snow,...rain];
}
const low=sample(30);
for(const fps of [60,120])sample(fps).forEach((n,i)=>assert(Math.abs(n-low[i])<1e-5));
console.log('PASS 48 measured running bands, suspension at three scales and surface response at 30, 60 and 120 Hz');
