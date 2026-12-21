// Read the same catalogues, delta streams, collision and tour code as the
// shipping build. Includes both sets of road widths and the open endpoints.
// node web/gpu/tests/mojave.mjs /path/to/game/gpu
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {json,load,edges} from './survey-pages.mjs';
import {Field} from '../runtime/contours.js';
import {unpack,surface,contact} from '../runtime/land.js';
import {heights} from '../runtime/keys.js';
import {nursery} from '../runtime/understory.js';
import {excursion} from '../runtime/drives.js';
import {stopsFor} from '../runtime/itineraries.js';

const districts={
 AMBO:[12,508,4323,[611000,3823000,200]],
 KELS:[11,1083,3249,[617000,3864000,700]],
 ARTD:[10,325,14083,[516000,4024000,0]]
};
// Verify the complete playable area, including places far from every
// marker and road. The perimeter in the pack must be the reviewed survey.
const masks=JSON.parse(readFileSync(new URL('../../../geography/fieldwork/mojave/worlds.json',import.meta.url))).regions;
function footprint(code,kit,f){
 const survey=masks[{AMBO:'amboy',KELS:'kelso',ARTD:'artists'}[code]];
 assert.deepEqual(f.meta.utm,survey.origin_ENH_m);
 const [e,n]=survey.origin_ENH_m;
 const shape=survey.mask_EN_m.flatMap(([x,y])=>[x-e,n-y]);
 assert.equal(f.rings.length,1);
 const [{xy,west,north,east,south}]=f.rings;
 assert.equal(xy.length,shape.length);
 assert(xy.every((p,i)=>Math.abs(p-shape[i])<.051),'Unexpected perimeter change in '+code);
 // Each 512 m square that touches the perimeter or lies inside it must
 // have a one metre page of its own. Overlapping skirts do not count.
 const cells=new Set(kit.heights.map(p=>[p.x+p.skirt,p.z+p.skirt].join()));
 function crosses(x,z){
  for(let i=2;i<xy.length;i+=2){
   const ax=xy[i-2]-x,az=xy[i-1]-z,bx=xy[i]-x,bz=xy[i+1]-z;
   if(Math.min(ax,bx)>256||Math.max(ax,bx)<-256||Math.min(az,bz)>256||Math.max(az,bz)<-256)continue;
   // Segment normal is the remaining separating axis against a square.
   if(Math.abs(ax*bz-az*bx)<=256*(Math.abs(bx-ax)+Math.abs(bz-az)))return true;
  }
  return false;
 }
 let covered=0;
 for(let l=Math.floor(west/512)*512;l<=east;l+=512)for(let t=Math.floor(north/512)*512;t<=south;t+=512){
  if(!f.inside(l+256,t+256)&&!crosses(l+256,t+256))continue;
  assert(cells.has([l,t].join()),code+' missing ground at '+[l,t]);
  covered++;
 }
 console.log(code,covered,'required pages cover the complete mapped boundary and interior');
}
// All 89 vertices of the double overlap belong to both adjacent cuts.
function checkCuts(kit){
 const pending=new Map(),side=512,seam=89;
 const lookup=new Set(kit.heights.map(e=>e.x+':'+e.z));
 assert.equal(lookup.size,kit.heights.length);
 let count=0,samples=0;
 for(const e of kit.heights.slice().sort((a,b)=>a.z-b.z||a.x-b.x)){
  assert(e.skirt===44&&e.width===601&&e.height===601&&e.step===1&&e.zigzag);
  const {q}=heights(e,load(e.files));
  const origin=e.x+':'+e.z;
  const west=pending.get('W'+origin),north=pending.get('N'+origin);
  if(north){
   assert.deepEqual(q.subarray(0,601*seam),north,'North height seam at '+origin);
   count++;samples+=north.length;pending.delete('N'+origin);
  }
  const east=(e.x+side)+':'+e.z,south=e.x+':'+(e.z+side);
  const keep=lookup.has(east)?new Float32Array(601*seam):null;
  if(west||keep){
   for(let j=0;j<601;j++){
    if(west)for(let i=0;i<seam;i++)if(west[j*seam+i]!==q[j*601+i])assert.fail('West height seam at '+origin);
    if(keep)keep.set(q.subarray(j*601+side,j*601+601),j*seam);
   }
   if(west){count++;samples+=west.length;pending.delete('W'+origin)}
   if(keep)pending.set('W'+east,keep);
  }
  if(lookup.has(south))pending.set('N'+south,q.slice(601*side));
 }
 assert.equal(pending.size,0);
 return {count,samples};
}
const round=n=>Math.round(n*100)/100;
const cache=new Map();
function bench(f,kit,x,z){
 const px=64*Math.round(x/64),pz=64*Math.round(z/64),key=f.cell(px,pz);
 f.pages.clear();
 for(let j=-1;j<=1;j++)for(let i=-1;i<=1;i++){
  const k=key+j*f.width+i;
  if(f.meta.cells[k])f.pages.set(k,unpack(load(f.meta.cells[k]),257));
 }
 for(const e of kit.heights){
  if(px>=e.x-156&&pz>=e.z-156&&px<=e.x+e.width+156&&pz<=e.z+e.height+156){
   if(!cache.has(e.name))cache.set(e.name,heights(e,load(e.files)));
   f.pages.set(e.name,cache.get(e.name));
  }
 }
 if(cache.size>60)cache.clear();
 const patch=f.build(px,pz);
 assert(patch.alt.every(Number.isFinite)&&patch.vegetation.actors.every(Number.isFinite));
 return patch;
}
function clearance(p,x,z){
 const c=p.vegetation.colliders;
 let free=400;
 for(let i=0;i<c.length;i+=5)free=Math.min(free,Math.hypot(x-c[i],z-c[i+1])-c[i+2]);
 return round(free);
}
// Use the production play archive as read by Godot. The render line comes
// independently from the stage deck. Check every centre and two pairs of
// tyres over triangulated terrain, including the two span crossings.
function wheels(code,kit,f,stands){
 const data=execFileSync('python3',['-c',
  'import pathlib,sys,json,zipfile,hashlib\n'+
  'game=pathlib.Path(sys.argv[1]).resolve().parent\n'+
  'k=sys.argv[2]; p=(game/"packs.js").read_text(); packs=json.loads(p[p.index("{"):p.rindex("}")+1])\n'+
  'file,n,digest,*_=packs[k+"play"]; assert hashlib.sha256((game/file).read_bytes()).hexdigest()==digest\n'+
  'a=zipfile.ZipFile(game/file); b="atlas/"+k+"/"; sys.stdout.buffer.write(a.read(b+"profile.dat")+b"\\n"+a.read(b+"line.dat"))',
  process.argv[2],code],{maxBuffer:5*1024*1024});
 const sep=data.indexOf(10),info=JSON.parse(data.subarray(0,sep));
 assert(info.stage&&info.apron*info.step>32&&info.after*info.step>28);
 const q=new Float32Array(Uint8Array.from(data.subarray(sep+1)).buffer);
 assert(q.length===7*(info.count+info.apron+1+info.after));
 const scale=info.scale,origin=info.apron;
 for(const [name,t] of [['startArch',0],['finishArch',info.count]]){
  const [[,x,z,,y,,,,layer]]=stands.fixtures.filter(e=>e[0]===name);
  const i=7*(t+origin);
  assert.equal(layer,1);assert(Math.hypot(q[i]/scale-x,q[i+1]/scale-y,q[i+2]/scale-z)<.018);
 }
 assert(stands.fixtures.filter(e=>e[0].startsWith('turn')&&e[8]===1).length>=3);
 let patch=null,grids=0,checked=0,loose=0,steep=0,worst=[0],maxWheel=[0],minClear=[999];
 for(let j=-Math.ceil(27/info.step);j<=info.count+Math.ceil(11/info.step);j++){
  const i=7*(origin+j),x=q[i]/scale,h=q[i+1]/scale,z=q[i+2]/scale;
  if(!patch||Math.max(Math.abs(patch.x-x),Math.abs(patch.z-z))>60){
   patch=bench(f,kit,x,z);grids++;
  }
  const dx=q[i+7]-q[i-7],dz=q[i+9]-q[i-5],length=Math.hypot(dx,dz);
  steep=Math.max(steep,Math.abs(q[i+8]-q[i-6])/length);
  assert(f.inside(x,z)&&length>.05&&q[i+3]>q[i-4]);
  if(j%4===0){
   const c=clearance(patch,x,z);
   if(c<minClear[0])minClear=[c,q[i+3],x,z];
  }
  for(const d of [0,-1.38,1.38,-2.51,2.51]){
   const u=x-dz*d/length,v=z+dx*d/length;
   const delta=Math.abs(h-contact(patch,u,v));
   assert(Number.isFinite(delta));
   if(!d&&delta>worst[0])worst=[delta,q[i+3],u,v,h];
   if(delta>maxWheel[0])maxWheel=[delta,q[i+3],u,v,h,d];
   if(![5,6].includes(surface(patch,u,v)))loose++;
   checked++;
  }
 }
 console.log(code,'grid builds',grids,'wheel checks',checked,'peak grade %',round(100*steep),'off-lane',loose,
   'max errors',worst.map(round),maxWheel.map(round),'closest object',minClear.map(round));
 assert.equal(loose,0,code+' lost contact with the stage surface');
 assert(worst[0]<.06&&maxWheel[0]<.139,code+' uneven stage deck');
 assert(steep<.46&&minClear[0]>3.86,code+' insufficient race clearance');
}
for(const code of process.argv.length>3?process.argv.slice(3):Object.keys(districts)){
 cache.clear();
 const [count,sheets,distance,origin]=districts[code];
 const meta=json(code+'-region'),world=json(code+'-walk'),stage=json(code),kit=json(code+'-kit'),stands=json(code+'-stands');
 assert.equal(meta.epsg,26911);
 assert.deepEqual(meta.utm,origin);
 assert(stage.stage&&!world.stage&&world.regionOnly&&stage.regionOnly);
 assert(Math.abs(stage.loopLength-distance)<1.2&&world.loopLength===stage.loopLength);
 assert.equal(kit.heights.length,sheets);
 const stops=stopsFor(code,{});
 assert.equal(stops.length,count);
 const mesh=Object.keys(kit.meshes);
 for(const [name]of stands.fixtures)assert(mesh.includes(name),name+' missing');
 const track=racing=>racing?{...meta,stage:true,flares:{...meta.flares,...meta.widths}}:meta;
 function field(racing){
  const f=new Field(track(racing),...['ridges',...racing?['race','deck']:['lines','grades']].map(k=>load(meta.files[k])),world.visit.extent,world.scale);
  f.faces=[];
  f.skyline=true;
  f.kit=nursery({keys:mesh,sites:[],faces:f.faces,fixtures:stands.fixtures,crowns:stands.crowns&&load(stands.crowns),clasts:stands.clasts&&load(stands.clasts)});
  return f;
 }
 const f=field(false);
 footprint(code,kit,f);
 if(process.env.WHEELS||!process.env.QUICK)wheels(code,kit,field(true),stands);
 if(!process.env.QUICK){
  const result=checkCuts(kit);
  const coarse=edges(meta.cells,f.width)+edges(meta.horizon,f.width/4);
  console.log(code,result.count,'overlaps',result.samples,'common height samples',coarse,'coarse seams');
 }
 let guided=0;
 for(const stop of stops){
  const {name,x,z,heading,mode}=stop;
  assert(f.inside(x,z),name+' outside');
  const patch=bench(f,kit,x,z);
  const alt=contact(patch,x,z)+f.datum;
  let ahead=20;
  for(let d=0;d<=20;d+=.5){
   if(clearance(patch,x+d*Math.sin(heading),z-d*Math.cos(heading))<.58){ahead=d;break}
  }
  assert(ahead>=8,name+' obstructed approach');
  if(!mode){
   assert.equal(stop.elevation,Math.round(alt),name+' atlas label differs from contact height '+alt);
   console.log(code,name,round(alt),ahead+' m clear',surface(patch,x,z));
   continue;
  }
  const route=excursion(f,stop);
  assert(route,name+' missing route');
  guided++;
  const p=new Float32Array(route.tour.buffer),pace=new Float32Array(route.pace.buffer);
  assert(p.length===3*pace.length&&pace.every(v=>v>0&&v<=11.01));
  let w=0,time=0,margin=1e4;
  for(let i=0;i<p.length;i+=3){
   const a=p[i],b=p[i+1],d=f.nearest(a,b,8)?.distance;
   assert(Number.isFinite(d),name+' leaves road');
   w=Math.max(w,d);
   if(i%90===0)margin=Math.min(margin,f.gap(a,b,40));
   if(i)time+=(p[i+2]-p[i-1])/pace[i/3];
  }
  assert(w<1.62&&margin>=12&&Math.cos(heading-route.heading)>.973&&Math.abs(stop.minutes-time/60)<.669,name+' guide geometry');
  console.log(mode,Math.round(route.span),round(time/60)+' min',round(w)+'m',ahead+'m free',round(Math.cos(heading-route.heading)),round(margin));
 }
 console.log(code,sheets,'height pages',guided,'guided starts');
}
