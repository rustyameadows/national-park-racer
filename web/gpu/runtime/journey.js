// Mirror only accepted Explore samples. A serial changes on any relocation.
// Each piece has a bounding box in park metres, independent of terrain pages.
// Free camera flight and loading previews never move the pen.
const size=128;
export class Journey {
 constructor(){
  this.pieces=[];this.count=0;this.metres=0;this.legs=0;
 }
 add(x,z,serial){
  if(!Number.isFinite(x+z))return;
  const cut=this.serial!==serial;
  let a=this.pieces.at(-1);
  if(cut||!a||a.n===size){
   a={xy:new Float32Array(2*size),n:0,x0:x,x1:x,z0:z,z1:z,cut};
   this.pieces.push(a);
   if(!cut)this.append(a,this.x,this.z);
  }
  if(cut)this.legs++;
  else this.metres+=Math.hypot(x-this.x,z-this.z);
  this.append(a,x,z);
  this.serial=serial;this.x=x;this.z=z;this.count++;
 }
 append(a,x,z){
  a.xy[2*a.n]=x;a.xy[2*a.n+1]=z;a.n++;
  a.x0=Math.min(a.x0,x);a.x1=Math.max(a.x1,x);
  a.z0=Math.min(a.z0,z);a.z1=Math.max(a.z1,z);
 }
 paint(ctx,x,z,w,h,scale){
  if(!this.count)return;
  const dx=(w/2+8)/scale,dz=(h/2+8)/scale;
  ctx.save();ctx.beginPath();
  for(const a of this.pieces){
   if(a.x0>x+dx||a.x1<x-dx||a.z0>z+dz||a.z1<z-dz)continue;
   let u0=Infinity,v0=Infinity;
   for(let i=0;i<a.n;i++){
    const u=w/2+(a.xy[i*2]-x)*scale,v=h/2+(a.xy[i*2+1]-z)*scale;
    if(i<a.n-1&&(u-u0)**2+(v-v0)**2<1.2)continue;
    if(i)ctx.lineTo(u,v);else ctx.moveTo(u,v);
    u0=u;v0=v;
   }
  }
  ctx.lineCap='round';ctx.lineJoin='round';
  ctx.strokeStyle='#fff8df';ctx.lineWidth=6;ctx.stroke();
  ctx.strokeStyle='#006c89';ctx.lineWidth=3.4;ctx.stroke();
  // At the park scale a new leg may occupy less than a pixel.
  for(const a of this.pieces)if(a.cut&&a.n>1){
   const u=w/2+(a.xy[0]-x)*scale,v=h/2+(a.xy[1]-z)*scale;
   if(u<-8||u>w+8||v<-8||v>h+8)continue;
   ctx.beginPath();ctx.arc(u,v,4.2,0,Math.PI*2);
   ctx.fillStyle='#006c89';ctx.fill();ctx.strokeStyle='#fff8df';ctx.lineWidth=1.7;ctx.stroke();
  }
  ctx.restore();
 }
}
