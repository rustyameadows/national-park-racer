// Cottonwood group camp. Coordinates are metres on the terrain grid.
// P6 through P15, measured in that order. Only three carry a verified
// number. Preserve the opening between their piers and the seats.
const rad=Math.PI/180;
export const canopies=[
 [33266.86,29792.9,24.25,9.35,7.63,929.54,931.8,1],
 [33265.99,29767.91,53.75,7.74,5.71,930.63,932.88],
 [33289.66,29769.21,30.25,7.58,5.82,930.9,933.22,2],
 [33270.37,29745.83,18.25,7.49,5.78,931.66,933.94],
 [33282.36,29718.4,53.25,7.6,5.79,933.05,935.34,3],
 [33300.53,29714.35,21.5,12.89,7.64,933.51,935.86],
 [33297.23,29695.06,30.25,7.43,5.86,934.27,936.57],
 [33278.45,29689.89,-74.75,7.67,5.68,934.17,936.49],
 [33311.82,29680.84,33.25,7.6,5.82,935.31,937.65],
 [33286.28,29664.04,36.5,7.67,5.87,935.44,937.7]
].map(([x,z,angle,w,d,level,top,group=0])=>{
 const theta=angle*rad,c=Math.cos(theta),s=Math.sin(theta);
 const roof=top-level,sx=w/(w>10?13:w>8?9.5:7.6),sz=d/(w>8?7.7:5.9),sy=roof/2.376;
 const span=w*.5-.91*sx,side=d*.5-.987*sz;
 return {x,z,w,d,level,roof,group,angle,theta,c,s,span,side,sx,sz,sy};
});
// The long table edges are across the shorter shelters. The large
// southern ramada has a pair of tables parallel to its long eave.
const seats=[
 [],
 [[33264.7,29792.98,114.25],[33265.9,29790.66,24.25],[33269.1,29792.24,24.25]],
 [[33290.97,29769.91,120.25],[33288.61,29768.51,120.25]],
 [[33283.12,29719.37,143.25],[33281.59,29717.37,143.25]]
];
const wires=[
 [33278.98,29796.77],
 [33279.63,29793.74],
 [33283.85,29794.2],
 [33281.07,29790.72],
 [33284.68,29793.11],
 [33282.97,29792.17],
 [33285.62,29794.73],
 [33294.58,29774.09],
 [33295.79,29773.38],
 [33295.31,29772.18],
 [33288.24,29718.59],
 [33289.69,29721.73]
];

// Concrete paths C1 and C2 lead to opposite ends of the comfort station.
// S1 starts at the reservation sign and stays sand all the way to P6.
export const footpaths=[
 [33285.07,29718.51,33286.8,29719.8,33288.95,29723.12,33289.88,29724.96,33291.65,29728.46,33293.47,29731.7,33295.66,29735.75,33297.12,29738.14,33298.27,29740.5,33299.74,29743.45,33300.28,29745.6,33300.61,29747.6],
 [33288.44,29768.41,33287.26,29766.89,33286.36,29764.66,33285.92,29762.88,33285.86,29761.3,33286.18,29759.39,33287.12,29758.13,33288.53,29757.05,33289.95,29756.62,33291.49,29756.36,33293.88,29757.05],
 [33290.8,29811.48,33287.22,29809.37,33285.02,29807.58,33281.36,29805.48,33278.86,29803.5,33276.72,29800.81,33274.83,29798.68,33272.47,29796.5,33270.39,29795.01]
];
export function groupClear(reserve){
 for(const [x,z] of wires)reserve(x,z,.48);
 for(const p of footpaths){
  for(let i=2;i<p.length;i+=2){
   const x=p[i-2],z=p[i-1],dx=p[i]-x,dz=p[i+1]-z;
   const n=Math.ceil(Math.hypot(dx,dz)/1.64);
   for(let j=0;j<=n;j++)reserve(x+dx*j/n,z+dz*j/n,1.28);
  }
 }
 for(const {x,z,w,d} of canopies)reserve(x,z,Math.hypot(w,d)*.5+.176);
}
export function groupGrades(grade){
 for(const {x,z,w,d,level} of canopies)grade(x,z,Math.hypot(w-.54,d-.48)*.5+.45,level);
 grade(33268.31,29772.17,1.27,930.36);
 grade(33294.17,29764.64,1.31);
 grade(33286.04,29713.97,1.31);
 grade(33264.49,29785.26,1.39,929.77);
 grade(33285.42,29809.06,.97,929.06);
}
export function ramadas({near,base,put,peg,stain,table}){
 for(const q of canopies){
  const {x,z,sx,sy,sz,w,angle,theta,c,s,span,side,group,roof}=q;
  if(!near(x,z,373))continue;
  const y=base(x,z);
  const model=w>10?'pitchLong':w>8?'pitchWide':'pitchShade';
  put(model,x,y,z,sx,sy,sz,theta,1);
  for(const a of w>10?[-span,0,span]:[-span,span])for(const b of [-side,side]){
   const u=x+a*c-b*s,v=z+a*s+b*c;
   peg(u,v,.074,y+roof-.127,false);
   stain(u,v,.82,.635,0);
   if(group&&a>0&&b<0){
    put('pitchRamada'+group,u+.072*c,y+1.9,v+.072*s,1,1,1,theta-Math.PI*.5,1);
   }
  }
  const support=y+.072*sy;
  if(group){
   for(const [u,v,yaw] of seats[group])table(u,v,yaw,support);
  }else{
   for(const a of w>10?[-3.85,-.135,3.57]:[-span*.594,span*.594]){
    table(x+a*c,z+a*s,angle+90,support);
   }
  }
  stain(x,z,w*.542,.37,0);
 }
 for(const [x,z] of wires)if(near(x,z,178)){
  put('pitchWire',x,base(x,z),z,1,1,1,x*.93+z*.18,1);
  stain(x,z,.426,.513,0);
 }
 if(near(33264,29785,185)){
  const y=base(33264.16,29785.2);
  put('pitchPebbles',33264.47,y+.004,29785.35,1,1,1,23*rad,1);
  put('pitchHatch',33264.92,y+.006,29785.3,1,1,1,23*rad,1);
 }
}
