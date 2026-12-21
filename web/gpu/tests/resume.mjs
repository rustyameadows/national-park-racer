// Exercise the production route chooser on every named desert drive.
// node web/gpu/tests/resume.mjs /path/to/game/gpu
import assert from 'node:assert/strict';
import {json,load} from './survey-pages.mjs';
import {Field} from '../runtime/contours.js';
import {excursion,stationOn} from '../runtime/drives.js';
import {stopsFor} from '../runtime/itineraries.js';
// Only the two static buffer constants are read at module load. No device,
// buffers, DOM or application instance are needed for guide selection.
globalThis.GPUBufferUsage??={VERTEX:32,INDEX:16};
const {Region}=await import('../runtime/region.js');
for(const [code,count] of Object.entries({VOGS:10,AMBO:4,KELS:3,ARTD:8})){
 const meta=json(code+'-region'),world=json(code+'-walk');
 const field=new Field(meta,...['ridges','lines','grades'].map(k=>load(meta.files[k])),world.visit.extent,world.scale);
 const r=Object.create(Region.prototype);
 r.meta=meta;
 r.drives=new Map(stopsFor(code,{}).filter(s=>s.mode).map(s=>[s.i,excursion(field,s)]));
 assert.equal(r.drives.size,count);
 let locations=0,shared=0;
 for(const trip of r.drives.values()){
  const {x,z}=trip.position;
  r.traveling=true;r.requestedTrip=trip;r.at={heading:trip.heading};
  assert.equal(r.roadGuide(x,z,true)?.stop.mode,trip.stop.mode);
  r.traveling=false;r.requestedTrip=null;
  const p=new Float32Array(trip.tour.buffer);
  for(let j=0;j+18<p.length&&p[j+2]<trip.span-9;j+=147){
   r.at.heading=Math.atan2(p[j+15]-p[j],p[j+1]-p[j+16]);
   const x=p[j]+1.15*Math.cos(r.at.heading),z=p[j+1]+1.15*Math.sin(r.at.heading);
   if(Array.from(r.drives.values()).some(t=>t!==trip&&stationOn(t,x,z,4.3).distance<4.3))shared++;
   // Asking for a caption at another road cannot change our chosen guide.
   for(const other of r.drives.values())r.roadGuide(other.position.x,other.position.z);
   assert.equal(r.resumeTrip?.stop.mode,trip.stop.mode);
   assert.equal(r.roadGuide(x,z,true)?.stop.mode,trip.stop.mode,code+' at '+p[j+2]);
   locations++;
  }
  assert.notEqual(r.roadGuide(trip.last.x,trip.last.z)?.stop.mode,trip.stop.mode,'Finished guide repeated');
 }
 assert.ok(shared>0);
 console.log(code,count,'guides resumed at',locations,'stations, including',shared,'shared with other routes');
}
