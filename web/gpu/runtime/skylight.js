// Indirect lighting for the driver and kart away from a baked site. Sample
// in survey metres so a change of floating origin cannot move the lighting.
// The sixteen directions are integrated once per view, outside the shaders.
import {clamp,contact,smooth,surface,maskIndex} from './land.js';
import {along,length as tunnelLength} from './wawona.js';

const directions=Array.from({length:16},(_,i)=>[Math.cos(i*Math.PI/8),Math.sin(i*Math.PI/8)]);
const radii=[3,9,26,57],receivers=[1.65,4.68];
function channel(b,w,x,z,c){
 const i=Math.floor(x),j=Math.floor(z),p=(i+j*w)*4+c,q=p+w*4;
 const u=x-i,v=z-j;
 return ((b[p]+(b[p+4]-b[p])*u)*(1-v)+(b[q]+(b[q+4]-b[q])*u)*v)/255;
}
const lining=[.068,.059,.053,.47,.94,0];
const soil=[.161,.099,.048],grass=[.092,.105,.047],granite=[.151,.131,.114];
const asphalt=[.058,.052,.048],water=[.062,.112,.147],snow=[.311,.342,.402];
export function skylight(r,x,z,weight,out){
 // 296..299 are diffuse bounce and sky visibility. 300..303 are ground
 // occlusion, sun visibility, interpolation weight and overhang depth.
 out[302]=0;
 if(!weight||!r?.patch||!r.stands?.current)return;
 const {patch,viewpoint:v,longRoad:hill}=r;
 const u=x-patch.x+256,w=z-patch.z+256;
 if(Math.max(Math.abs(u-256),Math.abs(w-256))>128)return;
 const desert=r.hasRock||r.meta.code==='VOGS',coast=r.meta.code==='OLYM';
 const ground=contact(patch,x,z),height=ground+r.datum;
 const vegetation=r.stands.current.shadows;
 let warm=0,green=0,blue=0,cover=0,sky=0,shade=0;
 const t=r.tunnel?along(x,z):-200;
 const bore=r.tunnel?smooth(-3,10,Math.min(t,tunnelLength-t)):0;
 // Inside Wawona use the lining's diffuse floor and the gallery fixtures.
 // The altitude and trees above the roof no longer contribute to the kart.
 if(bore===1){
  out.set(lining,296);out[302]=weight;out[303]=1;return;
 }
 // A rising skyline blocks a fraction sin²(elevation) of a cosine-weighted
 // hemisphere. Nearby tree crowns and the road shoulder have local influence.
 const frost=Math.max(out[261],desert?0:smooth(out[283]+(coast?0:390),out[283]+(coast?0:390)+357,ground));
 for(const [dx,dz] of directions){
  let slope=0;
  for(const radius of radii){
   const top=contact(patch,x+radius*dx,z+radius*dz)-ground-1.1;
   slope=Math.max(slope,top/radius);
  }
  sky+=1/(1+slope*slope);
  for(const step of receivers){
   const a=x+step*dx,b=z+step*dz,i=u+step*dx,j=w+step*dz;
   const canopy=channel(vegetation,512,i,j,2);
   const ambient=channel(vegetation,512,i,j,0);
   const k=maskIndex(patch,a,b),road=surface(patch,a,b,0);
   const stream=k>=0&&patch.mask[k+2]>75;
   const snowCover=frost*(road===5?.16:1);
   const light=road===5?asphalt:stream?water:desert?soil:height>2570?granite:grass;
   const sun=1-.29*canopy-.33*ambient;
   warm+=sun*(light[0]+(snow[0]-light[0])*snowCover);
   green+=sun*(light[1]+(snow[1]-light[1])*snowCover);
   blue+=sun*(light[2]+(snow[2]-light[2])*snowCover);
   cover+=canopy;
   shade+=ambient;
  }
 }
 let sun=1;
 if(hill&&v){
  const i=256+(x-v[0])/8,j=256+(z-v[1])/8;
  if(i>0&&i<511&&j>0&&j<511)sun=channel(hill,v[2],i,j,3);
 }
 const overhead=clamp(sky/16*(1-.46*cover/32),.19,1);
 const multiplier=(.6+.4*sun)/32;
 out[296]=warm*multiplier;out[297]=green*multiplier;out[298]=blue*multiplier;
 out[299]=overhead;
 out[300]=clamp(1-.5*shade/32-.14*(1-overhead),.56,1);
 out[301]=.32+.68*sun;
 if(bore>0)for(let i=0;i<6;i++)out[296+i]+=(lining[i]-out[296+i])*bore;
 out[302]=weight;out[303]=bore;
}
