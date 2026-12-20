// Run on a staged game or directly on the renderer cache. No game server,
// device or survey downloads. Uses the production geometry worker code.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {gunzipSync} from 'node:zlib';
import {createHash} from 'node:crypto';
import {riverX,riverZ,onBridge,spanHeight} from '../runtime/mora.js';
import {spans,boards} from '../runtime/garden.js';
import {heights} from '../runtime/keys.js';
import {skylight} from '../runtime/skylight.js';
import {plaza,booth,bajada,contactMine,entryLift} from '../runtime/arrivals.js';
import {Field} from '../runtime/contours.js';
import {Banks} from '../runtime/water.js';
import {unpack,contact,roadWidth,surface} from '../runtime/land.js';
import {nursery} from '../runtime/understory.js';
import {placements} from '../runtime/painted.js';
import {Granite} from '../runtime/stone-contacts.js';
import {jumbo} from './jumbo.mjs';
import {campgrounds} from './campgrounds.mjs';
import {testCrowns} from './crowns.mjs';
import {stones} from '../runtime/boulevard.js';
import {stopsFor} from '../runtime/itineraries.js';
import {campSites,laneFor} from '../runtime/camp-index.js';
import {along,across,invert,length,below,onDeck,lining} from '../runtime/wawona.js';
import {excursion,stationOn} from '../runtime/drives.js';
const dir=process.argv[2];
if(!dir)throw Error('Pass the directory containing GPU assets as the first argument');
const json=name=>JSON.parse(readFileSync(join(dir,name+'.json')));
import {unpack as unpackPage} from '../runtime/unpack.js';
function load(params){
 const result=new Uint8Array(params.size);
 let pos=0,chunk=0;
 for(const [url,off,n,w,size,sha] of params.chunks){
  assert.equal(off,pos);
  const blob=readFileSync(join(dir,url));
  assert.equal(blob.length,size);
  assert.equal(createHash('sha256').update(blob).digest('hex'),sha);
  const a=gunzipSync(blob);
  assert.equal(a.length,n*w);
  unpackPage(a,result,off,n,w,params.steps?.[chunk]);
  chunk++;
  pos+=n*w;
 }
 assert.equal(pos,result.byteLength);
 return result;
}
function terrain(code){
 const meta=json(code+'-region'),original=json(code+'-walk'),plots=json(code+'-stands');
 const f=new Field(meta,...['ridges','lines','rim'].map(k=>load(meta.files[k])),original.visit.extent,original.scale);
 for(const e of json(code+'-kit').heights||[])f[e.name]=heights(e,load(e.files));
 if(plots.banks)f.banks=new Banks(load(plots.banks));
 f.kit=nursery({arms:json(code+'-kit').arms,keys:Object.keys(json(code+'-kit').meshes),sites:plots.sites.map(s=>({
  ...s,centers:load(s.centers),samples:load(s.samples)
 }))});
 return f;
}
// Compare every shared vertex, including the mask and the vegetation sample.
// Only two rows of edges are retained even on the largest park.
function edges(table,width){
 const south=new Map(),east=new Map();
 let seams=0;
 for(const [num,spec] of Object.entries(table)){
  const i=Number(num);
  const p=unpack(load(spec),257);
  const v=k=>p.q[k]*65536+p.c[k]*256+p.cover[k];
  const edge=(off,stride)=>Array.from({length:257},(_,j)=>v(off+stride*j));
  if(i%width&&east.has(i-1)){
   assert.deepEqual(edge(0,257),east.get(i-1),'west seam '+i);
   seams++;
  }
  if(south.has(i-width)){
   assert.deepEqual(edge(0,1),south.get(i-width),'north seam '+i);
   seams++;
  }
  east.delete(i-1);south.delete(i-width);
  if(table[i+width])south.set(i,edge(256*257,1));
  if((i+1)%width&&table[i+1])east.set(i,edge(256,257));
 }
 return seams;
}
function patch(f,x,z){
 const key=f.cell(x,z);
 f.pages.clear();
 for(let j=-1;j<=1;j++)for(let i=-1;i<=1;i++){
  const k=key+j*f.width+i;
  if(f.meta.cells[k])f.pages.set(k,unpack(load(f.meta.cells[k]),257));
 }
 const near=f.lookout&&Math.abs(x+1412)<720&&Math.abs(z-9804)<720;
 const north=f.strait&&Math.max(Math.abs(x-31660),Math.abs(z+12555))<4768;
 if(north)f.pages.set('strait',f.strait);
 if(near)for(const k of ['lookout','skyline'])f.pages.set(k,f[k]);
 if(f.garden&&Math.abs(x-22488)<700&&Math.abs(z-9745)<700)f.pages.set('garden',f.garden);
 for(const name of ['twin','tioga','mariposa','solduc','mora','rialto','glacier','hurricane','hillrise','ridgecenter','hillsummit']){
  const s=f[name];
  if(s&&x>=s.x-476&&z>=s.z-476&&x<=s.x+s.width+476&&z<=s.z+s.height+476)f.pages.set(name,s);
 }
 const p=f.build(x,z);
 assert(p.alt.every(Number.isFinite)&&p.vegetation.actors.every(Number.isFinite));
 assert.equal(p.vegetation.actors.length%10,0);
 const {actors,blockers,horizon}=p.vegetation;
 assert.equal(horizon.length%2,0);
 for(let i=0;i<horizon.length;i+=2){
  assert(horizon[i]<actors.length&&horizon[i]%10===0&&horizon[i+1]>0,'Invalid skyline range');
  if(i)assert(horizon[i]>horizon[i-2],'Skyline out of order');
 }
 const start=f.kit.ids.get('rock0'),end=Math.max(...[...f.kit.ids].filter(([name])=>/^rock\d+$/.test(name)).map(([,i])=>i));
 assert(blockers.every(Number.isFinite)&&blockers.length%8===0&&blockers.length<=32768*8);
 for(let i=0;i<actors.length;i+=10){
  const tag=actors[i+9];
  if(tag<1||actors[i]<start||actors[i]>end)continue;
  assert(Number.isInteger(tag));
  assert((tag&15)<=10&&((tag>>4)+(tag&15))*8<=blockers.length,'bad granite neighbour index');
 }
 assert.equal(p.vegetation.colliders.length%5,0);
 assert.equal(p.blocks.length,north?472:near?436:f.meta.code==='JOTR'?304:376);
 return p;
}
const snap=x=>Math.round(x/64)*64;
function checkPlace(f,c){
 const [name,x,z,w,,d,yaw,,,r]=c;
 assert(f.kit.ids.has(name),name);
 const gap=(x,z,body)=>{
  const road=f.nearest(x,z,body+6,4),path=f.nearest(x,z,body+2,1);
  const desc=f.meta.code+' '+name+' @ '+x+', '+z;
  if(road)assert(road.distance>=roadWidth(road.way.kind)+body+.12,desc+' intersects a road');
  if(path?.way.kind===1)assert(path.distance>=body+1,desc+' intersects a trail');
 };
 gap(x,z,name.startsWith('rock')?Math.max(w,d)*.483:r>0?r+.334:Math.max(w,d)*.233);
 if(name.startsWith('log')&&name!=='log0'){
  const a=yaw*Math.PI/180;
  for(const k of [-2.45,-1.4,1.4,2.27])gap(x+k*w*Math.cos(a),z+k*w*Math.sin(a),.44*d);
 }
}
function drive(f,stops){
 const routes=stops.map(stop=>excursion(f,stop)).filter(Boolean);
 assert.equal(routes.length,{JOTR:9,OLYM:5,YOSE:7}[f.meta.code]);
 return routes.map(route=>testDrive(f,route));
}
// Test the published approaches at crossing points, including non-perpendicular
// spurs ending inside the highway. Sample both travelled lanes and the turn.
function testJunctions(f){
 const found=new Set();
 for(const line of f.roads){
  if(line.kind!==4&&line.kind!==5)continue;
  for(const i of [0,line.xy.length-2]){
   const x=line.xy[i],z=line.xy[i+1],hit=f.nearest(x,z,1.2,6);
   if(!hit||!f.inside(x,z))continue;
   const name=[x,z].join(',');
   if(found.has(name))continue;
   found.add(name);
   const u=Math.round(x/64)*64,v=Math.round(z/64)*64;
   f.trace(u,v);
   const zone={x:u,z:v,mask:f.road};
   const r=hit.way,a=r.dx*Math.sqrt(r.inv),b=r.dz*Math.sqrt(r.inv);
   for(const d of [-3,-1.8,0,1.8,3]){
    const px=hit.x+d*b,pz=hit.z-d*a;
    assert.equal(surface(zone,px,pz),5,'Side road cut highway at '+name+' offset '+d);
   }
   const k=4*((256+Math.round(z)-v)*512+256+Math.round(x)-u);
   assert(f.junctions[k]>=191&&f.junctions[k+6-line.kind]>=232,'Missing junction at '+name);
  }
 }
 assert(found.size>=20);
 if(f.meta.code==='JOTR'){
  f.trace(8000,896);
  const zone={x:8000,z:896,mask:f.road};
  for(const d of [0,1,2,3,4,5,6,7,8,9]){
   const kind=surface(zone,8003.9+d*.307,876.8-d*.952);
   assert.equal(kind,d<=3?5:6,'Desert Queen Mine wheel contact at '+d);
  }
 }
 console.log(f.meta.code,'junctions',found.size);
}
function testBoundaries(f){
 const kit=json('JOTR-kit');
 const station=(name,u,v,level,plant)=>{
  const p=patch(f,snap(u),snap(v));
  const {actors,colliders}=p.vegetation;
  const find=(k)=>{
   const id=f.kit.ids.get(k);
   assert(id!=null,'Absent mesh '+k);
   for(let i=0;i<actors.length;i+=10)if(actors[i]===id)return actors.slice(i+1,i+10);
   assert.fail('Not placed '+k)
  };
  find(plant);
  const [x,y,z]=find('gateEntry');
  assert(Math.abs(f.datum+y-level)<.11,'Incorrect monument grade at '+name);
  for(const part of ['In','Out']){
   const key='gate'+name+part;
   const [a,b,c,,,,yaw]=find(key),co=Math.cos(yaw),si=Math.sin(yaw);
   const arm=kit.arms[key];
   assert(arm.length>57&&arm.length<132);
   for(const [dx,dz,r,h] of arm){
    const px=a+co*dx-si*dz,pz=c+si*dx+co*dz;
    const exposed=h+b-contact(p,px,pz);
    assert(exposed>.18&&exposed<1.33,name+' wall exposure '+exposed+' at '+px+' / '+pz);
    let hit=false;
    for(let i=0;i<colliders.length;i+=5){
     if(Math.hypot(colliders[i]-px,colliders[i+1]-pz)<.012&&
       Math.abs(r-colliders[i+2])<.005&&Math.abs(b+h-colliders[i+3])<.012){hit=true;break}
    }
    assert(hit,name+' '+part+' missing wall contact');
   }
  }
  const near=f.nearest(x,z,30,6);
  assert(near?.distance>7.9&&near.distance<11.2);
  for(let t=-28;t<=25;t++){
   const a=Math.atan2(near.way.dx,-near.way.dz);
   const lane=f.nearest(near.x+t*Math.sin(a),near.z-t*Math.cos(a),8,6);
   assert(lane,name+' truncated highway');
   assert.equal(surface(p,lane.x,lane.z),5);
   for(let i=0;i<colliders.length;i+=5)assert(
    Math.hypot(colliders[i]-lane.x,colliders[i+1]-lane.z)>colliders[i+2]+3.03,
    name+' masonry or planting blocks the lane at '+t);
  }
 };
 station('West',-8752,-8693,1069.56,'joshua3');
 station('North',12390,-7156,862.64,'cholla1');
 station('South',34589,37270,549.79,'whip');
 assert(kit.meshes.gateEntry[0][0]>kit.meshes.gateEntry[1][0]*8);
}

function stationLane(q,p,lane,lo,hi,width){
 const {colliders}=p.vegetation;
 let h;
 for(let j=0;j<=Math.round((hi-lo)*4);j++){
  const t=lo+j*.25,u=lane(t);
  const [x,z]=q.at(u,t);
  const y=contact(p,x,z)+entryLift(x,z);
  assert(h==null||Math.abs(h-y)<.061,'step at '+u+'/'+t);
  h=y;
  for(const shift of [-width,0,width]){
   const [a,b]=q.at(u+shift,t);
   assert.equal(surface(p,a,b),5,'asphalt at '+(u+shift)+'/'+t);
   assert.equal(entryLift(a,b),0,'curb lies in marked lane at '+(u+shift)+'/'+t);
   assert(Math.abs(contact(p,a,b)-y)<.079,'crossfall at '+(u+shift)+'/'+t);
  }
  for(let i=0;i<colliders.length;i+=5){
   assert(Math.hypot(x-colliders[i],z-colliders[i+1])>width+colliders[i+2],
    'blocked at '+u+'/'+t+' by '+colliders[i]+','+colliders[i+1]);
  }
 }
}
function testWaysides(f){
 for(const [q,id,drive] of [
  [bajada,'stationBajada',[[34551.9,36672],[34562,36665],[34564.6,36656],[34564.3,36630],
     [34564.1,36607],[34561.7,36600],[34548.59,36596.76]]],
  [contactMine,'northKiosk',[[12753,-6515.46],[12748.4,-6504],[12751.6,-6497.3],[12760,-6497],[12766.68,-6508.61]]]
 ]){
  const p=patch(f,snap(q.x),snap(q.z));
  const {actors,colliders}=p.vegetation;
  assert(actors.some((v,i)=>i%10===0&&v===f.kit.ids.get(id)),id);
  const footing=contact(p,q.x,q.z)+f.datum;
  assert(Math.abs(footing-q.level)<.024,'floating pad at '+id);
  assert.equal(entryLift(q.x,q.z),.08);
  let y;
  for(let j=1;j<drive.length;j++){
   const [u,v]=drive[j-1],[a,b]=drive[j];
   const n=Math.ceil(Math.hypot(a-u,b-v)*5);
   for(let i=0;i<=n;i++){
    const x=u+(a-u)*i/n,z=v+(b-v)*i/n;
    assert.equal(surface(p,x,z),5,'unpaved gap at '+id);
    const top=contact(p,x,z)+entryLift(x,z);
    assert(y==null||Math.abs(top-y)<.041,'bad access grade at '+id);
    y=top;
    for(let m=0;m<colliders.length;m+=5){
     assert(Math.hypot(x-colliders[m],z-colliders[m+1])>colliders[m+2]+1.54,'blocked access at '+id);
    }
   }
  }
 }
}

function testPlaza(f){
 const island=patch(f,snap(booth.x),snap(booth.z));
 for(const side of [-1,1])stationLane(booth,island,t=>{
  let v=Math.min(1,Math.max(0,(Math.abs(t)-13)/25));v=v*v*(3-2*v);
  return side*(3.631-1.89*v)-v*(.198+t*.004);
 },-39,40,1.194);
 for(const i of [0,4,10])assert(entryLift(...booth.at(.31,i))>.12);
 for(const id of ['stationFlag','northBooth','northIsland','northPanels','ocotillo0']){
  assert(island.vegetation.actors.some((n,j)=>!(j%10)&&n===f.kit.ids.get(id)),id+' missing at North');
 }
 const p=patch(f,snap(plaza.x),snap(plaza.z));
 for(const u of [2.755,10.26,15.46,-4.882,-9.229]){
  stationLane(plaza,p,t=>u+(u< -8?.1*Math.max(0,-29-t):0),u===15.46?-30:-44,u===15.46?21:24,1.342);
 }
 const {actors,colliders}=p.vegetation;
 for(const [name,count] of [['westSteel',2],['westTandem',4],['westBollard',18],['westKiosk',1],['westOpen',1]]){
  assert.equal(actors.filter((id,i)=>i%10===0&&id===f.kit.ids.get(name)).length,count);
 }
 for(const u of [-1,6.51]){
  for(const t of [-7.35,7.35,-21.4]){
   const [x,z]=plaza.at(u,t);
   assert(entryLift(x,z)>.12);
   let blocks=0;
   for(let i=0;i<colliders.length;i+=5)if(Math.hypot(colliders[i]-x,colliders[i+1]-z)<1.85&&colliders[i+4]===0)blocks++;
   assert(blocks>=3,'booth missing perimeter');
  }
 }
}
function testParkBoulevard(f){
 // Samples in parking bays, a turn, and undisturbed islands. The same
 // half-metre mask is consumed by the kart, plants and the road shader.
 for(const [x,z,tar,soil] of [
   [704,2816,[[724,2821],[713,2833],[733,2830],[750,2850],[724,2885]],[[701,2855],[708,2801]]],
   [2496,1792,[[2454,1771],[2468,1758],[2477,1745]],[[2485,1771],[2504,1784]]],
   [3264,1280,[[3215,1308],[3269,1323],[3301,1317]],[[3215,1286],[3260,1274],[3325,1318]]]
 ]){
  const a=patch(f,x,z);
  for(const [u,v] of tar)assert.equal(surface(a,u,v),5);
  for(const [u,v] of soil)assert.equal(surface(a,u,v),0);
 }
}
function testSheepPass(f){
 const count=(patch,name)=>patch.vegetation.actors.filter((val,i)=>i%10===0&&val===f.kit.ids.get(name)).length;
 const pass=patch(f,4352,1408);
 assert.equal(count(pass,'stationSwing'),2);
 const camp=patch(f,4736,1600);
 for(const [name,n] of [['stationSheep',1],['stationPlanks',1],['stationPassVault',6],
    ['stationTable',18],['stationGrill',6],...Array.from({length:6},(_,i)=>['stationGroup'+(i+1),1])]){
  assert.equal(count(camp,name),n,'Missing Sheep Pass fixture '+name);
 }
 assert.equal(surface(camp,4684,1609.5),5);
 assert.equal(surface(camp,4730,1633),6);
 for(const p of [pass,camp]){
  const blockers=p.vegetation.colliders;
  for(let i=0;i<blockers.length;i+=5){
   const [x,z,r]=blockers.subarray(i,i+3);
   const lane=f.nearest(x,z,8,4);
   if(lane)assert(lane.distance>roadWidth(lane.way.kind)+r,'Obstruction in Sheep Pass approach '+x+','+z);
  }
 }
 const tour=patch(f,7936,960);
 for(const name of ['stationPassVault','stationGuide','stationBox','stationGuideKerb'])assert.equal(count(tour,name),1);
 // The far edge of the stopping apron extends beyond the road grade
 // buffer. Check every vertex around the post, map and vault.
 for(let z=940;z<=985;z++)for(let x=7956;x<=7980;x++){
  const y=contact(tour,x,z)+f.datum;
  assert(y>1348.9&&y<1350.62,'Geology Tour apron grade '+x+','+z+' at '+y);
 }
 assert.equal(surface(tour,7964,968),6);
 const way=f.roads.filter(s=>f.meta.names[s.name]==='Geology Tour Road');
 assert.equal(way.length,1);
 const {xy}=way[0];
 let distance=0,joins=0,zone=tour;
 for(let i=2;i<xy.length;i+=2){
  const x0=xy[i-2],z0=xy[i-1],dx=xy[i]-x0,dz=xy[i+1]-z0;
  const length=Math.hypot(dx,dz),n=Math.ceil(length);
  assert(length>.1);
  for(let j=0;j<n;j++){
   if(distance+length*j/n<7)continue;
   const x=x0+dx*j/n,z=z0+dz*j/n;
   if(Math.max(Math.abs(x-zone.x),Math.abs(z-zone.z))>198){
    const u=snap(x),v=snap(z);
    f.trace(u,v);
    zone={x:u,z:v,mask:f.road};
   }
   assert(f.inside(x,z));
   assert.equal(surface(zone,x,z),6,'Broken gravel lane at '+x+','+z);
  }
  if(xy[i]===xy.at(-2)&&xy[i+1]===xy.at(-1))joins++;
  distance+=length;
 }
 assert.equal(joins,2,'Pleasant Valley loop is disconnected');
 assert(distance>18500&&distance<18800);
 console.log('Sheep Pass, Geology Tour Road',Math.round(distance),'metres');
}
function testGranite(f){
 const profile=json('JOTR-kit').files;
 const s=new Granite(load(profile.stoneCaps),stones,f.datum,load(profile.arches));
 // The small survey inside Hidden Valley uses the same surface and
 // collision data as an outer streaming patch, with no doubled stands.
 const loop=patch(f,768,-64);
 for(const [x,z] of [[768,-117],[814,-100],[776,-118]])
  assert.equal(surface(loop,x,z),0,'Lost Intersection Rock island');
 for(const [x,z] of [[780,-127],[803,-125],[794,-108],[776,-96]])
  assert.equal(surface(loop,x,z),5,'Missing Intersection Rock parking');
 assert(Math.abs(s.height(764.60,-44.42)+f.datum-1320.6)<.38,'Intersection Rock summit drift');
 const adjacent=patch(f,1088,-64);
 const names=['rock28','stationVault','stationPhone','stationNotices','stationRock'];
 for(const name of names){
  const id=f.kit.ids.get(name);
  assert.notEqual(id,undefined);
  const matches=p=>p.vegetation.actors.filter((val,i)=>i%10===0&&val===id).length;
  assert.equal(matches(loop),1,'Expected one '+name+' at Intersection Rock');
  assert.equal(matches(adjacent),0,'Duplicated starter '+name+' on district boundary');
 }
 const lot=patch(f,13760,2624);
 for(const [x,z]of [[13745,2667],[13761,2610],[13768,2611]])assert.equal(surface(lot,x,z),0,'Lost Twin Tanks island');
 for(const [x,z]of [[13749,2643],[13754,2632],[13782,2604]])assert.equal(surface(lot,x,z),5,'Missing Twin Tanks parking');
 const twin=patch(f,14400,3008);
 for(let x=14424;x<14437;x+=.1){
  const z=3036.45+(x-14422)*.069,h=contact(twin,x,z),shift={};
  assert.equal(s.push(x,z,.374,h+.144,0,shift),x,'Blocked arch approach');
  assert.equal(shift.clipZ,z);
  assert(s.height(x,z,h+.97)<h,'Camera in rock');
  if(x>14430&&x<14431.9)assert(s.height(x,z)>h+4,'No arch overhead');
 }
 assert(s.height(14623,2819)+f.datum>1177.44);
 assert(s.height(14431,3033)+f.datum>1173.1);
 // Every independent block has a non-empty cap. Check the highest visible
 // surfaces at the Cap, Hall of Horrors and the two Ryan Mountain shoulders.
 for(const [,x,z] of stones)assert(s.height(x,z)>-1000,'Missing granite at '+x+','+z);
 for(const [x,z,expected] of [[754.5,2752,1333.7],[2251,1751,1343],[2338,1611,1347],
     [2318,1840,1346],[3388,1301,1364],[3419,1303,1363],[3227,1476,1381],[3392,1471,1385]]){
  const h=s.height(x,z);
  assert(Math.abs(h+f.datum-expected)<2.25,'Granite height at '+x+','+z);
  assert.equal(s.support(x,z,h-4,h+.3),h,'Missed landing shelf');
  assert.equal(s.support(x,z,h-4,h-1),h-4,'Teleported up a cliff');
 }
 // The crack below Headstone is clear of its neighbour, even though a
 // single survey grid cell can include both. Use the actual tire surfaces.
 for(const [x,z,y] of [[1792.84,3346.52,1348.43],[1800.75,3358.92,1341.96]]){
  assert(Math.abs(s.height(x,z)+f.datum-y)<.27,'Headstone summit');
 }
 assert(s.height(1795.5,3355.4)+f.datum<1332.5,'Filled the saddle under Headstone');
 const ranch=patch(f,2112,3328);
 for(const [x,z] of [[2076,3346],[2082,3345],[2088,3344]]){
  assert(Math.abs(contact(ranch,x,z)+f.datum-1332.487)<.103,'Ranch footing under ground');
 }
 assert.equal(surface(ranch,2070.23,3408.21),1,'Missing worn track above Ryan Ranch');
 for(const name of ['horseRanch','horseSnag']){
  assert(ranch.vegetation.actors.some((id,i)=>i%10===0&&id===f.kit.ids.get(name)),name);
 }
 for(const [x,z] of [[724.5,2210],[1984,2482]]){
  assert.equal(surface(patch(f,snap(x),snap(z)),x,z),5,'Lost Horse or water station apron');
 }
 // 2017 3DEP high returns. Check both the placed caps and the streaming
 // distance at the boundary viewpoint. The tyre test uses the same caps.
 for(const [sx,sz,peaks] of [[-8762,-8690,[[-8318.27,-8063.72,1140.59],[-8337.44,-8044.76,1151.79],
      [-8379.78,-8038.57,1143.15],[-8527.12,-8063.79,1166.51],[-8639.59,-8118.5,1147.25],[-8673.25,-8127.07,1159.43]]],
    [12387,-7163,[[11992.54,-6433.73,958.31],[11979.3,-6468.36,967.84],[12031.93,-6643.86,927.03],
      [12017.12,-6663.61,918.59],[11982.91,-6664.41,920.58],[11887.79,-6564.96,956.81],[11854.92,-6577.49,954.71]]]]){
  const {actors,horizon}=patch(f,snap(sx),snap(sz)).vegetation;
  for(const [x,z,y] of peaks){
   const height=s.height(x,z)+f.datum;
   assert(Math.abs(height-y)<1.0,'Skyline cap '+x+','+z+' '+height+' vs '+y);
   assert(horizon.some((k,j,a)=>j%2===0&&Math.hypot(actors[k+1]-x,actors[k+3]-z)<.02&&
     Math.hypot(x-sx,z-sz)<a[j+1]),'Missing skyline range for '+x+','+z);
  }
 }
 const a=patch(f,768,2752),x=773,z=2780.5,out={};
 const y=contact(a,x,z);
 const moved=s.push(x,z,.42,y+.267,.17,out);
 assert(out.clipZ>2780.69&&out.clipZ<2780.81&&Math.abs(moved-x)<.11,'Approach from the lot');
 assert.equal(s.push(x,z,.42,y+60,.17,out),x);
 assert.equal(out.clipZ,z,'A flyover hit the foot of the face');
}
function paintedLane(path){
 const {extent,size,field}=json('JOTR-walk').visit;
 const buf=load(field);
 // The road is encoded in alpha in 2 × 2 half-metre blocks as in terrain.wgsl.
 const at=(x,z)=>(buf[(z*size+x)*8+3]-128)/16;
 let n=0,sum=0,wrong=0;
 for(let i=0;i<path.length&&path[i+2]<895;i+=3){
  const u=path[i]-extent[0]-.5,v=path[i+1]-extent[1]-.5;
  const x=Math.floor(u),z=Math.floor(v),s=u-x,t=v-z;
  const d=(1-t)*((1-s)*at(x,z)+s*at(x+1,z))+t*((1-s)*at(x,z+1)+s*at(x+1,z+1));
  sum-=d;
  if(d>0)wrong++;
  n++;
 }
 assert(n>2100&&wrong/n<.01&&sum/n>1.28&&sum/n<1.68,'Wrong side of the paint in Hidden Valley');
}
function testDrive(f,route){
 const path=new Float32Array(route.tour.buffer),pace=new Float32Array(route.pace.buffer);
 const p=route.position;
 let point,level;
 if(route.stop.mode==='valley')paintedLane(path);
 const distance={westGate:1136,northGate:927,southGate:814,grove:2691,giant:1188,tunnelTree:138,sol:12676,falls:1339,arch:1052,heart:315,hurricane:5403,glacier:2815,valley:14705,mora:1630,pass:1385,garden:376,keys:2095,wawona:1411,bend:4390,crescent:4030,tenaya:3210};
 assert(Math.abs(route.span-distance[route.stop.mode])<5,route.title+' length');
 assert.equal(path.length,pace.length*3);
 assert(stationOn(route,p.x,p.z).distance<.01);
 assert(stationOn(route,route.last.x,route.last.z).station>route.span-.02);
 // This raster is also used by the kart. Test both approaches and the turn
 // from Park Boulevard to the crossing at the end of the drive.
 let art;
 if(f.meta.code==='JOTR'){
  const t=load(json('JOTR-skull').files.type);
  art=(x,z)=>t[Math.round((z-1480)*2)*2689+Math.round((x-9264)*2)];
  for(const [x,z] of [[9264,2546.35],[10608,1545.78]]){
   const a=patch(f,snap(x),snap(z));
   for(const dz of [-1.6,0,1.6]){
    assert.equal(surface(a,x,z+dz),5);
    assert.equal(art(x,z+dz),5);
   }
  }
 }
 for(let i=0;i<pace.length;i++){
  const x=path[i*3],z=path[i*3+1];
  assert(pace[i]>=1.39&&pace[i]<11);
  assert(i===0||path[i*3+2]>path[i*3-1]);
  if(['westGate','northGate','southGate'].includes(route.stop.mode)){
   const begin=path[i*3+2]<32;
   assert(f.gap(x,z)>(begin?3:12),route.title+' crosses a park boundary');
   const split=route.stop.mode==='northGate'&&Math.abs(z-booth.z)<43;
   assert(f.nearest(x,z,5,5)?.distance<(split?3.94:2.1),route.title+' leaves the highway');
   if(!point||Math.max(Math.abs(point.x-x),Math.abs(point.z-z))>81)point=patch(f,snap(x),snap(z));
   assert.equal(surface(point,x,z),5,'leaves asphalt at '+i);
   assert.equal(entryLift(x,z),0,'hits island at '+i);
   const h=contact(point,x,z),delta=Math.abs(h-(level??h));
   assert(delta<.072,route.title+' step at '+i+' of '+delta);
   level=h;
   const bodies=point.vegetation.colliders;
   for(let k=0;k<bodies.length;k+=5)
    assert(Math.hypot(x-bodies[k],z-bodies[k+1])-bodies[k+2]>1.03,route.title+' obstructed at '+i);
   continue;
  }
  if(route.stop.mode==='pass'&&path[i*3+2]<42){
   assert(f.gap(x,z)>3,route.title+' crosses a park boundary');
   assert(Math.hypot(x-29830.05,z+17596.6)>2.8,'inside station');
   assert(f.nearest(x,z,5,5)?.distance<3.236,'off the entrance lane');
   continue;
  }
  assert(f.gap(x,z)>12,route.title+' crosses a park boundary');
  if(['giant','grove','tunnelTree'].includes(route.stop.mode)){
   const lanes=route.stop.mode==='grove',at=path[i*3+2];
   assert(f.nearest(x,z,5,1)?.distance<(lanes?1.96:1.014),'Mariposa path departure at '+at);
   if(!point||Math.max(Math.abs(point.x-x),Math.abs(point.z-z))>81)point=patch(f,snap(x),snap(z));
   const h=contact(point,x,z),delta=Math.abs(h-(level??h));
   assert(delta<(lanes?.09:.116),route.title+' step at '+at+' of '+delta);
   level=h;
   if(i%5===0){
    const bodies=point.vegetation.colliders;
    for(let j=0;j<bodies.length;j+=5){
     const limit=bodies[j+2]+.73;
     assert((x-bodies[j])**2+(z-bodies[j+1])**2>limit*limit,route.title+' obstruction at '+at+' near '+bodies[j]+', '+bodies[j+1]);
    }
   }
   if(lanes&&at<2586)assert(f.nearest(x,z,5,5)?.distance<1.87,'Mariposa Grove Road lane at '+at);
   if(!lanes)assert.equal(surface(point,x,z),1,'Mariposa trail surface at '+at);
   continue;
  }else if(route.stop.mode==='falls'||route.stop.mode==='sol'){
   const forest=route.stop.mode==='falls',at=path[i*3+2];
   if(forest&&at<11.04){
    assert(Math.abs(x-7418.41-1.335*(z+10116.68))<.56,'left the trailhead turnout');
   }else if(forest&&at>1281){
    assert(x>8534&&x<8568&&z> -9773&&z< -9738,'left the viewing approach');
   }else assert(f.nearest(x,z,5,forest?1:5)?.distance<(forest?1.52:2.6),'off mapped alignment at '+at);
   if(!point||Math.max(Math.abs(point.x-x),Math.abs(point.z-z))>88)point=patch(f,snap(x),snap(z));
   const k=surface(point,x,z);
   if(forest)assert.notEqual(k,4,'fell into the river at '+at);
   else assert.equal(k,5,'left Sol Duc Hot Springs Road at '+at);
   const h=contact(point,x,z),delta=Math.abs(h-(level??h));
   assert(delta<(forest?.123:.084),'sharp edge at '+at+' of '+delta);
   level=h;
   if(forest||i%10===0){
    const obs=point.vegetation.colliders;
    for(let j=0;j<obs.length;j+=5)assert(Math.hypot(obs[j]-x,obs[j+1]-z)>obs[j+2]+.519,'approach blocked at '+at);
   }
   continue;
  }
  if(route.stop.mode==='hurricane'){
   const at=path[i*3+2];
   if(at<2776)assert(f.nearest(x,z,8,5)?.distance<2.31,'missed the ridge road');
   else assert(f.nearest(x,z,5,1)?.distance<2.54,'missed Hurricane Hill Nature Trail');
   if(!point||Math.max(Math.abs(point.x-x),Math.abs(point.z-z))>90)point=patch(f,snap(x),snap(z));
   assert.equal(surface(point,x,z),5,'unsealed trail at '+at);
   const h=contact(point,x,z);
   assert(Math.abs(h-(level??h))<(at>2784&&at<3589?.038:.118),'ridge grade at '+at);
   level=h;
   const obstacles=point.vegetation.colliders;
   for(let k=0;k<obstacles.length;k+=5){
    if(obstacles[k+3]<h+.05||Math.abs(obstacles[k]-x)>7||Math.abs(obstacles[k+1]-z)>7)continue;
    assert(Math.hypot(obstacles[k]-x,obstacles[k+1]-z)>obstacles[k+2]+.85,'blocked on ridge at '+at);
   }
   continue;
  }
  if(route.stop.mode==='glacier'){
   const at=path[i*3+2];
   if(at<2306)assert(f.nearest(x,z,16,5)?.distance<2.16,'off Glacier Point Road');
   else if(at<2356)assert(x>1433&&x<1448&&z>2003&&z<2054,'off the drop-off apron');
   else assert(f.nearest(x,z,4,1)?.distance<2.22,'off the park footpath');
   if(at<2256)continue;
   if(!point||Math.max(Math.abs(point.x-x),Math.abs(point.z-z))>90)point=patch(f,snap(x),snap(z));
   const h=contact(point,x,z);
   assert(Math.abs(h-(level??h))<.145,'too steep on Glacier Point walk at '+at);
   level=h;
   const obstacles=point.vegetation.colliders;
   for(let k=0;k<obstacles.length;k+=5){
    if(obstacles[k+3]<h+.05||Math.abs(obstacles[k]-x)>7||Math.abs(obstacles[k+1]-z)>7)continue;
    assert(Math.hypot(obstacles[k]-x,obstacles[k+1]-z)>obstacles[k+2]+.85,'blocked at '+at);
   }
   continue;
  }
  if(route.stop.mode==='mora'&&path[i*3+2]>1599){
   assert(x> -52651&&x< -52619&&z> -7219&&z< -7202,'missed the gravel access');
  }else if(route.stop.mode==='arch'&&path[i*3+2]>route.span-27){
   // The unmarked scramble from the mapped loop ends at the west foot.
   // No road ribbon or trail paint is added to this rock.
   assert(x>14420&&x<14426&&z>3011&&z<3037,'outside the gap');
   if(!point)point=patch(f,14400,3008);
   const h=contact(point,x,z);
   if(level!=null)assert(Math.abs(h-level)<.191,'bad rock step');
   level=h;
   if(path[i*3+2]>route.span-23)assert.notEqual(surface(point,x,z),5,'paint on the scramble');
  }else if(route.stop.mode==='arch'||route.stop.mode==='heart'){
   assert(f.nearest(x,z,2,1)?.distance<1.02,route.title+' leaves its mapped trail at '+i);
  }else if(route.stop.mode==='garden'){
   assert(path[i*3+2]<11||f.nearest(x,z,3,1)?.distance<1.23,'leaving garden trail '+i);
  }else if(route.stop.mode==='keys'&&path[i*3+2]>1944){
   assert(f.nearest(x,z,16,1)?.distance<2.41,route.title+' leaves the nature loop');
  }else{
   const valley=route.stop.mode==='valley'&&path[i*3+2]<917;
   assert(f.nearest(x,z,16,5)?.distance<(valley?3.02:2.1),route.title+' leaves the highway');
  }
  if(art&&x>=9264&&x<=10608&&z>=1480&&z<=2696)assert([3,5].includes(art(x,z)));
 }
 return Math.round(route.span);
}
for(const code of ['JOTR','OLYM','YOSE']){
 const f=terrain(code);
 testJunctions(f);
 if(code==='JOTR'){
  testGranite(f);
  testParkBoulevard(f);
  testSheepPass(f);
  testBoundaries(f);
  testPlaza(f);
  testWaysides(f);
  if(!process.env.QUICK||process.env.CAMPS)campgrounds(f,json('JOTR-kit'),patch,load);
 }else if(code==='YOSE'){
  const granite=patch(f,4800,-64);
  for(const [x,z] of [[4776,-56],[4870,-55],[4832,-126]]){
   assert.equal(surface(granite,x,z),0,'Cliff shadow became water');
  }
  assert.equal(surface(patch(f,7040,3200),7023,3210),4,'Lost alpine water');
 }else if(code==='OLYM'){
  assert.equal(surface(patch(f,7680,-21120),7654,-21113),4,'Lost Lake Crescent');
 }
 const grove=testCrowns(json(code+'-walk'),load);
 console.log(code,'native plants',grove);
 const waypoints=stopsFor(code,{});
 const locations=waypoints.filter(p=>p.i>0&&p.mode!=='skull');
 const labels=campSites(f.meta);
 assert.equal(labels.length,code==='JOTR'?517:0);
 if(code==='JOTR'){
  const formation=json('JOTR-skull');
  assert.equal(waypoints.filter(p=>p.camp).length,10);
  const r=Object.assign(Object.create(f),{waypoints});
  const {types}=jumbo(r,formation,load);
  for(const site of labels){
   const arrival=laneFor(r,site);
   assert(arrival&&Number.isFinite(arrival.heading),site.camp+' '+site.id+' has no approach');
   const {x,z}=arrival;
   assert(Math.hypot(x-site.x,z-site.z)<115,arrival.name+' too far');
   if(site.camp==='jumbo')for(let i=0;i<=12;i++){
    const u=x+1.29*Math.sin(i*.524),v=z+1.29*Math.cos(i*.524);
    assert.equal(types[Math.round((v-1480)*2)*2689+Math.round((u-9264)*2)],5,arrival.name+' off the road');
   }
  }
 }
 let seams=0,maxDelta=0,lightingDelta=0;
 const ambient=(patch,x,z)=>{
  const out=new Float32Array(320);
  out[283]=1900;
  skylight({hasRock:code==='JOTR',meta:f.meta,datum:f.datum,patch,stands:{current:patch.vegetation}},x,z,1,out);
  const light=out.slice(296,304);
  assert(light.every(n=>n>=0&&n<=1)&&light[3]>0&&light[6]===1,'Invalid kart lighting');
  return light;
 };
 if(!process.env.QUICK)seams=edges(f.meta.cells,f.width)+edges(f.meta.horizon,f.width/4);
 for(const c of placements[code])checkPlace(f,c);
 for(const {name,x,z,heading,camp} of locations){
  assert(f.inside(x,z),name);
  const cx=snap(x),cz=snap(z);
  const p=patch(f,cx,cz);
  assert.equal(p.inset.byteLength,257*257*4,name+' missing map terrain');
  for(let i=0;i<p.inset.length;i+=4){
   assert(p.inset[i]+p.inset[i+1]+p.inset[i+2]>0&&p.inset[i+3]===255,name+' invalid terrain tint');
  }
  if(camp&&camp!=='black'&&camp!=='indian'){
   // A stationary start must be on the lane with enough room for
   // two seconds of acceleration before the player has to steer.
   for(let d=0;d<=19;d+=.5){
    const u=x+Math.sin(heading)*d,v=z-Math.cos(heading)*d;
    assert([5,6].includes(surface(p,u,v)),name+' leaves road after '+d+' m');
    const c=p.vegetation.colliders;
    for(let j=0;j<c.length;j+=5)assert(Math.hypot(u-c[j],v-c[j+1])>c[j+2]+.76,name+' blocked');
   }
  }
  if(['Keys View','Glacier Point','Grizzly Giant','Mariposa Grove','California Tunnel Tree'].includes(name)){
   // Aim the lens at the landmark but keep the wheels clear of the wall.
   // A straight departure must also fit through the tunnel tree.
   const c=p.vegetation.colliders;
   for(let d=0;d<=25;d+=.2){
    const u=x+Math.sin(heading)*d,v=z-Math.cos(heading)*d;
    for(let j=0;j<c.length;j+=5)
     assert(Math.hypot(u-c[j],v-c[j+1])>c[j+2]+.56,name+' blocked after '+d+' m');
   }
  }
  if(name==='Keys View'){
   assert(Math.abs(contact(p,x,z)+f.datum-1581.48)<.09);
   assert(f.mountains&&f.precision);
   const map=f.approach(-1536,9728,1024);
   const count=[0,0,0,0];
   for(let j=0;j<512;j++)for(let i=0;i<512;i++){
    const a=(j*1024+i)*4,b=a+512*1024*4,c=b+2048;
    if(map[a+3]<200)count[0]++;
    if(map[b+3]<200)count[1]++;
    if(map[c+2])count[2]++;
    if(map[c+3])count[3]++;
   }
   for(const n of count)assert(n>100&&n<260000,'Lookout shadow or land-cover channel empty '+count);
   assert(f.skyline.q[376*1345+230]>3400);
   assert(f.skyline.q[623*1345+338]>3220);
  }else if(name==='Hurricane Hill'){
   assert(f.mountains?.name==='strait'&&f.alpine);
   const relief=f.mountains.q,n=f.mountains.width;
   assert.equal(relief[400*n+613],0,'Strait of Juan de Fuca');
   assert(relief[111*n+476]>210,'Island relief missing');
   assert.equal(surface(p,x,z),5,'summit path');
   assert(Math.abs(contact(p,x,z)+f.datum-1748)<1.13);
  }else if(name==='Glacier Point'){
   assert.equal(f.precision.name,'glacier');
   assert.notEqual(surface(p,x,z),4,'deep water on the overlook');
   assert(Math.abs(contact(p,x,z)+f.datum-2201.756)<.035);
   const pieces=Array.from(p.vegetation.actors).filter((_,i)=>i%10===0);
   assert.equal(pieces.filter(n=>n===f.kit.ids.get('pointHut')).length,1);
   assert.equal(pieces.filter(n=>n===f.kit.ids.get('pointPlaque')).length,1);
   const arm=id=>pieces.filter(n=>n===f.kit.ids.get('pointRail'+id)).length;
   assert(arm(0)+arm(1)+arm(2)>=16);
  }else if(name==='Sol Duc Falls'||name==='Sol Duc Falls Trail'){
   assert.equal(f.precision?.name,'solduc');
   if(name==='Sol Duc Falls Trail'){
    assert.equal(surface(p,x,z),5,'guide must start on pavement');
    const roads=p.vegetation.actors;
    for(const k of ['solMap','solPointer'])assert(roads.some((id,i)=>i%10===0&&id===f.kit.ids.get(k)));
    for(let j=0;j<31;j++){
     const u=x+j*.327,v=z+j*.246;
     assert([1,5].includes(surface(p,u,v)),'gap in trail at '+u);
    }
    for(let xx=7417;xx<=7427;xx+=.25){
     assert.equal(surface(p,xx,-10116),5,'broken seam at the paved turnout');
    }
    const trip=excursion(f,stopsFor('OLYM',{}).find(s=>s.mode==='sol'));
    assert(Math.hypot(x-trip.last.x,z-trip.last.z)<.22,'Sol Duc routes disconnected');
   }else{
    assert.equal(surface(p,x,z),1,name+' clearing datum');
    const ids=Array.from(p.vegetation.actors).filter((_,i)=>i%10===0);
    for(const id of ['Deck','Basalt','Moss','Run','Curtain','Fallen','Spray','Shelter'])assert(ids.includes(f.kit.ids.get('sol'+id)));
    for(let k=-8.5;k<=8.52;k+=.1){
     const u=8545.6,v=-9754.24+k;
     assert.equal(surface(p,u,v),2,'lost footbridge');
     assert(Math.abs(contact(p,u,v)+f.datum-602.43)<.02);
     if(Math.abs(k)<1.25)assert(contact({...p,falls:0},u,v)+f.datum<590.1,'gorge filled in below deck');
    }
    assert.equal(surface(p,8548.1,-9754.24),4);
   }
  }else if(name==='Arch Rock'||name==='Heart Rock'){
   assert.equal(f.precision?.name,'twin');
   assert.equal(surface(p,x,z),1,name+' start is off the nature trail');
   assert(f.nearest(x,z,.25,1)?.distance<.1,name+' missing trail datum');
  }else if(name==='Mariposa Grove'||name==='Grizzly Giant'||name==='California Tunnel Tree'){
   assert.equal(f.precision?.name,'mariposa');
   assert.equal(surface(p,x,z),1,name+' start is off the path');
   assert(f.nearest(x,z,.3,1)?.distance<.1);
   if(name!=='Mariposa Grove'){
    const forest=p.vegetation,ids=Array.from(forest.actors).filter((_,i)=>i%10===0);
    for(const k of ['sequoiaGiant','sequoiaTunnel'])assert.equal(ids.filter(id=>id===f.kit.ids.get(k)).length,1);
    const gap=(u,v)=>{
     const c=forest.colliders;
     let free=20;
     for(let j=0;j<c.length;j+=5)free=Math.min(free,Math.hypot(u-c[j],v-c[j+1])-c[j+2]);
     return free;
    };
    assert(gap(-1568,26804.5)<-4,'Grizzly Giant is hollow');
    for(let t=-5;t<5;t+=.2)assert(gap(-1528.45-t*.197,26720.19+t*.98)>1.18,'Blocked carriage passage at '+t);
    for(const side of [-1,1])assert(gap(-1528.45+side*1.82,26720.1+side*.36)<0);
   }
  }else if(name==='Rialto Beach'||name==='Tunnel View'){
   assert.notEqual(surface(p,x,z),4,name+' wet landing');
  }else assert([5,6].includes(surface(p,x,z)),name+' start is off road');
  const b=p.vegetation.colliders;
  for(let k=0;k<b.length;k+=5)assert(Math.hypot(x-b[k],z-b[k+1])>b[k+2]+.42,name+' is obstructed');
  const dx=Math.abs(Math.sin(heading))>.707?64*Math.sign(Math.sin(heading)):0;
  const dz=dx===0?-64*Math.sign(Math.cos(heading)):0;
  const next=patch(f,cx+dx,cz+dz);
  for(let j=-18;j<=18;j+=3){
   const a=cx+dx/2+j,b=cz+dz/2-j;
   const near=ambient(p,a,b),after=ambient(next,a,b);
   for(let k=0;k<near.length;k++)lightingDelta=Math.max(lightingDelta,Math.abs(near[k]-after[k]));
  }
  for(let i=-27;i<27;i+=2)for(let j=-27;j<27;j+=2){
   const a=cx+dx/2+i,b=cz+dz/2+j;
   maxDelta=Math.max(maxDelta,Math.abs(contact(p,a,b)-contact(next,a,b)));
  }
  if(name==='Cholla Cactus Garden'){
   assert(p.garden);
   // Sample both sills every centimetre, across the kart width.
   for(const [v,end] of [[spans[0],0],[spans.at(-1),1]]){
    const ux=v.dx/v.length,uz=v.dz/v.length;
    for(const side of [-.71,-.4,0,.4,.71]){
     let previous,grade=0;
     for(let i=-250;i<=250;i++){
      const x=v.left+end*v.dx+ux*i*.01+uz*side,z=v.top+end*v.dz+uz*i*.01-ux*side;
      const h=contact(p,x,z);
      if(i>-250)grade=Math.max(grade,Math.abs(h-previous)*100);
      previous=h;
     }
     assert(grade<.21,'boardwalk step at sill '+end+' side '+side+' grade '+grade);
    }
   }
   for(const {left,top,y,dy,dx,dz} of spans){
    for(let t=0;t<1;t+=.065){
     const a=left+t*dx,b=top+t*dz;
     assert.equal(surface(p,a,b),2,'lost timber');
     assert(Math.abs(boards(a,b)-y-t*dy)<.035);
     assert(Math.abs(contact(p,a,b)-y-t*dy)<.077,'sand above deck '+a+' '+b);
     const native=contact({x:p.x,z:p.z,alt:p.alt},a,b);
     assert(native>=y+t*dy-.66,'deck foot above sand');
    }
   }
  }
  if(name==='Indian Cove')assert(p.vegetation.blockers.length>=1200,'missing outcrop occlusion');
  if(name==='Cottonwood Springs'){
   const names=new Set();
   for(let i=0;i<p.vegetation.actors.length;i+=10)names.add(p.vegetation.actors[i]);
   for(const kind of ['smoke','verde','ocotillo0'])assert(names.has(f.kit.ids.get(kind)),kind);
  }
  if(name==='Kalaloch'){
   assert(Math.abs(f.pacific(z)+32716)<9);
   assert.equal(surface(p,x-100,z),4,'ocean');
   assert.notEqual(surface(p,x-62,z),4,'beach');
  }
  if(name==='Rialto Beach'){
   const kit=json(code+'-kit');
   const at=load(kit.focus.files.vb),positions=new Float32Array(at.buffer);
   load(kit.focus.files.ib);
   const ids=new Set();
   for(let i=0;i<p.vegetation.actors.length;i+=10)ids.add(p.vegetation.actors[i]);
   const pieces=Object.entries(kit.focus.meshes);
   assert.equal(pieces.length,4);
   for(let j=0;j<4;j++){
    const [key,shapes]=pieces[j];
    assert(ids.has(f.kit.ids.get(key)),key);
    let h=0;
    for(let i=shapes[0][2];i<shapes[1][2];i++)h=Math.max(h,positions[i*8+1]);
    assert(Math.abs(h-[41.5,49.5,22.,17.2][j])<.3,'Split Rock profile '+key);
   }
   // One continuous lane on the upper strand from the opening view
   // past both stacks. Check for drift logs, water and park cutouts.
   for(let j=0;j<4;j++){
    const reach=patch(f,snap(x+(.375*j*64)),snap(z+j*64));
    for(let t=j*64;t<j*64+64;t++){
     const u=x+t*.367,v=z+t;
     assert(f.gap(u,v)>4,'interrupted beach '+t);
     assert.notEqual(surface(reach,u,v),4,'inland water on beach '+t);
     const bodies=reach.vegetation.colliders;
     for(let k=0;k<bodies.length;k+=5)assert(Math.hypot(u-bodies[k],v-bodies[k+1])>bodies[k+2]+.5,'beach obstructed '+t);
    }
   }
   const bottom=patch(f,snap(-53420),snap(-9420));
   assert.equal(surface(bottom,-53492,-9430),4);
   assert.notEqual(surface(bottom,-53403,-9421),4);
  }
  if(name==='Lake Crescent'){
   for(let m=0;m<19;m++)assert.notEqual(surface(p,7811,-20916-m),4,'false channel by US 101');
   for(let m=22;m<64;m++)assert.equal(surface(p,7811,-20916-m),4,'lake interior');
  }
 }
 if(code==='YOSE'){
  for(let t=-5;t<length+5;t+=3.57){
   for(const offset of [-2.3,1.43]){
    const [x,z]=invert(t,offset);
    assert(Math.abs(along(x,z)-t)<1.e-5&&Math.abs(across(x,z)-offset)<1.e-5);
    assert(below(x,z,true));
    if(t>1&&t<length-1){
     assert(!below(x,z,false),'ridge sent the driver underground');
     const h=onDeck(x,z);
     assert(Math.abs(h-201.53+t*.05-offset*.00694)<.001);
     assert(lining(x,z,h+1.5)<h&&lining(x,z,h+6)>h);
    }
   }
  }
  const pocket=patch(f,snap(-9012),snap(3001));
  for(let offset=-8.85;offset<=1;offset+=.31){
   for(let t=-36;t< -15;t+=.375){
    const [u,v]=invert(t,offset);
    assert.equal(surface(pocket,u,v),5,'surface in pullout '+t+'/'+offset);
    const pieces=pocket.vegetation.colliders;
    for(let j=0;j<pieces.length;j+=5)assert(Math.hypot(u-pieces[j],v-pieces[j+1])>pieces[j+2]+.41,'object in pullout '+t+'/'+offset);
    assert(Math.abs(contact(pocket,u,v)-201.53+t*.05-.00694*offset)<.42,'lip in pullout '+t+'/'+offset);
   }
  }
  const [x,z]=invert(634,1);
  const top=patch(f,snap(x),snap(z));
  assert(contact(top,x,z)>onDeck(x,z)+45,'lost Wawona ridge');
  assert.notEqual(surface(top,x,z),5,'painted road on the mountain');
  const inlet=patch(f,snap(-4998),snap(3002));
  assert.equal(surface(inlet,-4998,3002),4,'missing Bridalveil Creek');
  assert.notEqual(surface(inlet,-5048,2996),4,'rock shadow classified as water');
 }
 if(code==='OLYM'){
  const deck=patch(f,snap(-51248),snap(-7342));
  for(const s of [-3.41,-1.39,0,1.39,3.41]){
   let last;
   for(let n=-656;n<=656;n++){
    const t=n/16,x=riverX(t,s),z=riverZ(t,s);
    const h=contact(deck,x,z);
    if(last!==undefined)assert(Math.abs(h-last)<.035,'step at the Dickey River joint '+t);
    if(Math.abs(t)<=34){
     assert(onBridge(x,z)&&surface(deck,x,z)===5);
     assert(Math.abs(h-spanHeight(x,z,f.datum))<.02);
    }
    last=h;
   }
  }
  for(const side of [-8,8]){
   assert.equal(surface(deck,riverX(0,side),riverZ(0,side)),4);
   assert(contact(deck,riverX(0,side),riverZ(0,side))+f.datum<3.1);
  }
  const ocean=patch(f,snap(-52631),snap(-7200));
  const mora=excursion(f,locations.find(s=>s.mode==='mora'));
  const ps=new Float32Array(mora.tour.buffer);
  const bodies=ocean.vegetation.colliders;
  for(let i=ps.length-384;i<ps.length;i+=3){
   assert.notEqual(surface(ocean,ps[i],ps[i+1]),4,'water in gravel lot '+[ps[i],ps[i+1],ps[i+2],f.rialto?.name,contact(ocean,ps[i],ps[i+1])]);
   for(let j=0;j<bodies.length;j+=5){
    assert(Math.hypot(ps[i]-bodies[j],ps[i+1]-bodies[j+1])>bodies[j+2]+.48,'drift log closes the path');
   }
  }
  assert.equal(surface(ocean,-52698,-7210),4);
  const a=patch(f,snap(7225),snap(-20830));
  for(let x=7205;x<7241;x++){
   const point=f.nearest(x,-20830,30,5);
   assert(point&&surface(a,x,point.z-4.7)!==4,'submerged US 101 shoulder');
  }
 }
 console.log(code,{seams,driveMetres:drive(f,locations),placements:placements[code].length,starts:locations.length,maxDelta,lightingDelta});
 assert(maxDelta<.12,code+' shifted the elevation under the kart between clips');
 assert(lightingDelta<.01,code+' changed the driver lighting between clips');
}
