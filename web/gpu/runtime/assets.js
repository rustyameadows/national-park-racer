import {get,provider,loadBlock,textures} from './io.js';
const vertex=GPUBufferUsage.VERTEX, index=GPUBufferUsage.INDEX, storage=GPUBufferUsage.STORAGE;
const json=async name=>(await get(name+'.json')).json();
const raw=(d,input,usage,label)=>{
 const b=d.createBuffer({size:input.byteLength,label,usage,mappedAtCreation:true});
 new Uint8Array(b.getMappedRange()).set(new Uint8Array(input.buffer,input.byteOffset,input.byteLength));b.unmap();return b;
};
function studio(d){
 const data=new ArrayBuffer(4*32);
 for(let i=0;i<4;i++){
  const t=new DataView(data,i*32,32);
  t.setFloat32(0,(i&1)?36:-36,true);t.setFloat32(8,(i&2)?36:-36,true);
  t.setInt8(13,127);t.setUint16(28,1,true);t.setUint32(16,0xffffffff,true);
 }
 const inst=new Float32Array(89*16);inst.set([1,0,0,0,0,1,0,-.002,0,0,1,0,1,1,1,1],88*16);
 return {
  vb:raw(d,new Uint8Array(data),vertex,'Studio ground'),
  ib:raw(d,new Uint32Array([0,1,2,1,3,2]),index,'Studio indices'),
  models:raw(d,inst,storage|GPUBufferUsage.COPY_DST,'Ground pose'),
  exposure:raw(d,new Uint32Array(89),storage,'Studio visibility')
 };
}
function distance(p,b){
 let dx=Math.max(b.low[0]-p[0],p[0]-b.high[0],0),dz=Math.max(b.low[2]-p[2],p[2]-b.high[2],0);
 return Math.hypot(dx,dz);
}
// One scheduler per world. Both chase cameras compete by distance to the
// nearest player. The full base draw stays active until both buffers arrive.
export class Detail {
 constructor(d,list,limit){
  this.d=d;this.areas=list;this.limit=limit;this.queue=[];this.live=new Map();this.inFlight=new Set();
  this.bytes=0;this.loaded=0;this.retired=0;this.missed=0;this.peak=0;this.stamp=0;
  for(const b of list)b.size=b.files.vb.size+b.files.ib.size;
 }
 setFocus(points,force=false){
  if(!this.areas.length)return;
  if(!force&&this.last?.length===points.length&&points.every((p,i)=>Math.hypot(p[0]-this.last[i][0],p[2]-this.last[i][2])<20))return;
  this.last=points;this.stamp++;
  const near=[];
  for(const zone of this.areas){
   zone.cost=Math.min(...points.map(p=>distance(p,zone)));
   if(zone.cost<(this.live.has(zone.id)?485:380))near.push(zone);
  }
  near.sort((a,b)=>a.cost-b.cost||a.size-b.size);
  this.queue.length=0;
  let n=0;
  for(const block of near){
   if(n+block.size>this.limit)continue;
   n+=block.size;block.wanted=this.stamp;
   if(!this.live.has(block.id)&&!this.inFlight.has(block)&&!(block.until>performance.now()))this.queue.push(block);
  }
  for(const [id,b] of this.live){
   if(b.wanted===this.stamp)continue;
   this.live.delete(id);
   b.vb.destroy();b.ib.destroy();b.vb=b.ib=null;
   this.bytes-=b.size;this.retired++;
  }
  this.pump();
 }
 pump(){
  while(this.inFlight.size<3&&this.queue.length){
   const b=this.queue.shift();this.inFlight.add(b);
   this.upload(b).catch(error=>{
    this.missed++;b.until=performance.now()+7000;
    console.warn('Keeping the base ground for page '+b.id,error);
    setTimeout(()=>this.setFocus(this.last,true),7300);
   }).finally(()=>{this.inFlight.delete(b);this.pump()});
  }
 }
 async upload(b){
  const a=await Promise.allSettled([loadBlock(this.d,b.files.vb,vertex,'Relief '+b.id),loadBlock(this.d,b.files.ib,index,'Index '+b.id)]);
  const fail=a.find(x=>x.status==='rejected');
  if(fail||b.wanted!==this.stamp){
   for(const item of a)item.value?.destroy();
   if(fail)throw fail.reason;
   return;
  }
  b.vb=a[0].value;b.ib=a[1].value;
  this.live.set(b.id,b);this.bytes+=b.size;this.peak=Math.max(this.peak,this.bytes);this.loaded++;
 }
 summary(){
  return {active:this.live.size,loading:this.inFlight.size,waiting:this.queue.length,bytes:this.bytes,limit:this.limit,peak:this.peak,loaded:this.loaded,retired:this.retired,missed:this.missed};
 }
}

export async function prepare(d,o,read,plan){
 const name=o.code+(o.explore?'-walk':'');
 const [cast,materials,world]=await Promise.all([json('cast'),json('textures'),o.studio?
   {name:'studio',sun:[.84,1.46,-.69],map:[-10,-10,20,-1,6],instances:89,pages:[],scale:1,draws:[[1,6,0,0,88,1,0,0,0,36,.1,36,0,0,'']]}:json(name)]);
 const texture=textures(d), visitors=o.explore||o.studio?[o.driver]:[...Array(12).keys()];
 const pack=[],needed=new Set(),taking=new Map();
 const active=new Map();
 const meadow=!o.studio&&!['JOTR','BRCA','WHSA','SUCR'].includes(o.code);
 function track(files){
  for(const entry of Object.values(files))for(const part of entry.chunks)if(!needed.has(part[5])){needed.add(part[5]);pack.push(part)}
 }
 track(Object.fromEntries(Object.entries(materials).filter(([key])=>meadow||key!=='spray')));
 if(world.files)track(world.files);
 if(world.visit)track([world.visit.field,world.visit.trail]);
 for(const id of visitors)track(cast.drivers[id].files);
 plan(pack.reduce((acc,c)=>acc+c[4],0));
 provider(spec=>{
  const digest=spec[2],count=needed.delete(digest);
  if(!taking.has(digest))taking.set(digest,read(spec,count).finally(()=>taking.delete(digest)));
  return taking.get(digest)
 });
 const ready=new Map();
 async function dress(id){
  const info=cast.drivers[id],load=(name,usage)=>loadBlock(d,info.files[name],usage,info.name+' '+name);
  const [vb,ib,morph,coats]=await Promise.all([load('vb',vertex),load('ib',index),load('morph',storage),info.guides?load('coats',vertex):null]);
  const driver={id,...info,vb,ib,morph,coats};ready.set(id,driver);
  return driver;
 }
 function driver(id){
  if(!active.has(id))active.set(id,dress(id).catch(err=>{active.delete(id);throw err}));
  return active.get(id);
 }
 const zero=new Uint8Array(16),light=zero.slice().fill(255);
 const load=(name,usage=0)=>loadBlock(d,world.files[name],usage,name);
 const paint=(k)=>texture(k,loadBlock(d,materials[k],0,k),1024,1024);
 const stone=paint('stone');
 const kit=Promise.all([stone,paint('nap'),paint('loom'),meadow?paint('spray'):texture('unused',light,2,2),
  o.studio?texture('bounce',light,2,2):texture('irradiance',load('light'),2048,2048),
  texture('sky','sunrise.png',0,0,true),texture('badges','icons.png',0,0,true),
  stone.then(t=>texture('relief',t,1024,1024)),paint('cedar'),
  world.visit?texture('roads',loadBlock(d,world.visit.field,0,'field'),world.visit.size,world.visit.size):texture('roads',zero,2,2),
  world.visit?texture('trail',loadBlock(d,world.visit.trail,0,'trail').then(v=>{
    const texels=new Uint8Array(v.length*4);for(let i=0;i<v.length;i++)texels[i*4]=v[i];return texels;
  }),2048,2048):texture('trail',light,2,2)
 ]);
 const startup=o.studio?studio(d):Promise.all([load('vb',vertex),load('ib',index),load('objects',storage|GPUBufferUsage.COPY_DST),load('exposure',storage)]).then(([vb,ib,models,exposure])=>({vb,ib,models,exposure}));
 const [map,inks]=await Promise.all([startup,kit,Promise.all(visitors.map(driver))]);
 const detail=new Detail(d,world.pages,(o.lite?36:o.split_driver>=0?96:72)*1024*1024);
 if(world.sight)detail.setFocus([world.sight]);
 return {world,cast,map,inks,driver,ready,detail};
}
