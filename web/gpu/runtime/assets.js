import {stopsFor} from './itineraries.js';
import {Detail} from './detail.js';
import {groomPipeline,expand,fineCoat} from './groom.js';
import {Region} from './region.js';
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
// Use R8 for the trail distance field. The shader reads only the red
// channel, including its mip chain on the approach to a path.
function pathImages(d,visit,texture){
 return [
  texture('roads',loadBlock(d,visit.field,0,'field'),visit.size,visit.size),
  texture('trail',loadBlock(d,visit.trail,0,'trail'),2048,2048,false,1)
 ];
}
// If the player starts several km away, the original trail mesh, textures
// and physics grid can all wait for the trip back.
// The same buffers and draw lists are used whether they arrive now or later.
function deferredTrail(d,world,texture){
 const reserve=k=>d.createBuffer({label:k,size:world.files[k].size,usage:storage|GPUBufferUsage.COPY_DST});
 // Far from the original trail the baked light has zero weight. Avoid
 // reserving 100+ MB of full-size home textures just to bind empty maps.
 const map={models:reserve('objects'),exposure:reserve('exposure')};
 let pending;
 async function deliver(){
  const region=world.name;
  const results=await Promise.allSettled([
   loadBlock(d,world.files.vb,vertex,region+' terrain'),
   loadBlock(d,world.files.ib,index,region+' indices'),
   loadBlock(d,world.files.objects,0,'objects',map.models),
   loadBlock(d,world.files.exposure,0,'exposure',map.exposure),
   texture('irradiance',loadBlock(d,world.files.light,0,'light'),2048,2048),
   ...pathImages(d,world.visit,texture),window.parkFetchFloor()
  ]);
  const bad=results.find(result=>result.status==='rejected');
  if(bad){
   // Object and exposure buffers are permanent and reusable on a retry.
   for(const i of [0,1,4,5,6])results[i].value?.destroy();
   throw bad.reason;
  }
  // Publish as one unit. While any page is missing, the current landscape
  // remains drawable. This also handles a retry after a transient failure.
  map.surfaces=results.slice(4,7).map(r=>r.value);
  map.vb=results[0].value;map.ib=results[1].value;
 }
 map.load=()=>map.vb?Promise.resolve():pending??=deliver().finally(()=>{pending=null});
 return map;
}
export async function prepare(d,o,read,plan,onPlan){
 const name=o.code+(o.explore?'-walk':'');
 const stage=!o.studio&&!o.explore&&['AMBO','KELS','ARTD'].includes(o.code);
 const [cast,materials,regionInfo,world]=await Promise.all([json('cast'),json('textures'),(o.explore||stage)?json(o.code+'-region'):null,o.studio?
   {name:'studio',sun:[.84,1.46,-.69],map:[-10,-10,20,-1,6],instances:89,pages:[],scale:1,draws:[[1,6,0,0,88,1,0,0,0,36,.1,36,0,0,'']]}:json(name)]);
 const texture=textures(d), visitors=o.explore||o.studio?[o.driver]:[...Array(12).keys()];
 const point=regionInfo&&o.departure?stopsFor(o.code,{})[o.departure]:null;
 const late=!world.regionOnly&&!!point&&Region.clearance(world.visit.extent,point.x,point.z)<-3000;
 onPlan?.(late);
 const pack=[],needed=new Set(),taking=new Map();
 const active=new Map();
 const meadow=!o.studio&&!world.regionOnly&&!['JOTR','BRCA','VOGS','WHSA','SUCR'].includes(o.code);
 function track(files){
  for(const entry of Object.values(files))for(const part of entry.chunks)if(!needed.has(part[5])){needed.add(part[5]);pack.push(part)}
 }
 track(Object.fromEntries(Object.entries(materials).filter(([key])=>meadow||key!=='spray')));
 if(world.files&&!late)track(world.files);
 if(world.visit&&!world.regionOnly&&!late)track([world.visit.field,world.visit.trail]);
 if(regionInfo){
  const {ridges,lines,grades,race,deck}=regionInfo.files;
  track(!regionInfo.regionOnly?regionInfo.files:stage?{ridges,race,deck}:{ridges,lines,grades});
 }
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
  const grow=info.guides>0,usage=grow?storage:0;
  const [vb,ib,morph,source,pipeline,nap]=await Promise.all([
   load('vb',vertex|usage),load('ib',index|usage),load('morph',storage),
   grow?load('roots',storage):null,
   grow?groomPipeline(d):null,info.moving?load('nap',storage):null
  ]);
  const coats=grow?expand(d,pipeline.grow,info,vb,ib,source):source;
  const fuzz=nap?fineCoat(d,pipeline.follow,info,vb,ib,morph,nap):null;
  const driver={id,...info,vb,ib,morph,coats,fuzz};ready.set(id,driver);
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
 const delayed=late?deferredTrail(d,world,texture):null;
 const kit=Promise.all([stone,paint('nap'),paint('loom'),meadow?paint('spray'):texture('unused',light,2,2),
  delayed?texture('Distant trail',zero,2,2):o.studio||world.regionOnly?texture('bounce',light,2,2):texture('irradiance',load('light'),2048,2048),
  texture('sky','sunrise.png',0,0,true),texture('badges','icons.png',0,0,true),
  stone.then(t=>texture('relief',t,1024,1024)),paint('cedar'),
  ...(world.visit&&!world.regionOnly&&!late?pathImages(d,world.visit,texture):[texture('roads',zero,2,2),texture('trail',light,2,2)])
 ]);
 // A regional destination can start at any surveyed point. Only dynamic
 // objects live in these two buffers. All ground is streamed by Region.
 const dynamic=async()=>{
  const [vb,ib]=stage?await Promise.all([load('vb',vertex),load('ib',index)]):[];
  return {vb,ib,
  models:d.createBuffer({label:'Regional vehicles',size:world.instances*64,usage:storage|GPUBufferUsage.COPY_DST}),
  exposure:d.createBuffer({label:'Regional exposure',size:world.instances*4,usage:storage})
  };
 };
 const startup=world.regionOnly?dynamic():late?delayed:o.studio?studio(d):Promise.all([load('vb',vertex),load('ib',index),load('objects',storage|GPUBufferUsage.COPY_DST),load('exposure',storage)]).then(([vb,ib,models,exposure])=>({vb,ib,models,exposure}));
 const [map,inks,region]=await Promise.all([startup,kit,regionInfo?Region.start(d,regionInfo,world,o.lite):null,Promise.all(visitors.map(driver))]);
 const detail=new Detail(d,world.pages,(o.lite?36:o.split_driver>=0?96:72)*1024*1024);
 const regions=region?[region]:[];
 if(stage&&o.split_driver>=0)regions.push(await Region.start(d,regionInfo,world,o.lite));
 if(world.regionOnly)await Promise.all(regions.map(r=>r.beginRegion(o.departure)));
 if(late)region.trailMesh=map;
 else if(world.sight)detail.setFocus([world.sight]);
 return {world,cast,map,inks,driver,ready,detail,region,regions};
}
