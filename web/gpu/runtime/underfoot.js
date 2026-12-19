// The native visitor sends each new 14 m cell once, after slope, trail,
// water, rock and habitat tests. Opposite edges share a physical slot.
import {inside} from './io.js';
const slot=x=>(x%7+7)%7;
const limit=240,cells=49,count=limit*cells;
export class Underfoot{
 constructor(view,world,empty,inks){
  this.view=view;this.scale=world.scale;
  this.meshes=world.underfoot;
  this.entries=new Map();
  this.added=0;this.removed=0;this.near=0;
  const d=view.d;
  this.instances=d.createBuffer({label:'Moving ground cover',size:count*64,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});
  this.exposure=d.createBuffer({label:'Ground cover atlas lookup',size:count*4,usage:GPUBufferUsage.STORAGE});
  this.rebind(empty,inks);
 }
 rebind(empty,inks){
  this.bind=this.view.binder(this.instances,empty,inks,this.exposure);
 }
 center(x,z){
  for(const [key,cell] of this.entries){
   if(Math.abs(cell.x-x)>3||Math.abs(cell.z-z)>3){
    this.entries.delete(key);this.removed++;
   }
  }
 }
 update(x,z,buf){
  const key=slot(x)+7*slot(z),base=key*limit;
  let at=0,n=0,low=Infinity,high=-Infinity;
  const groups=[];
  for(const mesh of this.meshes){
   const length=buf[at++];
   if(!Number.isInteger(length)||length<0||n+length>limit)throw Error('Invalid ground cover batch');
   if(!length)continue;
   const end=at+length*16;
   for(let i=at+7;i<end;i+=16){
    low=Math.min(low,buf[i]);high=Math.max(high,buf[i]);
   }
   groups.push([mesh,base+n,length]);
   buf.copyWithin(n*16,at,end);
   at=end;n+=length;
  }
  if(at!==buf.length)throw Error('Wrong ground cover data size');
  if(!n)return;
  this.view.d.queue.writeBuffer(this.instances,base*64,buf,0,n*16);
  const w=14*this.scale;
  const cx=(x+.5)*w,cz=(z+.5)*w;
  this.entries.set(key,{x,z,cx,cz,box:[cx,.5*(low+high),cz,.5*w+1,.5*(high-low)+1.6,.5*w+1],groups});
  this.added++;
 }
 draw(pass,light,eye,frustum){
  let visible=0,calls=0,tris=0;
  for(const {cx,cz,box,groups} of this.entries.values()){
   if((cx-eye[0])**2+(cz-eye[2])**2>(51*this.scale)**2)continue;
   if(!light&&!inside(frustum,...box))continue;
   for(const [[count,start,vertex,shadows],base,n] of groups){
    if(light&&!shadows)continue;
    if(!calls)pass.setBindGroup(0,this.bind);
    pass.drawIndexed(count,n,start,vertex,base);
    visible+=n;calls++;tris+=count*n/3;
   }
  }
  if(!light)this.near=visible;
  return [calls,tris];
 }
 report(){
  return {live:this.entries.size,added:this.added,removed:this.removed,visible:this.near};
 }
}
