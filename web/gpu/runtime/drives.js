// Selected drives on the same public road lines as the map, road material
// and collision. No tracks are made for these. The onboard driver gets only
// a steering reference and target speeds. The player can take over at any time.
import {mesaDrive} from './mesa.js';
import {redwoodRoute} from './mariposa.js';
import {solRoute} from './solduc.js';
import {ridgeDrive} from './hurricane.js';
import {pointLine} from './glacier.js';
import {twinLine} from './twin.js';
import {gardenLine} from './garden.js';
import {keysTour} from './keys.js';
import {clamp,smooth} from './land.js';
const drives={
 westGate:{name:'Park Boulevard',title:'Through West Entrance',length:1138,heading:1.658,gate:true},
 northGate:{name:'Utah Trl',title:'Through North Entrance',length:925,heading:3.133,gate:true},
 southGate:{name:'Cottonwood Springs',title:'South Entrance to Bajada',length:814,heading:.144,gate:true},
 grove:{title:'Mariposa Grove Road'},
 giant:{title:'Big Trees Loop to Grizzly Giant'},
 tunnelTree:{title:'Through the California Tunnel Tree'},
 sol:{title:'Up the Sol Duc Valley'},
 falls:{title:'Forest path to Sol Duc Falls'},
 hurricane:{title:'Hurricane Ridge to Hurricane Hill'},
 glacier:{title:'Glacier Point Road to Half Dome view'},
 valley:{name:'Park Boulevard',title:'Hidden Valley to Skull Rock',length:14705,heading:2.17},
 mora:{name:'Mora Road',title:'Over the Dickey to Rialto Beach',length:1584,heading:-1.38},
 pass:{name:'Tioga Road',title:'South from Tioga Pass',length:1385,heading:-3.084},
 arch:{title:'Twin Tanks to Arch Rock'},
 heart:{title:'Heart Rock spur'},
 garden:{title:'Cholla Cactus Garden'},
 keys:{name:'Keys View',title:'Climb to Keys View',heading:-2.919},
 bend:{name:'Park Boulevard',title:'West to Skull Rock',length:4390,heading:-2.27},
 crescent:{name:'US 101',title:'Lake Crescent',length:4030,heading:-1.75},
 wawona:{name:'Wawona Road',title:'East to Tunnel View',length:1411,heading:1.604},
 tenaya:{name:'Tioga Road',title:'Tenaya Lake',length:3210,heading:.96}
};
const distance=(a,b)=>Math.hypot(b.x-a.x,b.z-a.z);
const ahead=(a,b)=>Math.atan2(b.x-a.x,a.z-b.z);
const way=(a,b,t)=>({x:a.x+(b.x-a.x)*t,z:a.z+(b.z-a.z)*t});
function line(park,stop,trip){
 // Start within two metres of the named alignment and use the authored
 // bearing to resolve which direction to take. Cross only short splits of
 // this particular line (junctions and survey segmentation).
 const near=park.nearest(stop.x,stop.z,stop.mode==='pass'?4:2,5);
 if(!near||park.meta.names[near.way.name]!==trip.name)throw Error('Missing road at '+stop.name);
 const out=[{x:near.x,z:near.z}];
 const {x,z,dx,dz}=near.way;
 const direction=dx*Math.sin(trip.heading)-dz*Math.cos(trip.heading);
 let prev=direction>0?{x:x+dx,z:z+dz}:{x,z};
 let n=distance(out[0],prev),bearing=trip.heading;
 if(n>.01)out.push(prev);
 for(let count=0;count<3500&&n<trip.length;count++){
  let best=null,score=Infinity;
  for(const v of park.nearby(prev.x,prev.z,5)){
   if(v.kind!==near.way.kind)continue;
   // Utah Trail becomes Park Boulevard at the north monument.
   if(v.name!==near.way.name&&!(stop.mode==='northGate'&&park.meta.names[v.name]==='Park Boulevard'))continue;
   if(stop.mode==='northGate'&&n>23&&park.meta.names[v.name]==='Utah Trl')continue;
   const end={x:v.x+v.dx,z:v.z+v.dz};
   const d0=distance(v,prev),d1=distance(end,prev);
   if(Math.min(d0,d1)>4.1||Math.max(d0,d1)<.3)continue;
   const next=d0<d1?end:{x:v.x,z:v.z};
   const point=ahead(prev,next),angle=Math.cos(bearing-point);
   if(angle<.36)continue;
   const rank=Math.min(d0,d1)+.85*(1-angle);
   if(rank<score){score=rank;best={next,point}}
  }
  if(!best)break;
  const len=distance(prev,best.next);
  bearing=best.point;
  if(n+len>trip.length)best.next=way(prev,best.next,(trip.length-n)/len);
  n+=Math.min(len,trip.length-n);
  out.push(best.next);prev=best.next;
 }
 if(n<trip.length-1)throw Error('Disconnected alignment on '+trip.name+' after '+Math.round(n)+' m');
 return out;
}
function regular(points,step){
 const span=[0];
 for(let i=1;i<points.length;i++)span.push(distance(points[i-1],points[i])+span[i-1]);
 const end=span.at(-1),count=Math.ceil(end/step),spacing=end/count;
 let t=1;
 const values=Array.from({length:count+1},(_,i)=>{
  const s=Math.min(end,i*spacing);
  while(t<points.length-1&&s>span[t])t++;
  return way(points[t-1],points[t],(s-span[t-1])/(span[t]-span[t-1]));
 });
 return {end,spacing,values};
}
function fit(values,k){
 // Three small box filters approximate a soft steering line through bends.
 // Continue the tangent before and after each end so the launch is stable.
 const a=values[0],b=values.at(-1),m=values.length-1;
 const at=i=>i<0?way(a,values[k],i/k):i>m?way(b,values[m-k],(m-i)/k):values[i];
 const v=2*k+1;
 let x=0,z=0;
 for(let i=-k;i<=k;i++){const p=at(i);x+=p.x;z+=p.z}
 return values.map((_,i)=>{
  const p={x:x/v,z:z/v},add=at(i+k+1),sub=at(i-k);
  x+=add.x-sub.x;z+=add.z-sub.z;
  return p;
 });
}
export function excursion(park,stop){
 const mesa=park.meta.regionOnly;
 const trip=mesa?mesaDrive(park,stop):drives[stop.mode];if(!trip)return;
 const crest=stop.mode==='keys';
 const twin=stop.mode==='arch'||stop.mode==='heart';
 const sol=stop.mode==='sol',falls=stop.mode==='falls';
 const grove=stop.mode==='grove',giant=stop.mode==='giant',carriage=stop.mode==='tunnelTree';
 const loop=giant||carriage||stop.mode==='garden'||twin||falls;
 const point=stop.mode==='glacier';
 const ridge=stop.mode==='hurricane';
 const center=mesa?trip.path:grove||giant||carriage?redwoodRoute(park,stop):sol||falls?solRoute(park,stop):twin?twinLine(park,stop):ridge?ridgeDrive(park,stop):point?pointLine(park,stop):loop?gardenLine(park,stop):crest?keysTour(park,stop):line(park,stop,trip);
 const beach=stop.mode==='mora';
 if(beach){
  // Leave the road on the gravel lot. The last 30 m are a kart line
  // through a break between the drift logs, not a mapped public road.
  for(const [x,z] of [[-52616,-7222],[-52619,-7217],[-52623,-7214.1],
      [-52631,-7213],[-52636,-7212],[-52641.5,-7209.6],[-52647.3,-7205.24]])center.push({x,z});
 }
 const fine=regular(center,.4).values;
 const course=mesa?fit(fit(fine,3),3):grove||ridge?fit(fit(fit(fine,5),5),5):loop?fit(fit(fit(fine,2),2),2):crest?fit(fit(fit(fine,3),3),3):fit(fit(fit(fine,8),8),8);
 const path=course.map((p,i)=>{
  const h=ahead(course[Math.max(0,i-7)],course[Math.min(i+7,course.length-1)]);
  let side=mesa?(stop.mode==='highways'||stop.mode==='cedars'?1.38:.23):1.43;
  if(park.meta.code==='AMBO'&&stop.mode!=='craterRoad')side=1.41;
  if(stop.mode==='dunesTrail')side=0;
  if(beach)side*=clamp((p.x+52607)/19,0,1);
  // Clear the entrance booth in the inbound lane before merging.
  else if(stop.mode==='pass')side+=1.72*clamp((-17565-p.z)/19,0,1);
  else if(stop.mode==='northGate'){
   const island=p.z+7024.88;
   side+=(2.422+island*.0045)*smooth(-39.,-13.,island)*(1-smooth(13.8,40.,island));
  }
  else if(stop.mode==='westGate'){
   // Stay in the first staffed lane. The road centre threads through
   // the divider, so the small offset begins before the split.
   const sideRoad=.33710*(p.x+8132.9)+.94147*(p.z+8261.4);
   side+=.399*smooth(-77,-46,sideRoad)*(1-smooth(26,69,sideRoad));
  }
  else if(ridge)side*=smooth(-12242,-12214,p.z);
  else if(point)side*=smooth(2055,2088,p.z);
  else if(grove)side*=1-smooth(-2580,-2524,p.x);
  else if(loop)side=0;
  else if(crest)side*=clamp((p.x+1273)/18,0,1);
  // The original Hidden Valley hand-painted centre stripe runs east of
  // the survey here. Hold the right lane until the two roads merge.
  else if(stop.mode==='valley'&&i*.4<910)side+=1.2*smooth(145,359,i*.4)*(1-smooth(710,750,p.z));
  return {x:p.x+side*Math.cos(h),z:p.z+side*Math.sin(h)};
 });
 const {end,spacing,values}=regular(path,.42),m=values.length-1;
 const coords=new Float32Array(values.length*3),speed=new Float32Array(values.length);
 const display=[];
 for(let i=0;i<=m;i++){
  const j=Math.max(0,i-12),k=Math.min(i+12,m),p=values[i];
  const chord=distance(values[j],values[k]);
  const arc=(k-j)*spacing;
  const curvature=Math.sqrt(Math.max(0,24*(1-chord/arc)))/arc;
  const pace=Math.sqrt(4.1/Math.max(curvature,.0001));
  speed[i]=clamp(Math.min(pace,Math.sqrt(Math.max(1,(end-i*spacing)*6.2))),1.4,10.9);
  if(stop.mode==='dunesTrail')speed[i]=Math.min(speed[i],6.22);
  if(mesa&&['dugway','ascent','switchbacks'].includes(stop.mode))speed[i]=Math.min(speed[i],8.73,pace*.84);
  if(trip.gate){
   const span=stop.mode==='westGate'?Math.hypot(p.x+8132.9,p.z+8261.4):
    stop.mode==='northGate'?Math.hypot(p.x-12391.49,p.z+7024.88):Infinity;
   speed[i]=Math.min(speed[i],3.44+Math.max(0,i*spacing-21.)*.311,3.173+Math.max(0,span-16)*.291);
  }
  if(stop.mode==='pass')speed[i]=Math.min(speed[i],3.71+Math.max(0,i*spacing-13)*.272);
  if(beach&&i*spacing>1520)speed[i]=Math.min(speed[i],3.02+clamp((end-i*spacing-22)*.089,0,7.6));
  if(sol)speed[i]=Math.min(speed[i],3.9+Math.max(0,end-i*spacing-53)*.094);
  if(grove)speed[i]=Math.min(speed[i],2.96+Math.max(0,end-i*spacing-38)*.12);
  if(carriage)speed[i]=Math.min(speed[i],i*spacing<18||p.z<26742?2.56:3.68);
  else if(giant)speed[i]=Math.min(speed[i],end-i*spacing<39||i*spacing<34?2.63:4.59);
  else if(falls)speed[i]=Math.min(speed[i],end-i*spacing<79?2.52:5.69);
  else if(twin)speed[i]=Math.min(speed[i],i*spacing<22||end-i*spacing<77?3.1:stop.mode==='arch'&&i*spacing<805?5.31:4.21);
  else if(loop)speed[i]=Math.min(speed[i],i*spacing<52?3.35:4.19);
  if(ridge&&p.z< -12210)speed[i]=Math.min(speed[i],p.z< -13750?4.86:6.19);
  if(point&&p.z<2091)speed[i]=Math.min(speed[i],p.z<1855?3.53:5.41);
  if(crest&&p.x< -1320)speed[i]=Math.min(speed[i],p.z>9750?4.4:7.4);
  coords.set([p.x,p.z,i*spacing],i*3);
  if(i%23===0||i===m)display.push(p);
 }
 // Brake in advance of any corner. This changes pedal pressure only.
 for(let i=m-1;i>=0;i--)speed[i]=Math.min(speed[i],Math.sqrt(speed[i+1]**2+5.2*spacing));
 return {
  stop,position:values[0],heading:ahead(values[0],values[6]),last:values[m],span:end,title:trip.title,
  display,tour:new Uint8Array(coords.buffer),pace:new Uint8Array(speed.buffer),segments:guideBounds(coords)
 };
}
// The HUD and the resume action must agree even at a fork. Skip distant
// stretches of the same guide in both queries. Each bounds record covers
// 128 consecutive steering samples (about 54 m).
const stride=128*3;
function guideBounds(points){
 const bounds=new Float32Array(Math.ceil(points.length/stride)*4);
 for(let i=0,j=0;i<points.length;i+=stride,j+=4){
  const end=Math.min(points.length,i+stride);
  let w=Infinity,n=Infinity,e=-Infinity,s=-Infinity;
  for(let k=i;k<end;k+=3){
   w=Math.min(w,points[k]);e=Math.max(e,points[k]);
   n=Math.min(n,points[k+1]);s=Math.max(s,points[k+1]);
  }
  bounds.set([w,n,e,s],j);
 }
 return bounds;
}
export function stationOn(route,x,z,radius=Infinity){
 const samples=new Float32Array(route.tour.buffer),b=route.segments;
 let dist=Infinity,station=0;
 for(let i=0,j=0;i<samples.length;i+=stride,j+=4){
  if(b&&(x+radius<b[j]||z+radius<b[j+1]||x-radius>b[j+2]||z-radius>b[j+3]))continue;
  const end=Math.min(i+stride,samples.length);
  for(let k=i;k<end;k+=3){
   const d=(samples[k]-x)**2+(samples[k+1]-z)**2;
   if(d<dist){dist=d;station=samples[k+2]}
  }
 }
 return {distance:Math.sqrt(dist),station};
}
