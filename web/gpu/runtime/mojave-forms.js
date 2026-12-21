// Small terrain relief stays registered to map coordinates. The field
// worker places it once for a patch. There are no camera-relative seeds.
import {clamp,smooth,roadWidth,maskIndex,contact} from './land.js';
import {stopsFor} from './itineraries.js';
// Parity fill at mask texel centres. The fourth component only uses
// 0..24 for approach trails here. Reserve three far codes for aprons.
export function pavedAreas(courts,mask,x,z,size,priority){
 for(const [tone,l,t,r,b,p]of courts){
  if(x>r||z>b||x+size*.5<l||z+size*.5<t)continue;
  const end=Math.min(size-1,Math.floor(2*(b-z)));
  for(let j=Math.max(0,Math.ceil(2*(t-z)));j<=end;j++){
   const y=z+j*.5,cuts=[];
   for(let k=0,h=p.length-2;k<p.length;h=k,k+=2){
    const u=p[h+1],v=p[k+1];
    if((y<u)===(y<v))continue;
    cuts.push(2*(p[h]+(y-u)/(v-u)*(p[k]-p[h])-x));
   }
   cuts.sort((a,b)=>a-b);
   for(let k=1;k<cuts.length;k+=2){
    const stop=Math.min(size-1,Math.floor(cuts[k]));
    for(let i=Math.max(0,Math.ceil(cuts[k-1]));i<=stop;i++){
     const slot=j*size+i;
     // The timed line uses part of the uncurbed traffic island to give
     // two drivers space. Keep the original gravel island in Explore.
     if(tone===247&&priority?.[slot])continue;
     mask[slot*4+3]=tone;
    }
   }
  }
 }
}
// Keep the rail bed below the driven grade. Outside the highway the low
// line of sleepers has the same crown and falls away onto the existing fan.
export function trackBed(lines,grids,cx,cz,radius){
 if(!lines?.length)return;
 const local=[],n=radius*2+1;
 for(const points of lines)for(let i=0;i<points.length-3;i+=3){
  const x=points[i]*.01,z=points[i+1]*.01,h=points[i+2]*.01;
  if(Math.abs(x-cx)>818||Math.abs(z-cz)>818)continue;
  const a=points[i+3]*.01,b=points[i+4]*.01,y=points[i+5]*.01;
  const dx=a-x,dz=b-z,dy=y-h,w=1/(dx*dx+dz*dz);
  const mx=(x+a)*.5,mz=(z+b)*.5;
  const road=Math.abs(mx-3530.78)<9&&Math.abs(mz+1520.51)<10&&
             Math.abs((mx-3530.78)*.782+(mz+1520.51)*.624)<1.74;
  local.push([mx,mz,(y+h)*.5,dx,dz,dy,road]);
  for(const {height,step}of grids){
   if(step>4)break;
   const s=(x-cx)/step+radius,t=(z-cz)/step+radius;
   const end=(a-cx)/step+radius,base=(b-cz)/step+radius,r=5.8/step;
   const left=Math.max(0,Math.ceil(Math.min(s,end)-r)),right=Math.min(n-1,Math.floor(Math.max(s,end)+r));
   const up=Math.max(0,Math.ceil(Math.min(t,base)-r)),down=Math.min(n-1,Math.floor(Math.max(t,base)+r));
   for(let j=up;j<=down;j++)for(let k=left;k<=right;k++){
    const rx=(k-s)*step,rz=(j-t)*step;
    const u=clamp((rx*dx+rz*dz)*w,0,1);
    const d=Math.hypot(rx-u*dx,rz-u*dz);
    if(d>=5.8)continue;
    const idx=j*n+k;
    const lane=road||Math.abs(mx-3530)<21&&Math.abs(mz+1521)<18&&Math.abs((x+rx-3530.78)*.782+(z+rz+1520.51)*.624)<4.59;
    const top=h+u*dy-(lane?.017:.104);
    height[idx]+=(top-height[idx])*(1.-smooth(1.651,4.73,d));
   }
  }
 }
 return local;
}
// Grade the soil to meet each concrete shade pad. Survey elevations
// can miss the lower rim by a hand span. Taper into the walk without
// levelling the ground on either side of the approach.
export function shadePads(fixtures,cx,cz,grid,radius){
 const stride=2*radius+1;
 for(const [name,x,z,yaw,y] of fixtures||[]){
  if(!name.startsWith('pergolaXA')||y==null)continue;
  const apron=name==='pergolaXA12'?3.47:name==='pergolaXA08'?2.16:2.51;
  const left=x-cx+radius,top=z-cz+radius;
  const reach=apron+2.04;
  for(let j=Math.max(0,Math.ceil(top-reach));j<=Math.min(stride-1,top+reach);j++)
   for(let i=Math.max(0,Math.ceil(left-reach));i<=Math.min(stride-1,left+reach);i++){
    const d=Math.hypot(i-left,j-top),k=j*stride+i;
    grid[k]+=(y+.012-grid[k])*(1.-smooth(apron+.4,reach,d));
   }
 }
}
// Class-17 bridge returns give the deck plane. The 1 m bare-earth
// surface gives the wash bottom. Only the approach grading between is
// inferred. The tyres and the road shader use the same lateral extent.
export function bridgeBeds(decks,grid,cx,cz,radius,race){
 if(!decks?.length)return;
 const list=[];
 const n=radius*2+1;
 for(const entry of decks){
  const [x,z,ax,az,top,fall,camber,half,skew,width,floor]=entry;
  if(Math.max(Math.abs(cx-x),Math.abs(cz-z))>radius+27)continue;
  const wide=race&&half<10?width+1.086:width;
  list.push([x,z,ax,az,top,fall,camber,half,skew,wide]);
  const l=Math.max(0,Math.floor(x-cx+radius-26)),r=Math.min(n-1,Math.ceil(x-cx+radius+26));
  const t=Math.max(0,Math.floor(z-cz+radius-24)),b=Math.min(n-1,Math.ceil(z-cz+radius+24));
  for(let j=t;j<=b;j++)for(let i=l;i<=r;i++){
   const rx=i+cx-radius-x,rz=j+cz-radius-z;
   const along=rx*ax+rz*az,across=rz*ax-rx*az;
   const d=Math.abs(along-skew*across),side=Math.abs(across);
   const y=top+fall*along+camber*across;
   const k=j*n+i;
   const foot=1-smooth(half-2.37,half+.13,d);
   const lane=(1-smooth(half+.47,half+3.24,d))*(1-smooth(wide-.11,wide+1.8,side));
   grid[k]+=(y-grid[k])*lane;
   const shape=foot*(1-smooth(wide+1.17,wide+5.84,side));
   grid[k]+=(floor+.14*Math.sin(across*.5)+.62*(1.-foot)-grid[k])*shape;
  }
 }
 return list.length?list:undefined;
}
const sq=x=>x*x;
const tau=2*Math.PI;
function sample(i,j,a){
 let v=Math.imul(i^a,0x7d813941)+Math.imul(j,0x7220f135);
 v=Math.imul(v^(v>>>16),0x21f0aaad);
 v=Math.imul(v^(v>>>15),0x735a2d97);
 return ((v^(v>>>15))>>>0)*2.3283064365386963e-10;
}
function shelter(x,z){
 const a=Math.sin(.059*x+.143*z)+.624*Math.sin(.379*x-.082*z);
 const b=Math.sin(.544*z+.247*x+a)+.448*Math.sin(.89*x+.739*z);
 return smooth(-1.01,1.33,a+.612*b);
}
export function desertLife(field,patch){
 const {x:cx,z:cz,mask}=patch;
 const {ids,lite,crowns,exposures,fixtures}=field.kit;
 const code=field.meta.code,cone=code==='AMBO',dune=code==='KELS';
 const arrivals=stopsFor(code,{}).filter(p=>Math.abs(p.x-cx)<203&&Math.abs(p.z-cz)<203);
 const actors=[],colliders=[],horizon=[],shadows=new Uint8Array(512*512*4);
 const reach=lite?.764:1;
 const [dx,dy,dz]=field.meta.sun;
 const sx=-dx/dy,sz=-dz/dy;
 const altitude=field.surface.slice(1,3).map(g=>({alt:g.support||g.height,x:0,z:0,step:g.step}));
 function ground(x,z){
  const dx=x-cx,dz=z-cz,d=Math.max(Math.abs(dx),Math.abs(dz));
  if(d<127.99)return contact(patch,x,z);
  const g=d<511.98?altitude[0]:altitude[1];
  return contact(g,dx/g.step,dz/g.step);
 }
 const within=(x,z,d)=>sq(cx-x)+sq(cz-z)<d*d;
 function stamp(x,z,r,w,k=0){
  const u=x-cx+256,v=z-cz+256;
  if(u<-r||v<-r||u>511+r||v>511+r)return;
  const l=Math.max(0,Math.ceil(u-r)),b=Math.min(511,Math.floor(u+r));
  const t=Math.max(0,Math.ceil(v-r)),g=Math.min(511,Math.floor(v+r));
  const iw=1/(r*r);
  for(let j=t;j<=g;j++)for(let i=l;i<=b;i++){
   const e=(sq(u-i)+sq(v-j))*iw;
   if(e<1){const a=4*(i+j*512)+k;shadows[a]=Math.min(255,shadows[a]+255*w*sq(1.-e))}
  }
 }
 function place(name,x,y,z,w,h,d,a,tint=1,range=0){
  const id=ids.get(name);
  if(id===undefined)throw Error('Missing district model '+name);
  if(range)horizon.push(actors.length,range);
  actors.push(id,x,y,z,w,h,d,a,tint,1);
 }
 const railMask=patch.tracks?.length?new Uint8Array(512*512):null;
 for(const [mx,mz,h,ax,az,dh,level]of patch.tracks||[]){
  const distance=Math.hypot(ax,az);
  const name=level?'crossingConcrete':'crossingTies';
  place(name,mx,h,mz,Math.hypot(distance,dh)/8.54,1,1,Math.atan2(az,ax),1);
  actors[actors.length-1]=Math.atan2(dh,distance);
  if(!within(mx,mz,371))continue;
  const r=Math.ceil(distance*.5)+3;
  const x=Math.round(mx-cx+256),z=Math.round(mz-cz+256);
  for(let j=Math.max(0,z-r);j<=Math.min(511,z+r);j++)for(let i=Math.max(0,x-r);i<=Math.min(511,x+r);i++){
   const dx=i+cx-256-mx,dz=j+cz-256-mz,s=clamp((dx*ax+dz*az)/(distance*distance),-.5,.5);
   if(sq(dx-s*ax)+sq(dz-s*az)<8.4)railMask[j*512+i]=1;
  }
  stamp(mx,mz,3.24,.276);
 }
 function reserve(x,z){
  if(railMask&&Math.abs(x-cx)<255&&Math.abs(z-cz)<255&&railMask[(Math.round(z-cz)+256)*512+Math.round(x-cx)+256])return true;
  if(cone){
   if(x>4175&&x<4360&&z<-1776&&z>-1901||sq(x-1409)+sq(z+1948)<15.)return true;
   if(x>748&&x<863&&z< -1487&&z> -1649){
    if(sq(x-849.78)+sq(z+1499.87)<16.7||sq(x-801)+sq(z+1626)<19.6)return true;
    if(sq(x-768.7)+sq(z+1599.4)<9.5||sq(x-776.2)+sq(z+1591.7)<9.5)return true;
    if(sq(x-777.41)+sq(z+1633)<7.4||sq(x-810.5)+sq(z+1578)<9.5||sq(x-756.6)+sq(z+1596.8)<5.89)return true;
   }
   return sq(x-470.5)+sq(z+1130.44)<4.7||sq(x+75.4)+sq(z+561)<4.7;
  }
  if(dune)return sq(x-1891.74)+sq(z-2108.9)<12.1||sq(x-1871)+sq(z-2113)<1.75||sq(x-6437.8)+sq(z-1093.5)<3.15;
  return sq(x-1676.02)+sq(z+289.08)<12.1;
 }
 function gap(x,z){
  if(reserve(x,z))return -10;
  const i=maskIndex(patch,x,z);
  if(i<0){
   const hit=field.nearest(x,z,12,1);
   if(!hit)return 87;
   const e=hit.way;
   return hit.distance-(e.kind===1?1.3:roadWidth(e.kind)+(e.widen?.[0]||0))-.311;
  }
  if(mask[i+3]===249||mask[i+3]===248)return -5;
  const k=mask[i+1]&7;
  const over=mask[i+3]/8-.856;
  if(!k)return over;
  return Math.min(over,Math.abs((mask[i]-128)*32+(mask[i+1]>>3))/384-roadWidth(k)-mask[i+2]/24);
 }
 function coverage(x,z){
  const u=(x-field.x0)*.125,v=(z-field.z0)*.125;
  const i=Math.floor(u/256),j=Math.floor(v/256),g=field.pages.get(i+j*field.width);
  if(!g?.cover)return 3;
  return g.cover[Math.round(u-i*256)+Math.round(v-j*256)*257];
 }
 function measured(data,r,callback){
  if(!data)return;
  const {points:q,bins}=data;
  for(let j=Math.floor((cz-r)/128);j<=Math.floor((cz+r)/128);j++)for(let i=Math.floor((cx-r)/128);i<=Math.floor((cx+r)/128);i++){
   const rows=bins.get(i+8192*j);
   if(!rows)continue;
   for(const k of rows){
    const x=q[k]*.5,z=q[k+1]*.5;
    if(within(x,z,r))callback(x,z,q[k+2],q[k+3],sample(q[k],q[k+1],3),sample(q[k+1],q[k],19),sample(q[k],q[k+1],14));
   }
  }
 }
 function land(r,step,seed,callback){
  const d=r*reach+49;
  const left=Math.floor((cx-d)/step),right=Math.ceil((cx+d)/step);
  const top=Math.floor((cz-d)/step),bottom=Math.ceil((cz+d)/step);
  for(let j=top;j<bottom;j++)for(let i=left;i<right;i++){
   const x=(i+.035+.93*sample(i,j,seed))*step,z=(j+.035+.93*sample(j,i,seed+1))*step;
   if(!within(x,z,d))continue;
   const k=coverage(x,z);
   callback(x,z,(k&15)/15,(k>>4)/15,sample(i,j,seed+2),sample(j,i,seed+3),sample(i,j,seed+4),sample(j,i,seed+5));
  }
 }
 function stone(x,z,w,h,d,a,b,c){
  const y=ground(x,z);
  if(w>.46&&arrivals.some(q=>sq(q.x-x)+sq(q.z-z)<sq(2.46+w*.71)))return;
  // Embed the largest faces into the uphill wall. A floater on the
  // underside of an overhang reads particularly badly in silhouette.
  const v=Math.max(.33,w*.382);
  const slope=Math.max(Math.abs(ground(x+v,z)-ground(x-v,z)),Math.abs(ground(x,z+v)-ground(x,z-v)))/(2*v);
  if(slope>(cone?1.036:.786))return;
  const dy=Math.min(h*.36,(.169*w+.096*h)*slope);
  place('clast'+(c*8|0),x,y-h*.11-dy,z,w,h,d,a,.791+b*.399);
  const r=.397*Math.min(w,d),top=y+h*.396-dy;
  if(within(x,z,139)&&r>.218&&top>y+.273)colliders.push(x,z,r,top,1);
  if(w>.27){
   stamp(x,z,.42+w*.678,.69);
   stamp(x+sx*h*.28,z+sz*h*.27,.59+.58*w,.57,1);
  }
 }
 function cover(x,z,w,h,seed,a,b,tree){
  const name=(tree?'larrea':'leaf')+(seed*4|0);
  place(name,x,ground(x,z)-.061*w,z,w,h,w*(.893+.18*b),a*tau,.803+b*.337);
  stamp(x,z,.44+w*.772,.679);
  stamp(x+sx*h*.37,z+sz*h*.37,.32+.712*w,.43,1);
 }
 const bare=(x,z,y)=>dune?(sq(x-122)+sq(z-893)<sq(1737)&&y>134.3):sq(x+42)+sq(z+233)<sq(307);
 // Candidate foliage aligned with the imagery. No roots on the salt
 // flat or in the naked core of the active dunes.
 measured(crowns,252*reach+45,(x,z,v,r,a,b,c)=>{
  const y=ground(x,z);
  if(bare(x,z,y))return;
  const ratio=clamp(.089+.274*v/30+.371*r/227,.27,1.37);
  const w=(dune?.843:.964)*ratio*(.78+.54*a);
  if(gap(x,z)<.189+w*.58)return;
  if(dune&&y>87&&Math.hypot(x-115,z-916)<1682.){
   if(y>113&&a<.816)return;
   place('tuft'+(a*3|0),x,y,z,w,w*.971,w,c*tau,.97);
   return;
  }
  cover(x,z,w,w*(.693+.571*c),a,b,c,b>.35);
 });
 measured(exposures,404*reach+44,(x,z,q,r,a,b,c)=>{
  if(q<0){
   if(!within(x,z,154*reach+47))return;
   const g=gap(x,z);
   if(g<.132||r<7&&q>-78)return;
   // The lava lip breaks into squat plates, then smaller rolled scree.
   const w=Math.min(.977*g,1.411,.149+.00437*(-q)+.00761*r);
   const h=w*(.324+.318*a);
   stone(x,z,w,h,w*(.663+.551*c),tau*b,c,a);
   if(w>.578&&within(x,z,105)){
    for(let j=0;j<3;j++){
     const delta=b*tau+j*2.051;
     const v=(.32+.165*j)*w,px=x+Math.cos(delta)*v,pz=z+Math.sin(delta)*v;
     const span=w*(.347+.251*sample(x,z,j+32));
     if(gap(px,pz)>span*.55)stone(px,pz,span,span*(.62+.232*b),span*.81,a+j,b,(c+j*.411)%1);
    }
   }
   return;
  }
  const edge=gap(x,z);
  if(edge<.35)return;
  const caldera=cone&&sq(x+41)+sq(z+231)<sq(217);
  const scale=cone?(caldera?.388:1.09):.617;
  const width=Math.min(edge*.984,scale*clamp(.369+q/149+r/111,.39,cone?2.08:1.525));
  const h=width*(.469+.354*a);
  stone(x,z,width,h,width*(.53+b*.47),b*tau,a,c);
  if(width>.84&&within(x,z,149)){
   for(let j=0;j<3;j++){
    const t=(b*tau+j*1.241)*1.67;
    const w=width*(.29+.29*sample(x*2,z*2,j+18));
    const u=x+Math.sin(t)*width*.56,v=z+Math.cos(t)*width*.56;
    if(gap(u,v)>w*.52)stone(u,v,w,w*.694,w*.791,t,a,(c+.466*j)%1);
   }
  }
 });
 if(!dune)land(152,1.762,793,(x,z,brush,stoneWeight,a,b,c,e)=>{
  const gather=shelter(x,z),y=ground(x,z);
  if(!cone&&y< -67.)return;
  const n=cone?.042+.428*stoneWeight:.063+.163*stoneWeight;
  if(e>n*(.066+1.7*gather))return;
  const edge=gap(x,z);
  if(edge<.114)return;
  const summit=cone&&sq(x+41)+sq(z+231)<sq(209);
  const w=Math.min(edge*1.1,(.087+(.247+.627*stoneWeight)*Math.pow(c,1.9))*(summit?.46:1));
  stone(x,z,w,w*(.498+.454*b),w*(.474+.473*c),tau*a,b,c);
 });
 if(cone&&Math.abs(cx+41)<470&&Math.abs(cz+231)<470){
  // Dark fragments of vesicular scoria trail down the inner slope. A low
  // ridge separates the two pale areas. Sparse fragments on their floors.
  land(86,1.457,378,(x,z,density,rock,a,b,c,e)=>{
   const rim=Math.hypot(x+41,z+231);
   if(rim>243.||gap(x,z)<.319)return;
   const y=ground(x,z);
   const terrace=rim<79&&(Math.abs(y-56.57)<.17||Math.abs(y-54.73)<.17);
   const train=shelter(x*.86+2.1,z*.71-1.63);
   if(e>(terrace?.069:.162+.282*train)||b>.916)return;
   const w=(.083+Math.pow(c,3)*.32)*(terrace?.613:1.);
   stone(x,z,w,w*(.483+.442*b),w*(.704+.464*a),tau*b,a,c);
  });
 }
 if(cone||dune){
  // Pale low crowns in the troughs between taller Larrea. The
  // measured fence and the Kelbaker fork have denser shoulder scrub.
  const nearFence=dune&&sq(cx-1867)+sq(cz-2118)<sq(470);
  const nearTurn=dune&&sq(cx-6425)+sq(cz-1092)<sq(424);
  land(159,3.091,683,(x,z,density,rock,a,b,c,e)=>{
   const y=ground(x,z);
   if(bare(x,z,y)||rock>.674||dune&&y>110&&Math.hypot(x-116,z-915)<1672)return;
   const gapRoad=gap(x,z);
   if(gapRoad<.548)return;
   let thicket=0;
   if(nearFence)thicket=smooth(198,44,Math.hypot(x-1867,z-2118));
   if(nearTurn)thicket=smooth(179,34,Math.hypot(x-6425,z-1092));
   const soil=shelter(x,z),angle=a*tau;
   const brush=dune?.132:.053;
   const chance=(brush+.367*density+.714*thicket)*(.381+.933*soil)*(1.-.854*rock);
   if(e>chance)return;
   const high=dune&&a>.42;
   const w=Math.min(gapRoad*.88,(.483+.874*c)*(high?1.7:1.12));
   if(high)cover(x,z,w,w*(.781+b*.325),c,a,b,true);
   else {
    place('scrub'+(a*4|0),x,y-.041,z,w,w*(.77+.47*b),w*(.72+.433*c),angle,.921+.179*b);
    stamp(x,z,.41+w*.833,.617);
   }
   if(thicket>.24&&a<.637&&within(x,z,104.)){
    const u=x+Math.sin(angle)*1.283,v=z+Math.cos(angle)*1.383;
    if(gap(u,v)<.541)return;
    place('scrub'+(b*4|0),u,ground(u,v)-.027,v,w*.746,w*.498,w*.858,angle+1.,.896);
    stamp(u,v,.317+w*.536,.559);
   }
  });
  land(219,5.13,621,(x,z,density,rock,a,b,c,e)=>{
   const y=ground(x,z);
   if(bare(x,z,y)||dune&&(y>110&&Math.hypot(x-116,z-915)<1566))return;
   const pocket=shelter(x,z);
   if(e>(.133+.82*density)*(.184+1.26*pocket)*(1.-.87*rock))return;
   const w=.391+1.046*a;
   if(gap(x,z)<w*.7)return;
   cover(x,z,w,w*(.641+.371*b),a,b,c,pocket>.54);
  });
  land(84,1.294,329,(x,z,density,rock,a,b,c,e)=>{
   const y=ground(x,z);
   if(bare(x,z,y))return;
   const pocket=shelter(x,z);
   const lower=dune?smooth(137.,78.,y):1.;
   if(e>(.109+.733*density)*(.056+1.261*pocket)*lower*(1.-.974*rock))return;
   if(gap(x,z)<.163)return;
   const w=(.337+.717*b)*(.47+lower*.56);
   place('tuft'+(a*3|0),x,y,z,w,w*(.56+.518*c),w,tau*a,.817+.41*c);
   stamp(x,z,w*.766+.22,.342);
   if(within(x,z,89)&&pocket>.65&&c>(dune?.827:.547)){
    const type=dune?(c>.931?1:2):(a>.68?1:0);
    for(let i=0;i<4;i++){
     const u=x+.68*Math.cos(tau*a+2.4*i)*(.361+.267*i),v=z+.77*Math.sin(tau*a+2.4*i);
     if(gap(u,v)<.133)continue;
     const f=.672+a*.444;
     place('flower'+type,u,ground(u,v),v,f,f,f,b*7.63+i*1.79,.941+.11*a);
    }
   }
  });
 }
 land(53,.894,802,(x,z,density,rock,a,b,c,e)=>{
  if(dune&&(ground(x,z)>90||e>.042))return;
  const edge=gap(x,z);
  if(e>.063+.254*rock+.33*(Math.abs(edge)<.84)||edge<-.327||(!cone&&!dune&&ground(x,z)< -69))return;
  const w=.411+1.12*b;
  // A cluster shares one transform. Reject shelves that leave its
  // downhill chips up in the air, including the falls at Desolation.
  const y=ground(x,z),v=.39*w,t=.073*w;
  if(Math.abs(ground(x+v,z)-y)>t||Math.abs(ground(x-v,z)-y)>t||
     Math.abs(ground(x,z+v)-y)>t||Math.abs(ground(x,z-v)-y)>t)return;
  place('scree'+(a*4|0),x,y-.017*w,z,w,w,w,c*tau,.834+.366*a);
 });
 // Structures carry a world anchor, optional post contacts in local XZ,
 // a shadow radius and a mode flag. Surveyed clearances stay open.
 for(const fixture of fixtures||[]){
  const [name,x,z,yaw,y,range,posts,shade,layer]=fixture;
  if(!within(x,z,range+53)||layer===1&&!field.meta.stage||layer===2&&field.meta.stage)continue;
  const foot=y??ground(x,z);
  place(name,x,foot,z,1,1,1,yaw,1,range);
  const c=Math.cos(yaw),s=Math.sin(yaw);
  for(const [u,v,r,h,step] of posts){
   const px=x+c*u-s*v,pz=z+s*u+c*v;
   if(within(px,pz,156))colliders.push(px,pz,r,foot+h,step);
   stamp(px,pz,r+.539,.64);
  }
  for(const [u,v,r,strength,k] of shade)stamp(x+c*u-s*v,z+s*u+c*v,r,strength,k);
 }
 return {actors:new Float32Array(actors),colliders:new Float32Array(colliders),shadows,
  blockers:new Float32Array(0),horizon:new Uint32Array(horizon)};
}
