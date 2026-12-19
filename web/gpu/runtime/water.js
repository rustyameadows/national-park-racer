// A survey polygon is expensive only when it crosses the driver's local
// patch. A row scan preserves tiny islands, shore inlets and separate lakes.
// We work in UTM metres and never warp lake data to match the camera.
import {lines} from './land.js';
const R=256,W=R*2+1,B=38;
export class Banks{
 constructor(stream){
  this.polys=[];
  let poly;
  for(const ring of lines(stream)){
   if(ring.kind===0){poly=[ring];this.polys.push(poly)}
   else if(poly)poly.push(ring);
  }
 }
 draw(cx,cz){
  let raster=null;
  const water=[];
  const x0=cx-R,z0=cz-R;
  for(const poly of this.polys){
   const head=poly[0];
   if(head.east<x0-B||head.west>x0+R*2+B||head.south<z0-B||head.north>z0+R*2+B)continue;
   if(!raster)raster=new Uint8Array(W*W);
   const strips=new Map();
   for(const {xy,west,north,south} of poly){
    if(west>x0+R*2+B||south<z0-B||north>z0+R*2+B)continue;
    for(let i=2;i<xy.length;i+=2){
     const x=xy[i-2]-x0,z=xy[i-1]-z0;
     const x1=xy[i]-x0,z1=xy[i+1]-z0;
     if(z===z1)continue;
     const direction=(x1-x)/(z1-z);
     const a=Math.max(-B,Math.ceil(Math.min(z,z1)));
     const b=Math.min(W+B,Math.ceil(Math.max(z,z1)));
     for(let k=a;k<b;k++){
      if(!strips.has(k))strips.set(k,[]);
      strips.get(k).push(x+direction*(k-z));
     }
    }
   }
   for(const [z,intersections] of strips){
    intersections.sort((a,b)=>a-b);
    for(let i=0;i+1<intersections.length;i+=2){
     const left=Math.ceil(intersections[i]),right=Math.ceil(intersections[i+1]);
     if(left>=W+B||right< -B)continue;
     // Near a surveyed bank the coarser classification can put water on
     // land, even across a road. Give both sides of that bank to NHD.
     // Write every wet span last to preserve islands and overlapping lakes.
     if(z%4===0){
      const lo=Math.max(0,left-B),hi=Math.min(W,right+B);
      for(let k=Math.max(0,z-B);k<=Math.min(W-1,z+B);k++)
       raster.fill(1,W*k+lo,W*k+hi);
     }
     if(z>=0&&z<W&&left<W&&right>0&&left<right)
      water.push(z*W+Math.max(0,left),z*W+Math.min(W,right));
    }
   }
  }
  for(let i=0;i<water.length;i+=2)raster.fill(2,water[i],water[i+1]);
  return raster;
 }
}
export const waterCell=(grid,dx,dz)=>grid[(dz+R)*W+dx+R];
