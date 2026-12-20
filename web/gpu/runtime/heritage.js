// Local coordinates on a small building, +X to driver's right, +Z back
// toward the road. Always set the base from the current streamed surface.
import {tools} from './forecourt.js';

function plot(x,z,azimuth){
 const yaw=azimuth*Math.PI/180,c=Math.cos(yaw),s=Math.sin(yaw);
 return {x,z,yaw,c,s,at:(u,v)=>[x+c*u+s*v,z+s*u-c*v]};
}
export const ranch=plot(2082,3345,-11);

export function objectsClear(x,z,r){
 if(Math.abs(x-2082)<10+r&&Math.abs(z-3345)<6.6+r)return true;
 return false;
}

function adobe(q,{place,limit,plant,stone},stain){
 const y=place('horseRanch',0,0,-.013);
 const snag=place('horseSnag',.98,-4.51,-.055);
 limit(.98,-4.51,.27,.263,snag+2.59);
 // The short west entrance is just over a metre wide. Preserve the
 // wider east opening. There is no wall through the middle of the court.
 for(const [u0,u1,z,h=3] of [
  [-6.03,-4.91,2.49],[-3.69,-.24,2.49],[-.24,1.41,2.49,.887],[1.41,4.16,2.49],[6.88,7.55,2.49],
  [-6.24,-3.826,-1.876],[-1.687,.532,-1.876,.89],[.835,4.665,-1.876],[4.665,5.58,-1.876,.793],[5.58,7.43,-1.876]
 ]){
  limit((u0+u1)*.5,-z,u1-u0,.685,y+h);
  for(let u=u0;u<u1;u+=.83)stain(...q.at(u,-z),1.21,.621,0);
 }
 limit(-6.095,.91,.696,2.636,y+2.958);
 limit(-6.095,-.72,.696,.621,y+1.035);
 limit(-6.095,-2.324,.696,2.592,y+3.059);
 limit(7.244,-.351,.712,4.65,y+3.05);
 // A recess above the south sill. It is not full height.
 const window=q.at(.602,-2.49);
 stain(...window,.916,.354,2);
 for(const [u,v,k] of [[-6.142,-3.612,.73],[-5.612,-3.74,.51],[7.55,-3.17,.36],
   [3.98,-3.91,.67],[4.88,-3.5,.39],[-7.52,.427,.547],[.49,-4.65,.26],
   [-1.69,3.13,.32],[5.4,3.97,.53]])stone(u,v,k,k*.39,k*.64,-v,6,.01);
 for(const [name,u,v,k] of [['claw',6.69,-3.94,1.14],['sage',7.43,-4.24,.86],
  ['broom',7.82,-3.65,1.066],['straw',5.52,-3.762,.85],['broom',-7.44,-2.971,.74],
  ['sage',-8.36,-.3,.94],['claw',-7.616,3.281,.873],['bloom',-7.352,2.844,.55],
  ['straw',-.531,-4.267,.49],['straw',3.966,-3.474,.56],['sage',1.667,4.417,.663],
  ['broom',3.21,5.66,1.124],['cholla4',9.937,6.423,.76]])plant(name,u,v,k,u);
}

export function landmarks(cx,cz,put,colliders,stain,base){
 if(Math.abs(cx-ranch.x)<492&&Math.abs(cz-ranch.z)<492)
  adobe(ranch,tools(ranch,cx,cz,put,colliders,stain,base),stain);
}
