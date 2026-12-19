// Hurricane Ridge to Hurricane Hill. The public path normally belongs to
// walkers. The game follows its switchbacks and marked summit spur by kart.
import {follow} from './waypoints.js';

export function ridgeDrive(park,stop){
 const path=[{x:stop.x,z:stop.z}];
 for(const [kind,x,z] of [
  [6,32855.4,-11526.5],[5,32425.5,-11520.2],[5,31484.5,-11835.7],
  [5,31401.1,-11805.5],[5,31307.9,-11844.4],[6,31292.4,-11883.4],
  [5,31114.5,-12242.4],[5,31116.4,-12299.7]
 ])follow(park,path,kind,x,z);
 // Short connection at the NW corner of the parking loop.
 path.push({x:31115.7,z:-12303.3});
 for(const [x,z] of [[30755.2,-12826.7],[30164.9,-13744.7],[30354.5,-13783.4],
  [30373,-13800.9],[30287.7,-13839.4]])follow(park,path,1,x,z);
 return path;
}

// Inward edge of two cuts above the three reversals. The NPS photographs
// constrain the materials and proportions. Runs and terminations below
// are fitted to the grade of the game trail. Each length has its own rake.
const cuts=[
 [30058.73,-13523.35,1668.38,30046.12,-13550.84,1673.91,1],
 [30046.12,-13550.84,1673.91,30042.97,-13557.71,1675.29,1],
 [30053.44,-13575.17,1681.05,30067.19,-13568.9,1684.02,-1],
 [30067.19,-13568.9,1684.02,30074.4,-13566.69,1685.51,-1],
 [30074.4,-13566.69,1685.51,30089.25,-13563.84,1688.48,-1],
 [30089.25,-13563.84,1688.48,30096.76,-13563.07,1689.97,-1],
 [30096.76,-13563.07,1689.97,30104.31,-13562.64,1691.46,-1]
].map(([x,z,h,u,v,k,side])=>{
 const a=u-x,b=v-z,n=Math.hypot(a,b),tx=a/n,tz=b/n;
 const dx=-side*tz,dz=side*tx;
 return {x,z,h,tx,tz,dx,dz,n,rise:(k-h)/n,angle:Math.atan2(tz,tx)};
});
const seat=[30752.37,-12829.85,.265];
function inCuts(x,z){
 return x>30036&&x<30112&&z> -13585&&z< -13513;
}
export function ledge(x,z,h){
 if(!inCuts(x,z))return h;
 // Fit only the uphill bank against the hidden back of the masonry.
 // Stop short of the paved strip even on the tightest bend.
 for(const c of cuts){
  const u=x-c.x,v=z-c.z;
  const along=u*c.tx+v*c.tz,across=u*c.dx+v*c.dz;
  if(along< -2.56||along>c.n+2.56||across<2.14||across>4.68)continue;
  const t=Math.min(1,(across-2.14)/.65,(4.68-across)/1.64,
   (along+2.56)/2.56,(c.n+2.56-along)/2.56);
  const bed=c.h+c.rise*along+.636;
  h+=Math.max(0,bed-h)*t*t*(3-2*t);
 }
 return h;
}
export function ridgeClear(x,z,r){
 if(Math.abs(x-seat[0])<2+r&&Math.abs(z-seat[1])<1+r)return true;
 if(!inCuts(x,z))return false;
 for(const c of cuts){
  const u=x-c.x,v=z-c.z,t=u*c.tx+v*c.tz;
  if(t> -r-.54&&t<c.n+r+.54&&Math.abs(u*c.dx+v*c.dz-2.274)<r+.478)return true;
 }
 return false;
}
export function stair(cx,cz,put,colliders,stain,base,datum){
 function peg(x,z,r,h){
  if(Math.abs(x-cx)<151&&Math.abs(z-cz)<151)colliders.push(x,z,r,h,1);
  stain(x,z,r*1.9,.54,0);
 }
 const [x,z,angle]=seat;
 if(Math.hypot(x-cx,z-cz)<213){
  const y=base(x,z);
  put('ridgeBench',x,y,z,1,1,1,angle,1);
  for(let j=-1;j<=1;j++)peg(x+.601*j*Math.cos(angle),z+.601*j*Math.sin(angle),.302,y+.513);
 }
 if(Math.abs(cx-30072)>334||Math.abs(cz+13557)>334)return;
 let id=0;
 for(const c of cuts){
  const count=Math.ceil(c.n/2.23),step=c.n/count;
  for(let j=0;j<count;j++){
   const t=(j+.5)*step;
   const x=c.x+c.tx*t+c.dx*2.274,z=c.z+c.tz*t+c.dz*2.274,y=c.h+c.rise*t-datum;
   put('ridgeCourse'+(id++%3),x,y,z,step/2,1,1,c.angle,.978);
   for(let k=-1;k<2;k++){
    const q=k*step/3;
    peg(x+c.tx*q,z+c.tz*q,.398,y+.751+c.rise*q);
   }
  }
 }
}
