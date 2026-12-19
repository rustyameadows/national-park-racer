import {loadBlock} from './io.js';
const vertex=GPUBufferUsage.VERTEX,index=GPUBufferUsage.INDEX;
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
  if(this.dead||!this.areas.length)return;
  if(!force&&this.last?.length===points.length&&points.every((p,i)=>Math.hypot(p[0]-this.last[i][0],p[2]-this.last[i][2])<20))return;
  this.last=points;this.stamp++;
  const near=[];
  for(const zone of this.areas){
   zone.cost=Math.min(...points.map(p=>distance(p,zone)));
   const radius=zone.layer===0?158:zone.layer===1?350:380;
   if(zone.cost<radius+(this.live.has(zone.id)?86:0))near.push(zone);
  }
  near.sort((a,b)=>(a.cost+(a.layer||0)*-54)-(b.cost+(b.layer||0)*-54)||a.size-b.size);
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
 dispose(){this.dead=true;this.stamp++;this.queue.length=0;for(const b of this.live.values()){b.vb.destroy();b.ib.destroy()}this.live.clear()}
 summary(){
  return {active:this.live.size,loading:this.inFlight.size,waiting:this.queue.length,bytes:this.bytes,limit:this.limit,peak:this.peak,loaded:this.loaded,retired:this.retired,missed:this.missed};
 }
}
