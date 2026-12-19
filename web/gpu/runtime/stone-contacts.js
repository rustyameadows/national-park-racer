// Both the authored trail and the granite families on the access road
// resolve the tires against an upper contour at four samples per metre.
// Ignore a ledge above the suspension's reach. It is a side contact.
export function floorOn(grid,u,v,alt,cap){
 const i=Math.floor(u),j=Math.floor(v);
 let top=alt;
 for(let a=0;a<=1;a++)for(let b=0;b<=1;b++){
  const h=grid.high(i+a,j+b);
  if(h<alt||h>cap)continue;
  top+=(1-Math.abs(u-i-a))*(1-Math.abs(v-j-b))*(h-alt);
 }
 return top;
}
export function outside(grid,x,z,u,v,r,limit,chip,out){
 const s=(r+.112)*4;
 let sx=0,sz=0,depth=0,hx=0,hz=0;
 for(let j=Math.ceil(v-s);j<=v+s;j++)for(let i=Math.ceil(u-s);i<=u+s;i++){
  const top=grid.high(i,j,limit+1.18);if(top<=limit+chip)continue;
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

const side=193;
const cell=(x,z)=>Math.floor(x/16)+32768*Math.floor(z/16);
export class Granite{
 constructor(bytes,places,datum,arches=null){
  this.arches=arches?new Uint16Array(arches.buffer,arches.byteOffset,arches.byteLength/2):null;
  if(arches&&this.arches.length!==4*97*97+2*49*49)throw Error('Incomplete Twin Tanks profile');
  this.datum=datum;
  const caps=this.caps=new Uint16Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/2);
  if(caps.length%(side*side))throw Error('Incomplete granite profiles');
  for(let i=0;i<caps.length;i+=side){
   for(let j=i+1;j<i+side;j++)caps[j]+=caps[j-1];
  }
  this.blocks=new Map();
  for(const [key,x,z,w,h,d,yaw,,,,,level] of places){
   const shape=Number(key.slice(4))-12;
   const offset=shape*side*side;
   if(!Number.isInteger(shape)||shape<0||offset>=caps.length)throw Error('Unknown granite outline '+key);
   const theta=yaw*Math.PI/180,c=Math.cos(theta),s=Math.sin(theta);
   const halfW=(Math.abs(c)*w+Math.abs(s)*d)*.5+1.5;
   const halfD=(Math.abs(c)*d+Math.abs(s)*w)*.5+1.5;
   const item={x,z,offset,base:level-datum-.366*h,lift:h/4094,
    a:c*192/w,b:s*192/w,c:-s*192/d,d:c*192/d};
   for(let j=Math.floor((z-halfD)/16);j<=Math.floor((z+halfD)/16);j++){
    for(let i=Math.floor((x-halfW)/16);i<=Math.floor((x+halfW)/16);i++){
     const k=i+32768*j;
     let list=this.blocks.get(k);
     if(!list)this.blocks.set(k,list=[]);
     list.push(item);
    }
   }
  }
 }
 // Each grid covers one solid. A vehicle or camera below its underside
 // can pass, while a kart above the same face can land on its crown.
 arch(x,z,head){
  if(!this.arches||x<14418||x>14630)return -1000;
  const heart=x>14616;
  const side=heart?49:97,size=side*side;
  const i=Math.round(4*(x-(heart?14623.25:14431)))+(side>>1);
  const j=Math.round(4*(z-(heart?2818.75:3037.5)))+(side>>1);
  if(i<0||i>=side||j<0||j>=side)return -1000;
  const zero=(heart?1175.2:1168.5)-16-this.datum;
  let high=-1000;
  for(let index=heart?4*97*97:0;index<this.arches.length&&index<=(heart?4*97*97:2*size);index+=2*size){
   const at=index+i+j*side;
   if(this.arches[at]&&zero+this.arches[at+size]*.01<=head)high=Math.max(high,zero+.01*this.arches[at]);
  }
  return high;
 }
 local(x,z){
  return this.blocks.has(cell(x,z))||this.arches&&(Math.abs(x-14431)<14&&Math.abs(z-3037.5)<14||Math.abs(x-14623.25)<8&&Math.abs(z-2818.75)<8);
 }
 height(x,z,head=Infinity){
  const list=this.blocks.get(cell(x,z));
  let hi=this.arch(x,z,head);
  if(!list)return hi;
  for(const t of list){
   const dx=x-t.x,dz=z-t.z;
   const i=Math.round(96+t.a*dx+t.b*dz),j=Math.round(96+t.c*dx+t.d*dz);
   if(i<0||i>=side||j<0||j>=side)continue;
   const sample=this.caps[t.offset+j*side+i];
   if(sample)hi=Math.max(hi,t.base+t.lift*(sample-1));
  }
  return hi;
 }
 high(i,j,head){return this.height(i*.25,j*.25,head)}
 support(x,z,alt,cap){
  return this.local(x,z)?floorOn(this,4*x,4*z,alt,cap):alt;
 }
 push(x,z,r,limit,chip,out){
  if(!this.local(x,z)){out.clipZ=z;return x}
  return outside(this,x,z,4*x,4*z,r,limit,chip,out);
 }
}
