// Compare the packed navigable district and the landmark the player sees.
// Reads only the staged bundle. No graphics adapter, downloads or source GIS.
import assert from 'node:assert/strict';
import {campSites,laneFor} from '../runtime/camp-index.js';
const shim=!globalThis.GPUBufferUsage;
if(shim)globalThis.GPUBufferUsage={VERTEX:32,INDEX:16};
const {Formation,XL,ZT,WX}=await import('../runtime/formation.js');
if(shim)delete globalThis.GPUBufferUsage;

export function jumbo(r,meta,load){
 const site=new Formation(r);
 const {files}=site.meta=meta;
 const width=WX*2+1;
 site.bed=new Int16Array(load(files.bed).buffer);
 for(let p=0;p<site.bed.length;p+=width){
  for(let i=p+1;i<p+width;i++)site.bed[i]+=site.bed[i-1];
 }
 site.types=load(files.type);
 site.lookup=new Int16Array(load(files.lookup).buffer);
 site.tops=new Int16Array(load(files.cap).buffer);
 const at=(x,z)=>site.high(Math.round((x-XL)*4),Math.round((z-ZT)*4));
 const extra=(x,z)=>at(x,z)-site.altitude(x,z);
 const out={};
 let count=0,travel=0;
 const drive=(x,z,key,asphalt)=>{
  count++;
  if(asphalt)assert.equal(site.type(x,z),5,key+' leaves asphalt at '+x+','+z);
  // Slow-speed Explore dimensions from explore/rover.gd. Zero chip
  // allowance means the driver can restart without boosting or hopping.
  const h=site.altitude(x,z);
  const u=site.contact(x,z,.374,h+.144,0,out);
  assert.equal(u,x,key+' blocked east/west at '+x+','+z);
  assert.equal(out.clipZ,z,key+' blocked north/south at '+x+','+z);
 };
 const streets=r.roads.filter(t=>r.meta.names[t.name]==='Jumbo Rocks Campground');
 assert.equal(streets.length,25);
 assert.equal(r.meta.jumboRoads.length,25);
 const ids=new Set();
 for(const [id,,,,points] of r.meta.jumboRoads){
  assert(!ids.has(id));
  ids.add(id);
  const aligned=streets.filter(({xy})=>xy.length===points.length&&xy.every((v,i)=>v===points[i]));
  assert.equal(aligned.length,1,'Missing or repeated Jumbo Rocks road '+id);
  for(let i=2;i<points.length;i+=2){
   const x=points[i-2],z=points[i-1],dx=points[i]-x,dz=points[i+1]-z;
   const length=Math.hypot(dx,dz),n=Math.ceil(length*4);
   assert(length>0);
   travel+=length;
   for(let j=0;j<=n;j++)drive(x+dx*j/n,z+dz*j/n,id,true);
  }
 }
 const stalls=campSites(r.meta).filter(t=>t.camp==='jumbo');
 assert.equal(stalls.length,124);
 assert.equal(new Set(stalls.map(t=>t.id)).size,124);
 assert.equal(Object.keys(r.meta.jumboApproach).length,124);
 for(const s of stalls){
  const {id,x,z,a,b}=s;
  assert.deepEqual([a,b],r.meta.jumboApproach[id]);
  const front=laneFor(r,s);
  assert(front&&Math.hypot(front.x-a,front.z-b)<20,'Wrong approach '+id);
  drive(front.x,front.z,'Arrival '+id,true);
  // A sample in the gap between planks can miss the top. Include four
  // neighbours, without reaching a seat, tree or grill.
  const top=Math.max(extra(x,z),extra(x-.25,z),extra(x+.25,z),extra(x,z-.25),extra(x,z+.25));
  assert(Math.abs(top-.76)<.06,'Table '+id+' surface at '+top);
 }
 // On the north side real step edges interrupt the packed trail.
 // The trail guide, fire lane and both side paths share the collision atlas.
 const [,,course]=JSON.parse(new TextDecoder().decode(load(files.draws)));
 // The game has two ways to draw a street. IDs tie each local map
 // stroke (metres around Skull Rock) to its less dense atlas trace.
 assert.equal(course.campIds.length,streets.length);
 assert.equal(course.camp.length,streets.length);
 assert.deepEqual(new Set(course.campIds),ids);
 for(const [i,road] of course.camp.entries()){
  const id=course.campIds[i];
  const trace=r.meta.jumboRoads.find(t=>t[0]===id)[4];
  for(const end of [0,-1]){
   const [x,z]=road.at(end);
   assert(Math.hypot(x+10320-trace.at(end*2),z+1800-trace.at(end*2+1))<.02,'Offset curb '+id);
  }
  for(const [x,z] of road)drive(10320+x,1800+z,'Local street '+id,true);
 }
 drive(9718.19,2461.77,'Site 122 parking',true);
 assert(Math.abs(at(9932.73,2530.68)+1270-1343.83)<.12,'Missing cap above site 18');
 const near=([x,z])=>x>-193&&x< -177&&z>514&&z<534;
 const march=(path,key)=>{
  for(let i=1;i<path.length;i++){
   const [x,z]=path[i-1],dx=path[i][0]-x,dz=path[i][1]-z;
   const n=Math.ceil(Math.hypot(dx,dz)*8);
   for(let j=0;j<=n;j++)drive(10320+x+dx*j/n,1800+z+dz*j/n,key,false);
  }
 };
 const ascent=course.loop.filter(near);
 assert(ascent.length>5);
 march(ascent,'Nature Trail steps');
 march(course.walk,'Amphitheater');
 march(course.spurs.at(-1).slice(0,-3),'Restroom');
 assert(at(10067.81,2424.15)>46+18.55,'Missing stage roof');
 console.log('Jumbo Rocks',ids.size,'lanes',Math.round(travel),'m',count,'clearance probes',stalls.length,'tables and arrivals');
 return site;
}
