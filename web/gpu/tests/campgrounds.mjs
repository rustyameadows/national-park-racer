// Exercise the live terrain worker and the packed mesh contact profiles.
// No source imagery, survey downloads, browser or native controller needed.
import assert from 'node:assert/strict';
import {Granite} from '../runtime/stone-contacts.js';
import {stones} from '../runtime/boulevard.js';
import {contact,roadWidth,surface} from '../runtime/land.js';
import {approach,groupTables} from '../runtime/camp-services.js';
import {canopies,loopHeight} from '../runtime/cottonwood.js';
import {scrub} from '../runtime/camp-wash.js';
import {sunshade} from '../runtime/camp-services.js';
import {plots} from '../runtime/camp-map.js';
import {campSites,laneFor} from '../runtime/camp-index.js';
import {stopsFor} from '../runtime/itineraries.js';
import {campStones} from '../runtime/camp-bed.js';
import {cove,cotton,aisle,northWalk,arc,branch,southWalk} from '../runtime/programs.js';

const by={white:'White Tank',belle:'Belle',hidden:'Hidden Valley',ryan:'Ryan',
 black:'Black Rock',indian:'Indian Cove',cotton:'Cottonwood'};
const counts={white:15,belle:18,hidden:44,ryan:32,black:99,indian:114,cotton:65};
export function campgrounds(f,kit,patch,load){
 const s=new Granite(load(kit.files.stoneCaps),stones,f.datum,load(kit.files.arches));
 for(const [camp,count] of Object.entries(counts)){
  assert.equal(plots[camp].length,count,camp+' pitch count');
  assert.equal(new Set(plots[camp].map(x=>x[0])).size,count,camp+' duplicated number');
  pitches(f,patch,s,camp);
 }
 natureCenter(f,kit,patch,load);
 blackApproach(f,patch);
 blackLoop(f,kit,patch,load);
 horseCamp(f,patch);
 atWhiteTank(f,patch,s);
 valleyCrests(f,patch,s);
 coveRidges(f,patch,s);
 indianWalks(f,patch,s);
 ryanRidge(f,patch,s);
 bikeCamp(f,patch,s);
 atCottonwood(f,kit,patch,load);
 cottonLoops(f,kit,patch,load);
 atBelle(f,patch,s);
 fork(f,patch,s);
 arrivals(f,patch,s);
 seating(f,patch,s);
 support(f,patch,kit,load,s);
}

// Check the actual terrain pages at each roadside arrival. The
// terrain test checks Jumbo against its separate packed road surface.
function arrivals(f,patch,s){
 const r=Object.assign(Object.create(f),{waypoints:stopsFor('JOTR',{})});
 const cells=new Map();
 for(const site of campSites(f.meta)){
  if(site.camp==='jumbo')continue;
  const route=laneFor(r,site);
  const x=Math.round(route.x/192)*192,z=Math.round(route.z/192)*192,key=x+':'+z;
  if(!cells.has(key))cells.set(key,{x,z,arrivals:[]});
  cells.get(key).arrivals.push(route);
 }
 for(const cell of cells.values()){
  const p=patch(f,cell.x,cell.z),c=p.vegetation.colliders;
  for(const {x,z,name} of cell.arrivals){
   assert.notEqual(surface(p,x,z),4,name+' in water');
   for(let i=0;i<c.length;i+=5){
    assert(Math.hypot(x-c[i],z-c[i+1])>c[i+2]+1.55,name+' occupied by a prop');
   }
   const base=contact(p,x,z);
   for(let i=0;i<12;i++){
    const u=x+1.33*Math.sin(i*Math.PI/6),v=z+1.33*Math.cos(i*Math.PI/6);
    assert(Math.abs(contact(p,u,v)-base)<.62&&s.height(u,v)-base<.54,name+' wheel on an obstacle');
   }
  }
 }
}

// Ray-test the packed triangles. The two valleys on the roof vanish
// from view at kart height, even with the whole side of a slope missing.
function roofHeight(kit,load){
 const vertices=new Float32Array(load(kit.files.vb).buffer),index=new Uint32Array(load(kit.files.ib).buffer);
 return ([count,first,base],x,z)=>{
  let top=-Infinity;
  for(let j=first;j<first+count;j+=3){
   const a=8*(base+index[j]),b=8*(base+index[j+1]),c=8*(base+index[j+2]);
   const px=vertices[a],pz=vertices[a+2],ux=vertices[b]-px,uz=vertices[b+2]-pz,
    vx=vertices[c]-px,vz=vertices[c+2]-pz,dx=x-px,dz=z-pz;
   const det=ux*vz-vx*uz;
   if(Math.abs(det)<.0000002)continue;
   const u=(dx*vz-vx*dz)/det,v=(ux*dz-dx*uz)/det;
   if(u>=-.00001&&v>=-.00001&&u+v<=1.00001)top=Math.max(top,
    vertices[a+1]*(1-u-v)+vertices[b+1]*u+vertices[c+1]*v);
  }
  return top;
 };
}

function blackApproach(f,patch){
 const area=patch(f,-20032,-6592),a=area.vegetation.actors,c=area.vegetation.colliders;
 function check(k,x,z){
  assert(a.some((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<.051),k);
 }
 for(const [type,x,z] of [['Canyon',-20030.84,-6652.37],['Wildlife',-20042.57,-6606.15],
  ['Mail',-20029.86,-6654.24],['Trailhead',-20016.77,-6557.17],['Limit',-20035.21,-6627.34]]){
  check('station'+type,x,z);
 }
 check('joshuaFork',-20031.12,-6649.92);
 // Both actual through lanes pass the squared timber without climbing
 // the shoulder. Leave a kart's width through the little hiking trail.
 for(const r of f.roads){
  const name=f.meta.names[r.name];
  const trail=name==='California Riding and Hiking';
  if(!trail&&name!=='Black Rock Campground')continue;
  for(let i=2;i<r.xy.length;i+=2){
   const x=r.xy[i-2],z=r.xy[i-1],u=r.xy[i]-x,v=r.xy[i+1]-z;
   if(x< -20083||x> -19970||z> -6515)continue;
   for(let j=0,n=Math.ceil(Math.hypot(u,v)*4);j<=n;j++){
    const px=x+u*j/n,pz=z+v*j/n;
    if(trail?(px< -20026||px> -20009):(pz> -6574||pz< -6666))continue;
    for(let k=0;k<c.length;k+=5){
     const gap=Math.hypot(c[k]-px,c[k+1]-pz)-c[k+2];
     assert(gap>(trail ? .619:2.33),'approach obstructed '+[px,pz,c[k],c[k+1],gap]);
    }
   }
  }
 }
}

// Test both LODs. The four roof spans and slopes come from separate
// surveys, and the short tiled building has a different footprint.
function atCottonwood(f,kit,patch,load){
 const top=roofHeight(kit,load);
 const a=patch(f,33280,29760).vegetation.actors;
 const find=(k,x,z)=>a.findIndex((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<.035);
 assert.equal(canopies.length,10);
 assert.deepEqual(canopies.filter(q=>q.group).map(q=>q.group),[1,2,3]);
 let tables=0;
 for(const q of canopies){
  const name=q.w>10?'pitchLong':q.w>8?'pitchWide':'pitchShade';
  const j=find(name,q.x,q.z);
  assert(j>=0,name+' missing');
  let seats=0;
  for(let i=0;i<a.length;i+=10){
   if(a[i]!==f.kit.ids.get('pitchCottonTable'))continue;
   const x=a[i+1],z=a[i+3];
   if(sunshade(x,z)!==q)continue;
   assert(sunshade(x,z,-1.063),'overhanging table '+[x,z]);
   assert(Math.abs(a[i+2]-a[j+2]-.072*q.sy)<.01,'seat below slab');
   seats++;
  }
  tables+=seats;
  assert.equal(seats,q.w>8?3:2,'seats at '+[q.x,q.z]);
  for(const lod of kit.meshes[name]){
   const width=q.w/(2*q.sx),depth=q.d/(2*q.sz);
   for(const u of [-.97*width,.0,.972*width])for(const v of [-.96*depth,.123,.95*depth]){
    const high=top(lod,u,v)*q.sy;
    assert(Math.abs(high-q.roof)<.026,'shade gap '+[q.x,q.z,u,v,high]);
    assert(Math.abs(high+a[j+2]+f.datum-q.level-q.roof)<.1,'shade not level');
   }
  }
 }
 assert.equal(tables,22);
 for(const [k,x,z] of [
  ['Ramada1',33271.54,29791.90],['Ramada2',33293.19,29769.03],['Ramada3',33285.68,29719.62],
  ['GroupNotice',33285.42,29809.06],['Riser',33264.16,29785.2],['Pebbles',33264.47,29785.35],
  ['Wire',33278.98,29796.77],['Wire',33295.79,29773.38],['Wire',33288.24,29718.59]
 ])assert(find('pitch'+k,x,z)>=0,k+' missing');
 for(const lod of kit.meshes.pitchCottonTable){
  assert(Math.abs(top(lod,.22,.031)-.75)<.012);
  assert(Math.abs(top(lod,.54,.659)-.421)<.012);
 }
 for(const [x,z,ridge] of [[33485.22,29596.84,948.24],[33522.68,29500.8,952.96],[33297.38,29752.53,935.51]]){
  const i=find('pitchCotton',x,z);
  assert(i>=0,'comfort station '+[x,z]);
  for(const lod of kit.meshes.pitchCotton)for(const u of [-3.23,-1.81,-.05,1.89,3.23])for(const v of [-4.48,.63,4.47]){
   const h=top(lod,u,v)+a[i+2]+f.datum;
   assert(Math.abs(h-ridge+.306*Math.abs(u))<.206,'tile gap '+[x,z,u,v,h]);
  }
 }
}

function cottonLoops(f,kit,patch,load){
 // The atlas, authored walks, render buffer and collision buffer must
 // all describe the same site, including the shifted A13–19 sequence.
 const area=patch(f,33472,29568),a=area.vegetation.actors,c=area.vegetation.colliders;
 const top=roofHeight(kit,load),sites=campSites(f.meta).filter(s=>s.camp==='cotton');
 const locate=(k,x,z)=>a.findIndex((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<.035);
 const hit=(x,z,y)=>c.some((v,i)=>i%5===0&&Math.hypot(v-x,c[i+1]-z)<.014&&Math.abs(c[i+3]-y)<.011);
 const rows=plots.cotton.filter(row=>row[0][0]!=='G');
 assert.equal(rows.length,62);
 assert.equal(Object.keys(loopHeight).length,rows.length);
 assert.equal(new Set(rows.map(([,x,z])=>Math.round(x)+'/'+Math.round(z))).size,62);
 assert.deepEqual(sites.filter(s=>s.label).map(s=>[s.id,s.label]),[['A22','Host']]);
 for(const [id,x,z,angle,u,v,m,n,,r,s,,,rotation] of rows){
  const site=sites.find(row=>row.id===id);
  assert.deepEqual([site.x,site.z,site.a,site.b],[x,z,u,v]);
  assert.equal(surface(area,u,v),5,id+' missed the loop road');
  for(const [p,q] of [[x,z],[m,n],[r,s]])if(p!=null){
   assert.equal(surface(area,p,q),0,id+' fixture outside the sand');
  }
  const j=locate('pitchComposite',x,z);
  assert(j>=0,id+' table missing');
  assert(Math.abs(a[j+7]-angle*Math.PI/180)<.001,id+' orientation');
  assert(Math.abs(a[j+2]+f.datum-loopHeight[id])<.013,id+' pad height changed');
  assert(hit(x,z,a[j+2]+.743),id+' cannot land on table');
  if(r!=null){
   const k=locate('pitchAsh',r,s),t=rotation*Math.PI/180;
   assert(k>=0&&Math.abs(a[k+7]-t)<.001,id+' missing grate');
   assert(hit(r,s,a[k+2]+.42),id+' steel rim');
   assert(hit(r+.605*Math.sin(t),s-.605*Math.cos(t),a[k+2]+.43),id+' rack overhang');
  }
 }
 for(const [id,x,z] of [['A13',33551.49,29648.35],['A15',33559.76,29631.22],
    ['A17',33553.99,29601.57],['A19',33534.64,29588.72],['B21',33544.20,29471.28]]){
  const pin=sites.find(q=>q.id===id);
  assert(Math.hypot(pin.x-x,pin.z-z)<.08,id+' east register');
 }
 for(const [key,x,z] of [
  ['pitchHoop',33547.02,29520.76],['pitchHoop',33548.88,29519.34],
  ['pitchFootpath',33596.72,29493.77],['pitchWaste',33486.39,29622.1],
  ['stationPlanks',33480.87,29606.79],['stationPlanks',33521.4,29510.48],
  ['skirt',33550.99,29596.33],['skirt',33532.51,29487.77]
 ])assert(locate(key,x,z)>=0,'missing '+key+' at '+[x,z]);
 for(const lod of kit.meshes.pitchComposite){
  for(const z of [-.2715,-.0905,.0905,.2715])assert(Math.abs(top(lod,.31,z)-.743)<.007,'plank height');
  for(const z of [-.589,.589])assert(Math.abs(top(lod,.31,z)-.414)<.007,'bench height');
 }
 for(const lod of kit.meshes.pitchAsh){
  assert(top(lod,.05,0)<.163,'fire ring must be open');
  assert(Math.abs(top(lod,.101,-.774)-.355)<.025,'grate rail');
 }
 for(const [x,z] of [[479,612],[519,518],[484,576],[531,594],[549,610],[541,642],[435,502],[588,510]]){
  assert.equal(surface(area,33000+x,29000+z),5,'asphalt pull-in '+[x,z]);
 }
 for(const [x,z] of [[477,634],[493,599],[531,589],[580,536]]){
  assert.equal(surface(area,33000+x,29000+z),0,'sand '+[x,z]);
 }
 // Check all of the hand-placed plants even if the camera is currently
 // too far away to draw the small ones. No brush through the asphalt.
 scrub({near:()=>true,base:()=>0,peg(){},stain(){},put(name,x,y,z,w){
  if(x<33370||x>33615||z<29430||z>29676)return;
  assert.notEqual(surface(area,x,z),5,'plant on paving '+[name,x,z]);
  for(const [id,u,v,,,,m,n,,r,s] of rows){
   assert(Math.hypot(x-u,z-v)>w*.55+1.29,id+' plant through a seat');
   if(m!=null)assert(Math.hypot(x-m,z-n)>w*.55+.05,id+' hidden number');
   if(r!=null)assert(Math.hypot(x-r,z-s)>w*.55+.58,id+' plant through grate');
  }
 }});
}

function blackLoop(f,kit,patch,load){
 const top=roofHeight(kit,load);
 const area=patch(f,-20224,-6336),a=area.vegetation.actors;
 const find=(k,x,z)=>a.findIndex((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<.036);
 for(const [k,x,z,d,w,apex] of [
  [11,-20287.96,-6422.04,11.95,13,1229.30],
  [13,-20354.75,-6216.5,-159.21,9.21,1243.56],
  [14,-20148.48,-6313.41,7.33,13.04,1228.41],
  [15,-20089.85,-6466.69,98.35,12.37,1219.91]
 ]){
  const name='stationRoom'+k,j=find(name,x,z);
  assert(j>=0,name+' missing');
  const angle=d*Math.PI/180;
  assert(Math.abs(a[j+7]-angle)<.001,name+' ridge axis '+Array.from(a.slice(j,j+10)));
  for(const lod of kit.meshes[name]){
   for(const u of [-.47*w,-1.25,.384,1.512,.47*w])for(const v of [-4.58,-3.31,-.057,1.93,4.67]){
    const y=top(lod,u,v)+a[j+2]+f.datum;
    // Allow the stack and its vent cap to project above the roof.
    assert(y>apex-Math.abs(v)/3-.108&&y<apex-Math.abs(v)/3+.85,'roof gap '+[name,u,v,y]);
   }
  }
 }
 for(const [name,x,z] of [
  ['Picnic',-20182.79,-6471.83],['SandTable',-20184.04,-6505.37],['SandTable',-20089.45,-6439.92],
  ['Spout',-20196.53,-6358.91],['Blue',-20323.54,-6514.4],['Cabinet',-20318.13,-6514.44],['Red',-20310.59,-6514.55]
 ]){
  assert(find('pitch'+name,x,z)>=0,'Missing fixture '+name);
 }
 for(const lod of kit.meshes.pitchSandTable){
  assert(Math.abs(top(lod,.21,.04)-.76)<.012);
  assert(Math.abs(top(lod,.51,.667)-.419)<.012);
 }
 for(const [k,x,z] of [['stationSites',-20348.13,-6346.36],['pitchLog',-20240.38,-6287.08],
  ['pitchDrum',-20314.53,-6136.84],['pitchDrum',-20320.52,-6271.58]]){
  const region=patch(f,Math.round(x/64)*64,Math.round(z/64)*64);
  const {actors:a}=region.vegetation;
  assert(a.some((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<.046),k);
 }
 const east=patch(f,-20096,-6400),{actors:e,colliders:logs}=east.vegetation;
 for(const [k,x,z] of [
  ['dagger',-20110.5,-6399.32],['pitchSandTable',-20108.87,-6403.67],
  ['joshua9',-20129.96,-6465.51],['joshua8',-20064.37,-6485.57],
  ['pitchSandTable',-20054.32,-6479.42],['pitchFirebox',-20050.45,-6482.27]
 ])assert(e.some((id,j)=>j%10===0&&id===f.kit.ids.get(k)&&Math.hypot(e[j+1]-x,e[j+3]-z)<.038),'east loop '+[k,x,z]);
 for(const [x,z] of [[-20129.96,-6465.51],[-20127.29,-6465.34],[-20128.2,-6463.84]]){
  assert(logs.some((v,j)=>j%5===0&&Math.hypot(v-x,logs[j+1]-z)<.22),'fallen trunk '+[x,z]);
 }
 const yard=patch(f,-20288,-6528),c=yard.vegetation.colliders;
 for(let x=-20330;x< -20303;x+=.218){
  for(let k=0;k<c.length;k+=5){
   const gap=Math.hypot(c[k]-x,c[k+1]+6516.45)-c[k+2];
   assert(gap>.927,'drive-through clearance '+[x,c[k],c[k+1],gap]);
  }
 }
}

function horseCamp(f,patch){
 const page=patch(f,-20224,-6592),{actors:a,colliders:c}=page.vegetation;
 const found=(k,x,z)=>a.some((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<.041);
 assert(found('yardGate',-20242.77,-6654.32)&&found('yardEnd',-20229.05,-6654.24));
 for(const [x,z] of [[-20248.49,-6601.58],[-20229.14,-6598.4],[-20209.96,-6595.47],[-20194.85,-6636.16]]){
  assert(found('pitchSandTable',x,z));
  const y=contact(page,x,z);
  for(let i=0;i<12;i++){
   const h=contact(page,x+1.24*Math.sin(.524*i),z+1.24*Math.cos(.524*i));
   assert(Math.abs(y-h)<.061,'horse table footing '+[x,z]);
  }
 }
 for(const [x,z] of [[-20253.48,-6587.67],[-20232.04,-6584.05],[-20212.94,-6580.92]]){
  assert(found('pitchRail',x,z));
 }
 // The gallery shows two simple gate ends and a drive straight through
 // the middle row. Do not put the many booking pins here as obstacles.
 for(let z=-6659;z< -6551;z+=.447){
  const x=-20237;
  if(z> -6651&&z< -6554)assert.equal(surface(page,x,z),6,'sand at '+z);
  assert(Math.abs(contact(page,x,z+.5)-contact(page,x,z-.5))<.171,'yard grade '+z);
  for(let j=0;j<c.length;j+=5){
   const gap=Math.hypot(c[j]-x,c[j+1]-z)-c[j+2];
   assert(gap>1.47,'horse camp access '+[x,z,c[j],c[j+1],gap]);
  }
 }
}

function natureCenter(f,kit,patch,load){
 const top=roofHeight(kit,load);
 const near=patch(f,-20288,-6336),a=near.vegetation.actors,d=near.vegetation.colliders;
 const found=(k,x,z)=>a.some((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<.09);
 assert(found('blackHouse',-20275.59,-6352.65));
 assert(found('blackPole',-20224.75,-6362.99));
 assert(found('blackReuse',-20277.08,-6364.05));
 const c=Math.cos(-175*Math.PI/180),s=Math.sin(-175*Math.PI/180);
 const point=(u,v)=>[-20275.59+u*c-v*s,-6352.65+u*s+v*c];
 const level=(u,v)=>contact(near,...point(u,v))+f.datum;
 assert(found('gateArrow',...point(-.96,7.063)));
 assert(Math.abs(level(-1.16,6)-1229.1)<.099);
 assert(Math.abs(level(-1.16,10.74)-1228.09)<.159);
 for(const sign of [-1,1]){
  for(let i=0;i<=34;i++){
   const v=6+.25*i,u=-1.17+.924*sign,[x,z]=point(u,v);
   assert(Math.abs(level(u,v+.42)-level(u,v-.42))<.393,'porch steps too steep');
   for(let j=0;j<d.length;j+=5){
    const gap=Math.hypot(x-d[j],z-d[j+1])-d[j+2];
    assert(gap>.53,'porch blocked at '+[u,v,gap,d[j],d[j+1]]);
   }
  }
 }
 for(const lod of kit.meshes.blackHouse){
  for(const u of [-15.82,-9.11,-4.93,-1.52,.337,3.592,8.62,14.37])for(const v of [-4.73,-1.82,.233,1.82,3.16,4.74,6.64]){
   if(v>5.374&&Math.abs(u+.96)>5.475)continue;
   const slope=v<-.28?Math.abs(v+.28):Math.min(Math.abs(u+.96),v+.28);
   const y=top(lod,u,v);
   assert(Math.abs(y-(4.45-.369*slope))<.113,'cross gable void at '+[u,v,y]);
  }
 }
}

// A directly measured frame from the fork. The road signs, post bases,
// crest heights and vegetation use the same scene as tyre contacts.
// Same outcrop, facing north from the last site and southeast from 15.
// Sample at the actual sightline intersection, not a nearby maximum.
function atBelle(f,patch,s){
 const crests=[
  ['W',13893.83,1264.47,1188.5],
  ['L',13891.54,1297.29,1186.85],
  ['A',13953.25,1335.45,1199.28],
  ['B',13975.67,1330.47,1200.13],
  ['C',13986.76,1327.86,1201.84],
  ['R',13983.8,1362.75,1185.68],
  ['D',14164.12,1292.22,1189.45],
  ['E',14168.18,1293.4,1188.4],
  ['F',14172.02,1290.97,1188.17],
  ['G',14162.5,1288.48,1188.19],
  ['H',14162.47,1296.17,1186.65],
  ['Q',14143.73,1275.86,1175.7],
  ['Y',14171.82,1270.93,1178.74]
 ];
 for(const [id,x,z,y] of crests){
  const h=s.height(x,z)+f.datum;
  assert(Math.abs(h-y)<.43,'Belle crown '+[id,x,z,y,h]);
 }
 const west=patch(f,13920,1280),east=patch(f,14144,1280);
 for(const [x,z,material] of [[13912,1275.2,5],[13922,1280,5],[13906,1269,6],[13936,1285,6]]){
  assert.equal(surface(west,x,z),material,'Belle surface '+[x,z]);
 }
 for(const [page,name,u,v] of [
  [west,'pitchSmall',13878.93,1279.34],[west,'joshua3',13910.14,1284.33],
  [east,'pitchTable',14149,1273.26],[east,'pitchBarbecue',14149.95,1270.49],
  [east,'pitchOne',14188.14,1313.04],[east,'joshua7',14186.27,1309.23]
 ]){
  const a=page.vegetation.actors;
  let hits=0;
  for(let j=0;j<a.length;j+=10){
   if(a[j]===f.kit.ids.get(name)&&Math.hypot(a[j+1]-u,a[j+3]-v)<.064)hits++;
  }
  assert.equal(hits,1,'Belle missing or double '+[name,u,v]);
 }
 for(const [x,z] of [[14139.57,1271.67],[14144.61,1271.23],[14146.17,1270.05],[14146.72,1267.37]]){
  const h=s.height(x,z)-contact(east,x,z);
  assert(h>.129&&h<.99,'Belle barrier stone '+[x,z,h]);
 }
}

// The bicycle spur has one communal fire. The horse loop on the west
// of the same road has two separate square hitch rails and no corral.
function bikeCamp(f,patch,s){
 const p=patch(f,1536,3520),a=p.vegetation.actors;
 for(const [id,x,z,y] of [
  ['A',1526.4,3502.45,1325.54],
  ['B',1516.69,3503.65,1320.54],
  ['C',1513.09,3510.56,1320.3],
  ['D',1515.36,3522.82,1319.09]
 ]){
  const h=s.height(x,z)+f.datum;
  assert(Math.abs(h-y)<.29,'Ryan bike crest '+[id,x,z,y,h]);
 }
 const count=(name,x,z,r)=>{
  let hits=0;
  for(let j=0;j<a.length;j+=10){
   if(a[j]===f.kit.ids.get(name)&&Math.hypot(a[j+1]-x,a[j+3]-z)<r)hits++;
  }
  return hits;
 };
 assert.equal(count('pitchRing',1527.95,3491.8,20),1,'Ryan shared hearth');
 assert.equal(count('pitchRanchGate',1540,3504,45),3,'Ryan open leaves');
 for(const [name,x,z] of [
  ['Table',1527.01,3495.83],['Table',1516.85,3496.61],['Table',1508.56,3502.42],
  ['Table',1528.07,3484.98],['Table',1509.72,3524.21],['Rack',1521.17,3481.8],
  ['BikeNote',1521.57,3484.46],['Ivory',1523.81,3480.02],['Slats',1544.13,3470.57],
  ['Rail',1516.18,3471.8],['Rail',1518.45,3469.04],['Twin',1614.13,3640.27],
  ['Twin',1616.43,3639.2],['CampPath',1612.26,3638.04]
 ]){
  assert.equal(count('pitch'+name,x,z,.067),1,'Ryan missing or double '+[name,x,z]);
  if(name!=='Table')continue;
  for(let i=0;i<18;i++){
   const u=x+1.42*Math.cos(i*.35),v=z+1.42*Math.sin(i*.35);
   assert(Math.abs(contact(p,u,v)-contact(p,x,z))<.096,'Ryan slab slope '+[u,v]);
   assert(s.height(u,v)<contact(p,u,v)+.069,'Ryan slab blocked '+[u,v]);
  }
 }
 const cols=p.vegetation.colliders;
 for(const [x,z] of [[1615.28,3639.73],[1525.84,3483.56],[1542,3462.14],[1552.7,3466.5]]){
  for(let k=0;k<cols.length;k+=5){
   assert(Math.hypot(cols[k]-x,cols[k+1]-z)>cols[k+2]+.683,'Ryan passage '+[x,z,cols[k],cols[k+1]]);
  }
 }
 assert.equal(surface(p,1521.1,3480.1),6,'Ryan gravel missing');
}

function ryanRidge(f,patch,s){
 const ties=[
  ['A',1605.04,3414.42,1330.2],
  ['A2',1602.13,3412.63,1327.29],
  ['B',1603.83,3422.98,1324.9],
  ['C',1600.74,3424.64,1323.88],
  ['D',1596.85,3424.99,1320.89],
  ['E',1609.17,3429.28,1321.13],
  ['F',1608.43,3431.66,1319.11],
  ['L',1587.19,3419.43,1318.39],
  ['M',1619.85,3432.06,1319.6],
  ['N',1602.92,3396.21,1320.43],
  ['G',1600.69,3568.01,1340.78],
  ['H',1605.15,3562.53,1339.62],
  ['I',1596.48,3562.25,1338.65],
  ['J',1605.28,3584.39,1333.09],
  ['K',1604.34,3589.82,1331.33],
  ['O',1612.2,3592.73,1330.16],
  ['R',1602.24,3546.3,1326.55]
 ];
 for(const [id,x,z,y] of ties){
  const h=s.height(x,z)+f.datum;
  assert(Math.abs(h-y)<.29,'Ryan crest '+[id,x,z,y,h]);
 }
 const p=patch(f,1600,3520),a=p.vegetation.actors;
 for(const [name,x,z] of [
  ['pitchContactGuide',1663.46,3614.03],['pitchRanchGuide',1678.57,3612.68],
  ['pitchDogsPost',1667.31,3616.82],['pitchEastPost',1658.18,3415.14],
  ['pitchTable',1605.28,3437.37],['pitchBarbecue',1582.32,3433.11],
  ['pitchStake',1581.41,3590.96],['pitchTable',1615.77,3444.9],
  ['joshua1',1590.63,3382.76],['joshua6',1587.47,3390.38],
  ['joshua4',1569.55,3520.13],['joshua7',1572.38,3522.2],
  ['joshua2',1563.48,3533.73],['joshua0',1576.08,3543.28]
 ]){
  let hits=0;
  for(let j=0;j<a.length;j+=10){
   if(a[j]===f.kit.ids.get(name)&&Math.hypot(a[j+1]-x,a[j+3]-z)<.061)hits++;
  }
  assert.equal(hits,1,'Ryan object absent or duplicated '+[name,x,z]);
 }
 for(const [x,z] of [[1574,3412],[1575,3586],[1639,3534],[1641,3427],[1611,3634]]){
  assert.equal(surface(p,x,z),6,'Ryan gravel bay '+[x,z]);
 }
 const c=p.vegetation.colliders;
 for(const [x,z] of [[1664.56,3615.79],[1667.6,3615.7],[1676.7,3610.2],[1655.8,3415.91]]){
  for(let k=0;k<c.length;k+=5){
   assert(Math.hypot(c[k]-x,c[k+1]-z)>c[k+2]+.674,'Ryan trail pinched '+[x,z,c[k],c[k+1]]);
  }
 }
}

function indianWalks(f,patch,s){
 const list=plots.indian;
 for(const [number,u,v,a] of [[14,1683.76,-8578.61,66.57],[18,1744.32,-8591.07,null],
  [23,1294.78,-8710.94,163.3],[31,1279.87,-8615.81,153.7],[96,650.68,-8668.41,.06],
  [99,669.48,-8629.64,79.2],[100,642.47,-8604.13,90.1],[101,657.52,-8591.54,null]]){
  const [,x,z,yaw,rx,rz]=list.find(row=>row[0]===String(number));
  assert(Math.hypot(u-x,v-z)<.12&&(a==null||Math.abs(a-yaw)<.06),'measured table '+number);
  if(number>=96){
   const actors=patch(f,x,z).vegetation.actors;
   const labelled=actors.some((k,i)=>i%10===0&&k===f.kit.ids.get('pitchPlate')&&Math.hypot(x-actors[i+1],z-actors[i+3])<.55);
   assert.equal(labelled,number<100,'walk-in label '+number);
   if(number>=100)assert(Math.hypot(x-rx,z-rz)>73,'far from parking '+number);
  }
 }
}

// Different scales of feature in the same frame. Use the contact surface
// at each registered point, not the maximum of its neighbours.
function coveRidges(f,patch,s){
 const marks=[
  ['G1',471.7,-9161.36,1011.24],
  ['G2',460.46,-9179,1009.65],
  ['G3',480.42,-9211.46,1009.49],
  ['G4',455.28,-9143.42,1017.99],
  ['G5',463.21,-9146.01,1015.42],
  ['G6',501.56,-9129.67,1003.44],
  ['I21',1397.78,-8625.97,980.22],
  ['I15',1715.7,-8564.05,958.94],
  ['I96',654.51,-8659.42,1016.44],
  ['4a',1426.8,-8696.9,974.1],
  ['4b',1430.86,-8694.2,974.8],
  ['4c',1434.46,-8695.77,974.96],
  ['4d',1441.4,-8696,975.8],
  ['4e',1446.5,-8692.98,977.46],
  ['4f',1430.8,-8732.3,998.3],
  ['4g',1462.4,-8774.3,1015.6],
  ['5a',1416.9,-8660.41,972.85],
  ['5b',1408.33,-8658.33,976.15],
  ['5c',1402.12,-8653.82,976.55],
  ['5d',1401.24,-8670.67,979],
  ['6a',1461.51,-8695.3,981.86],
  ['6b',1468.87,-8695.06,983.64],
  ['6c',1474.57,-8698.68,981.3],
  ['7a',1491.64,-8687.04,973.6],
  ['7b',1498.46,-8694.31,976.28],
  ['7c',1498.32,-8701.32,977.41],
  ['7d',1502.7,-8707.1,983.8],
  ['7e',1508.1,-8708.62,986.33]
 ];
 for(const [name,x,z,y] of marks){
  const h=s.height(x,z)+f.datum;
  assert(Math.abs(h-y)<.55,'Indian Cove crest '+[name,h,y]);
 }
 const observe=(x,z,checks)=>{
  const a=patch(f,x,z).vegetation.actors;
  for(const [name,u,v] of checks){
   const id=f.kit.ids.get(name);
   assert(a.some((k,i)=>i%10===0&&k===id&&Math.hypot(a[i+1]-u,a[i+3]-v)<.035),'Cove '+[name,u,v]);
  }
 };
 observe(512,-9130,[['stationGroup13',509.62,-9133.6]]);
 observe(1430,-8680,[
  ['pitchTable',1432.53,-8686.56],['pitchStake',1421.91,-8683.42],
  ['pitchLetter4',1421.86,-8683.33],['pitchBarbecue',1429.15,-8687.97],
  ['pitchBarbecue',1424.14,-8663.12],['pitchRing',1420.92,-8664.75],
  ['pitchBarbecue',1473.16,-8685.69],['pitchRing',1476.3,-8689.18],
  ['pitchRing',1508.09,-8688.61],['pitchBarbecue',1510.57,-8688.4]
 ]);
}

// Station and skyline appear in the same frame from the road and the
// campground. A hand-placed cap must keep its supports beyond the edge
// of a moving 5 m / 1 m floor transition.
function valleyCrests(f,patch,s){
 const marks=[
  ['d',749.58,-564.66,1320.68],
  ['lip',766.23,-51.4,1319.22],
  ['J',747,-57.42,1317.17],
  ['B2',669.32,-406.44,1336.18],
  ['P',663.99,-416.76,1337.53],
  ['wA',742.49,-205.89,1294.08],
  ['wB',672.41,-409.71,1336.15],
  ['wC',746.24,-211.58,1289.52],
  ['wD',755.14,-211.6,1287.64],
  ['wE',721.7,-197.08,1310.4],
  ['wF',714.53,-210.09,1318.38],
  ['wG',743.59,-184.38,1291.02],
  ['wJ',754.48,-184.02,1284.41],
  ['oA',810.52,-315.32,1300.43],
  ['oB',810.53,-310.61,1299.83],
  ['oC',916.48,-379.48,1326.28],
  ['oD',956,-337,1319.1],
  ['oE',789.61,-323.49,1288.07],
  ['oF',797.98,-336.29,1290.75],
  ['oG',792.78,-331.82,1288.82],
  ['oL',926.75,-229.01,1312.63],
  ['oR',935.17,-216.79,1311.91],
  ['oS',919.04,-230.88,1308.65],
  ['oI',764.89,-42.4,1320.56],
  ['oY',831,-241.62,1284.32],
  ['sD',958.59,-331.89,1318.84],
  ['sE',979.13,-388.45,1316.04],
  ['sF',982.55,-392.04,1316.71],
  ['sG',987.17,-372.53,1300.29],
  ['sH',1013.03,-396.67,1293.75],
  ['sI',958.17,-453.81,1300.71],
  ['sJ',955.64,-461.91,1295.95],
  ['sK',880.18,-450.52,1309.47],
  ['sM',874.88,-452.89,1308.69],
  ['sN',882.93,-480.72,1302.87],
  ['sO',876.35,-491.79,1304.63]
 ];
 for(const [name,x,z,y] of marks){
  const h=s.height(x,z)+f.datum;
  assert(Math.abs(h-y)<.55,'Hidden Valley crest '+[name,h,y]);
 }
 const observe=(x,z,checks)=>{
  const a=patch(f,x,z).vegetation.actors;
  for(const [name,u,v] of checks){
   const id=f.kit.ids.get(name);
   assert(a.some((k,i)=>i%10===0&&k===id&&Math.hypot(a[i+1]-u,a[i+3]-v)<.035),'Valley '+[name,u,v]);
  }
 };
 observe(768,-128,[
  ['stationPhone',779.72,-152.1],['stationNotices',785.3,-157.37],
  ['stationRock',790.03,-168.37],['pitchOne',774.37,-228.49],
  ['rock55',916.99,-366.55],['rock62',911.65,-372.4],
  ['rock55',917.14,-379.6]
 ]);
 observe(960,-448,[
  ['shadeFork',903.69,-471.64],['pitchBarbecue',966.98,-462.33],
  ['pitchRing',967.1,-458.75]
 ]);
 observe(1024,-256,[['joshua6',1060.02,-271.86]]);
 assert(f.nearest(1073.1,-287.81,10,4)?.distance<1.67,'East bend runs west of the Joshua tree');
}

// Several successive ridges line up behind 12 in the February 2014
// southeast view. Sample the road, 8, 6 and 4 on the same coordinate
// grid as the wheel solver. Every letter is a separate crest.
function atWhiteTank(f,patch,s){
 const landmarks=[
  ['A',14446.25,3234.02,1175.2],
  ['B',14348.51,3169.39,1171.67],
  ['C',14391.49,3212.66,1168.35],
  ['D',14387.2,3212.16,1167.75],
  ['E',14382.29,3212.25,1167.99],
  ['F',14321.42,3164.34,1169.9],
  ['G',14358.74,3205.39,1168.64],
  ['H',14325.13,3175.36,1171.62],
  ['A2',14452.38,3233.51,1172.43],
  ['A3',14406.85,3207.71,1171.98],
  ['I',14364.63,3224.04,1170.39]
 ];
 for(const [name,x,z,y] of landmarks){
  const h=s.height(x,z)+f.datum;
  assert(Math.abs(h-y)<.64,'White Tank crown '+[name,x,z,y,h]);
 }
 const page=patch(f,14368,3220);
 // The kiosk turnout touches both edges of the approach. A layer
 // painted over the middle leaves little squares of changing grip.
 for(let x=14317;x<14334;x+=.25){
  for(let z=3264;z<=3266;z+=.5)assert.equal(surface(page,x,z),5,'White Tank paving '+[x,z]);
 }
 for(const [x,z] of [[14314,3256],[14317,3268]])assert.equal(surface(page,x,z),6,'White Tank sand '+[x,z]);
 const stone=(x,z)=>s.height(x,z)-contact(page,x,z);
 const items=page.vegetation.actors;
 function present(name,x,z){
  for(let i=0;i<items.length;i+=10){
   if(items[i]===f.kit.ids.get(name)&&Math.hypot(items[i+1]-x,items[i+3]-z)<.055)return true;
  }
  return false;
 }
 for(const [name,x,z] of [
  ['pitchGrate',14351.55,3181.37],['pitchBarbecue',14352.83,3184.34],
  ['pitchTable',14353.81,3227.2],['pitchBarbecue',14354.9,3229.7],
  ['pitchRing',14353.74,3232.23],['dryTwigs',14356.62,3226.23],
  ['pitchTable',14419.26,3226.23],['pitchSlip',14389.94,3246.57]
 ])assert(present(name,x,z),'White Tank missing '+name+' at '+x+','+z);
 for(const [x,z] of [[14335.32,3273.94],[14337.12,3275.1],[14338.85,3276.04],[14339.95,3277.25]]){
  const height=stone(x,z);
  assert(height>.17&&height<1.33,'White Tank boundary stone '+[x,z,height]);
 }
 // The right turn into 4 is well past the line of the other tables.
 // It is a sandy passage. Grading it like a road buries the toes.
 const path=approach('white',plots.white[3]);
 assert(Math.hypot(path[0][0]-14419.26,path[0][1]-3226.23)>39,'4 beyond pull-in');
 const pegs=page.vegetation.colliders;
 for(let i=1;i<path.length;i++){
  const [a,b]=path[i-1],[u,v]=path[i];
  const d=Math.hypot(u-a,v-b),dx=(u-a)/d,dz=(v-b)/d;
  for(let n=0;n<d-(i===path.length-1?2.17:0);n+=.216){
   const x=a+n*dx,z=b+n*dz;
   for(const w of [-.75,-.4,0,.4,.75])assert(stone(x+dz*w,z-dx*w)<.099,'White Tank 4 pinched '+[x,z,w]);
   for(let j=0;j<pegs.length;j+=5){
    assert(Math.hypot(pegs[j]-x,pegs[j+1]-z)-pegs[j+2]>.533,'4 path collision '+[x,z,pegs[j],pegs[j+1]]);
   }
  }
 }
}

function fork(f,patch,space){
 const page=patch(f,1304,-8775),a=page.vegetation.actors;
 const present=(k,x,z,r)=>a.some((v,i)=>i%10===0&&v===f.kit.ids.get(k)&&Math.hypot(a[i+1]-x,a[i+3]-z)<r);
 for(const [name,x,z] of [['Split',1302.61,-8773.51],['ToEast',1304.37,-8772.91],['ToWest',1300.52,-8776.64]]){
  assert(present('pitch'+name,x,z,.03),'direction '+name);
 }
 assert(present('bursage',1305,-8778,2.7)&&present('blackbrush',1302,-8777,4),'fork planting');
 for(const [x,z] of [[1307.57,-8779.28],[1305.73,-8774.34],[1301.93,-8778.19]]){
  const y=space.height(x,z)-contact(page,x,z);
  assert(y>.18&&y<1.13,'traffic island stone '+[x,z,y]);
 }
 const theta=-129*Math.PI/180,c=Math.cos(theta),s=Math.sin(theta);
 for(const [u,v,h] of [[-14.3,-45.77,1012.8],[-1.87,-46.52,1014.22],[-16.73,-61.66,1011.28],[43.92,-91.05,997.38]]){
  let top=0;
  for(let i=-4;i<=4;i++)for(let j=-4;j<=4;j++){
   const x=1257+u*c-v*s+i*.61,z=-8693+u*s+v*c+j*.61;
   top=Math.max(top,space.height(x,z)+f.datum);
  }
  assert(Math.abs(top-h)<1.67,'ridge near '+[u,v,top,h]);
 }
}

// Test the whole lane in five strips, then follow each actual turn-in.
// A sign at the shoulder or a rock just inside a turn can block either.
function pitches(f,patch,s,camp){
 const list=plots[camp]||[], cells=new Map(),fault=new Map();
 function cell(x,z){
  const wx=Math.round(x/192)*192,wz=Math.round(z/192)*192,key=wx+'/'+wz;
  if(!cells.has(key))cells.set(key,{wx,wz,spots:[],ways:[]});
  return cells.get(key);
 }
 for(const entry of list)cell(entry[1],entry[2]).spots.push(entry);
 const scope=by[camp];
 for(const r of f.roads){
  const n=f.meta.names[r.name];
  if(!n?.startsWith(scope)||(!n.includes('Campground')&&n!=='Sheep Pass')||r.kind<2)continue;
  for(let i=2;i<r.xy.length;i+=2){
   const u=r.xy[i-2],v=r.xy[i-1],du=r.xy[i]-u,dv=r.xy[i+1]-v,d=Math.hypot(du,dv);
   if(!d)continue;
   for(let l=0;l<d;l+=.8){
    const x=u+l/d*du,z=v+l/d*dv,w=roadWidth(r.kind);
    cell(x,z).ways.push([x,z,-dv/d,du/d,Math.min(2.12,w-.26)]);
   }
  }
 }
 let max=0,roadMax=0,total=0;
 function issue(tag,h,x,z){
  if(!fault.has(tag)||fault.get(tag)[0]<h)fault.set(tag,[h,x,z].map(t=>Number(t.toFixed(2))));
 }
 for(const {wx,wz,spots,ways} of cells.values()){
  const p=patch(f,wx,wz),y=(x,z)=>contact(p,x,z),g=(x,z)=>s.height(x,z)-y(x,z),a=p.vegetation.actors,col=p.vegetation.colliders;
  function collide(u,v){
   let best=20,hit;
   for(let i=0;i<col.length;i+=5){
    const dx=u-col[i],dz=v-col[i+1],d=Math.sqrt(dx*dx+dz*dz)-col[i+2];
    if(d<best){best=d;hit=[col[i],col[i+1],col[i+2]]}
   }
   return {best,hit};
  }
  for(const [x,z,n,m,w] of ways){
   const plate=y(x,z);
   total++;
   for(let s=-2;s<=2;s++){
    const u=x+n*w*s*.5,v=z+m*w*s*.5;
    const raised=g(u,v);
    if(raised>.095)issue('blocked_'+Math.round(u/5)+'_'+Math.round(v/5),raised,u,v);
    const cross=Math.abs(y(u,v)-plate);
    if(cross>1.1)issue('bank_'+Math.round(u/12)+'_'+Math.round(v/12),cross,u,v);
   }
   const slope=Math.hypot(y(x+.5,z)-y(x-.5,z),y(x,z+.5)-y(x,z-.5));
   if(slope>.4)issue('steepRoad_'+Math.round(x/12)+'_'+Math.round(z/12),slope,x,z);
   roadMax=Math.max(roadMax,slope);
   const {best,hit}=collide(x,z);
   if(best<1.91)issue('collision_'+Math.round(hit[0])+'_'+Math.round(hit[1]),1.91-best,x,z);
  }
  for(const row of spots){
   const [id,x,z,,,,m,n,,r,l,u,v]=row;
   for(const [name,j,k,size] of [['table',x,z,1.4],['ring',r,l,.68],['grill',u,v,.56],['post',m,n,.21]]){
    const loop=camp==='cotton'&&id[0]!=='G';
    if(loop&&['A13','A22','B21'].includes(id)&&(name==='post'||name==='ring')){
     assert.equal(j,null,id+' has no confirmed '+name);
     continue;
    }
    if((name==='grill'&&(u==null||camp==='black'||camp==='cotton'))||(name==='table'&&camp==='cotton'&&id[0]==='G'))continue;
    let range=0;
    const off=y(j,k);
    for(let i=0;i<=14;i++){
     const a=j+Math.sin(i*.45)*size,h=k+Math.cos(i*.45)*size;
     const lift=Math.abs(y(a,h)-off);
     range=Math.max(range,lift);
     if(g(a,h)>.08)issue(id+' '+name+' inside stone',g(a,h),a,h);
    }
    if(range>({table:.119,ring:.109,grill:.167,post:.25}[name]))issue(id+' '+name+' footing',range,j,k);
    const raised=camp==='black'&&[28,29,30,31,32,33,34,48].includes(+id);
    const low=camp==='black'&&id!=='61'&&id!=='92'||camp==='cotton';
    const kf={
     table:loop?'pitchComposite':camp==='cotton'?'pitchCottonTable':camp==='black'?'pitchSandTable':'pitchTable',
     ring:loop?'pitchAsh':raised?'pitchDrum':low?'pitchFirebox':'pitchRing',
     post:loop?(id[0]==='A'?'pitchAmber':'pitchPale'):camp==='ryan'&&id==='32'?'pitchIvory':id[0]==='G'?(camp==='cotton'?'pitchRamada':'stationGroup')+id.slice(1):({black:'pitchIvory',cotton:'pitchChalk'}[camp]||'pitchStake'),
     grill:'pitchBarbecue'
    }[name];
    let found=false;
    for(let i=0;i<a.length;i+=10){
     const range=Math.hypot(a[i+1]-j,a[i+3]-k);
     if(range<.051&&(a[i]===f.kit.ids.get(kf)||(name==='post'&&a[i]===f.kit.ids.get('pitchSlip')))){
      found=true;
     }
    }
    if(!found) issue(id+' '+name+' missing',0,j,k);
   }
   if(camp==='indian'&&id==='1'){
    const near=(name,x,z,r)=>a.some((k,i)=>i%10===0&&k===f.kit.ids.get(name)&&Math.hypot(a[i+1]-x,a[i+3]-z)<r);
    assert(near('pitchTerrace',1360,-8717,.01));
    assert(near('pitchRaised',1357.11,-8723.56,.01));
    assert(!near('pitchBarbecue',1359.47,-8718.2,10),'grate on the ring at site 1');
    for(let i=0;i<4;i++)assert(near('pitchBollard',1359.96+i*1.55,-8714.32+i*.13,.02));
    assert(collide(1362.285,-8714.125).best>.65,'gap through timber posts');
   }
   if(camp==='indian'&&id[0]==='G'){
    let count=0;
    for(const [u0,v0] of groupTables){
     const delta=Math.hypot(u0-x,v0-z);
     if(delta>7)continue;
     count++;
     if(delta<2.93||Math.hypot(u0-r,v0-l)<2.11||Math.hypot(u0-u,v0-v)<2.02)issue(id+' crowding',delta,u0,v0);
     for(let k=0;k<16;k++){
      const xx=u0+1.4*Math.sin(k*.393),zz=v0+1.4*Math.cos(k*.393);
      const lift=Math.abs(y(u0,v0)-y(xx,zz));
      if(g(xx,zz)>.08)issue(id+' extra buried',g(xx,zz),xx,zz);
      if(lift>.122)issue(id+' extra footing',lift,u0,v0);
     }
    }
    if(count<2)issue(id+' group seating',count,x,z);
   }
   const route=approach(camp,row);
   for(let step=1;step<route.length;step++){
    const [A,B]=route[step-1],[X,Z]=route[step];
    const d=Math.hypot(X-A,Z-B),end=step===route.length-1&&X===x&&Z===z?1.9:0;
    for(let i=0;i<d-end;i+=.45){
     const j=A+(X-A)*i/d,k=B+(Z-B)*i/d;
     const slope=Math.hypot(y(j+.5,k)-y(j-.5,k),y(j,k+.5)-y(j,k-.5));max=Math.max(max,slope);
     if(slope>.5)issue(id+' steep',slope,j,k);
     if(g(j,k)>.15)issue(id+' blocked',g(j,k),j,k);
     const {best,hit}=collide(j,k);
     if(best<.43)issue(id+' solid at '+hit.slice(0,2).map(t=>t.toFixed(1)).join(' '),.43-best,j,k);
    }
   }
  }
 }
 console.log(camp,list.length,'pitches',total,'road samples',cells.size,'terrain frames',max.toFixed(2),'max slope',roadMax.toFixed(2),'road slope',fault.size,'flags');
 assert(total>150,camp+' has no campground road');
 assert.equal(fault.size,0,camp+' access/footing '+JSON.stringify([...fault]));
}

function seating(f,patch,s){
 const bad={},pages=new Map();
 function reach(x,z){
  const u=Math.round(x/192)*192,v=Math.round(z/192)*192,key=u+'/'+v;
  if(!pages.has(key))pages.set(key,patch(f,u,v));
  return pages.get(key);
 }
 function flag(test,name,value,x,z){
  if(test&&(!bad[name]||bad[name].value<value))bad[name]={value,x,z};
 }
 function around(x,z,w,t=0,label='bench'){
  const p=reach(x,z),g=contact(p,x,z);
  const h=(u,v)=>contact(p,u,v);
  for(const q of [-.493,-.353,0,.353,.493]){
   const u=x+w*q*Math.cos(t),v=z+w*q*Math.sin(t);
   const d=Math.abs(g-h(u,v));
   flag(d>.113,label+' slope '+Math.round(x/6),d,x,z);
   const k=s.height(u,v)-h(u,v);
   flag(k>.035,label+' stone '+Math.round(z/6),k,x,z);
  }
 }
 function route(key,xy,margin){
  let gp=9,danger,row=0,grade=0;
  for(let i=2;i<xy.length;i+=2){
   const dx=xy[i]-xy[i-2],dz=xy[i+1]-xy[i-1],L=Math.ceil(Math.hypot(dx,dz)/.226);
   for(let j=0;j<=L;j++){
    const x=xy[i-2]+dx*j/L,z=xy[i-1]+dz*j/L,p=reach(x,z),c=p.vegetation.colliders;
    const h=(u,v)=>contact(p,u,v),g=h(x,z);
    const lift=Math.hypot(h(x+.5,z)-h(x-.5,z),h(x,z+.5)-h(x,z-.5));
    if(lift>grade)grade=lift;
    flag(lift>.35,key+' grade',lift,x,z);
    for(const q of [-.812,0,.812]){
     const u=x+q*dz/Math.hypot(dx,dz),v=z-q*dx/Math.hypot(dx,dz);
     const rock=s.height(u,v)-h(u,v);
     flag(rock>.056,key+' stone',rock,u,v);
    }
    for(let n=0;n<c.length;n+=5){
     const u=c[n],v=c[n+1];
     if(Math.abs(u-x)>21||Math.abs(v-z)>21)continue;
     const gap=Math.hypot(x-u,z-v)-c[n+2];
     if(gap<gp){gp=gap;danger=[x,z,u,v].map(a=>+a.toFixed(2))}
     if(gap<margin)flag(true,key+' near '+Math.round(u)+' '+Math.round(v),margin-gap,x,z);
    }
    row++;
   }
  }
  console.log(key,row,'grade',grade.toFixed(2),'gap',gp.toFixed(2),danger);
 }
 for(const [x,z,a] of [...cove,...cotton])around(x,z,2.04,a*Math.PI/180);
 route('cove',aisle,.516);route('south',southWalk,.516);route('north',northWalk,.516);route('arc',arc,.516);route('branch',branch,.516);
 assert.equal(cove.length+cotton.length,71);
 assert.deepEqual(bad,{});
}

// For each bottom surface, require support from soil or a lower solid.
// Evaluate in translated mesh space. Sample the more detailed vertices
// again for grazing cases to distinguish a small foot from a floating slab.
function support(f,patch,kit,load,space){
 const vert=new Float32Array(load(kit.files.vb).buffer);
 let pages=0;
 const cells=new Map(),sampleBy=new Map();
 function mesh(i,lod){
  const key=i+'_'+lod;
  if(sampleBy.has(key))return sampleBy.get(key);
  const lods=kit.meshes['rock'+i];
  const begin=lods[lod][2],end=lods[lod+1][2];
  const rows=[];
  for(let j=begin;j<end;j++)rows.push([vert[j*8],vert[j*8+1]+.366,vert[j*8+2]]);
  sampleBy.set(key,rows);return rows;
 }
 let count=0,solids=0;
 for(const [id,x,z,w,d,theta,low,high] of campStones){
  const code=x>10000?z<2000?'belle':'white':z< -2000?'indian':x>1200?'ryan':'hidden';
  const key=[Math.round(x/184),Math.round(z/184)].join('/');
  if(!cells.has(key))cells.set(key,[]);
  cells.get(key).push({id,x,z,w,d,theta,low,high,code});
 }
 const flags=[];
 for(const [cell,pieces] of cells){
  const [wx,wz]=cell.split('/').map(j=>+j*184);
  const p=patch(f,wx,wz);pages++;
  for(const {id,x,z,w,d,theta,low,high,code} of pieces){
   count++;
   const h=high-low,a=theta*Math.PI/180,c=Math.cos(a),s=Math.sin(a);
   const stamp=(u,v)=>Math.floor(u/16)+32768*Math.floor(v/16);
   const list=space.blocks.get(stamp(x,z));
   const target=list.find(t=>Math.abs(t.x-x)<1e-5&&Math.abs(t.z-z)<1e-5&&Math.abs(t.lift*4094-h)<1e-3);
   if(!target)throw Error('unknown '+[id,x,z]);
   const other=list.filter(t=>t!==target);
   let min=1e6,inside=0,seen=0,support;
   function run(lod){
    for(const [fx,fy,fz] of mesh(id,lod)){
     if(fy>.655)continue;
     const u=x+fx*w*c-fz*d*s,v=z+fz*d*c+fx*w*s,y=low+fy*h-f.datum;
     let ground=contact(p,u,v),by='soil';
     for(const t of other){
      if(t.base>=high-f.datum||t.base>y+.105||t.base+t.lift*4094<ground)continue;
      const dx=u-t.x,dz=v-t.z,i=Math.round(96+t.a*dx+t.b*dz),j=Math.round(96+t.c*dx+t.d*dz);
      if(i<0||j<0||i>=193||j>=193)continue;
      const sample=space.caps[t.offset+j*193+i];
      if(sample&&t.base+t.lift*(sample-1)>ground){
       ground=t.base+t.lift*(sample-1);by=[t.x,t.z];
      }
     }
     if(y-ground<min){min=y-ground;support=by;}
     if(ground>y)inside++;
     seen++;
    }
   }
   run(1);
   if(min>-.18||inside/seen<.01)run(0);
   if(min>-.055||inside/seen<.003)flags.push([min,inside/seen,code,id,x,z,low,high,support]);
   if(min>0)solids++;
  }
 }
 console.log(pages+' pages, '+count+' hand-set rocks, '+solids+' with no sampled support, '+flags.length+' thin contacts');
 assert.equal(flags.length,0,'Loose stone contacts '+JSON.stringify(flags));
}
