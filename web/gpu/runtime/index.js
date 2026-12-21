// WebGPU is the 3D surface. The original Godot canvas keeps the UI, input
// focus, menu navigation and simulation. The renderer never advances a kart.
import {groundIndex,wheelStates} from './rolling.js';
import {prepare} from './assets.js';
import {createView} from './main.js';

const parts=12, maxPins=40, head=28+parts*16;
const decode=s=>{
 if(Uint8Array.fromBase64)return new Float32Array(Uint8Array.fromBase64(s).buffer);
 const text=atob(s),b=new Uint8Array(text.length);
 for(let j=0;j<b.length;j++)b[j]=text.charCodeAt(j);
 return new Float32Array(b.buffer);
};
class Stage {
 constructor(d,o,assets,views,report){
  this.o=o;this.roam=o.explore?assets.region:null;this.device=d;this.assets=assets;this.views=views;this.report=report;
  this.actors=assets.cast.actors;this.slots=new Map();this.frames=0;
  this.frameSize=head+(this.actors+maxPins)*12+wheelStates;
  this.history=[];this.last=performance.now();this.photoStatus=1;
 }
 // The simulation and HUD live on the other canvas. When WebGPU goes
 // away they can stay paused while only the presentation is replaced.
 stop(){
  if(this.stopped)return;
  this.stopped=this.failed=true;
  for(const v of this.views){
   v.shot?.reject(Error('Graphics connection lost'));v.shot=null;
   v.ctx.unconfigure();v.ctx.canvas.remove();
  }
  for(const region of this.assets.regions)region.stop();
  this.assets.detail.dispose();
  this.device.destroy();
 }
 async reconnect(){
  this.stop();
  const next=await open({...this.o,driver:this.status?.driver??this.o.driver},
   this.hud,this.read,()=>{},this.notify);
  if(!next)throw Error('The graphics adapter remains unavailable');
  try{
   await Promise.all(this.assets.regions.map((r,i)=>next.assets.regions[i].reconnect(r)));
   await next.device.queue.onSubmittedWorkDone();
   if(next.failed)throw Error('The new device could not restore the current scene');
   return next;
  }catch(e){next.stop();throw e}
 }
 grassArea(x,z){this.views[0].cover.center(x,z)}
 grassCell(x,z,packet){this.views[0].cover.update(x,z,decode(packet))}
 postcard(){
  if(!this.o.explore||this.photoStatus===0)return false;
  const view=this.views[0];
  this.photoStatus=0;
  let job;
  const task=new Promise((resolve,reject)=>{job={resolve,reject};view.shot=job});
  const timer=setTimeout(()=>job.reject(Error('Postcard timeout')),9000);
  task.then(file=>{
   const link=document.createElement('a');
   const url=URL.createObjectURL(file);
   link.href=url;link.download='PARKBOUND-'+this.o.code+'.png';
   document.body.appendChild(link);link.click();link.remove();
   setTimeout(()=>URL.revokeObjectURL(url),20000);
   this.photoStatus=1;
  }).catch(error=>{console.warn('Postcard unavailable',error);this.photoStatus=-1}).finally(()=>{
   if(view.shot===job)view.shot=null;
   clearTimeout(timer);
  });
  return true;
 }
 attach(id,n,tracks){
  const info=this.assets.cast.drivers[id];
  const keys=info.shapes.reduce((a,b)=>a+b[2],0);
  if(info.parts!==n||keys!==tracks){
   this.report('Driver rig mismatch for '+info.name+' ('+n+'/'+info.parts+' parts, '+tracks+'/'+keys+' keys).');
   return;
  }
  if(this.o.studio||this.o.explore)this.slots.clear();
  this.slots.set(id,info);
  if(!this.assets.ready.has(id)){
   this.assets.driver(id).catch(this.report);
  }
 }
 draw(source,id,second,json,night,weather){
  if(this.failed)return;
  try{
   // The first Godot update establishes the original trail coordinates,
   // even on a direct arrival elsewhere. Keep that frame behind the curtain.
   const r=this.roam;
   if(r?.trailPending()){
    if(!r.departed)return;
    // Atlas trips await their destination. The original trail-guide hotkeys
    // can also jump straight back without a visit to the atlas.
    if(r.margin(r.at.x,r.at.z)> -540){
     r.requestTrail();
     return;
    }
   }
   const start=performance.now();
   const packet=decode(source),solo=this.o.studio||this.o.explore;
   if(solo&&this.slots.has(id)&&!this.assets.ready.has(id))return;
   const drivers=solo?[id]:Array.from({length:parts},(_,j)=>(j+id)%parts);
   const values=new Float32Array(this.assets.cast.weights+144),cues=values.subarray(this.assets.cast.weights);
   const events=json?JSON.parse(json):[];
   const sample=new Float32Array(this.frameSize);
   const screens=[sample],finds=[];
   sample.set(packet.subarray(0,head));
   let at=head;
   for(let i=0;i<parts;i++){
    const info=this.slots.get(i);if(!info)continue;
    const end=at+info.parts*12;
    sample.set(packet.subarray(at,end),head+info.start*12);at=end;
    for(const [,slot,count] of info.shapes){
     values.set(packet.subarray(at,at+count),slot);at+=count;
    }
   }
   if(!solo){
    cues.set(packet.subarray(at,at+144));at+=144;
    sample.set(packet.subarray(at,at+wheelStates),groundIndex(sample,0));at+=wheelStates;
    sample.set(packet.subarray(at,at+480),this.frameSize-480);at+=480;
    if(second>=0){
     const right=sample.slice();
     right[1]=packet[at];right.set(packet.subarray(at+1,at+6),3);right[13]=packet[at+6];
     const leftMask=packet[at+7],rightMask=packet[at+8];at+=9;
     right.set(packet.subarray(at,at+12),16);at+=12;
     right.set(packet.subarray(at,at+480),this.frameSize-480);at+=480;
     for(let slot=0;slot<parts;slot++){
      const bit=slot===0?1<<17:slot===second?1<<18:1<<19;
      if(!(leftMask&bit))sample[28+slot*16]=0;
      if(!(rightMask&bit))right[28+slot*16]=0;
     }
     screens.push(right);
    }
   }else if(this.o.explore){
    sample[groundIndex(sample,0)]=sample[7];
    sample[groundIndex(sample,0)+3]=packet[at++];
    for(;at<packet.length;at+=17)finds.push(packet.subarray(at,at+17));
    if(sample[5]>.5){cues[0]=sample[2]+1;cues[9]=sample[2]-.2}
   }
   if(at!==packet.length||screens.length!==this.views.length)throw Error('Incomplete live render packet '+at+'/'+packet.length);
   const cameras=screens.map(f=>[f[19],f[23],f[27]]);
   if(this.assets.map.vb)this.assets.detail.setFocus(cameras);
   const state={drivers,values,cues,events,night,weather,finds,screens,main:[0,second]};
   if(this.assets.world.stage)this.assets.regions.forEach((r,i)=>r.followRace(screens[i],state.main[i]));
   const w=this.hud.width/this.views.length,h=this.hud.height;
   for(const view of this.views){
    view.resize(w,h);
    view.render(state);
   }
   const now=performance.now();
   this.frames++;
   if(this.frames>1)this.history.push([start-this.last,now-start]);
   if(this.history.length>150)this.history.shift();
   this.last=start;
   this.frame=sample;this.status={driver:id,second,cameras,positions:screens.map((f,k)=>{
    const a=32+16*state.main[k];return [f[a+3],f[a+7],f[a+11]]
   }),speed:sample[4],air:sample[7],time:sample[2],events:events.length,objects:finds.length,night,weather};
  }catch(e){
   this.failed=true;this.report(e);
  }
 }
 stats(){
  const average=k=>this.history.reduce((a,b)=>a+b[k],0)/Math.max(1,this.history.length);
  return {renderer:'WebGPU',frames:this.frames,views:this.views.map(v=>v.stamp),...this.status,
   fps:Math.round(1000/Math.max(.001,average(0))),cpu:+average(1).toFixed(2),
   actors:[...this.slots.keys()],stream:this.assets.detail.summary(),region:this.assets.region?.summary(),secondRegion:this.assets.regions[1]?.summary()};
 }
}
export async function open(options,hud,read,plan,report,onDevice){
 const adapter=await navigator.gpu?.requestAdapter({powerPreference:'high-performance'});
 if(!adapter||adapter.info?.isFallbackAdapter)return null;
 const d=await adapter.requestDevice();
 let stage=null,failed=false;
 function issue(error){
  if(failed)return;
  failed=true;
  if(stage){stage.failed=true;report(error)}
  else console.error(error);
 }
 d.addEventListener('uncapturederror',e=>issue(e.error));
 d.lost.then(info=>{if(info.reason!=='destroyed')issue(Error('WebGPU device disconnected. '+info.message))});
 try{
  const assets=await prepare(d,options,read,plan,onDevice);
  const split=options.split_driver>=0;
  const nodes=Array.from({length:split?2:1},(_,i)=>{
   const c=document.createElement('canvas');
   c.setAttribute('aria-hidden','true');c.className='park-world';
   c.style.left=i*50+'%';c.style.width=(split?50:100)+'%';
   c.width=hud.width/(split?2:1);c.height=hud.height;
   return c;
  });
  const views=await Promise.all(nodes.map((c,i)=>createView(d,c,options,i&&assets.world.stage?{...assets,region:assets.regions[i]}:assets,i)));
  await d.queue.onSubmittedWorkDone();
  if(failed)throw Error('Could not initialize WebGPU');
  for(const node of nodes)hud.parentNode.append(node);
  stage=new Stage(d,options,assets,views,issue);
  stage.notify=report;
  stage.read=read;
  stage.hud=hud;
  stage.adapter=adapter.info?.architecture||'hardware';
  return stage;
 }catch(error){
  d.destroy();throw error;
 }
}
