// The visitor, camera, tires and shadows all use this same local datum.
// Independent draw layers let a player approach from any direction.
import {clamp,bilinear} from './land.js';
import {loadBlock,get,inside,textures} from './io.js';
import {Detail} from './detail.js';

export const OX=10320,OY=46,OZ=1800,XL=OX-1056,ZT=OZ-320,WX=1344,HZ=1216;
export const areaGap=(x,z)=>Math.min(x-XL,z-ZT,XL+WX-x,ZT+HZ-z);
const NX=2689,NZ=2433;
const pitch=(x,z)=>[clamp((x-XL)*2,0,NX-1.0001),clamp((z-ZT)*2,0,NZ-1.0001)];
export class Formation {
 constructor(region){this.region=region;this.d=region.d;this.nodes=[]}
 async build(){
  const d=this.d;
  const m=this.meta=await (await get('JOTR-skull.json')).json();
  if(m.version!==2||m.origin[0]!==OX||m.origin[1]!==OY||m.origin[2]!==OZ)throw Error('Skull Rock version mismatch');
  this.total=Object.values(m.files).reduce((a,f)=>a+f.chunks.reduce((b,item)=>b+item[4],0),0);
  this.read=0;
  const load=async(k,usage=0)=>{
   const a=await loadBlock(d,m.files[k],usage,'Skull Rock • '+k);
   this.read+=m.files[k].chunks.reduce((b,t)=>b+t[4],0);
   if(usage)this.nodes.push(a);
   return a;
  };
  const texture=textures(d);
  const bitmap=async(k,color)=>{
   const b=await createImageBitmap(new Blob([await load(k)],{type:'image/png'}),{colorSpaceConversion:'none',premultiplyAlpha:'none'});
   const a=await texture(k,b,0,0,color);this.nodes.push(a);return a;
  };
  const supply=async()=>{
   this.models=await load('objects',GPUBufferUsage.STORAGE);
   this.vb=await load('vb',GPUBufferUsage.VERTEX);
   this.ib=await load('ib',GPUBufferUsage.INDEX);this.bits='uint'+m.bits;
  };
  const ground=async()=>{
   this.bed=new Int16Array((await load('bed')).buffer);
   for(let p=0;p<this.bed.length;p+=NX)for(let i=p+1;i<p+NX;i++)this.bed[i]+=this.bed[i-1];
   this.types=await load('type');
   this.lookup=new Int16Array((await load('lookup')).buffer);
   this.tops=new Int16Array((await load('cap')).buffer);
   for(const key of ['tour','pace','look','slow'])this[key]=await load(key);
  };
  const artwork=async()=>{
   this.lighting=await texture('Boulder transport',load('light'),m.irr,m.irr);
   this.nodes.push(this.lighting);
   this.crown=await bitmap('leaves',false);
   this.sky=await bitmap('sky',false);
   this.sign=await bitmap('signs',true);
  };
  const draws=async()=>{
   const [base,rows,course]=JSON.parse(new TextDecoder().decode(await load('draws')));
   this.groups=[1,2,4,7,5,11].map(k=>base.filter(q=>q[0]===k));
   this.course=course;
   for(let i=0;i<m.pages.length;i++){
    const b=m.pages[i];b.draws=rows[i];
    b.center=b.low.map((x,j)=>(b.high[j]+x)*.5);b.extent=b.low.map((x,j)=>b.high[j]-b.center[j]);
   }
   this.detail=new Detail(d,m.pages,(this.region.lite?38:88)*1048576);
   this.tiers=new Uint8Array(m.sets);
  };
  const results=await Promise.allSettled([supply(),ground(),artwork(),draws()]);
  const issue=results.find(x=>x.status==='rejected');
  if(issue){this.release();throw issue.reason}
  this.ready=true;
  this.region.worker.postMessage({action:'art',edge:this.edge()});
  return this;
 }
 release(){
  this.detail?.dispose();
  this.ready=false;
  for(const node of this.nodes)node.destroy();
  this.nodes.length=0;
 }
 edge(){
  const rim=[];
  for(const z of [ZT,ZT+HZ])for(let x=XL;x<=XL+WX;x++)rim.push(this.altitude(x,z));
  for(const x of [XL,XL+WX])for(let z=ZT;z<=ZT+HZ;z++)rim.push(this.altitude(x,z));
  return new Float32Array(rim);
 }
 altitude(x,z){
  const [u,v]=pitch(x,z);return bilinear(this.bed,NX,u,v)/128+OY;
 }
 type(x,z){
  const [u,v]=pitch(x,z);
  return this.types[Math.round(v)*NX+Math.round(u)];
 }
 high(x,z){
  if(x<0||z<0||x>=5376||z>=4864)return -1000;
  const node=this.lookup[(x>>6)+(z>>6)*84];
  if(node<0)return -1000;
  return this.tops[(node<<12)+((z&63)<<6)+(x&63)]/128+OY;
 }
 support(x,z,alt,cap){
  const u=(x-XL)*4,v=(z-ZT)*4;
  const i=Math.floor(u),j=Math.floor(v);
  let top=alt;
  for(let a=0;a<=1;a++)for(let b=0;b<=1;b++){
   const h=this.high(i+a,j+b);
   if(h<alt||h>cap)continue;
   top+=(1-Math.abs(u-i-a))*(1-Math.abs(v-j-b))*(h-alt);
  }
  return top;
 }
 contact(x,z,r,limit,chip,out){
  const u=(x-XL)*4,v=(z-ZT)*4,s=(r+.112)*4;
  let sx=0,sz=0,depth=0,hx=0,hz=0;
  for(let j=Math.ceil(v-s);j<=v+s;j++)for(let i=Math.ceil(u-s);i<=u+s;i++){
   const top=this.high(i,j);if(top<=limit+chip)continue;
   let dx=u-i,dz=v-j;
   const reach=top<limit+.28?s*.88:s;
   let q=Math.sqrt(dx*dx+dz*dz);if(q>=reach)continue;
   const penetration=reach-q;
   if(q<.000001){dx=.0995;dz=.995;q=1}
   dx/=q;dz/=q;
   if(penetration>depth){depth=penetration;hx=dx;hz=dz}
   sx+=dx*penetration;sz+=dz*penetration;
  }
  if(depth<.00003){out.clipZ=z;return x}
  const length=Math.max(1e-8,Math.sqrt(sx*sx+sz*sz));
  sx/=length;sz/=length;
  if(sx*hx+sz*hz<.33){sx=hx;sz=hz}
  out.clipZ=z+sz*depth*.2503;
  return x+sx*depth*.2503;
 }
 // Use the original close boulder if it has arrived. Otherwise draw the
 // next available level for this precise group, never an empty hole.
 draw(view,p,mode){
  let calls=0,triangles=0;
  const light=mode===1,far=mode===2,eye=view.cam[3];
  const [focus,r]=view.nearBox;
  const sx=view.sx,sy=view.sy;
  const pipes=view.formationPipes;
  const set=k=>p.setPipeline(light?pipes.near:far?pipes.far:pipes[k]);
  const mesh=batch=>{
   p.setVertexBuffer(0,batch.vb);p.setIndexBuffer(batch.ib,batch===this?this.bits:'uint'+batch.bits);
  };
  p.setBindGroup(0,view.rockBase);mesh(this);
  const visible=(a,lod=true)=>{
   const k=a[0],x=a[6],y=a[7],z=a[8],ex=a[9],ey=a[10],ez=a[11];
   if(far){
    if(k===11||k===7)return false;
    if(k===4&&(a[12]<.01||a[13]<=a[12]||a[12]>74))return false;
    return true;
   }
   if(lod){
    const dx=x-eye[0],dy=y-eye[1],dz=z-eye[2],q=dx*dx+dy*dy+dz*dz;
    if(q<a[12]*a[12]||a[13]&&q>a[13]*a[13])return false;
   }
   if(!light)return inside(view.cull,x,y,z,ex,ey,ez);
   const px=x-focus[0],py=y-focus[1],pz=z-focus[2];
   if(Math.abs(px*sx[0]+pz*sx[2])>r+Math.abs(sx[0])*ex+Math.abs(sx[2])*ez)return false;
   if(Math.abs(px*sy[0]+py*sy[1]+pz*sy[2])>r+Math.abs(sy[0])*ex+Math.abs(sy[1])*ey+Math.abs(sy[2])*ez)return false;
   return px*view.sun[0]+py*view.sun[1]+pz*view.sun[2]>=-55-ex-ey-ez;
  };
  const render=a=>{p.drawIndexed(a[1],a[5],a[2],a[3],a[4]);calls++;triangles+=a[1]*a[5]/3};
  const [ground,rocks,trees,grit,fixtures,glass]=this.groups;
  set('floor');
  for(const a of ground)if(visible(a))render(a);
  this.tiers.fill(0);
  if(!far){
   for(const layer of [0,1])for(const batch of this.detail.live.values()){
    if(batch.layer!==layer)continue;
    if(!light&&!inside(view.cull,...batch.center,...batch.extent))continue;
    let bound=false;
    for(const a of batch.draws){
     if(this.tiers[a[14]]||!visible(a,false))continue;
     const rr=(a[6]-eye[0])**2+(a[7]-eye[1])**2+(a[8]-eye[2])**2;
     if(rr>a[13]*a[13])continue;
     this.tiers[a[14]]=1;
     if(!bound){mesh(batch);bound=true}
     render(a);
    }
   }
   mesh(this);
  }
  for(const a of rocks)if(!this.tiers[a[14]]&&visible(a,false))render(a);
  set('flora');
  for(const a of trees)if(visible(a))render(a);
  if(!far)for(const a of grit)if(visible(a))render(a);
  set('timber');for(const a of fixtures)if(visible(a))render(a);
  if(!mode){set('windows');for(const a of glass)if(visible(a))render(a)}
  return [calls,triangles];
 }
 summary(){
  return {ready:!!this.ready,loaded:this.read,total:this.total,detail:this.detail?.summary()};
 }
}
