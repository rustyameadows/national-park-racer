// Validate the drivable area, the bearings of all ten starts and the streamed
// terrain directly from a checkout or an installed game. No survey cache.
import assert from 'node:assert/strict';
import {json,load,edges} from './survey-pages.mjs';
import {Field} from '../runtime/contours.js';
import {unpack,surface,contact} from '../runtime/land.js';
import {heights} from '../runtime/keys.js';
import {nursery} from '../runtime/understory.js';
import {excursion} from '../runtime/drives.js';
import {stopsFor} from '../runtime/itineraries.js';
const code='VOGS';
const meta=json(code+'-region'),world=json(code+'-walk'),kit=json(code+'-kit'),stands=json(code+'-stands');
const f=new Field(meta,...['ridges','lines','grades'].map(k=>load(meta.files[k])),world.visit.extent,world.scale);
assert.equal(meta.epsg,26912);
assert.deepEqual(meta.utm,[594000,4126000,1500]);
assert.equal(meta.regionOnly,true);
assert.equal(world.regionOnly,true);
const journal=new Float32Array(load(world.files.journal).buffer);
assert(journal.length%3===0&&journal.every(Number.isFinite));
assert(Math.abs(world.loopLength-43254)<20);
const stops=stopsFor(code,{});
assert.equal(stops.length,10);
let terrain=0,total=0,max=0,grade=0;
const snap=x=>Math.round(x/64)*64;
for(const {xy,kind,name,grade:y} of f.roads)if(kind){
 const title=meta.names[name];
 let peak=0,len=0;
 for(let i=2;i<xy.length;i+=2){
  const gap=Math.hypot(xy[i]-xy[i-2],xy[i+1]-xy[i-1]);
  assert(gap>0&&gap<7,title+' gap '+gap);
  peak=Math.max(peak,Math.abs(y[i/2]-y[i/2-1])/gap);
  len+=gap;
 }
 grade=Math.max(grade,peak);total+=len;
 console.log(title,Math.round(len),'m, maximum grade',peak.toFixed(3));
}
for(const stop of stops){
 const {x,z,name}=stop,route=excursion(f,stop),p=new Float32Array(route.tour.buffer),pace=new Float32Array(route.pace.buffer);
 assert(f.inside(x,z)&&p.length===3*pace.length&&pace.every(n=>n>0&&n<=11));
 const delta=Math.cos(stop.heading-route.heading);
 let time=0,width=0,margin=1e5;
 for(let i=0;i<p.length;i+=3){
  const a=p[i],b=p[i+1];
  const d=f.nearest(a,b,7)?.distance;
  assert(d<6,name+' leaves road at '+a+','+b);
  width=Math.max(width,d);
  if(i%60===0)margin=Math.min(margin,f.gap(a,b,40));
  if(i)time+=(p[i+2]-p[i-1])/pace[i/3];
 }
 assert(delta>.98&&margin>12&&Math.abs(stop.minutes-time/60)<.65,name+' bearing, margin or duration');
 max=Math.max(max,width);
 console.log(name,Math.round(route.span)+' m', (time/60).toFixed(2)+' min, max offset',width.toFixed(2),'m, starts',delta.toFixed(3),'margin',margin);
}
assert(max<1.6&&grade<.208&&Math.abs(total-66663)<10);
console.log('All roads',Math.round(total),'m, max guide offset',max,'grade',grade);
f.faces=kit.towers.filter(t=>!t.backdrop).map(t=>t.box);
f.skyline=true;
f.kit=nursery({keys:Object.keys(kit.meshes),sites:[],faces:f.faces,fixtures:stands.fixtures,crowns:load(stands.crowns),clasts:load(stands.clasts)});
function bench(x,z){
 const key=f.cell(x,z);
 f.pages.clear();
 for(let j=-1;j<=1;j++)for(let i=-1;i<=1;i++){
  const k=key+j*f.width+i;
  if(meta.cells[k])f.pages.set(k,unpack(load(meta.cells[k]),257));
 }
 for(const e of kit.heights){
  if(x>=e.x-256&&z>=e.z-256&&x<=e.x+e.width+256&&z<=e.z+e.height+256)f.pages.set(e.name,heights(e,load(e.files)));
 }
 const field=f.build(x,z);
 assert(field.alt.every(Number.isFinite)&&field.vegetation.actors.every(Number.isFinite));
 return field;
}
for(const {x,z,name,heading} of [...stops,...stands.fixtures.map(([name,x,z])=>({name,x,z}))]){
 const b=bench(snap(x),snap(z)),alt=contact(b,x,z)+f.datum;
 assert(alt>1050&&alt<2150);
 if(heading===undefined)continue;
 let free=0,road=0;
 const c=b.vegetation.colliders;
 for(let i=0;i<=20;i+=.5){
  const u=x+Math.sin(heading)*i,v=z-Math.cos(heading)*i;
  let gap=100;
  for(let j=0;j<c.length;j+=5)gap=Math.min(gap,Math.hypot(u-c[j],v-c[j+1])-c[j+2]);
  if(gap<.75)break;
  free=i;
  assert([5,6].includes(surface(b,u,v)),name+' leaves its lane');
  road=i;
 }
 assert.equal(free,20,name+' blocked departure');
 console.log(name,alt.toFixed(1),surface(b,x,z),road,'m paved or dirt,',free,'m clear');
}
if(!process.env.QUICK){
 const seams=edges(meta.cells,f.width)+edges(meta.horizon,f.width/4);
 for(const t of kit.towers)for(const level of [t.far,t.near])if(level){
  const vb=load(level.vb),ib=new Uint32Array(load(level.ib).buffer);
  for(let i=28;i<vb.length;i+=32)assert.equal(vb[i],33,t.name+' wrong vertex type');
  assert(ib.length%3===0&&ib.every(index=>index<vb.length/32));
  terrain+=ib.length/3;
 }
 console.log(seams,'continuous coarse edges,',terrain,'rock triangles');
}
