// Materialize a reference view of a PARKBOUND region with the same code as the game.
// A consumer can compare arrays and placements without a GPU, browser or physics build.
// No network requests, no changing the source checkout, no simulated input.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {endianness} from 'node:os';
import {resolve,join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {gunzipSync} from 'node:zlib';
import {unpack as unpackPage} from '../runtime/unpack.js';
import {Field} from '../runtime/contours.js';
import {heights} from '../runtime/keys.js';
import {unpack,tile} from '../runtime/land.js';
import {nursery} from '../runtime/understory.js';
import {Stands} from '../runtime/stands.js';
import {Granite} from '../runtime/stone-contacts.js';
import {stones} from '../runtime/boulevard.js';
import {Banks} from '../runtime/water.js';
import {below} from '../runtime/wawona.js';
import {stopsFor} from '../runtime/itineraries.js';
import {campSites,laneFor} from '../runtime/camp-index.js';
import {excursion} from '../runtime/drives.js';

// detail.js takes its buffer flags at import time. No device is created here.
const noGPU=!globalThis.GPUBufferUsage;
if(noGPU)globalThis.GPUBufferUsage={VERTEX:32,INDEX:16};
const {Region}=await import('../runtime/region.js');
const {Formation,areaGap,XL,ZT,WX,HZ}=await import('../runtime/formation.js');
if(noGPU)delete globalThis.GPUBufferUsage;
const gpu=fileURLToPath(new URL('../',import.meta.url));
const dir=join(gpu,'bundles');
const read=name=>JSON.parse(readFileSync(join(dir,name+'.json')));
const digest=a=>createHash('sha256').update(a).digest('hex');
const json=obj=>JSON.stringify(obj,(_,v)=>{
 if(typeof v==='number')assert(Number.isFinite(v),'nonfinite value in export');
 return v;
})+'\n';

export function load(desc){
 const out=new Uint8Array(desc.size);
 let at=0,i=0;
 for(const [name,start,n,width,size,sha] of desc.chunks){
  assert(/^[a-f0-9]{64}$/.test(sha)&&name==='pages/'+sha.slice(0,24)+'.bin');
  assert.equal(start,at);
  const packed=readFileSync(join(dir,name));
  assert.equal(packed.length,size);
  assert.equal(digest(packed),sha,name);
  unpackPage(gunzipSync(packed,{maxOutputLength:n*width}),out,at,n,width,desc.steps?.[i++]);
  at+=n*width;
 }
 assert.equal(at,out.length);
 return out;
}

function rocks(region){
 const site=new Formation(region);
 const {files,origin}=site.meta=read('JOTR-skull');
 assert.deepEqual(origin,[10320,46,1800]);
 const w=WX*2+1;
 site.bed=new Int16Array(load(files.bed).buffer);
 assert.equal(site.bed.length,w*(HZ*2+1));
 for(let p=0;p<site.bed.length;p+=w)for(let i=p+1;i<p+w;i++)site.bed[i]+=site.bed[i-1];
 site.types=load(files.type);
 site.lookup=new Int16Array(load(files.lookup).buffer);
 site.tops=new Int16Array(load(files.cap).buffer);
 site.ready=true;
 return site;
}

// Give Region.make the complete set of resident pages for a stationary
// viewpoint. The normal page selection, grade, roads, collars, placement,
// collision indexing and all sampling functions are production code.
export function world(code,stage=false){
 assert.equal(endianness(),'LE');
 const stages=['AMBO','KELS','ARTD'];
 assert(['JOTR','OLYM','YOSE','VOGS',...stages].includes(code),'Choose a park with an Explore atlas');
 assert(!stage||stages.includes(code),'Only the open desert races share the regional contact surface');
 const base=read(code+'-region'),walk=read(stage?code:code+'-walk');
 const meta=stage?{...base,stage:true,flares:{...base.flares,...base.widths}}:base;
 const kit=read(code+'-kit'),stands=read(code+'-stands');
 const {extent}=walk.visit,scale=walk.scale;
 const layers=['ridges',stage?'race':'lines',stage?'deck':meta.regionOnly?'grades':'rim'];
 const f=new Field(meta,...layers.map(n=>load(meta.files[n])),extent,scale);
 const r=Object.assign(Object.create(Region.prototype),f,{
  valley:code==='YOSE',hasRock:code==='JOTR',lite:false,
  limit:meta.regionOnly?27:23,sight:1536,seq:0,cooldown:new Map(),memo:new Map(),
  waypoints:stopsFor(code,{}),tunnel:false,
  page(k){
   const spec=this.stands.relief[k]??(typeof k==='number'?meta.cells[k]:meta.horizon[k.slice(1)]);
   if(!this.memo.has(k))this.memo.set(k,load(spec));
   return this.memo.get(k);
  },
  backfill(){for(const k of this.viewQueue)this.page(k)},
  buildQueue:{
   async build(x,z,inputs,longRoad){
    f.pages.clear();
    for(const [key,bytes] of inputs){
     const spec=kit.heights?.find(v=>v.name===key);
     f.pages.set(key,spec?heights(spec,bytes):unpack(bytes,257));
    }
    const patch=f.build(x,z);
    patch.overview=longRoad;
    patch.approach=f.approach(...longRoad);
    return {patch,ms:0};
   }
  }
 });
 if(meta.regionOnly){
  r.station=load(walk.files.journal);r.loopLength=walk.loopLength;
 }
 r.stands=new Stands(r);
 r.stands.start=async()=>{};
 r.stands.surveys=(kit.heights??[]).filter(h=>h.step===1);
 r.stands.relief=Object.fromEntries((kit.heights??[]).map(h=>[h.name,h.files]));
 if(stands.banks)f.banks=new Banks(load(stands.banks));
 if(r.hasRock)r.stands.granite=new Granite(load(kit.files.stoneCaps),stones,r.datum,load(kit.files.arches));
 f.faces=kit.towers?.filter(t=>!t.backdrop).map(t=>t.box);
 f.skyline=kit.towers?.some(t=>t.backdrop);
 f.kit=nursery({keys:Object.keys(kit.meshes),arms:kit.arms,lite:false,faces:f.faces,
  fixtures:stands.fixtures,crowns:stands.crowns&&load(stands.crowns),clasts:stands.clasts&&load(stands.clasts),
  sites:stands.sites.map(s=>({...s,samples:load(s.samples),centers:load(s.centers)}))});
 const snap=v=>Math.round(v/64)*64;
 const prepare=async(x,z)=>{
  if(!Number.isFinite(x)||!Number.isFinite(z)||!meta.cells[r.cell(x,z)])throw Error('Outside regional terrain coverage');
  r.memo.clear();
  if(r.hasRock&&areaGap(x,z)>-863){
   r.formation??=rocks(r);
   f.siteRim=r.formation.edge();
  }else f.siteRim=null;
  r.tunnel=r.valley&&below(x,z,false,true);
  r.patch=await r.make(snap(x),snap(z),0);
  return r.patch;
 };
 return {code,meta,walk,kit,region:r,field:f,prepare};
}

export function sample(r,x,z){
 const p=r.patch;
 assert(p&&Math.max(Math.abs(x-p.x),Math.abs(z-p.z))<127,'Outside the current contact window');
 const [ox,oz,w]=r.home;
 const home=!r.meta.regionOnly&&x>=ox&&z>=oz&&x<ox+w&&z<oz+w;
 const gap=home&&x>=552&&x<=1112&&z>=-564&&z<=56?r.insetGap(x,z):1e4;
 const inset=gap<=-2;
 // In the original walk levels Godot owns tire contact. Do not report a
 // regional approximation as the answer in those cells.
 const source=r.meta.code+(home&&!inset?'-walk':r.onRock(x,z)?'-skull':'-region');
 if(home&&!inset)return gap<16?{x,z,source,insetGap:gap}:{x,z,source};
 const y=r.elevation(x,z),obstacle=r.obstacle(x,z,y+1);
 return {x,z,source,y,altitude:r.datum+y,surface:r.surface(x,z,0),water:r.water(x,z),
         obstacle:obstacle<y?null:obstacle,
         supportBelowStep:r.summit(x,z,y,y+.22),supportFromAbove:r.summit(x,z,y,1e6)};
}

export function atlas({region:r,code}){
 const home=r.meta.regionOnly?{}:JSON.parse(execFileSync(process.env.PYTHON||'python3',
  ['-B',join(gpu,'build','trail-data.py'),code,'--entry'],{encoding:'utf8'}));
 const stops=stopsFor(code,home);
 const camps=(r.meta.regionOnly?[]:campSites(r.meta)).map(site=>{
  const arrival=laneFor(r,site);
  assert(arrival,'Missing arrival '+site.camp+' '+site.id);
  return {camp:site.camp,id:site.id,label:[site.x,site.z],arrival:[arrival.x,arrival.z,arrival.heading]};
 });
 const lines=r.roads.map(({kind,name,xy})=>({kind,name,xy:Array.from(xy)}));
 const guides=[];
 for(const stop of r.waypoints){
  if(stop.mode==='skull'){
   guides.push({stop:stop.i,catalogue:'JOTR-skull',fields:['tour','pace','look','slow']});
   continue;
  }
  const trip=excursion(r,stop);
  if(trip)guides.push({stop:stop.i,title:trip.title,span:trip.span,heading:trip.heading,
   triples:[...new Float32Array(trip.tour.buffer)],pace:[...new Float32Array(trip.pace.buffer)]});
 }
 return {code,lines,names:r.meta.names,stops,camps,guides};
}

function siteInfo(r){
 const s=r.formation;
 return {catalogue:'JOTR-skull',name:s.meta.name,origin:s.meta.origin,bounds:[XL,ZT,WX,HZ],
         bed:[2*WX+1,2*HZ+1,.5],tops:[4*WX,4*HZ,.25],scale:s.meta.scale};
}

function indexBlock(){
 const ib=new Uint16Array(tile*tile*6);
 for(let j=0,k=0;j<tile;j++)for(let i=0;i<tile;i++,k+=6){
  const w=tile+1,t=i+j*w;
  ib.set([t,t+w,t+1,t+1,t+w,t+w+1],k);
 }
 return ib;
}

export async function extract(w,point,path){
 const {code,region:r,field:f,meta}=w;
 const files={};
 function binary(key,view){
  assert(ArrayBuffer.isView(view));
  const data=Buffer.from(view.buffer,view.byteOffset,view.byteLength);
  const file=key+'.bin';
  writeFileSync(join(path,file),data,{flag:'wx'});
  files[key]={file,type:view.constructor.name,bytes:data.byteLength,sha256:digest(data)};
 }
 const expectedWorld=JSON.parse(readFileSync(join(gpu,'asset-lock.json'))).world;
 const info={version:1,expectedWorld,code,epsg:meta.epsg,utm:meta.utm,scale:r.scale,home:r.home,files};
 if(meta.regionOnly){
  info.mode=meta.stage?'stage':'explore';info.length=r.loopLength;
  binary('journal',new Float32Array(r.station.buffer));
 }
 if(!point){
  assert(!meta.stage,'Request --atlas from Explore');
  const a=atlas(w);
  const data=Buffer.from(json(a));
  writeFileSync(join(path,'atlas.json'),data,{flag:'wx'});
  info.atlas={file:'atlas.json',sha256:digest(data),lines:a.lines.length,stops:a.stops.length,camps:a.camps.length,guides:a.guides.length};
 }else{
  const [x,z]=point;
  const p=await w.prepare(x,z);
  info.center=[p.x,p.z];info.sample=sample(r,x,z);info.tunnel=r.tunnel;
  if(info.sample.source.endsWith("-walk")){
   console.warn("Original walk terrain at this point. Use trail-data.py for the local surface. The regional patch here is background.");
  }
  info.resident=Array.from(f.pages.keys());
  info.blocks=p.blocks;info.overview=p.overview;info.meshNames=Array.from(f.kit.ids.keys());
  info.level=p.level;info.garden=p.garden;info.bridge=p.bridge;info.falls=p.falls;info.grove=p.grove;
  if(meta.regionOnly){
   // The rendered abutments and the surface under the tyres differ.
   // Preserve the deck and centreline records for a native collision test.
   info.spans=p.spans;info.tracks=p.tracks;info.courts=p.courts;info.flares=p.flares;
  }
  assert.equal(p.vb.length,p.blocks.length*(tile+1)**2*32);
  assert(p.alt.every(Number.isFinite)&&p.vegetation.actors.every(Number.isFinite));
  assert.equal(p.vegetation.actors.length%10,0);
  assert.equal(p.vegetation.colliders.length%5,0);
  binary('index',indexBlock());
  for(const key of ['vb','alt','type','mask','junctions','valleyBed','inset','approach'])if(p[key])binary(key,p[key]);
  for(const [key,array] of Object.entries(p.vegetation))binary(key,array);
  if(f.siteRim){
   const s=r.formation;
   info.skull=siteInfo(r);
   binary('skull-bed',s.bed);
   binary('skull-type',s.types);
   binary('skull-lookup',s.lookup);
   binary('skull-cap',s.tops);
  }
 }
 // The manifest is the completion marker. An interrupted write cannot be
 // mistaken for a complete transfer.
 writeFileSync(join(path,'index.json'),json(info),{flag:'wx'});
 return info;
}

if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const [code,...args]=process.argv.slice(2);
 const stage=args[0]==='--stage';
 if(stage)args.shift();
 const map=args.length===2&&args[0]==='--atlas';
 const point=map?null:args.slice(0,2).map(Number);
 if(!map&&(args.length!==3||point.some(v=>!Number.isFinite(v))))throw Error(
  'Usage: node web/gpu/build/world-sample.mjs CODE [--atlas | [--stage] x z] new-directory');
 const w=world(code,stage);
 const path=resolve(args.at(-1));
 mkdirSync(path);
 const info=await extract(w,point,path);
 console.log(info.atlas||info.sample);
 console.log(join(path,'index.json'));
}
