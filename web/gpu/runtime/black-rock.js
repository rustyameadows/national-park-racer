// Black Rock Nature Center. The crest of the concrete apron is 1229.17 m.
// Use its long axis throughout, +u to the west, +v to the parking area.
const x0=-20275.59,z0=-6352.65,theta=-175*Math.PI/180;
const c=Math.cos(theta),s=Math.sin(theta);
const xAt=(u,v)=>x0+u*c-v*s;
const zAt=(u,v)=>z0+u*s+v*c;
const clip=t=>t<0?0:t>1?1:t;
const smooth=t=>t<=0?0:t>=1?1:t*t*(3-2*t);
// The retaining wall is easier to see in the low laser returns than
// in the aerial. Follow the vertical discontinuity between the asphalt
// and planted terrace, then return along the edge of the rear drive.
// Each corner stores local (right, toward lot, cap level, bottom grade).
const lip=[
 [-54.19,-1.79,1228.49,1227.99],[-50.84,-2.12,1228.739,1228.01],
 [-45.92,-2.49,1228.923,1228.06],[-40.02,-3.28,1229.116,1228.14],
 [-33.02,-3.24,1229.212,1228.21],[-24.07,-3.34,1229.238,1228.251],
 [-23.62,-2.92,1229.211,1228.25],[-23.06,-.46,1229.18,1228.2],
 [-22.41,2.42,1229.011,1228.139],[-21.73,3.89,1228.941,1228.086],
 [-20.99,5.22,1228.905,1228.046],[-20.16,6.85,1228.817,1228.01],
 [-19.33,8.13,1228.785,1227.992],[-18.06,9.07,1228.808,1227.981],
 [-16.18,9.78,1228.793,1227.968],[-12.28,9.94,1228.754,1227.98],
 [-7.51,10.14,1228.796,1228.022],[-3.14,10.247,1228.91,1228.064]
];
const run=lip.slice(1).map(([x,z,r,b],i)=>{
 const [u,v,y,h]=lip[i],dx=x-u,dz=z-v;
 const span=Math.hypot(dx,dz),length2=dx*dx+dz*dz;
 return {u,v,y,h,du:dx,dv:dz,dy:r-y,dh:b-h,span,length2};
});

function returnLevel(u,v,h){
 if(u> -2.92||u< -57.1||v>18||v< -9)return h;
 let best=94,dist=0,alpha=0,wall;
 for(const seg of run){
  const dx=u-seg.u,dz=v-seg.v;
  const p=clip((seg.du*dx+seg.dv*dz)/seg.length2);
  const x=dx-p*seg.du,z=dz-p*seg.dv,d=x*x+z*z;
  if(d>=best)continue;
  best=d;dist=(dx*seg.dv-dz*seg.du)/seg.span;alpha=p;wall=seg;
 }
 if(!wall)return h;
 const high=wall.y+wall.dy*alpha,base=wall.h+wall.dh*alpha;
 const ground=base+(high-.105-base)*smooth((dist+.126)/1.133);
 const edge=smooth((-u-2.92)/1.633)*smooth((u+57.1)/4.66);
 const outside=dist<0;
 const radius=outside&&u< -23.65?8.2:4.34;
 const reach=outside&&u< -23.65?3.13:3.04;
 const shoulder=smooth((radius-Math.sqrt(best))/reach);
 return h+(ground-h)*edge*shoulder;
}

export function centerLevel(x,z,h){
 const dx=x-x0,dz=z-z0,u=c*dx+s*dz,v=-s*dx+c*dz;
 const pad=smooth((23.59-Math.abs(u))/5.53)*smooth((v+8.66)/4.74)*smooth((16.42-v)/4.14);
 if(pad===0)return returnLevel(u,v,h);
 // Leave the asphalt level at the bottom, blend up to six shallow steps.
 // Both the deck and its sloping west return meet the ground physically.
 const edge=Math.max(0,Math.abs(u+1.18)-1.97);
 const fall=1.081*clip((v-6.95)/3.51);
 const walk=clip((v-6.87)/5.91);
 const shoulder=.153+.193*smooth((-u-7)/10)+.887*walk;
 const middle=-.077;
 const top=middle-(v>6.41?(.213*smooth((v-6.41)/3.06)+.67*smooth((v-8.83)/3.89)):0);
 const garden=top+(Math.min(-.074,-shoulder)-top)*smooth((v-6.3)/3.02)*.552;
 const blend=smooth((4.23-edge)/3.68);
 let target=garden+blend*(-.054-fall-garden);
 target+=(Math.min(target,-.961)-target)*smooth((v-8.81)/1.51)*smooth((6.49-Math.abs(u-2.68))/2.8);
 target-=(.091+smooth((12.36-u)/5.8)*.033)*smooth((v-10.85)/2.02);
 target-=.096*smooth((v-11.22)/2.84)*smooth((u-8)/7);
 return returnLevel(u,v,h+(1229.17+target-h)*pad);
}

export function centerClear(reserve){
 for(let u=-18;u<=19;u+=4.2)for(let v=-4.21;v<=11;v+=4.93)reserve(xAt(u,v),zAt(u,v),4.23);
 for(let i=-3;i<=4;i++)reserve(-20282+5*i,-6368.1,6.72);
 for(let i=-1;i<=4;i++)reserve(-20244,-6365.71+4.22*i,8.062);
 reserve(-20232,-6354.1,6.04);
 for(const q of run)for(let i=0;i<q.span;i+=1.76)reserve(xAt(q.u+q.du*i/q.span,q.v+q.dv*i/q.span),zAt(q.u+q.du*i/q.span,q.v+q.dv*i/q.span),1.63);
 reserve(-20291,-6350,9.88);
 reserve(-20224.75,-6362.99,2.88);
}

export const parking=[
 // PC asphalt. Bypass the island with the Joshua over the second row.
 [-20298.9,-6370.8,-20287.6,-6373.3,-20275.19,-6377.12,-20261.64,-6378.43,
  -20257.37,-6378.62,-20249.7,-6378.02,-20246.6,-6372.76,-20242.3,-6369.67,
  -20235.93,-6367.62,-20236.35,-6363.25,-20228.94,-6357.77,-20219.53,-6352.22,
  -20222.1,-6346.13,-20229.34,-6346.11,-20235.44,-6345.89,-20252.22,-6347.36,
  -20254.07,-6353.14,-20256.77,-6359.99,-20258.43,-6360.61,-20261.38,-6361.12,
  -20273.28,-6362.39,-20276.32,-6364.52,-20279.17,-6364.99,-20284.51,-6365.24,
  -20289.68,-6369.35,-20294.1,-6369.22],
 // Spur at west end and the ramp to the porch.
 [-20304.98,-6350.8,-20301.65,-6357.68,-20297.53,-6359.91,-20294.92,-6359.04,
  -20293.13,-6357.59,-20292.72,-6355.74,-20292.81,-6350.21,-20292.11,-6347.73,
  -20296.9,-6347.3]
];

export function center({near,put,base,peg,stain,datum}){
 const y=1229.17-datum;
 function point(u,v,r,dy,ride=true){
  peg(xAt(u,v),zAt(u,v),r,y+dy,ride);
 }
 if(near(x0,z0,497)){
  put('blackHouse',x0,y,z0,1,1,1,theta,1);
  put('gateArrow',xAt(-.96,7.063),y+3.357,zAt(-.96,7.063),1.134,.999,.789,theta,1);
  put('blackReuse',xAt(2.48,11.23),y-.879,zAt(2.48,11.23),1,1,1,theta,1);
  for(const u of [-13.61,-8.67,-3.21,2.69,8.01,13.23]){
   stain(xAt(u,0),zAt(u,0),9.24,.76,0);
   stain(xAt(u,4.17),zAt(u,4.17),4.519,.74,0);
  }
  stain(xAt(-.96,6.03),zAt(-.96,6.03),6.18,.82,0);
  stain(xAt(2.48,11.23),zAt(2.48,11.23),2.219,.78,0);
  stain(xAt(9.03,10.54),zAt(9.03,10.54),2.724,.59,1);
  for(const q of run){
   const n=Math.ceil(q.span/.916),step=q.span/n,a=theta+Math.atan2(q.dv,q.du);
   for(let i=0;i<n;i++){
    const t=(i+.5)/n,u=q.u+t*q.du,v=q.v+t*q.dv,y=q.y+t*q.dy-datum;
    const x=xAt(u,v),z=zAt(u,v);
    put('blackWall',x,y,z,step+.017,1,1,a,1);
    stain(x,z,1.39,.461,0);
    const k=Math.cos(a)*step*.282,l=Math.sin(a)*step*.282;
    peg(x+k,z+l,.181,y);
    peg(x-k,z-l,.181,y);
   }
  }
  if(near(x0,z0,176)){
   // Rafter height, not the bounding box. Cover landable surfaces
   // without extending the collision through the open porch.
   for(let i=0;i<=31;i++)for(let j=0;j<=9;j++){
    const u=(i-15.5)*.99,v=-4.274+.919*j;
    const roof=v>-.28?Math.min(Math.abs(v+.28),Math.abs(u+.96)):Math.abs(v+.28);
    point(u,v,.687,4.45-.369*roof);
   }
   for(const u of [-5.892,-5.009,3.089,3.972]){
    point(u,6.951,.089,4.41-.369*Math.abs(u+.96),false);
    stain(xAt(u,6.951),zAt(u,6.951),.679,.79,0);
   }
   for(let i=0;i<=7;i++){
    const v=6.421+i*.658;
    point(-1.172,v,.065,1-.18*Math.min(6,Math.max(0,(v-6.95)/.587)),false);
    point(.765,v,.135,.414);
    point(-3.127,v,.135,.414);
   }
   for(const u of [7.34,8.2,9.06])point(u,9.49,.647,.083);
   for(let i=0;i<6;i++)point(1.577+i*.528,11.14,.39,i>3?-.179:.238);
   point(16.81,.06,.644,3.23,false);
   point(17.013,2.91,.518,.92);
   point(19.35,.72,.079,1.34,false);
   for(const u of [1.37,2.57])for(const edge of [-.26,.26])point(u+edge,6.071,.322,1.287,false);
  }
 }
 if(near(-20224.75,-6362.99,437)){
  const x=-20224.75,z=-6362.99,b=base(x,z);
  put('blackPole',x,b,z,1,1,1,theta,1);
  peg(x,z,.081,b+8.199,false);
  for(const u of [-.5,0,.5])peg(x+u,z,.569,b+.376);
  stain(x,z,2.249,.69,0);
 }
}
