// Local coordinates on a small building, +X to driver's right, +Z back
// toward the road. Always set the base from the current streamed surface.
import {tools} from './forecourt.js';

function plot(x,z,azimuth){
 const yaw=azimuth*Math.PI/180,c=Math.cos(yaw),s=Math.sin(yaw);
 return {x,z,yaw,c,s,at:(u,v)=>[x+c*u+s*v,z+s*u-c*v]};
}
export const ranch=plot(2082,3345,-11);

export function objectsClear(x,z,r){
 if(Math.abs(x-787)<15+r&&Math.abs(z+146)<9+r)return true;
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

// Single shallow roof. Two solar and information fixtures stand away
// from the entrance. Their exact offsets are estimated from the photos.
function camp(cx,cz,put,colliders,stain,base){
 for(const [name,x,z,yaw] of [['stationVault',785.76,-144.23,27.15],
    ['stationPhone',787.49,-147.47,146],['stationNotices',790.12,-149.52,98],
    ['stationRock',793.83,-146.42,117]]){
  const q=plot(x,z,yaw);
  const {place,peg,limit}=tools(q,cx,cz,put,colliders,stain,base);
  const y=place(name,0,0);
  if(name==='stationVault'){
   limit(0,.318,4.603,2.642,y+2.74);
   for(const side of [-1,1])limit(2.242*side,-1.35,.127,.737,y+2.274);
  }else if(name==='stationPhone')peg(0,0,.121,y+2.91);
  else limit(0,0,name==='stationRock'?1.51:1.803,.171,y+2.12);
 }
 // Mature crowns at the edge of the apron and on the two islands.
 // Feet are offset from the highest return by the reach of the limb.
 for(const [k,x,z,h,turn] of [[1,714.62,-89.8,1.57,1.74],[1,769.21,-146.41,1.49,.57],
    [3,756,-161.4,1.41,-.03],[2,806.6,-100.14,1.41,.98],[0,817.45,-96.59,1.63,3.613],
    [1,840.41,-99.7,1.33,2.312],[0,690.2,-122.8,1.58,4.64],[2,722.11,-78.8,1.41,2.44],
    [3,833.07,-120.65,1.11,-1.67],[0,806.74,-145.3,1.242,-.021],[2,795.6,-158.05,1.07,.55],
    [1,753.01,-157.4,.998,-.1],[0,701.75,-121.82,1.054,2.712],[3,836.65,-119.1,.888,4.17],
    [2,717.31,-83.62,1.245,-1.481],[4,693.35,-138.75,1.33,.768]]){
  const y=base(x,z);
  put('joshua'+k,x,y-.074*h,z,h,h,h,turn,1,.178*h,4.55*h);
  stain(x,z,2.34*h,.67,0);
  stain(x+2.64*h,z-.713*h,2.237*h,.262,1);
 }
 const {plant,stone}=tools(plot(0,0,0),cx,cz,put,colliders,stain,base);
 for(const [name,x,z,k] of [
  ['juniper',790.69,141.14,1.448],['sage',794.94,142.36,1.545],['claw',793.28,142.66,1.26],
  ['broom',786.81,150.39,1.17],['broom',794.28,149.76,1.148],['sage',794.45,151.02,1.4],
  ['sage',777.33,154.36,1.714],['yucca',779.83,143.66,1.27],['claw',778.21,142.21,1.13],
  ['juniper',781.81,156.83,1.25],['sage',781.77,155.33,1.11],['straw',779.62,142.22,1.14],
  ['bloom',778.61,141.03,.921],['broom',780.01,141.36,.847],['broom',772.33,139.76,.892],
  ['sage',809.55,104.83,1.34],['sage',808.03,103.2,1.12],['yucca',810.5,104.37,.914],
  ['broom',816.7,93.28,.689],['bloom',818.14,94.41,.626],['yucca',816.7,99.44,1.19],
  ['sage',820.71,97.27,1.12],['broom',822.11,100.14,1.22],['claw',812.21,101.5,1.185],
  ['broom',765.16,118.85,1.198],['sage',768.26,120.3,1.58],['bloom',764.29,118.14,.98],
  ['claw',771.32,110.66,1.53],['broom',771.96,111.25,1.37],['broom',782.08,119.38,1.38],
  ['sage',783.35,117.08,1.52],['yucca',784.08,118.46,1.21],['straw',786.19,117.73,1.28],
  ['broom',799.83,78.31,1.47],['broom',793.26,77.31,1.35],['claw',794.12,78.07,1.35],
  ['broom',798.89,77.69,1.58],['claw',797.84,76.43,1.12],['sage',780.2,82.6,1.51],
  ['yucca',780.64,83.44,1.04],['broom',767.62,85.34,1.57],['broom',766.7,85.23,1.26]
 ])plant(name,x,z,k,x*.173);
 for(const [x,z,w,k] of [[780.63,141.35,.98,2],[794.73,148.79,.717,7],[792.25,147.52,.545,4],
   [784.42,117.45,.63,9],[814.93,94.79,1.33,8],[777.14,140.45,1.15,6],[765.51,116.52,.38,11],
   [775.12,139.54,.73,3],[815.91,95.08,.68,1],[772.9,140.11,1.15,9],[770.21,140.23,.884,3]]){
  stone(x,z,w,.55*w,.764*w,x,k,.053);
 }
}

export function landmarks(cx,cz,put,colliders,stain,base){
 if(cx===768&&cz===-64)camp(cx,cz,put,colliders,stain,base);
 if(Math.abs(cx-ranch.x)<492&&Math.abs(cz-ranch.z)<492)
  adobe(ranch,tools(ranch,cx,cz,put,colliders,stain,base),stain);
}
