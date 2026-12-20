// A bed is a local drawing in metres. Place each of the joints, freestanding
// blocks and ledges independently. Heights above the local apron are signed.
// The same solids feed lighting, both cameras and the tyre contact solver.
export const campStones=[];
const beds=[];
export function bed(x,z,y,slabs,cut=null){
 if(cut){
  const [w,d,deg=0,slopeZ=0,slopeX=0]=cut;
  const t=deg*Math.PI/180;
  beds.push({x,z,w,d,y,slopeX,slopeZ,c:Math.cos(t),s:Math.sin(t),r:Math.max(w,d)*1.3});
 }
 for(const [model,u,v,w,d,angle,high,low=-1.8,tint=1] of slabs){
  campStones.push([model,x+u,z+v,w,d,angle,y+low,y+high,tint]);
 }
}
// Cut down the survey's interpolated "tent" at a boulder's feet. The ground
// between the clumps still follows the survey. Partition once, off the
// sampling path. A page contains over 250,000 ground samples.
const blocks=new Map();
const index=(x,z)=>Math.floor(x/48)+32768*Math.floor(z/48);
export function packBeds(){
 for(const b of beds){
  for(let i=Math.floor((b.x-b.r)/48);i<=Math.floor((b.x+b.r)/48);i++){
   for(let j=Math.floor((b.z-b.r)/48);j<=Math.floor((b.z+b.r)/48);j++){
    const id=i+j*32768;
    if(!blocks.has(id))blocks.set(id,[]);
    blocks.get(id).push(b);
   }
  }
 }
}
const ease=t=>t<=0?0:t>=1?1:t*t*(3-2*t);
export function bench(x,z,h,range){
 const local=blocks.get(index(x,z));
 if(!local||range>1080)return h;
 let floor=h;
 for(let i=0;i<local.length;i++){
  const a=local[i],u=x-a.x,v=z-a.z;
  if(Math.abs(u)>a.r||Math.abs(v)>a.r)continue;
  const p=(u*a.c+v*a.s)/a.w,q=(v*a.c-u*a.s)/a.d;
  const line=a.y+a.slopeX*u+a.slopeZ*v;
  if(line<h)floor=Math.min(floor,h+(line-h)*.978*ease((1.59-p*p-q*q)*.817));
 }
 return floor+(h-floor)*ease((range-586)/494);
}
