import {Stands} from './stands.js';
import {stopsFor} from './itineraries.js';
import {Atlas} from './atlas.js';
import {drawInset,place} from './cartography.js';
import {Formation,areaGap,OX,OZ} from './formation.js';
import {loadBlock,inside} from './io.js';
import {District,clamp,contact,maskIndex,surface,radius,tile,maskSide} from './land.js';
const same=(a,x,z)=>a&&a.x===x&&a.z===z;
const dist=(a,x,z)=>a?Math.max(Math.abs(a.x-x),Math.abs(a.z-z)):1e12;
const snap=v=>Math.round(v/64)*64;

// The worker owns decoded elevation pages and clipmap construction. Keep only
// a small LRU of delta streams here. GPU resources have a fixed maximum size,
// even after crossing the whole park or revisiting every destination.
export class Region extends District{
 static async start(d,meta,world,performanceMode){
  const [vertical,paths,rim]=await Promise.all(['ridges','lines','rim'].map(k=>loadBlock(d,meta.files[k],0,k)));
  return new Region(d,meta,vertical,paths,rim,world,performanceMode);
 }
 constructor(d,meta,vertical,paths,rim,world,lite){
  super(meta,vertical,paths);
  this.hasRock=meta.code==='JOTR';this.showRock=false;
  this.d=d;this.stands=new Stands(this);this.home=world.visit.extent;this.scale=world.scale;this.lite=lite;
  this.datum=meta.utm[2];this.memo=new Map();this.requests=new Map();this.resident=new Set();
  this.peak=0;this.bytes=0;this.loaded=0;this.evicted=0;this.failed=0;this.changes=0;
  this.active=false;this.serial=0;this.seq=0;this.jobs=new Map();this.limit=lite?14:23;this.vistaErrors=0;this.vistaRetry=0;
  this.at={x:0,z:0,heading:0};this.working=false;this.traveling=false;
  this.worker=new Worker(new URL('./contours.js',import.meta.url),{type:'module',name:'PARKBOUND terrain'});
  this.worker.onmessage=({data})=>{
   const done=this.jobs.get(data.id);
   if(!done)return;
   this.jobs.delete(data.id);
   if(data.error)done.reject(Error(data.error));
   else{this.ms=data.ms;this.stands.prep(data.patch);done.resolve(data.patch)}
  };
  this.worker.onerror=e=>{
   this.broken=e.message||'Map worker failed';
   for(const p of this.jobs.values())p.reject(Error(this.broken));
   this.jobs.clear();
  };
  this.worker.postMessage({action:'start',meta,vertical,paths,rim,visit:this.home,scale:this.scale},[vertical.buffer,paths.buffer,rim.buffer]);
  this.indices=tile*tile*6;
  const grid=new Uint16Array(this.indices);
  for(let j=0,k=0;j<tile;j++)for(let i=0;i<tile;i++,k+=6){
   const w=tile+1,t=i+j*w;grid.set([t,t+w,t+1,t+1,t+w,t+w+1],k);
  }
  this.ib=d.createBuffer({label:'Terrain patch grid',size:grid.byteLength,usage:GPUBufferUsage.INDEX,mappedAtCreation:true});
  new Uint16Array(this.ib.getMappedRange()).set(grid);this.ib.unmap();
  this.heights=d.createTexture({label:'Forest floor in contact metres',size:[radius*2+1,radius*2+1],format:'r32float',usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.TEXTURE_BINDING});
  this.texture=d.createTexture({label:'Regional roads and paths',size:[maskSide,maskSide],format:'rgba8unorm',usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.TEXTURE_BINDING});
 }
 margin(x,z){
  const [x0,z0,w]=this.home;
  return Math.min(x-x0,z-z0,x0+w-x,z0+w-z);
 }
 async rocks(){
  if(!this.hasRock)return;
  if(this.formation?.ready)return this.formation;
  if(!this.baking){
   const site=this.formation=new Formation(this);
   this.baking=site.build().then(complete=>{
    this.regenerate=true;
    return complete;
   }).finally(()=>{this.baking=null});
  }
  return this.baking;
 }
 changeSite(x,z){
  this.showRock=this.hasRock&&!!this.formation?.ready&&areaGap(x,z)>-337;
  if(this.showRock){
   this.formation.detail.setFocus([[(x-OX)*this.scale,0,(z-OZ)*this.scale]]);
   this.farSince=0;
  }else if(this.formation?.ready&&areaGap(x,z)<-1100){
   if(!this.farSince)this.farSince=performance.now();
   if(performance.now()-this.farSince>24000){
    this.formation.release();this.formation=null;this.farSince=0;
   }
  }
 }
 async page(key){
  if(this.memo.has(key)){
   const data=this.memo.get(key);this.memo.delete(key);this.memo.set(key,data);
   return data;
  }
  if(this.requests.has(key))return this.requests.get(key);
  const wide=typeof key==='string';
  const item=wide?this.meta.horizon[key.slice(1)]:this.meta.cells[key];
  if(!item)return null;
  const load=loadBlock(this.d,item,0,'Height '+key).then(data=>{
   this.memo.set(key,data);this.loaded++;this.bytes+=data.length;
   while(this.memo.size>this.limit){
    const old=this.memo.keys().next().value;
    this.bytes-=this.memo.get(old).length;
    this.memo.delete(old);this.evicted++;
   }
   this.peak=Math.max(this.bytes,this.peak);return data;
  }).finally(()=>this.requests.delete(key));
  this.requests.set(key,load);
  return load;
 }
 keys(x,z){
  const center=this.cell(x,z);
  if(!this.meta.cells[center])throw Error('Outside terrain coverage.');
  const keys=[center];
  for(let j=-1;j<=1;j++)for(let i=-1;i<=1;i++){
   if(center%this.width+i<0||center%this.width+i>=this.width)continue;
   const k=center+i+j*this.width;
   if((i||j)&&this.meta.cells[k])keys.push(k);
  }
  return keys;
 }
 hills(x,z){
  const width=this.width/4;
  const midX=(x-this.x0)/8192,midZ=(z-this.z0)/8192;
  const range=this.lite?.439:.973;
  const keys=[];
  for(let j=Math.floor(midZ-range);j<=Math.floor(midZ+range);j++){
   for(let i=Math.floor(midX-range);i<=Math.floor(midX+range);i++){
    if(i<0||i>=width)continue;
    const k=i+j*width;
    if(this.meta.horizon?.[k])keys.push('v'+k);
   }
  }
  return keys;
 }
 async make(x,z,seq){
  if(this.broken)throw Error(this.broken);
  const keep=this.keys(x,z),vis=this.hills(x,z);
  const [rows,,hills]=await Promise.all([Promise.all(keep.map(k=>this.page(k))),this.stands.start(),
   Promise.all(vis.map(async k=>{
    if(this.vistaRetry>performance.now()&&!this.memo.has(k))return null;
    try{return await this.page(k)}
    catch{
     // The coarse atlas stays resident through an interrupted vista load.
     // Missing detail on a distant hill must not strand a kart on good road.
     this.vistaErrors++;this.vistaRetry=performance.now()+3300;return null;
    }
   }))]);
  for(let i=0;i<hills.length;i++)if(hills[i]){keep.push(vis[i]);rows.push(hills[i])}
  if(seq!==this.seq)return null;
  const pages=[];
  for(let i=0;i<keep.length;i++)if(!this.resident.has(keep[i]))pages.push([keep[i],rows[i].slice()]);
  this.resident=new Set(keep);
  const id=++this.serial;
  return new Promise((resolve,reject)=>{
   this.jobs.set(id,{resolve,reject});
   this.worker.postMessage({action:'build',x,z,id,pages,keep},pages.map(p=>p[1].buffer));
  });
 }
 use(next){
  const d=this.d;
  if(!this.vb)this.vb=d.createBuffer({label:'Continuous relief',size:next.vb.length,usage:GPUBufferUsage.COPY_DST|GPUBufferUsage.VERTEX});
  d.queue.writeBuffer(this.vb,0,next.vb);
  d.queue.writeTexture({texture:this.heights},next.alt,{bytesPerRow:(radius*2+1)*4},[radius*2+1,radius*2+1]);
  d.queue.writeTexture({texture:this.texture},next.mask,{bytesPerRow:maskSide*4},[maskSide,maskSide]);
  this.vbBytes=next.vb.length;next.vb=null;
  this.stands.swap(next);
  this.patch=next;this.changes++;
  this.error='';this.retryAfter=0;
 }
 request(x,z){
  const seq=++this.seq;this.working={x,z};
  this.make(x,z,seq).then(next=>{
   if(seq!==this.seq||!next)return;
   if(dist(next,this.at.x,this.at.z)<radius-24)this.use(next);
  }).catch(error=>{
   if(seq!==this.seq)return;
   this.failed++;this.retryAfter=performance.now()+2400;this.error=error.message;
   console.warn('Holding the last complete terrain patch.',error);
  }).finally(()=>{if(seq===this.seq)this.working=false});
 }
 locate(x,z,heading,vx,vz,driving,roaming,tour=-1,approach=false){
  this.at={x,z,heading,vx,vz,driving,roaming,tour,approach};
  if(!this.arrival){
   this.arrival={x,z,heading};
   this.waypoints=stopsFor(this.meta.code,this.arrival);
  }
  if(this.traveling)return;
  const margin=this.margin(x,z);
  if(this.hasRock){
   if(areaGap(x,z)>-822&&!this.formation?.ready&&!this.baking&&!(this.rockRetry>performance.now())){
    this.rocks().catch(error=>{this.rockRetry=performance.now()+5500;this.error=error.message;this.failed++});
   }
   this.changeSite(x,z);
  }
  this.active=!!this.patch&&margin<86&&dist(this.patch,x,z)<radius-3;
  if(margin>166||this.working||this.retryAfter>performance.now())return;
  const cx=snap(x+clamp(vx*.48,-10,10)),cz=snap(z+clamp(vz*.48,-10,10));
  if(this.regenerate||!same(this.patch,cx,cz)&&dist(this.patch,x,z)>34){
   this.regenerate=false;this.request(cx,cz);
  }
 }
 onRock(x,z){return this.hasRock&&this.formation?.ready&&areaGap(x,z)>=0}
 push(x,z,r,limit,chip){
  if(this.onRock(x,z))return this.formation.contact(x,z,r,limit,chip,this);
  if(this.patch?.contacts)return this.patch.contacts.push(x,z,r,limit,chip,this);
  this.clipZ=z;return x;
 }
 summit(x,z,h,cap){return this.onRock(x,z)?this.formation.support(x,z,h,cap):(this.patch?.contacts?.top(x,z,h,cap,true)??h)}
 obstacle(x,z){
  return this.onRock(x,z)?this.formation.high(Math.round((x-9264)*4),Math.round((z-1480)*4)):(this.patch?.contacts?.top(x,z,-1000)??-1000);
 }
 elevation(x,z){
  if(this.onRock(x,z))return this.formation.altitude(x,z);
  if(dist(this.patch,x,z)<radius-.1)return contact(this.patch,x,z);
  return this.baseY(x,z)-this.datum;
 }
 water(x,z){
  if(this.onRock(x,z))return 0;
  if(!this.patch)return 0;
  const idx=maskIndex(this.patch,x,z);
  return idx<0?0:this.patch.mask[idx+2]/255;
 }
 surface(x,z,margin){if(this.onRock(x,z))return this.formation.type(x,z);return this.patch?surface(this.patch,x,z,margin):0}
 gapAt(x,z){
  const m=this.margin(x,z);
  if(m>30)return 30;
  const ready=this.patch?radius-7-dist(this.patch,x,z):-1;
  if(ready<0)return Math.min(30,m);
  const art=this.hasRock&&!this.formation?.ready?-areaGap(x,z)-6:40;
  return Math.min(this.gap(x,z),Math.max(m,ready),art);
 }
 clip(x,z,r){
  if(this.gapAt(x,z)>=r){this.clipZ=z;return x}
  const at=this.at;
  if(this.margin(x,z)>-2&&dist(this.patch,x,z)>radius-8){
   const [x0,z0,n]=this.home;
   this.clipZ=clamp(z,z0+r,z0+n-r);return clamp(x,x0+r,x0+n-r);
  }
  // When a tile is awaiting a retry or the boundary is reached, slide
  // along the edge. Never place a wheel on missing elevation samples.
  if(this.gapAt(x,at.z)>=r){this.clipZ=at.z;return x}
  if(this.gapAt(at.x,z)>=r){this.clipZ=z;return at.x}
  this.clipZ=at.z;return at.x;
 }
 insetBytes(x,z,span){return drawInset(this,x,z,span)}
 nameAt(x,z){return place(this,x,z)}
 notice(){
  if(this.error)return 'Catching up on terrain. The game will retry.';
  if(this.baking)return 'Loading Skull Rock';
  return this.working?'Loading terrain':'Park boundary';
 }
 openAtlas(){
  if(!window.parkAtlas)return false;
  queueMicrotask(()=>window.parkAtlas());
  return true;
 }
 showMap(dialog,root){return new Atlas(this,dialog,root)}
 async travel(x,z,heading=0,tour=false,signal=null){
  if(this.traveling||!this.inside(x,z))return false;
  const seq=++this.seq,old=this.patch;
  this.traveling=true;this.working=false;this.placed=false;
  try{
   const m=this.margin(x,z);
   if(this.hasRock&&areaGap(x,z)>-400)await this.rocks();
   if(signal?.aborted)return false;
   const next=m<166&&!same(this.patch,snap(x),snap(z))?await this.make(snap(x),snap(z),seq):null;
   if(signal?.aborted||seq!==this.seq)return false;
   if(next)this.patch=next;
   window.parkControl('region',x,z,heading,!!tour);
   if(this.placed)this.destination=null;
   if(!this.placed){this.patch=old;return false}
   if(next)this.use(next);
   this.active=m<86;
   this.changeSite(x,z);
   return true;
  }catch(error){
   this.patch=old;throw error;
  }finally{this.traveling=false}
 }
 confirm(x,z,h){
  this.placed=true;this.at={...this.at,x,z,heading:h};
 }
 draw(view,p,mode){
  if(!this.active||!this.patch||(mode===2&&!view.boundary)||(mode===3&&!view.reflectLake))return [0,0];
  const [center,r]=mode===2?view.farBox:view.nearBox;
  let calls=0;
  const planted=this.stands.draw(view,p,mode);
  if(!mode)p.setPipeline(view.surveyPipe);
  p.setBindGroup(0,view.regionBase);p.setVertexBuffer(0,this.vb);p.setIndexBuffer(this.ib,'uint16');
  for(const [offset,level,x,y,z,a,b,c] of this.patch.blocks){
   if(!mode||mode===3){
    if(!inside(mode===3?view.waterView:view.cull,x-view.shift[0],y-view.shift[1],z-view.shift[2],a,b,c))continue;
   }else if(level>(mode===2?2:0)||Math.abs(center[0]+view.shift[0]-x)>a+2*r||Math.abs(center[2]+view.shift[2]-z)>c+2*r)continue;
   p.drawIndexed(this.indices,1,0,offset);calls++;
  }
  return [calls+planted[0],calls*this.indices/3+planted[1]];
 }
 summary(){
  const {x,z,heading}=this.at;
  return {x,z,heading,plants:this.stands.summary(),tour:this.at.tour,approach:this.at.approach,site:this.formation?.summary(),showRock:this.showRock,active:this.active,pages:this.memo.size,worker:this.resident.size,bytes:this.bytes,peak:this.peak,limit:this.limit,horizons:[...this.resident].filter(k=>typeof k==='string').length,vistaErrors:this.vistaErrors,
    gpu:(this.vbBytes||0)+maskSide**2*4+(radius*2+1)**2*4,loaded:this.loaded,changes:this.changes,retired:this.evicted,awaiting:this.requests.size,
    failed:this.failed,error:this.error||'',geometryMs:this.ms||0,center:this.patch?[this.patch.x,this.patch.z]:[]};
 }
}
