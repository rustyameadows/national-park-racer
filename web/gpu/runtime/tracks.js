import {supportOffset,groundIndex} from './rolling.js';
import {Impressions} from './impressions.js';
import {shader,target} from './io.js';
// Each segment connects adjacent positions of one rear hub. The small
// orthographic target travels with the camera in whole texel increments.
const duration=144;
const vertices=new Float32Array(12*2*duration*8);
const code= `
struct Output { @builtin(position) pos:vec4f,@location(0) shape:vec4f,@location(1) along:f32 };
@vertex fn stamp(@builtin(vertex_index) i:u32, @location(0) segment:vec4f,@location(1) state:vec4f)->Output{
 var q=array(vec2f(-1,0),vec2f(1,0),vec2f(1,1),vec2f(1,1),vec2f(-1,1),vec2f(-1,0));
 var o:Output;
 let line=segment.zw-segment.xy;let t=line*inverseSqrt(dot(line,line)+.0000001);
 let uv=q[i];
 let side=state.w*uv.x;
 let origin=floor(u.eye.xz*16.)/16.;
 let p=mix(segment.xy,segment.zw,uv.y)+vec2f(t.y,-t.x)*side+t*(uv.y-.5)*.132;
 o.shape=vec4f(uv.x,state.x,state.y,state.z);
 o.along=floor(state.y)/64.-(length(line)*uv.y+(uv.y-.5)*.132)/.282;
 o.pos=vec4f((p-origin)*vec2f(1./32.,-1./32.),.5,1.);
 return o;
}
@fragment fn rut(i:Output)->@location(0) vec4f{
 let x=abs(i.shape.x);let age=i.shape.y;
 let explore=u.site.z>.5;
 let force=select(i.shape.z,fract(i.shape.z),explore);let skid=i.shape.w;
 let wet=u.track.y;
 let plough=(1.-smoothstep(.446,.792,x))*(.516+.487*force);
 let ridge=smoothstep(.41,.715,x)*(1.-smoothstep(.65,1.,x));
 let worn=.44*(1.-smoothstep(.0,.023,-age))+.56*(1.-smoothstep(.0,1.,-age));
 let clear=select(1.-smoothstep(.04,1.-.641*wet,age),worn,age<0.);
 if(explore){
  let phase=fract(i.along-.38*x+.173*i.shape.x);
  let stamp=1.-smoothstep(.306,.49,abs(phase-.5));
  let die=.578+.422*mix(stamp,1.,skid);
  let groove=(1.-smoothstep(.534,.811,x))*(.856+.144*force);
  return vec4f(groove*die*clear,ridge*clear,skid*groove*clear,groove*clear);
 }
 return vec4f(plough*clear,ridge*clear,skid*plough*clear,1.);
}`;
export class TireMask{
 constructor(d,park=null){
  if(park){
   this.park=park;
   this.log=new Impressions();
  }
  this.target=target(d,1024,1024,'rgba8unorm',1,'Wheel history');
  this.buffer=d.createBuffer({size:vertices.byteLength,usage:GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_DST});
 }
 async init(d,base,layout){
  const module=await shader(d,'Rut coverage',base+code);
  const blend={operation:'max',srcFactor:'one',dstFactor:'one'};
  this.pipe=await d.createRenderPipelineAsync({label:'Tire tracks',layout,
    vertex:{module,entryPoint:'stamp',buffers:[{arrayStride:32,stepMode:'instance',attributes:[{shaderLocation:0,offset:0,format:'float32x4'},{shaderLocation:1,offset:16,format:'float32x4'}]}]},
    fragment:{module,entryPoint:'rut',targets:[{format:'rgba8unorm',blend:{color:blend,alpha:blend}}]}});
 }
 draw(cmd,ctx,time,stamp){
  const fr=ctx.frame,wet=ctx.value[260];
  let ex=ctx.cam[3][0],ez=ctx.cam[3][2];
  const book=this.log;
  if(book)book.tick(fr[2],wet,this.park.journey.serial,this.park.at.driving);
  let k=0;
  for(let i=0;i<ctx.drivers.length;i++){
   let state=28+i*16,wheels=ctx.data.tires[i];
   if(!fr[state]||book&&!book.usable)continue;
   const scale=Math.hypot(fr[state+4],fr[state+8],fr[state+12]),support=groundIndex(fr,i);
   for(let a=0;a<2;a++){
    const j=220+wheels[a]*12;
    // The centre of the print follows the hub. Widen a skid, preserve a
    // soft shoulder, and keep a tyre at least two mask texels across.
    const width=Math.max(.107,1.61*scale*ctx.value[supportOffset+16*i+4*a+3]);
    for(let age=0;age<(book?1:duration)&&age<time;age++){
     const f=ctx.partFrame(time-age),before=ctx.partFrame(time-age-1),offset=j;
     const x=f[offset+3],z=f[offset+11],prev=before[offset+3],last=before[offset+11];
     if(!f[state]||!before[state]||Math.abs(f[state+1])<2.)continue;
     if(!book&&(Math.abs(x-ex)>34||Math.abs(z-ez)>34))continue;
     const d2=(x-prev)**2+(z-last)**2;if(d2<.001||d2>4.)continue;
     if(f[support]>.087||before[support]>.087)continue;
     const slip=Math.min(1,Math.abs(f[state+3])*1.4);
     const force=Math.min(1,.004*Math.abs(f[state+1])+.82*slip),band=width+.082*slip+.034*wet;
     if(book){
      // Use unshifted coordinates so leaving this streamed page and
      // returning to it places the track under the original wheels.
      const [sx,,sz]=ctx.shift;
      book.add(a,x+sx,z+sz,prev+sx,last+sz,force,slip,band);
     }else{
      vertices[k++]=x;vertices[k++]=z;vertices[k++]=prev;vertices[k++]=last;
      vertices[k++]=age/duration;vertices[k++]=force;vertices[k++]=slip;vertices[k++]=band;
     }
    }
   }
  }
  if(book)k=book.visible(vertices,ex,ez,ctx.shift[0],ctx.shift[2]);
  const n=k/8;
  const r=cmd.beginRenderPass({label:'Tire prints',timestampWrites:stamp,colorAttachments:[{view:this.target.createView(),loadOp:'clear',storeOp:'store'}]});
  if(n){
   ctx.d.queue.writeBuffer(this.buffer,0,vertices,0,k);
   r.setPipeline(this.pipe);r.setBindGroup(0,ctx.base);r.setVertexBuffer(0,this.buffer);
   r.draw(6,n);
  }
  r.end()
 }
}
