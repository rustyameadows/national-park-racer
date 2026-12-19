// Wawona Road. UTM metres east and south of the valley datum. Keep two
// surfaces here. The ridge is continuous above a descending five percent bore.
// See HAER CA-105 sheet 2 and the two 1 m elevation profiles in sources.md.
import {smooth,clamp} from './land.js';
export const length=Math.hypot(1285.1,89.1);
const c=1285.1/length,s=89.1/length,yaw=Math.atan2(s,c);
export const inArea=(x,z)=>z>2935&&z<3190&&x> -9110&&x< -7560;
export const along=(x,z)=>c*(x+8992.4)+s*(z-3002);
export const across=(x,z)=>c*(z-3002)-s*(x+8992.4);
const reach=t=>Math.min(t,length-t);
const floor=(t,v)=>201.53-t*.05+.00694*v;
export const invert=(t,v)=>[c*t-s*v-8992.4,s*t+c*v+3002];
export const covered=e=>e.kind===6&&Math.abs(e.x+8992.4)<.12&&Math.abs(e.z-3002)<.12&&Math.abs(e.dx-1285.1)<.12;
// The north apron between the viewing wall and the road, and the narrower
// pull-in by the south trailhead. Positive number means outside.
export function terrace(x,z){
 const dx=x+7707.3,dz=z-3091.1;
 if(dx< -10||dx>137||dz< -60||dz>85)return 50;
 return Math.min(Math.max(5-dx,-35-dz+.215*(dx-5),.83*(dx-64)-.555*(dz+23),dz-3-.00195*dx*dx),
  Math.max(.68*(dx-100)+.73*(dz-53),.68*(79-dx)+.73*(20-dz),.68*(79-dx)+.73*(dz-20)-15,.68*(dx-79)+.73*(20-dz)-3));
}
const shelf=(x,z)=>137.12-(x+7707.3)*.05+.00694*(z-3091.1);
export function cut(x,z,h){
 const t=along(x,z),v=across(x,z),d=reach(t);
 const a=Math.abs(v),bed=floor(t,v);
 if(d<0&&t>length*.5){
  const offset=terrace(x,z);
  h+=(shelf(x,z)-h)*(1-smooth(.8,9.7,offset));
 }
 if(d< -48||a>18)return h;
 // Lock the portal road and key the edges into native rock. A surface
 // cut in the material reveals the independent road deck below.
 const weight=smooth(-48,-18,d)*(1-smooth(5.6,15.5,a));
 const top=Math.max(10.4,Math.min(13.,h-bed))+Math.sin(v*1.17)*.44;
 const fit=bed+top*smooth(.63,3.84,d);
 const dome=Math.max(bed+8.32,h);
 return h+weight*(fit+(dome-fit)*smooth(3.84,14,d)-h);
}
export function cleared(x,z,r){
 const t=along(x,z),d=reach(t),v=Math.abs(across(x,z));
 if(d> -55&&d<8.4&&v<7.3+r)return true;
 if(t>length-3&&terrace(x,z)<.81+r)return true;
 // The cone from the retaining wall toward El Capitan and the hanging
 // valley is kept clear of large trees. Low plants still grow beneath it.
 return r>.85&&x> -7680&&x< -7490&&z>3026-.51*(x+7667)&&z<3090+.26*(x+7667);
}
// Approach from either portal, or go over the mountain and stay on top.
// Horizontal overlap alone never teleports a driver between the two levels.
export function below(x,z,was=false,landing=false){
 if(!inArea(x,z))return false;
 const t=along(x,z),v=across(x,z),d=reach(t);
 return d>=-9&&Math.abs(v)<(was?5.74:4.28)&&(d<=.5||was||landing&&Math.abs(v)<3.7);
}
export function onDeck(x,z){
 const t=along(x,z),v=across(x,z);
 return reach(t)>=-2.5&&Math.abs(v)<6.1?floor(t,v):null;
}
export function lining(x,z,height){
 const t=along(x,z),v=across(x,z);
 if(reach(t)< -.95)return -1000;
 const a=Math.abs(v+.29);
 const roof=1.5+Math.sqrt(Math.max(.0,4.21**2-a*a));
 return a>=4.06||height>=floor(t,v)+roof-.24?1000:-1000;
}
export function shoulder(region,x,z,r){
 const t=along(x,z),v=across(x,z);
 let adjust=0;
 if(reach(t)> -2.8)adjust=(clamp(v,-3.83+r*.94,3.74-r)-v)*smooth(-2.8,-1.15,reach(t));
 region.clipZ=z+c*adjust;
 return x-s*adjust;
}
const rim=[[-7701,3057],[-7699,3056.3],[-7691,3058],[-7680,3060.3],[-7667,3063.1],
 [-7655,3065.8],[-7645,3068.2],[-7642.8,3070.4],[-7639,3076],[-7635,3082.1],
 [-7630.1,3089.3],[-7626.2,3095.2],[-7624.8,3099.2]];
export function passage(cx,cz,put,colliders,stain){
 if(cx> -6820||cx< -9910||Math.abs(cz-3047)>920)return;
 const place=(name,t,v,dy=0)=>{
  const [x,z]=invert(t,v);
  put(name,x,floor(t,v)+dy,z,1,1,1,yaw,1);
 };
 // Full length carried as instances. That pin of daylight at the exit
 // must be visible even in the longest sightline from the other portal.
 for(let i=0;i<70;i++){
  const t=(i+.5)*length/70;
  const vent=i===17||i===35||i===52;
  const formed=i<10||i>=34&&i<=36;
  const name=formed?'boreConcrete':'boreStone'+(i%4);
  place(vent?(formed?'boreFans':'boreVent'):name,t,0);
  if(i<2||i>67)for(const dt of [-6.135,6.135])place('boreLamp',t+dt,0);
 }
 place('boreWest',0,0);place('boreEast',length,0);
 // Two pines above the west portal in HAER CA-105-1. Roots sit on the
 // headwall. Their crowns stay clear of the cliff behind the approach.
 put('pine4',-8991.57,209.51,2999.43,.64,.684,.766,2.89,.756);
 put('pine1',-8991.78,209.48,3002.04,.671,.782,.687,1.12,.767);
 if(Math.abs(cx+7660)<540&&Math.abs(cz-3077)<540){
  for(let i=1;i<rim.length;i++){
   const [ax,az]=rim[i-1],[bx,bz]=rim[i],dx=bx-ax,dz=bz-az;
   const len=Math.hypot(dx,dz),n=Math.ceil(len/2.62);
   const heading=Math.atan2(dz,dx);
   for(let j=0;j<n;j++){
    const t=(j+.5)/n,x=ax+t*dx,z=az+t*dz,y=shelf(x,z);
    put('lookout'+(i+j)%3,x,y,z,len/n+.018,1,1,heading,.97+.05*Math.sin(x));
    if(Math.abs(cx-x)>152||Math.abs(cz-z)>152)continue;
    for(let k=-2;k<=2;k++){
     const w=x+k*.2*dx/n,q=z+k*.2*dz/n;
     colliders.push(w,q,.368,y+.91,0);stain(w,q,.71,.213,0);
    }
   }
  }
 }
}
