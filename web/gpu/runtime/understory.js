// Model placement follows the survey below each plot. Positions do not
// depend on the order of streaming, camera path or direction of travel.
import {canyonPlants,indexCrowns} from './mesa-plants.js';
import {desertLife} from './mojave-forms.js';
import {fallScene,fallsClear,gorgeForest} from './solduc.js';
import {crossing,riverClear} from './mora.js';
import {stair,ridgeClear} from './hurricane.js';
import {atGrove,sequoiaClear} from './mariposa.js';
import {atPoint,pointClear} from './glacier.js';
import {valleyPage,valleyGap} from './valley.js';
import {campClear,pitches} from './campgrounds.js';
import {objectsClear,landmarks} from './heritage.js';
import {arrivalClear,welcome} from './arrivals.js';
import {atPass,stationClear} from './pass.js';
import {furniture as twinFurniture} from './twin.js';
import {boardwalk,boards} from './garden.js';
import {cleared,passage} from './wawona.js';
import {berm,tidalRocks} from './headlands.js';
import {waterCell} from './water.js';
import {roadWidth,clamp,smooth,contact} from './land.js';
import {palette,placements} from './painted.js';
const sq=x=>x*x;
function seed(x,z,layer){
 let s=(Math.imul(x,3708571)^Math.imul(z,73428761)^Math.imul(layer,3144731))|0;
 s=Math.imul(s^(s>>>16),0x21f0aaad);
 s=Math.imul(s^(s>>>15),0x735a2d97);
 return ((s^(s>>>15))>>>0)*2.3283064365386963e-10;
}
const hue=['rock','tuft','pebble','fern','maple','pine','log'].map((s,i)=>Array.from({length:[12,3,12,6,3,6,2][i]},(_,n)=>s+n));
const [rock,tuft,pebble,fern,maple,pine,log]=hue;
const choose=(a,t)=>a[Math.floor(t*a.length)];
const lowerDesert=['thicket','oldbrush','bursage','creosote','broom','silver','blackbrush','skirt','silver'];
const coveBrush=['bursage','blackbrush','creosote','bursage','yucca','claw','broom','blackbrush'];
const desertBrush=['broom','sage','sage','broom','claw','yucca','pear'];
const chollas=['cholla','cholla1','cholla2','cholla3','cholla4','cholla5'];
const joshua=['joshua0','joshua1','joshua2','joshua3','joshua4'];
const shoulder=['tuft0','tuft1','tuft2','straw','bloom','phacelia'];
const points=(list,cx,cz,r,step,kind,visit)=>{
 const u0=Math.floor((cx-r)/step),v0=Math.floor((cz-r)/step);
 const u1=Math.ceil((cx+r)/step),v1=Math.ceil((cz+r)/step);
 for(let j=v0;j<v1;j++)for(let i=u0;i<u1;i++){
  const x=(i+.11+.78*seed(i,j,kind))*step,z=(j+.11+.78*seed(j,i,kind+1))*step;
  const dx=x-cx,dz=z-cz;
  if(dx*dx+dz*dz>r*r)continue;
  visit(x,z,seed(i,j,kind+3),seed(j,i,kind+4),seed(i,j,kind+6),seed(i,j,kind+7));
 }
};
export function nursery(data){
 const ids=new Map(data.keys.map((t,i)=>[t,i]));
 const desert=ids.has('scree0');
 return {ids,exposures:desert?indexCrowns(data.clasts):null,clasts:!desert&&data.clasts?new Int32Array(data.clasts.buffer,data.clasts.byteOffset,data.clasts.byteLength/4):null,fixtures:data.fixtures,crowns:indexCrowns(data.crowns),lite:data.lite,arms:data.arms,sites:data.sites.map(s=>({...s,centers:new Uint16Array(s.centers.buffer)}))};
}
// Local granite occlusion. Each boulder sees at most ten other blocks.
// Work in the terrain worker as the district streams in. The draw can
// then approximate the obscured sky at every vertex, in world metres,
// without a temporal history that would swim while the kart is moving.
const rockCell=(x,z)=>x+32768*z;
function neighbours(actors,rocks){
 const grid=new Map(),out=[];
 for(const i of rocks){
  const x=actors[i+1],y=actors[i+2],z=actors[i+3];
  const w=actors[i+4],h=actors[i+5],d=actors[i+6],a=actors[i+7];
  const ix=Math.floor(x/32),iz=Math.floor(z/32);
  const key=rockCell(ix,iz),cell=grid.get(key)||[];
  cell.push({x,y:y+h*.12,z,r:Math.max(w,h,d)*.52,i,ix,iz,w,h,d,c:Math.cos(a),s:Math.sin(a)});
  if(!grid.has(key))grid.set(key,cell);
 }
 for(const cell of grid.values())for(const a of cell){
  const nearby=[];
  const delta=a.r>9?3:2;
  for(let j=a.iz-delta;j<=a.iz+delta;j++)for(let i=a.ix-delta;i<=a.ix+delta;i++){
   const group=grid.get(rockCell(i,j));
   if(group)for(const b of group){
    if(a===b)continue;
    const d=sq(a.x-b.x)+sq(a.y-b.y)+sq(a.z-b.z);
    if(d>sq(a.r+b.r*2.2+2.7))continue;
    const score=d/sq(.86*a.r+b.r);
    nearby.push({b,score});
   }
  }
  if(!nearby.length)continue;
  nearby.sort((a,b)=>a.score-b.score);
  const total=Math.min(nearby.length,10);
  const start=out.length/8;
  if(start+total>32768)break;
  for(let n=0;n<total;n++){
   const {x,y,z,w,h,d,c,s}=nearby[n].b;
   out.push(x,y,z,c,2.22/w,2.16/h,2.22/d,s);
  }
  actors[a.i+9]=start*16+total;
 }
 return new Float32Array(out);
}
import {atView,upper,furniture} from './keys.js';
export function plant(field,patch){
 if(field.meta.regionOnly)return field.meta.code==='VOGS'?canyonPlants(field,patch):desertLife(field,patch);
 const {x:cx,z:cz,mask:way}=patch;
 const {ids,sites,lite}=field.kit;
 const code=field.meta.code,arid=code==='JOTR',coast=code==='OLYM';
 const [homeX,homeZ,homeW]=field.home;
 const inset=arid&&valleyPage(cx,cz);
 const pocket=(x,z)=>valleyGap(x,z)<0;
 const resident=(x,z,r)=>x>homeX-r&&x<homeX+homeW+r&&z>homeZ-r&&z<homeZ+homeW+r;
 const active=sites.filter(s=>Math.abs(s.x-cx)<1060&&Math.abs(s.z-cz)<1060);
 const zones=palette[code].filter(p=>Math.abs(p[0]-cx)<p[2]+950&&Math.abs(p[1]-cz)<p[2]+950);
 const shadows=new Uint8Array(512*512*4);
 const actors=[],colliders=[],rocks=[],horizon=[];
 const displays=placements[code].filter(e=>{
  // The valley walls form whole stacks. Cropping the anchors to the
  // ground texture page can leave a summit hanging above empty air.
  if(arid&&pocket(e[1],e[2])){
   if(!inset)return false;
   if(!e[0].startsWith('rock')&&(Math.abs(cx-e[1])>270||Math.abs(cz-e[2])>270))return false;
  }
  const dist=e[12]?e[12]+208:e[0].startsWith('rock')&&Math.max(e[3],e[4],e[5])>=6?1580:766;
  return Math.abs(e[1]-cx)<dist&&Math.abs(e[2]-cz)<dist;
 });
 // A clump of scrub can grow beside the hero trunks, never through them.
 const occupied=new Map();
 for(const [k,x,z,w,ht,d,yaw,dy,tone,rad] of displays){
  const radius=k.startsWith('rock')?Math.max(w,d)*.52:rad>0?1.24:.464;
  const a=Math.floor((x-radius)/8),b=Math.floor((z-radius)/8);
  for(let j=b;j<=Math.floor((z+radius)/8);j++)for(let i=a;i<=Math.floor((x+radius)/8);i++){
   const id=i+j*32768;
   if(!occupied.has(id))occupied.set(id,[]);
   occupied.get(id).push([x,z,radius]);
  }
 }
 let page=0,c=0,h=0,solid=0,layer=0,side=0;
 // A named zone's mask is in two-metre cells. Use only peaks in the
 // measured footprint. Peripheral tree spacing follows the wider survey.
 function lookup(x,z){
  // Do not seed bushes through the bare bed and overhang at Arch Rock.
  if(arid&&x>14417&&x<14630&&z>2810&&z<3049&&(
   x<14440&&z>3015&&z<3044&&sq((x-14428)/11.23)+sq((z-3036)/10)<1||
   Math.abs(x-14422)<3.41&&z>3011&&z<3038||
   sq(x-14623.25)+sq(z-2818.75)<4.28**2))return false;
  const u=(x-field.x0)*.125,v=(z-field.z0)*.125,i=Math.floor(u/256),j=Math.floor(v/256);
  const grid=field.pages.get(i+j*field.width);
  if(!grid)return false;
  const a=Math.round(u-i*256),b=Math.round(v-j*256),loc=a+b*257;
  page=grid.cover?.[loc]??8;c=grid.c[loc];h=grid.q[loc];
  const ax=Math.min(255,Math.max(1,a)),bz=Math.min(255,Math.max(1,b)),t=ax+bz*257;
  side=Math.sqrt(sq(grid.q[t+1]-grid.q[t-1])+sq(grid.q[t+257]-grid.q[t-257]))/16;
  solid=(page>>4)/15;
  layer=(page&15)/15;
  // Built cells here often mean the road itself. The distance field
  // keeps the travel lane clear without stripping its adjacent brush.
  if(coast&&z> -9619&&z< -9225&&x< -53050&&x<berm(z)+6){
   const dist=x-field.pacific(z);
   if(dist<=0)return false;
   c=60;side=0;solid=0;layer=0;h=Math.min(4.,dist*.1);return true;
  }
  if(field.shore&&Math.abs(x-cx)<=256&&Math.abs(z-cz)<=256){
   const bank=waterCell(field.shore,Math.round(x-cx),Math.round(z-cz));
   if(bank===2)return false;
   if(bank===1&&c===80)c=60;
  }
  return c!==80&&c!==70;
 }
 function site(x,z){
  for(const a of active)if(Math.max(Math.abs(a.x-x),Math.abs(a.z-z))<332)return a;
  return null;
 }
 function clear(x,z,r,path){
  if(coast&&x>30030&&x<30764&&ridgeClear(x,z,r))return false;
  if(coast&&fallsClear(x,z,r))return false;
  if(coast&&r>.24&&riverClear(x,z,r))return false;
  if(coast&&field.precision?.name==='mora'&&Math.abs(x+51248)<128&&Math.abs(z+7342)<134&&field.y(x,z)+field.datum<2.85)return false;
  if(code==='YOSE'&&(stationClear(x,z,r)||pointClear(x,z,r)||sequoiaClear(x,z,r)))return false;
  if(arid&&(arrivalClear(x,z,r)||objectsClear(x,z,r)||campClear(x,z,r)))return false;
  if(arid&&Math.abs(x-13740.4)<4.18+r&&Math.abs(z-2688.1)<5.22+r)return false;
  if(patch.garden&&boards(x,z,true)>-1e3)return false;
  if(arid&&atView(x,z)&&upper(x,z)<r+.51)return false;
  if(code==='YOSE'&&Math.abs(x+4975)<46&&Math.abs(z-3015)<51&&Math.abs((x+4975)*.764-(z-3015)*.645)<29)return false;
  if(code==='YOSE'&&x> -9100&&x< -7490&&z>2900&&z<3210&&cleared(x,z,r))return false;
  if(coast&&z> -9619&&z< -9225&&x< -53050&&x<berm(z)+4.&&r>.62)return false;
  if(displays.length){
   const f=occupied.get(Math.floor(x/8)+Math.floor(z/8)*32768);
   if(f)for(const a of f)if(sq(a[0]-x)+sq(a[1]-z)<sq(a[2]+Math.min(r*.61,2.)))return false;
  }
  if(resident(x,z,r)&&!(inset&&pocket(x,z)))return false;
  if(arid&&x>9264-r&&x<10608+r&&z>1480-r&&z<2696+r)return false;
  const dx=Math.round((x-cx)*2)+512,dz=Math.round((z-cz)*2)+512;
  if(dx<0||dx>1023||dz<0||dz>1023)return true;
  const k=(dz*1024+dx)*4;
  if(way[k+2]>28)return false;
  if((way[k+1]&7)&&Math.abs(32*(way[k]-128)+(way[k+1]>>3))/384<roadWidth(way[k+1]&7)+r)return false;
  if(way[k+3]/8<path)return false;
  return true;
 }
 function base(x,z){
  const dx=x-cx,dz=z-cz;
  if(Math.abs(dx)<127.99&&Math.abs(dz)<127.99)return contact(patch,x,z);
  if(field.surface){
   const n=Math.max(Math.abs(dx),Math.abs(dz));
   const g=field.surface[n<512?1:n<2048?2:3];
   return contact({alt:g.height,x:0,z:0},dx/g.step,dz/g.step);
  }
  return field.y(x,z);
 }
 function stain(x,z,r,depth,k){
  const u=x-cx+256,v=z-cz+256;
  if(u< -r||v< -r||u>511+r||v>511+r)return;
  const x0=Math.max(0,Math.ceil(u-r)),x1=Math.min(511,Math.floor(u+r));
  const z0=Math.max(0,Math.ceil(v-r)),z1=Math.min(511,Math.floor(v+r));
  for(let j=z0;j<=z1;j++)for(let i=x0;i<=x1;i++){
   const t=sq(i-u)+sq(j-v);if(t>r*r)continue;
   const n=(i+j*512)*4+k;
   shadows[n]=Math.min(255,shadows[n]+255*depth*sq(1-t/(r*r)));
  }
 }
 // Beyond the near shadow atlas, keep a footprint on the rendered slope.
 // Alpha in the same texture covers twice the ground at half resolution.
 function distantShadow(x,z,w,height,d){
  const r=(w+d)*.25;
  if(r<.39)return;
  const dx=x-cx,dz=z-cz;
  if(dx*dx+dz*dz<115**2||Math.max(Math.abs(dx),Math.abs(dz))>491)return;
  const a=dx*.5+256,b=dz*.5+256;
  const cast=height*(arid?.729:coast?.512:.392);
  const width=.64+r*.53,reach=cast+.52*width;
  const x0=Math.max(0,Math.floor(a-width)),x1=Math.min(511,Math.ceil(a+reach));
  const y0=Math.max(0,Math.floor(b-width-.27*cast)),y1=Math.min(511,Math.ceil(b+width));
  for(let j=y0;j<=y1;j++)for(let i=x0;i<=x1;i++){
   const u=i-a,v=j-b,vx=clamp((u-.211*v)*.957,0,cast);
   const g=sq(u-vx)+sq(v+.211*vx);
   const opacity=(1-smooth(.04,1.,g/sq(width)))*(1.-.48*vx/(cast+.1))*Math.min(.89,.24+r*.33);
   if(opacity>.013){
    const k=4*(j*512+i)+3;
    shadows[k]=Math.max(shadows[k],Math.round(255*opacity));
   }
  }
 }
 function put(name,x,y,z,w,height,d,angle,tone,r=0,rise=0,ao=.5){
  if(inset&&resident(x,z,0)&&!pocket(x,z))return;
  const id=ids.get(name);
  if(id===undefined)throw Error('Missing prototype '+name);
  if(name.startsWith('log')&&name!=='log0'){
   // A fallen trunk is rigid. Lay its long axis between the two supports
   // and let the tires meet its whole length, including the broken end.
   const c=Math.cos(angle),s=Math.sin(angle),span=2.1*w;
   const rear=base(x-c*span,z-s*span),front=base(x+c*span,z+s*span);
   const slope=Math.atan2(front-rear,2*span);
   const m=Math.cos(slope),v=Math.sin(slope);
   y+=(front+rear-2*base(x,z))*.43;
   actors.push(id,x,y,z,w,height,d,angle,tone,slope);
   const dist=Math.max(.27,.408*d);
   for(let j=-4;j<=4;j++){
    const a=j*.25*span;
    const px=x+c*a*m,pz=z+s*a*m;
    if(r>0&&Math.abs(cx-px)<152&&Math.abs(cz-pz)<152)
     colliders.push(px,pz,dist,y+rise+v*a,1);
    stain(px,pz,Math.max(.87,dist*2.66),.23,0);
   }
   return;
  }
  if(name.startsWith('rock')){
   distantShadow(x,z,w,height,d);
   ao=0;
   if(Math.max(w,d)>.71&&Math.max(Math.abs(x-cx),Math.abs(z-cz))<358)rocks.push(actors.length);
  }
  actors.push(id,x,y,z,w,height,d,angle,tone,ao);
  if(r>0&&Math.abs(cx-x)<152&&Math.abs(cz-z)<152){
   colliders.push(x,z,r,y+rise,rise>=5?0:1);
   stain(x,z,Math.max(1,r*2.45),.69,0);
  }
 }
 function granite(x,z,w,height,d,angle,tone,num,dy=0,hard=true){
  const y=base(x,z)+dy;
  // Test the actual footprint as well as the 8 m slope estimate. A
  // talus block settles on a ledge or at the foot of a cliff.
  if(w>1.07){
   const e=w*.42;
   const fall=Math.max(Math.abs(base(x+e,z)-y),Math.abs(base(x-e,z)-y),Math.abs(base(x,z-e)-y),Math.abs(base(x,z+e)-y));
   if(fall>e*1.36)return;
  }
  put(rock[num%12],x,y,z,w,height,d,angle,tone,hard&&w>.38?.406*Math.min(w,d):0,.61*height,.74);
  if(w>.4){
   const a=(w+d)*.42;
   stain(x,z,a*1.46,.44,2);
   stain(x+height*.66,z-height*.14,a*1.6,.46,1);
  }
 }
 function shrub(x,z,type,scale,n,m){
  const high=type==='joshua'||type==='juniper'||type==='smoke'||type==='verde';
  if(type==='joshua')type=choose(joshua,seed(x|0,z|0,775));
  put(type,x,base(x,z)-.07*scale,z,scale,scale*(.86+.25*m),scale,6.283*n,.832+.273*m,high?.132*scale:0,high?6:0,.5);
  stain(x,z,(high?2.48:1.19)*scale,high?.52:.38,0);
  if(high)stain(x+2.83*scale,z-.69*scale,2.58*scale,.31,1);
 }
 function conifer(x,z,a,b,n,t,measured=false){
  if(!clear(x,z,1.58,1.39)||c===50)return;
  const giants=patch.grove&&x> -2530&&x< -1430&&z>26625&&z<27051;
  if(side>1.04||c===60&&layer<.26||c===30&&layer<.33)return;
  if(coast&&h<9&&x<field.pacific(z)+38)return;
  const timber=coast?1.-smooth(1100,1810,h):1.-smooth(2370,3220,h);
  const deciduous=!giants&&a<(coast?.24:.118)&&h<(coast?880:1900);
  const name=choose(deciduous?maple:pine,seed(Math.floor(x*2),Math.floor(z*2),943));
  const scale=(.353+.545*n+.281*t)*(coast?1.279:1.048)*(.52+.48*timber);
  const height=scale*(.856+.357*a)*(giants?1.69:1),width=scale*(.856+.247*b)*(giants?1.37:1);
  // Keep buttress roots and hanging moss clear of moving traffic.
  if(!clear(x,z,width*2.14+.42,width*1.13+.47))return;
  const local=site(x,z);
  if(local?.name==='Tenaya Lake'&&x-local.x+(z-local.z)*1.31<0&&side>.21&&layer<.526)return;
  const y=base(x,z)-.16*scale;
  put(name,x,y,z,width,height,width,t*6.283,.842+.296*b,(deciduous?.62:coast?.50:.39)*width,18*height,.813);
  stain(x,z,6.73*scale,.37,2);
  stain(x,z,4.05*scale,.71,0);
  stain(x+9.5*height,z-2.14*height,8.54*scale,.60,1);
  stain(x+17.6*height,z-4.1*height,7.12*scale,.50,1);
 }
 // Individual brush and tree silhouettes resolved in the ortho reference.
 for(const a of active){
  const seats=a.centers;
  for(let i=0;i<seats.length;i+=3){
   const x=a.x-336+seats[i]*2,z=a.z-336+seats[i+1]*2;
   if(Math.abs(x-cx)>(arid?244:715)||Math.abs(z-cz)>(arid?244:715)||!lookup(x,z))continue;
   const size=seats[i+2]/255;
   const r=seed(x,z,951),s=seed(x,z,952),t=seed(x,z,953);
   if(arid){
    if(!clear(x,z,.68,1.28))continue;
    const place=zones.find(p=>sq(p[0]-x)+sq(p[1]-z)<sq(p[2]));
    const cactus=place&&s<place[5];
    const tree=c!==50&&!cactus&&h>870&&h<1670&&size>.51&&t<.4*(place?place[3]:1);
    if(tree&&!clear(x,z,1.41,1.3))continue;
    const wash=place&&place[0]===32717;
    if(wash&&size>.39&&side<.37&&t<.37&&clear(x,z,1.6,1.54)){
     shrub(x,z,r<.39?'verde':'smoke',.57+size*.72,s,t);
     continue;
    }
    // Leave the low desert open behind the Cottonwood and Utah Trail
    // entrance gardens. Large dark aerial marks can also be shrub shadows.
    const scrub=place&&(place[0]===1432||place[0]===34589||place[0]===12390);
    if(place?.[0]===33390){
     shrub(x,z,cactus?choose(chollas,t):choose(lowerDesert,r),.51+size*.91,s,t);
     continue;
    }
    const name=tree?'joshua':cactus?choose(chollas,t):!scrub&&size>.81&&t<.26?'juniper':choose(desertBrush,r);
    shrub(x,z,name,(.65+size*.89)*(tree?.81:1),s,t);
   }else conifer(x,z,r,s,size,t,true);
  }
 }
 if(arid){
  // Teddy bears intensify between the looping footpath and Pinto Basin
  // Road, then thin rapidly across the wash and up the exposed slope.
  if(Math.abs(cx-22436)<395&&Math.abs(cz-9760)<389){
   points(null,cx,cz,182,2.27,5711,(x,z,a,b,t,n)=>{
    const east=x-22508,north=z-9719;
    const span=sq((east+54)/162)+sq((north-57-.18*east)/104);
    if(span>1.41||!lookup(x,z)||!clear(x,z,.48,1.31))return;
    const within=smooth(-13,24,north-.22*east);
    const threshold=(.18+.79*within)*(1.-smooth(.69,1.45,span));
    if(t>threshold)return;
    shrub(x,z,choose(chollas,b),.351+.778*a,n,t);
   });
   // Low shrubs, broken branches and windblown gravel in the open
   // pockets between the groups of cactus. Preserve the accessible aisle.
   points(null,cx,cz,112,1.62,5791,(x,z,a,b,t,n)=>{
    if(!lookup(x,z)||!clear(x,z,.47,1.44)||b>.43)return;
    if(Math.abs(x-22447)>128||Math.abs(z-9771)>103)return;
    if(b>.142){
     const size=.155+a*.62;
     shrub(x,z,choose(['broom','claw','sage'],t),size,n,t);
    }else{
     for(let j=0;j<6;j++){
      const theta=2.4*j+n*6.28,r=.18+.44*(j%3);
      const u=x+r*Math.cos(theta),v=z+r*Math.sin(theta);
      if(!clear(u,v,.113,1.07))continue;
      const w=.05+.13*seed(j+v|0,u|0,73);
      put(pebble[j],u,base(u,v),v,w,w*.67,w*.79,theta,.74+.44*t);
      stain(u,v,.33+w,.24,0);
     }
    }
   });
  }
  points(null,cx,cz,288,6.44,767,(x,z,a,b,t,n)=>{
   if(site(x,z)||!lookup(x,z)||!clear(x,z,.77,1.13))return;
   const place=zones.find(p=>sq(p[0]-x)+sq(p[1]-z)<sq(p[2]));
   if(place?.[0]===33390){
    if(a<.026)shrub(x,z,t>.5?'ocotillo0':'ocotillo1',.68+b*.448,n,t);
    else if(a<.33+.64*layer)shrub(x,z,choose(lowerDesert,n),.492+b*.945,t,b);
    return;
   }
   const freq=place?place[3]:1;
   const stand=h>865&&h<1760&&side<.61&&a<(.016+.105*layer)*freq;
   if(stand&&clear(x,z,1.42,1.44))shrub(x,z,'joshua',.72+b*.76,n,t);
   else if(h<830&&n<.038&&b<.68)shrub(x,z,t>.5?'ocotillo0':'ocotillo1',.63+a*.5,n,t);
   else if(b<.11+.68*layer)shrub(x,z,place?.[0]===1432?choose(coveBrush,t):h>1400&&t<.29?'juniper':choose(desertBrush,t),.63+a*.76,n,b);
  });
 }else{
  points(null,cx,cz,lite?527:728,8.64,33,(x,z,a,b,t,n)=>{
   if(site(x,z)||!lookup(x,z))return;
   const density=c===10?.183+.73*layer:c===20?.071+.37*layer:c===30?.19*layer:0;
   if(a>density)return;
   conifer(x,z,t,b,n,seed(x|0,z|0,31));
  });
 }
 // Talus and outcrops adjust to the scale and exposure of the real slope.
 // No ridges are displaced, and no driveable road is buried under stone.
 points(null,cx,cz,lite?309:438,10.78,467,(x,z,a,b,n,t)=>{
  if(!lookup(x,z))return;
  const local=site(x,z);
  if(coast&&h<9&&x<field.pacific(z)+27)return;
  const rockCover=local?local.samples[(Math.round((x-local.x)*.5+168)+Math.round((z-local.z)*.5+168)*337)*2+1]/255:solid;
  const steeper=smooth(.15,.8,side),zone=arid?zones.find(p=>sq(p[0]-x)+sq(p[1]-z)<sq(p[2])):null;
  const factor=zone?zone[4]:1;
  if(c===50||side>1.15||b>factor*((arid?.026:.008)+.333*steeper+.35*rockCover*(.22+steeper)))return;
  const size=(.52+3.6*sq(a))*(.83+1.47*steeper+rockCover*.61);
  if(!clear(x,z,size*.8+1.48,size*.81+1.44))return;
  const lower=arid&&(h<892||x>22000&&z>12500&&h<1125);
  granite(x,z,size,size*(lower?.221+.327*t:.46+.751*t),size*(.65+.33*b),n*6.283,lower?.253+.204*a:.78+.27*a,Math.floor(n*12),lower?-.053*size:0);
  const w=size*(.25+.5*b);
  const ex=x+size*Math.cos(n*6.28)*.582,ez=z+size*Math.sin(n*6.28)*.582;
  if(clear(ex,ez,w*.74+.87,w*.75+1.2))granite(ex,ez,w,w*(lower?.51:.73),w*.659,t*6.283,lower?.372+.26*b:.79+.283*b,Math.floor(t*12));
 });
 points(null,cx,cz,179,3.33,770,(x,z,a,b,t,n)=>{
  if(!lookup(x,z)||!clear(x,z,.37,1.04))return;
  const loc=site(x,z);
  let amount=layer;
  if(loc)amount=loc.samples[(Math.round((x-loc.x)*.5+168)+Math.round((z-loc.z)*.5+168)*337)*2]/255;
  if(arid){
   const zone=zones.find(p=>sq(p[0]-x)+sq(p[1]-z)<sq(p[2]));
   const q=zone?zone[6]:1;
   if(a>(.12+.365*amount)*q)return;
   const type=zone&&t<zone[5]?choose(chollas,n):zone?.[0]===33390?choose(lowerDesert,n):zone?.[0]===1432?choose(coveBrush,n):b>.82&&amount<.487?'yucca':choose(desertBrush,n);
   shrub(x,z,type,.253+.676*b,n,t);
  }else{
   if(coast&&h<9&&x<field.pacific(z)+36)return;
   const open=(c===10||c===20||c===30);
   if(!open||n>.117+(coast?.59:.343)*amount)return;
   if(c===10&&b>.971&&side<.47&&clear(x,z,3.1,2.47)){
    const fallen=a>.42;
    const s=.48+.627*n;
    put(log[+fallen],x,base(x,z),z,s,s,s,t*6.283,.786+.283*t,.33*s,fallen?.72*s:s,.68);
   }else{
    const s=.133+.439*b;
    put(choose(fern,t),x,base(x,z)-.04,z,s,s*(.78+n*.4),s,a*6.283,.842+.253*n,0,0,.43);
    stain(x,z,1.8*s,.43,0);
   }
  }
 });
 // The exposed verge belongs to a different plant community than the
 // shaded interior. A road cell in the satellite map covers both verges.
 // Use the finer vector distance and the local colour signature here.
 if(!arid){
  points(null,cx,cz,128,1.36,1871,(x,z,a,b,t,n)=>{
   if(!lookup(x,z)||!clear(x,z,.37,.99)||side>1.)return;
   if(coast&&h<9&&x<field.pacific(z)+38)return;
   const alpine=coast?h>1260:h>2460;
   const slope=side;
   const loc=site(x,z);
   const measured=loc?loc.samples[(Math.round((x-loc.x)*.5+168)+Math.round((z-loc.z)*.5+168)*337)*2]/255:layer;
   const cover=clamp((c===10?.26:c===20?.15:.01)+.36*layer+.514*measured,0,1);
   const shape=seed(Math.floor(x*.112),Math.floor(z*.112),123);
   const woods=coast&&!alpine&&h<1040;
   const dry=c===60||c===90||slope>.76;
   const shade=shadows[(Math.round(z-cz+256)*512+Math.round(x-cx+256))*4+2]/255;
   const lakeside=coast&&loc?.name==='Lake Crescent'&&z< -20916.7-(x-7833.5)*.222;
   const beach=coast&&(loc?.name==='Kalaloch'&&x< -32636.+(z-32326.4)*.14||loc?.name==='Rialto Beach'&&x<berm(z)+4.);
   const open=lakeside||beach;
   const plants=woods?(.104+cover*.64+shade*.28):alpine?.28:.078+cover*.24+shade*.078;
   if(a>plants*(dry?.24:1.)*(.26+.97*shape)*(open?.059:1))return;
   const root=base(x,z);
   let name,s;
   if(patch.grove&&x> -2560&&x< -1420&&z>26654&&z<27045){
    name=b<.64?'litter0':b<.87?'salal0':'sword1';s=.427+.51*n;
   }else if(woods){
    name=b<.59?(t<.5?'sword0':'sword1'):b<.91?(t<.5?'salal0':'salal1'):'litter0';
    s=(.332+.905*n)*(.684+.49*shape)*(open?.38:1.);
   }else if(alpine||c===30||(!coast&&shape>.613&&shade<.15)){
    name=t<.45?'petals0':t<.78?'petals1':'petals2';
    s=.52+.823*n;
   }else{
    name=b<.53?'litter0':b<.71?'sword1':'salal1';
    s=.49+n*.76;
   }
   put(name,x,root,z,s,s,s,6.283*t,.83+.28*t,0,0,.51);
   stain(x,z,.73*s+.24,.43,0);
  });
  // Irregular fans of small stones at road cuts, scree and the waterline.
  points(null,cx,cz,123,2.53,3921,(x,z,a,b,t,n)=>{
   if(!lookup(x,z)||!clear(x,z,.492,.91))return;
   const edge=coast&&h<10&&x<field.pacific(z)+31;
   const exposure=edge?.038:(c===60?.89:smooth(.14,.65,side)*.627+.038);
   if(a>exposure)return;
   const num=1+Math.floor(4*b);
   for(let j=0;j<num;j++){
    const l=.91*Math.cos(j*2.4+t*6.28),k=.61*Math.sin(j*2.39+t*6.28);
    const ex=x+l,ez=z+k;
    if(!clear(ex,ez,.18,.67))continue;
    const w=.073+.592*n*(1.-j/num);
    put(pebble[(j+Math.floor(11*t))%12],ex,base(ex,ez)-.03*w,ez,w,(.4+.38*n)*w,w*.816,j+6.28*a,.72+.283*b,0,0,.5);
    if(w>.272)stain(ex,ez,w*1.66,.37,0);
   }
  });
 }
 // At Rialto the upper beach is a band of sorted, round, dark pebbles.
 // Arrange small groups around the drift lines with uniformly low contact.
 const south=coast&&Math.abs(cx+52640)<268&&Math.abs(cz+7210)<278;
 if(south||coast&&Math.abs(cx+53440)<570&&Math.abs(cz+9430)<410){
  points(null,cx,cz,64,.84,3218,(x,z,a,b,n,t)=>{
   const shelf=south?x-field.pacific(z)-44:x-berm(z);
   if(x<field.pacific(z)+1.6||shelf>3||!clear(x,z,.2,.23))return;
   const striation=Math.sin(x*.89-z*.51+1.62*Math.sin(z*.51));
   if(a>.316+.17*striation+.26*smooth(-17.,-5.,shelf))return;
   const count=1+Math.floor(3*n);
   for(let j=0;j<count;j++){
    const size=(.042+.17*b*b)*(1.-.21*j);
    const u=x+.349*Math.cos(2.4*j+b*5.),v=z+.34*Math.sin(2.4*j+b*5.);
    put(pebble[(j+Math.floor(11*t))%12],u,base(u,v),v,size,size*(.327+.251*t),size*.791,a*6.+j,.73+.627*n,0,0,.5);
   }
  });
 }
 // Ground-scale details deliberately preserve the edge of each treadway.
 points(null,cx,cz,103,1.15,219,(x,z,a,b,n,t)=>{
  if(!lookup(x,z)||!clear(x,z,.133,.63))return;
  const tide=coast&&h<13?x-field.pacific(z):1e4;
  if(tide<30+4.*n){
   if(tide<5.||a>.041+.217*smooth(10.,31.,tide))return;
   const w=.025+.14*sq(b);
   put(choose(pebble,t),x,base(x,z),z,w,.49*w,.71*w,6.28*n,.83+.41*n,0,0,.48);
   return;
  }
  if(patch.grove&&x> -2560&&x< -1420&&z>26654&&z<27045){
   if(a>.37)return;
   const s=.34+.67*b;
   put('litter0',x,base(x,z)+.012,z,s,s,s,6.283*t,.91+.27*n,0,0,.45);
  }else if(a<(arid?.254:.44)){
   const type=arid?choose(shoulder,n):choose(tuft,n);
   const s=arid?.27+.91*b:.177+.735*b;
   put(type,x,base(x,z)-.011,z,s,s,s,6.283*t,.82+.324*n,0,0,.41);
   if(b>.55)stain(x,z,.78*s,.27,0);
  }else if(n<.35&&t<.607){
   const w=.051+.54*sq(b);
   put(choose(pebble,a),x,base(x,z),z,w,.57*w,.72*w,6.283*n,.72+.398*n,0,0,.55);
  }
 });
 for(const entry of displays){
  const [name,x,z,w,ht,d,yaw,dy=0,tone=1,radius=0,top=0,level,visible]=entry;

  const first=actors.length;
  put(name,x,level==null?base(x,z)+dy:level-field.datum,z,w,ht,d,yaw*Math.PI/180,tone,level==null?radius:0,top,.81);
  if(first===actors.length)continue;
  if(visible)horizon.push(first,visible);
  stain(x,z,Math.max(1,w),.6,0);
  if(name==='bursage'||name==='blackbrush')stain(x+ht*.47,z-ht*.18,w*1.36,.32,1);
  if(name.startsWith('pine')||name.startsWith('maple')){
   stain(x,z,6.73*w,.39,2);stain(x,z,4.05*w,.71,0);
   stain(x+10.1*ht,z-2.27*ht,8.5*w,.61,1);
   stain(x+17.62*ht,z-4*ht,7.3*w,.48,1);
  }
  if(name.startsWith('rock')){
   stain(x,z,(w+d)*.721,.43,2);stain(x+ht*.632,z-ht*.124,(w+d)*.71,.566,1);
  }
 }
 if(code==='YOSE'){
  atGrove(cx,cz,put,colliders,stain,base,clear);
  atPoint(cx,cz,put,colliders,stain,base,field.datum);
  atPass(cx,cz,put,colliders,stain,base);
  passage(cx,cz,put,colliders,stain,base);
  if(Math.hypot(cx+4957,cz-3042)<7890)put('bridalveil',-4957,254,3042,1,1,1,0,1);
 }
 if(arid){
  landmarks(cx,cz,put,colliders,stain,base);
  pitches(cx,cz,put,colliders,stain,base,field.datum);
  welcome(cx,cz,put,colliders,stain,base,field.kit.arms);
  furniture(cx,cz,put,colliders,stain);
  twinFurniture(cx,cz,put,colliders,stain,base,field.datum);
 }
 if(patch.garden)boardwalk(cx,cz,put,stain);
 if(coast&&cx>29600&&cx<31200)stair(cx,cz,put,colliders,stain,base,field.datum);
 if(patch.falls)gorgeForest(cx,cz,base,put,stain);
 if(patch.falls)fallScene(cx,cz,put,colliders,stain,base,field.datum,clear);
 if(coast)crossing(cx,cz,put,colliders,stain,field.datum);
 if(coast)tidalRocks(cx,cz,field.datum,put,colliders,stain);
 const blockers=neighbours(actors,rocks);
 return {blockers,horizon:new Uint32Array(horizon),actors:new Float32Array(actors),colliders:new Float32Array(colliders),shadows};
}
