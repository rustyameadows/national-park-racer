// Tioga Pass. Park metres on the USGS NAIP mosaic (WGS84 11N).
// The national road line stops at the south parking area. Continue through
// the booth and far enough outside the boundary to avoid a visible cut.
export function tioga(meta,roads){
 const xy=new Float64Array([
  29824.8,-17548.9,29826.4,-17558,29827.71,-17569,29828.94,-17581,
  29829.92,-17594.5,29830.36,-17602,29830.54,-17617,29830.38,-17637,
  29830.1,-17662,29829.6,-17689,29829.4,-17718,29825.4,-17751,
  29826.92,-17771,29832.83,-17800
 ]);
 roads.push({xy,kind:6,name:meta.names.indexOf('Tioga Road'),west:29824,east:29833,north:-17800,south:-17548});
}
// The east bay, two fee lanes, the west pullout and its grass island. Store
// polygons as half-metre row intersections so all pages paint identical edges.
const bays=[
 [29823,-17615,29838,-17615,29839,-17605,29847,-17604,29848,-17594,
  29834,-17586,29832,-17576,29831,-17567,29823,-17569,29823,-17587],
 [29824,-17562,29797,-17548,29793,-17536,29794,-17517,29809,-17500,
  29815,-17496,29818,-17512,29809,-17515,29808,-17522,29812,-17541,
  29822,-17545,29826,-17548]
];
const rows=[];
for(const ring of bays){
 for(let z=-17616;z<-17493;z+=.5){
  const cuts=[];
  for(let j=ring.length-2,i=0;i<ring.length;j=i,i+=2){
   const z0=ring[i+1],z1=ring[j+1];
   if((z0>z)===(z1>z))continue;
   cuts.push(ring[i]+(z-z0)*(ring[j]-ring[i])/(z1-z0));
  }
  cuts.sort((a,b)=>a-b);
  for(let i=0;i<cuts.length;i+=2)rows.push([z,Math.ceil(cuts[i]*2),Math.floor(cuts[i+1]*2)]);
 }
}
export function junction(cx,cz,map){
 if(Math.abs(cx-29825)>295||Math.abs(cz+17560)>328)return;
 for(const [z,x0,x1] of rows){
  const j=(z-cz)*2+512;
  if(j<0||j>=1024)continue;
  for(let x=x0;x<=x1;x++){
   const i=x-2*cx+512;
   if(i<0||i>=1024)continue;
   const k=(j*1024+i)*4;
   if(z>-17566&&(map[k+1]&7)===6&&Math.abs(32*(map[k]-128)+(map[k+1]>>3))<3.72*384)continue;
   map[k]=128;map[k+1]=3;
  }
 }
}
export function stationClear(x,z,r){
 if(x<29782||x>29854||z< -17621||z> -17487)return false;
 if(Math.abs(x-29816.71)<6.9+r&&Math.abs(z+17598)<6.5+r)return true;
 if(Math.abs(x-29830)<7.9+r&&Math.abs(z+17595)<20.5+r)return true;
 return false;
}
export function atPass(cx,cz,put,colliders,stain,base){
 if(Math.abs(cx-29822)>418||Math.abs(cz+17598)>418)return;
 function fix(name,x,z,yaw,w,d,h){
  const y=base(x,z)-.026;
  const c=Math.cos(yaw),s=Math.sin(yaw);
  put(name,x,y,z,1,1,1,yaw,1);
  for(let i=-1;i<=1;i++)for(let j=-3;j<=3;j++){
   const u=(w-.6)*i,v=(d-.6)*j/3,r=name==='passBooth'?.73:1.86;
   colliders.push(x+u*c-v*s,z+u*s+v*c,r,y+h,0);
  }
  stain(x,z,d*1.65,.89,0);
  stain(x+h*.66,z-h*.16,d*1.28,.72,1);
 }
 fix('passBooth',29830.05,-17596.6,.061,.98,3.33,3.13);
 fix('passCabin',29816.71,-17598.11,-.076,3.28,3.25,4.79);
}
