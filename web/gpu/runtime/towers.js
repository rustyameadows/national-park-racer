// A pinnacle can be narrower than one vertex of the second terrain ring.
// Its silhouette is therefore resident. Only the chisel work streams, on
// approach. Rendering never waits for that page after the first pose.
import {loadBlock,inside} from './io.js';

function dispose(data){
 data?.vb.destroy();data?.ib.destroy();
}
async function mesh(d,entry,name){
 const result=await Promise.allSettled([loadBlock(d,entry.vb,GPUBufferUsage.VERTEX,name),
   loadBlock(d,entry.ib,GPUBufferUsage.INDEX,name+' triangles')]);
 const failed=result.find(item=>item.status==='rejected');
 if(failed){
  for(const part of result)part.value?.destroy();
  throw failed.reason;
 }
 return {draws:entry.draws,vb:result[0].value,ib:result[1].value,count:entry.count,bytes:entry.vb.size+entry.ib.size};
}
export class Towers {
 constructor(region,entries){
  this.r=region;this.entries=entries;
  this.busy=0;this.loads=0;this.errors=0;
  this.resident=0;this.peak=0;this.serial=0;
  this.limit=region.lite?4:8;
 }
 async start(){
  let j=0;
  const next=async()=>{
   while(j<this.entries.length&&!this.closed){
    const entry=this.entries[j++];
    const data=await mesh(this.r.d,entry.far,entry.name+' skyline');
    if(this.closed){dispose(data);return}
    entry.shape=data;
    this.resident+=data.bytes;
   }
  };
  try{await Promise.all([next(),next(),next()])}
  catch(e){this.stop();throw e}
 }
 stop(){
  this.closed=true;
  for(const part of this.entries){dispose(part.shape);dispose(part.full)}
 }
 request(x,z){
  if(this.closed)return;
  for(const part of this.entries){
   const [px,pz,rx,rz]=part.box;
   part.gap=Math.hypot(Math.max(0,Math.abs(px-x)-rx),Math.max(0,Math.abs(pz-z)-rz));
  }
  const order=this.entries.filter(e=>e.near).sort((a,b)=>a.gap-b.gap);
  const threshold=this.r.lite?998:1840;
  for(const [i,part] of order.entries()){
   part.wanted=i<this.limit&&part.gap<threshold;
   if(part.full&&(i>=this.limit||part.gap>threshold+388)){
    this.resident-=part.full.bytes;dispose(part.full);part.full=null;
   }
  }
  this.order=order;this.advance();
 }
 advance(){
  if(this.closed||this.busy>=2)return;
  for(const e of this.order){
   if(!e.wanted||!e.near||e.full||e.loading||performance.now()<e.retry)continue;
   this.busy++;e.loading=true;
   mesh(this.r.d,e.near,e.name+' ledges').then(data=>{
    if(!e.wanted||this.closed){dispose(data);return}
    this.loads++;this.serial++;this.resident+=data.bytes;
    this.peak=Math.max(this.peak,this.resident);
    e.full=data;
   }).catch(error=>{
    e.retry=performance.now()+4500;
    this.errors++;this.lastError=error.message;
   }).finally(()=>{
    this.busy--;e.loading=false;this.advance();
   });
   if(this.busy>=2)break;
  }
 }
 draw(view,p,mode){
  const scale=this.r.scale;
  const [center,radius]=mode===2?view.farBox:view.nearBox;
  let calls=0,faces=0;
  for(const part of this.entries){
   if(mode&&part.backdrop)continue;
   const [px,pz,rx,rz,floor]=part.box;
   const x=px*scale-view.shift[0],z=pz*scale-view.shift[2];
   const y=((part.top+floor-27)*.5-this.r.datum)*scale-view.shift[1];
   const a=(rx+9)*scale,b=(part.top-floor+38)*.5*scale,c=(rz+9)*scale;
   if(mode){
    if(Math.abs(x-center[0])>a+2*radius||Math.abs(z-center[2])>c+2*radius)continue;
   }else if(!inside(view.cull,x,y,z,a,b,c))continue;
   const geom=part.full||part.shape;
   p.setVertexBuffer(0,geom.vb);p.setIndexBuffer(geom.ib,'uint32');
   if(geom.draws){
    for(const [start,count,px,py,pz,sx,sy,sz] of geom.draws){
     const tx=px*scale-view.shift[0],ty=py*scale-view.shift[1],tz=pz*scale-view.shift[2];
     if(mode){
      if(Math.abs(tx-center[0])>sx*scale+2*radius||Math.abs(tz-center[2])>sz*scale+2*radius)continue;
     }else if(!inside(view.cull,tx,ty,tz,sx*scale,(sy+(part.backdrop?167:0))*scale,sz*scale))continue;
     p.drawIndexed(count,1,start);calls++;faces+=count/3;
    }
   }else{
    p.drawIndexed(geom.count);faces+=geom.count/3;calls++;
   }
  }
  return [calls,faces];
 }
 stats(){
  return {loads:this.loads,bytes:this.resident,peak:this.peak,busy:this.busy,pieces:this.entries.length,
          near:this.entries.filter(e=>e.full).map(e=>e.name),errors:this.errors};
 }
}
