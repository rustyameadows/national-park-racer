import {sunshade} from './camp-services.js';
import {valleyGap,valleyPage,valleyPlot} from './valley.js';
import {entryLift} from './arrivals.js';
import {Journey} from './journey.js';
import {groveName} from './mariposa.js';
import {fallsSpan,overFalls} from './solduc.js';
import {onBridge} from './mora.js';
import {below,onDeck,lining,shoulder,terrace} from './wawona.js';
import {BuildQueue} from './build-queue.js';
import {Stands} from './stands.js';
import {closestStop,stopDistance,stopsFor} from './itineraries.js';
import {excursion,stationOn} from './drives.js';
import {Atlas} from './atlas.js';
import {drawInset,place,jumboCamp} from './cartography.js';
import {Formation,areaGap,OX,OZ} from './formation.js';
import {loadBlock,inside} from './io.js';
import {District,bilinear,clamp,contact,maskIndex,surface,radius,tile,maskSide} from './land.js';
const same=(a,x,z)=>a&&a.x===x&&a.z===z;
const dist=(a,x,z)=>a?Math.max(Math.abs(a.x-x),Math.abs(a.z-z)):1e12;
const snap=v=>Math.round(v/64)*64;

// The worker owns decoded elevation pages and clipmap construction. Keep only
// a small LRU of delta streams here. GPU resources have a fixed maximum size,
// even after crossing the whole park or revisiting every destination.
export class Region extends District{
 static async start(d,meta,world,performanceMode){
  if(world.stage)meta={...meta,stage:true,flares:{...meta.flares,...meta.widths}};
  const [vertical,paths,rim]=await Promise.all(['ridges',world.stage?'race':'lines',world.stage?'deck':meta.regionOnly?'grades':'rim'].map(k=>loadBlock(d,meta.files[k],0,k)));
  const station=meta.regionOnly?await loadBlock(d,world.files.journal,0,'Journal path'):null;
  const region=new Region(d,meta,vertical,paths,rim,world,performanceMode);
  if(station){
   if(!(world.loopLength>0&&station.byteLength%12===0))throw Error('Missing regional station data');
   region.station=station;region.loopLength=world.loopLength;
  }
  return region;
 }
 constructor(d,meta,vertical,paths,rim,world,lite){
  super(meta,vertical,paths,meta.regionOnly?rim:null);
  this.valley=meta.code==='YOSE';this.tunnel=false;
  this.hasRock=meta.code==='JOTR';this.showRock=false;
  this.d=d;this.stands=new Stands(this);this.home=world.visit.extent;this.scale=world.scale;this.lite=lite;
  this.datum=meta.utm[2];this.memo=new Map();this.requests=new Map();
  this.peak=0;this.bytes=0;this.loaded=0;this.evicted=0;this.failed=0;this.changes=0;
  this.active=false;this.seq=0;this.limit=meta.regionOnly?(lite?18:27):lite?(this.hasRock?16:14):23;this.vistaErrors=0;
  this.background=0;this.viewQueue=[];this.target=new Set();this.refreshAt=0;this.cooldown=new Map();
  this.journey=new Journey();
  this.at={x:0,z:0,heading:0};this.working=false;this.traveling=false;
  this.buildQueue=new BuildQueue({action:'start',meta,vertical,paths,rim,visit:this.home,scale:this.scale});
  this.indices=tile*tile*6;
  const grid=new Uint16Array(this.indices);
  for(let j=0,k=0;j<tile;j++)for(let i=0;i<tile;i++,k+=6){
   const w=tile+1,t=i+j*w;grid.set([t,t+w,t+1,t+1,t+w,t+w+1],k);
  }
  this.ib=d.createBuffer({label:'Terrain patch grid',size:grid.byteLength,usage:GPUBufferUsage.INDEX,mappedAtCreation:true});
  new Uint16Array(this.ib.getMappedRange()).set(grid);this.ib.unmap();
  this.sight=lite?1024:1536;
  this.ribbon=d.createTexture({label:'Raking sunlight, habitat and distant roads',size:[this.sight,this.sight],format:'rgba8unorm',usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.TEXTURE_BINDING});
  this.heights=d.createTexture({label:'Forest floor in contact metres',size:[radius*2+1,(radius*2+1)*(this.hasRock?2:1)],format:'r32float',usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.TEXTURE_BINDING});
  this.texture=d.createTexture({label:'Regional roads, paths and junctions',mipLevelCount:2,size:[maskSide,maskSide],format:'rgba8unorm',usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.TEXTURE_BINDING});
 }
 async beginRegion(index){
  const waypoint=this.meta.stage?[this.meta.start]:stopsFor(this.meta.code,{});
  const p=this.entry=waypoint[index]||waypoint[0];
  if(!this.inside(p.x,p.z))throw Error('Departure falls beyond this district.');
  this.span=this.meta.bounds[2];
  this.traveling=true;
  try{
   this.locate(p.x,p.z,p.heading,0,0,true,true);
   this.use(await this.make(snap(p.x),snap(p.z),this.seq));
   this.active=true;this.departed=true;
   if(this.meta.stage)this.grid={patch:this.patch,ribbon:this.longRoad,sight:this.viewpoint};
  }finally{this.traveling=false}
 }
 circuit(){return this.station}
 geographic(key,x,z){
  const g=this.meta.geo;
  return bilinear(g[key],g.stride,clamp((x-g.x)/g.step,0,g.stride-1.001),clamp((z-g.z)/g.step,0,g[key].length/g.stride-1.001));
 }
 longitude(x,z){return this.geographic('lon',x,z)}
 latitude(x,z){return this.geographic('lat',x,z)}
 stop(){
  this.seq++;this.viewQueue.length=0;this.target.clear();
  this.buildQueue.stop();this.stands.towers?.stop();
  this.formation?.detail?.dispose();
 }
 async reconnect(old){
  // Retain the CPU contact sheet, the pin, any parked return point and the
  // tunnel layer. Re-landing a kart through travel() would reset the player.
  for(const k of ['arrival','waypoints','drives','destination','at','journey','tunnel','parked','active'])this[k]=old[k];
  this.departed=old.departed;
  if(!old.trailPending())await this.trailMesh?.load();
  const stone=old.showRock||old.parked?.rock;
  await Promise.all([stone&&this.rocks(),(old.patch||old.parked?.point)&&this.stands.start()]);
  if(old.patch){
   this.use({...old.patch,approach:old.longRoad,overview:old.viewpoint});
   this.regenerate=true;
  }
  if(this.hasRock)this.changeSite(this.at.x,this.at.z);
 }
 trailPending(){return !!this.trailMesh&&!this.trailMesh.vb}
 requestTrail(){
  const scene=window.parkScene;
  if(!this.trailPending()||scene?.roam!==this||scene.homing)return;
  scene.homing=true;
  queueMicrotask(()=>window.parkLoadTrail(scene));
 }
 static clearance(bounds,x,z){
  const [x0,z0,w]=bounds;
  return Math.min(x-x0,z-z0,x0+w-x,z0+w-z);
 }
 margin(x,z){return this.meta.regionOnly?-1e6:Region.clearance(this.home,x,z)}
 // Intersection Rock and the campground occupy part of the resident
 // start mesh. The same rolling contact page serves both park districts.
 get intersection(){return !!(this.hasRock&&this.patch&&valleyPage(this.patch.x,this.patch.z))}
 insetGap(x,z){return this.intersection?valleyPlot(x,z,this.patch.x,this.patch.z):1e4}
 approachingRock(x,z){
  return this.hasRock&&valleyGap(x,z)<148&&this.margin(x,z)>166;
 }
 async rocks(){
  if(!this.hasRock)return;
  if(this.formation?.ready)return this.formation;
  if(!this.baking){
   const site=this.formation=new Formation(this);
   this.baking=site.build().then(complete=>{
    this.regenerate=true;
    return complete;
   }).finally(()=>{this.baking=null});
  }
  return this.baking;
 }
 changeSite(x,z){
  this.showRock=this.hasRock&&!!this.formation?.ready&&areaGap(x,z)>-816;
  if(this.showRock){
   this.formation.detail.setFocus([[(x-OX)*this.scale,0,(z-OZ)*this.scale]]);
   this.farSince=0;
  }else if(this.formation?.ready&&!this.parked?.rock&&areaGap(x,z)<-1600){
   if(!this.farSince)this.farSince=performance.now();
   if(performance.now()-this.farSince>24000){
    this.formation.release();this.formation=null;this.farSince=0;
    this.buildQueue.rim(null);
   }
  }
 }
 async page(key){
  if(this.memo.has(key)){
   const data=this.memo.get(key);this.memo.delete(key);this.memo.set(key,data);
   return data;
  }
  if(this.requests.has(key))return this.requests.get(key);
  const item=typeof key==='number'?this.meta.cells[key]:
   key[0]==='v'?this.meta.horizon[key.slice(1)]:this.stands.relief?.[key];
  if(!item)return null;
  const load=loadBlock(this.d,item,0,'Height '+key).then(data=>{
   this.memo.set(key,data);this.loaded++;this.bytes+=data.length;
   while(this.memo.size>this.limit){
    // Late downloads from a previous destination must not push out
    // a pinned survey or the page directly under the wheels.
    const old=[...this.memo.keys()].find(k=>!this.target.has(k))??this.memo.keys().next().value;
    this.bytes-=this.memo.get(old).length;
    this.memo.delete(old);this.evicted++;
   }
   this.peak=Math.max(this.bytes,this.peak);return data;
  }).finally(()=>this.requests.delete(key));
  this.requests.set(key,load);
  return load;
 }
 keys(x,z){
  const center=this.cell(x,z);
  if(!this.meta.cells[center])throw Error('Outside terrain coverage.');
  const keys=[center];
  for(let j=-1;j<=1;j++)for(let i=-1;i<=1;i++){
   if(center%this.width+i<0||center%this.width+i>=this.width)continue;
   const k=center+i+j*this.width;
   if((i||j)&&this.meta.cells[k])keys.push(k);
  }
  return keys;
 }
 hills(x,z){
  const width=this.width/4;
  const midX=(x-this.x0)/8192,midZ=(z-this.z0)/8192;
  const range=this.lite?.439:.973;
  const keys=[];
  for(let j=Math.floor(midZ-range);j<=Math.floor(midZ+range);j++){
   for(let i=Math.floor(midX-range);i<=Math.floor(midX+range);i++){
    if(i<0||i>=width)continue;
    const k=i+j*width;
    if(this.meta.horizon?.[k])keys.push('v'+k);
   }
  }
  if(this.valley&&x> -10900&&x<7110&&z> -3700&&z<6900){
   for(const east of [-49,4864])for(const south of [-608,3112]){
    const key=Math.floor((east-this.x0)/8192)+width*Math.floor((south-this.z0)/8192);
    if(keys.length<this.limit-10&&this.meta.horizon[key]&&!keys.includes('v'+key))keys.push('v'+key);
   }
  }
  return keys;
 }
 // A late distant hillside must never block the road. At most two optional
 // downloads can run alongside the pages carrying the kart and its camera.
 backfill(){
  while(this.background<2&&this.viewQueue.length){
   const key=this.viewQueue.shift();
   if(this.memo.has(key)||this.requests.has(key)||this.cooldown.get(key)>performance.now())continue;
   this.background++;
   this.page(key).then(()=>{
    this.cooldown.delete(key);
    if(this.target.has(key)&&!this.buildQueue.resident.has(key)&&!this.refreshAt)
     this.refreshAt=performance.now()+196;
   }).catch(()=>{
    this.vistaErrors++;this.cooldown.set(key,performance.now()+5600);
   }).finally(()=>{this.background--;this.backfill()});
  }
 }
 async make(x,z,seq){
  const range=key=>{
   const wide=typeof key==='string';
   const i=wide?+key.slice(1):key,side=wide?8192:2048,width=wide?this.width/4:this.width;
   const a=x-this.x0-side*(i%width),b=z-this.z0-side*Math.floor(i/width);
   return Math.max(0,-a,-b,a-side,b-side);
  };
  const near=this.keys(x,z).sort((a,b)=>range(a)-range(b));
  const hills=this.hills(x,z).sort((a,b)=>range(a)-range(b));
  const need=near.filter(k=>range(k)<=346);
  const want=near.concat(hills);
  // Close surveys set the actual grade. Give them priority over the
  // background rings, which can arrive later without moving the kart.
  const backdrop=this.meta.code==='OLYM'?'strait':'skyline';
  const lookout=this.hasRock?Math.max(Math.abs(x+1412),Math.abs(z-9804)):
   this.meta.code==='OLYM'?Math.max(Math.abs(x-31660),Math.abs(z+12555)):Infinity;
  this.target=new Set(want);
  this.viewQueue=near.filter(k=>!need.includes(k)).concat(hills);
  // The skyline joins the target set after loading the local survey.
  // Keep its retry timer even when the driver crosses patch boundaries.
  for(const k of this.cooldown.keys())if(!this.target.has(k)&&(k!==backdrop||lookout>=4768))this.cooldown.delete(k);
  const essential=Promise.all(need.map(k=>this.page(k)));
  const plants=this.stands.start();
  this.backfill();
  const [driving]=await Promise.all([essential,plants]);
  if(seq!==this.seq)return null;
  const reach=this.meta.regionOnly?293:476;
  const sites=this.stands.surveys.filter(h=>x>=h.x-reach&&z>=h.z-reach&&x<=h.x+h.width+reach&&z<=h.z+h.height+reach);
  const scenic=lookout<4768&&this.stands.relief?.[backdrop];
  // In reduced-memory mode two overlapping LiDAR sheets plus a skyline
  // can displace a page. Always give up a far hill before a driving page.
  const budget=this.limit-sites.length-(scenic?1:0);
  if(want.length>budget){
   for(const k of want.splice(budget))this.target.delete(k);
   this.viewQueue=this.viewQueue.filter(k=>this.target.has(k));
  }
  for(const h of sites){this.target.add(h.name);want.push(h.name)}
  await Promise.all(sites.map(h=>this.page(h.name)));
  if(seq!==this.seq)return null;
  if(scenic){
   this.target.add(backdrop);want.push(backdrop);
   this.viewQueue.unshift(backdrop);this.backfill();
  }
  const inputs=new Map();
  for(const k of want){
   const data=this.memo.get(k)||driving[need.indexOf(k)];
   if(!data)continue;
   inputs.set(k,data);
  }
  this.refreshAt=0;
  // First draw the road, then update shadows as the hills arrive.
  const complete=+(inputs.size===want.length);
  const state=complete+(inputs.has('lookout')?2:0)+(inputs.has(backdrop)?4:0);
  const stable=this.viewpoint&&Math.abs(x-this.viewpoint[0])<384&&Math.abs(z-this.viewpoint[1])<384;
  const current=stable&&((state^this.viewpoint[3])&6)===0;
  const longRoad=current&&(!complete||(this.viewpoint[3]&1))?null:
   [Math.round(x/512)*512,Math.round(z/512)*512,this.sight,state];
  const data=await this.buildQueue.build(x,z,inputs,longRoad);
  if(!data||this.seq!==seq)return null;
  this.ms=data.ms;
  this.stands.prep(data.patch);
  return data.patch;
 }
 use(next){
  const d=this.d;
  if(!this.vb||this.vb.size<next.vb.length){
   const before=this.vb;
   this.vb=d.createBuffer({label:'Continuous relief',size:next.vb.length,usage:GPUBufferUsage.COPY_DST|GPUBufferUsage.VERTEX});
   before?.destroy();
  }
  d.queue.writeBuffer(this.vb,0,next.vb);
  if(next.approach){
   this.viewpoint=next.overview;
   this.longRoad=next.approach;
   d.queue.writeTexture({texture:this.ribbon},next.approach,{bytesPerRow:this.sight*4},[this.sight,this.sight]);
   next.approach=null;
  }
  d.queue.writeTexture({texture:this.heights},next.alt,{bytesPerRow:(radius*2+1)*4},[radius*2+1,radius*2+1]);
  if(next.valleyBed){
   const w=radius*2+1;
   d.queue.writeTexture({texture:this.heights,origin:[0,w]},next.valleyBed,{bytesPerRow:w*4},[w,w]);
  }
  d.queue.writeTexture({texture:this.texture,mipLevel:1},next.junctions,{bytesPerRow:maskSide*2},[maskSide/2,maskSide/2]);
  d.queue.writeTexture({texture:this.texture},next.mask,{bytesPerRow:maskSide*4},[maskSide,maskSide]);
  this.vbBytes=next.vb.length;
  this.stands.swap(next);
  this.patch=next;this.changes++;
  this.error='';this.retryAfter=0;
 }
 // A player can fly several km from a parked kart and close the
 // survey while the connection is down. Keep one complete patch, so
 // restoring the exact wheel heights, plants and road takes no fetch.
 park(x,z){
  const point=this.intersection||dist(this.patch,x,z)<radius?this.patch:null;
  const rock=this.hasRock&&areaGap(x,z)>-863;
  this.parked={point,x,z,rock,focus:this.at,road:this.longRoad,viewpoint:this.viewpoint,tunnel:this.tunnel};
  this.tunnel=false;
 }
 land(back){
  const saved=this.parked;
  this.parked=null;
  if(!back||!saved)return;
  const {point,x,z,focus,road,viewpoint}=saved;
  this.at=focus;this.tunnel=saved.tunnel;
  this.seq++;this.working=false;this.error='';this.retryAfter=0;
  if(point&&this.patch!==point){
   if(viewpoint!==this.viewpoint){point.overview=viewpoint;point.approach=road}
   this.use(point);
   this.regenerate=true;
  }
  this.active=!!point&&this.margin(x,z)<86;
  if(this.hasRock)this.changeSite(x,z);
 }
 request(x,z){
  const seq=++this.seq;this.working={x,z};
  this.make(x,z,seq).then(next=>{
   if(seq!==this.seq||!next)return;
   if(dist(next,this.at.x,this.at.z)<radius-24)this.use(next);
  }).catch(error=>{
   if(seq!==this.seq)return;
   this.failed++;this.retryAfter=performance.now()+2400;this.error=error.message;
   console.warn('Holding the last complete terrain patch.',error);
  }).finally(()=>{if(seq===this.seq)this.working=false});
 }
 // Split stages have two independent clipmaps. Recenter each on the
 // corresponding *kart*, even in rear view or while the camera orbits.
 followRace(fr,slot){
  const j=32+slot*16;
  const x=fr[j+3]/this.scale,z=fr[j+11]/this.scale;
  const heading=Math.atan2(-fr[j+2],fr[j+10]);
  const speed=fr[j-3]/this.scale;
  if(this.grid&&dist(this.patch,x,z)>90&&dist(this.grid.patch,x,z)<62){
   // A rapid restart can jump the whole length of a stage. Keep a
   // complete starting patch, including its ribbon, for this one case.
   this.seq++;this.working=false;
   this.use({...this.grid.patch,approach:this.grid.ribbon,overview:this.grid.sight});
   this.regenerate=true;
  }
  this.locate(x,z,heading,Math.sin(heading)*speed,-Math.cos(heading)*speed,true,true);
 }
 locate(x,z,heading,vx,vz,driving,roaming,tour=-1,approach=false){
  this.at={x,z,heading,vx,vz,driving,roaming,tour,approach};
  if(!this.arrival){
   this.arrival={x,z,heading};
   this.waypoints=this.meta.stage?[]:stopsFor(this.meta.code,this.arrival);
   this.drives=new Map();
   for(const s of this.waypoints){
    try{
     const trip=excursion(this,s);
     if(trip)this.drives.set(s.i,trip);
    }catch(e){console.warn('Guided drive unavailable.',e)}
   }
  }
  if(this.traveling||this.trailPending()&&!this.departed)return;
  if(this.valley&&!this.parked)this.tunnel=below(x,z,this.tunnel);
  const margin=this.margin(x,z);
  // Three km of approach before the loop. Retry an interrupted request
  // without holding the kart when local terrain is still available.
  if(this.trailPending()&&margin> -3000&&!this.warming&&!(this.warmRetry>performance.now())){
   this.warming=this.trailMesh.load().catch(()=>{
    this.warmRetry=performance.now()+5200;
   }).finally(()=>{this.warming=null});
  }
  if(this.hasRock){
   if(areaGap(x,z)>-1360&&!this.formation?.ready&&!this.baking&&!(this.rockRetry>performance.now())){
    this.rocks().catch(error=>{this.rockRetry=performance.now()+5500;this.error=error.message;this.failed++});
   }
   this.changeSite(x,z);
  }
  this.active=!!this.patch&&margin<86&&dist(this.patch,x,z)<radius-3;
  if(this.working||this.retryAfter>performance.now())return;
  if(margin>166&&!this.approachingRock(x,z))return;
  const cx=snap(x+clamp(vx*.48,-10,10)),cz=snap(z+clamp(vz*.48,-10,10));
  const now=performance.now();
  if(this.cooldown.size){
   for(const [k,time] of this.cooldown)if(time<=now){
    this.cooldown.delete(k);
    if(this.target.has(k))this.viewQueue.push(k);
   }
   this.backfill();
  }
  const fresh=this.refreshAt&&this.refreshAt<=now;
  if(this.regenerate||fresh||!same(this.patch,cx,cz)&&dist(this.patch,x,z)>34){
   this.regenerate=false;this.request(cx,cz);
  }
 }
 // A scenic arrival can face the view while the wheels point down the
 // way out. This is only queried on arrival, never while driving past.
 arrivalView(x,z){
  const stop=this.waypoints?.find(s=>s.view!=null&&Math.hypot(s.x-x,s.z-z)<1.95);
  return stop?.view??null;
 }
 terraceLift(x,z){
  if(this.meta.code==='OLYM'&&x>8536&&x<8582&&z> -9771&&z< -9735){
   const bridge=clamp((13.7-Math.abs(z+9754.24))/7,0,1)*clamp((5-Math.abs(x-8545.6))/3,0,1);
   const edge=clamp((9.38-Math.hypot(x-8564.77,z+9747.87))/5.97,0,1);
   return Math.max(4.16*edge,2.58*bridge);
  }
  if(this.valley)return .821*clamp((18-Math.hypot(x-1511,z-1671))*.085,0,1);
  return this.hasRock?clamp((30-Math.hypot(x+1398,z-9804))*.053,0,1):0;
 }
 widen(x,z,angle){
  if(this.valley&&x> -1611&&z>26770&&z<26835)return 74*this.vista(x,z);
  if(this.valley&&x> -1552&&z>26720&&z<26743)return 62*this.vista(x,z);
  if(this.meta.code==='OLYM')return this.terraceLift(x,z)*4.38;
  if(!this.hasRock||x<14390||x>14660)return 0;
  const arch=z>3010&&z<3060;
  if(!arch&&(z<2780||z>2860))return 0;
  const dx=(arch?14431:14623.25)-x,dz=(arch?3037.5:2818.75)-z;
  const range=Math.hypot(dx,dz);
  const facing=(Math.sin(angle)*dx-Math.cos(angle)*dz)/Math.max(range,.01);
  return (arch?18:6)*clamp((facing-.38)*2.17,0,1)*clamp((18-range)/9,0,1)*clamp((range-.5)*.36,0,1);
 }
 vista(x,z){
  if(this.hasRock&&x>14390&&x<14660){
   if(z>3010&&z<3060)return .278*clamp((18-Math.hypot(x-14426,z-3037))/8,0,1);
   if(z>2780&&z<2860)return .178*clamp((21-Math.hypot(x-14623,z-2819))/11,0,1);
  }
  if(this.hasRock&&z>9730&&z<9890&&x> -1490&&x< -1290){
   return .163*clamp((62-Math.hypot(x+1393,z-9805))/37,0,1);
  }else if(this.meta.code==='OLYM'){
   if(x>8536&&x<8582&&z> -9771&&z< -9735)return (x>8553?.098:.112)*this.terraceLift(x,z);
   if(x>29900&&x<30660&&z< -13450&&z> -14400)return .103*clamp((328-Math.hypot(x-30308,z+13805))/200,0,1);
   if(z< -9400&&z> -9660&&x< -53320)return .148*clamp((107-Math.hypot(x+53429,z+9582))/48,0,1);
  }else if(this.valley&&x> -1611&&x< -1501&&z>26684&&z<26845){
   const giant=.406*clamp((29-Math.hypot(x+1582,z-26802))/18,0,1);
   const passage=.192*clamp((12-Math.hypot(x+1530,z-26736))/7,0,1);
   return Math.max(giant,passage);
  }else if(this.valley&&z< -17580&&x>29800){
   return .143*clamp((18-Math.hypot(x-29829,z+17602))/10,0,1);
  }else if(this.valley&&z<1723&&x>1485&&x<1563){
   return .192*clamp((24-Math.hypot(x-1513,z-1670))/15,0,1);
  }else if(this.valley&&z>3000&&x< -7590){
   return .107*clamp((49-Math.hypot(x+7655,z-3077))/24,0,1);
  }
  return 0;
 }
 onRock(x,z){return this.hasRock&&this.formation?.ready&&areaGap(x,z)>=0}
 // A picnic shade is open underneath. Test both faces of its roof,
 // independently of the posts, ground and low table contact patches.
 shadeTop(x,z,pad=0){
  const q=this.hasRock&&sunshade(x,z,pad);
  return q?this.elevation(q.x,q.z)+q.roof:-1e6;
 }
 push(x,z,r,limit,chip){
  if(this.tunnel)return shoulder(this,x,z,r);
  if(this.onRock(x,z))return this.formation.contact(x,z,r,limit,chip,this);
  if(this.hasRock&&x>33254&&x<33323&&z>29653&&z<29804){
   const q=sunshade(x,z,r);
   if(q){
    const top=this.elevation(q.x,q.z)+q.roof;
    if(limit<top&&limit>top-1.305){
     // Sliding past a fascia must not snap the kart onto the roof.
     const u=(x-q.x)*q.c+(z-q.z)*q.s,v=(z-q.z)*q.c-(x-q.x)*q.s;
     const dx=q.w*.5+r-Math.abs(u),dz=q.d*.5+r-Math.abs(v);
     if(dx<dz){x+=q.c*Math.sign(u)*dx;z+=q.s*Math.sign(u)*dx}
     else{x-=q.s*Math.sign(v)*dz;z+=q.c*Math.sign(v)*dz}
    }
   }
  }
  if(this.patch?.contacts)return this.patch.contacts.push(x,z,r,limit,chip,this);
  this.clipZ=z;return x;
 }
 summit(x,z,h,cap){
  if(this.tunnel)return h;
  if(this.onRock(x,z))return this.formation.support(x,z,h,cap);
  const top=this.shadeTop(x,z,.374);
  if(top<=cap)h=Math.max(h,top);
  return this.patch?.contacts?.top(x,z,h,cap,true)??h;
 }
 obstacle(x,z,height=0){
  if(this.tunnel)return lining(x,z,height);
  const top=this.shadeTop(x,z,.12);
  if(height>top-.362&&height<=top+.146)return top;
  return this.onRock(x,z)?this.formation.high(Math.round((x-9264)*4),Math.round((z-1480)*4)):(this.patch?.contacts?.top(x,z,-1000,1e6,false,height)??-1000);
 }
 elevation(x,z){
  if(this.tunnel){const y=onDeck(x,z);if(y!==null)return y}
  if(this.onRock(x,z))return this.formation.altitude(x,z);
  if(dist(this.patch,x,z)<radius-.1)return contact(this.patch,x,z)+(this.hasRock?entryLift(x,z):0);
  return this.baseY(x,z)-this.datum;
 }
 water(x,z){
  if(this.tunnel||this.onRock(x,z)||this.patch?.bridge&&onBridge(x,z))return 0;
  // On a graded desert map the blue channel encodes extra road width
  // in 1/24 m steps. Reading it as shore cover makes a wide turnout wet.
  if(!this.patch||this.patch.flares)return 0;
  if(this.patch.falls){if(fallsSpan(x,z))return 0;if(overFalls(x,z))return 1}
  const idx=maskIndex(this.patch,x,z);
  return idx<0?0:this.patch.mask[idx+2]/255;
 }
 surface(x,z,margin){
  if(this.valley&&(this.tunnel&&onDeck(x,z)!==null||terrace(x,z)<0))return 5;
  if(this.onRock(x,z))return this.formation.type(x,z);
  return this.patch?surface(this.patch,x,z,margin):0;
 }
 gapAt(x,z){
  const m=this.margin(x,z);
  if(m>30)return 30;
  const ready=this.patch?radius-7-dist(this.patch,x,z):-1;
  if(ready<0)return Math.min(30,m);
  const art=this.hasRock&&!this.formation?.ready?-areaGap(x,z)-6:40;
  return Math.min(this.gap(x,z),Math.max(m,ready),art);
 }
 pendingEdge(x,z){
  if(this.gap(x,z,2)<.5)return false;
  if(this.hasRock&&!this.formation?.ready&&areaGap(x,z)>-26)return true;
  return this.margin(x,z)<21&&dist(this.patch,x,z)>radius-28;
 }
 clip(x,z,r){
  if(this.gapAt(x,z)>=r){this.clipZ=z;return x}
  const at=this.at;
  if(this.margin(x,z)>-2&&dist(this.patch,x,z)>radius-8){
   const [x0,z0,n]=this.home;
   this.clipZ=clamp(z,z0+r,z0+n-r);return clamp(x,x0+r,x0+n-r);
  }
  // When a tile is awaiting a retry or the boundary is reached, slide
  // along the edge. Never place a wheel on missing elevation samples.
  if(this.gapAt(x,at.z)>=r){this.clipZ=at.z;return x}
  if(this.gapAt(at.x,z)>=r){this.clipZ=z;return at.x}
  this.clipZ=at.z;return at.x;
 }
 placePin(x,z){
  this.destination=Number.isFinite(x+z)?{x,z}:null;
 }
 recordVisit(x,z,serial){this.journey.add(x,z,serial)}
 insetBytes(x,z,span){return drawInset(this,x,z,span)}
 nameAt(x,z){return place(this,x,z)}
 edgeAhead(){
  if(this.error||this.baking||this.working||this.pendingEdge(this.at.x,this.at.z))return true;
  const {x,z,vx,vz,heading}=this.at;
  const v=Math.hypot(vx,vz),dx=v>1?vx/v:Math.sin(heading),dz=v>1?vz/v:-Math.cos(heading);
  return this.gap(x+dx*5,z+dz*5,33)<this.gap(x,z,33)+.35;
 }
 notice(){
  if(this.error)return 'Catching up on terrain. The game will retry.';
  if(this.baking)return 'Loading Skull Rock';
  return this.working||this.pendingEdge(this.at.x,this.at.z)?'Loading terrain':'Park boundary';
 }
 openAtlas(){
  if(!window.parkAtlas)return false;
  queueMicrotask(()=>window.parkAtlas());
  return true;
 }
 locality(){
  if(!this.waypoints)return '';
  const stop=closestStop(this.at,this.waypoints);
  if(this.tunnel)return 'Wawona Tunnel';
  if(this.meta.code==='OLYM'){
   const {x,z}=this.at;
   if(Math.hypot(x-8489,z+9787)<25)return 'Canyon Creek Shelter';
   if(Math.hypot(x-7421,z+10115)<71)return 'Sol Duc Falls Trail';
   if(Math.hypot(x+51248,z+7342)<56)return 'Dickey River';
   if(Math.hypot(x+52641,z+7224)<249)return 'Rialto Beach';
   if(Math.hypot(x+51944,z+7374)<572)return 'Mora Road';
  }
  if(this.valley&&this.at.z>26500){
   const label=groveName(this.at.x,this.at.z);
   if(label)return label;
  }
  if(this.onRock(this.at.x,this.at.z)){
   return jumboCamp(this.at.x,this.at.z)?'Jumbo Rocks':'Skull Rock';
  }
  return stopDistance(stop,this.at)<650?stop.name:'';
 }
 showMap(dialog,root){return new Atlas(this,dialog,root)}
 guideAction(x,z){
  return this.roadGuide(x,z)||this.onRock(x,z)||this.margin(x,z)>=0?'Guide':'Places';
 }
 roadGuide(x,z,start=false){
  if(!this.tunnel&&this.valley&&below(x,z,true))return null;
  let best=null,score=-Infinity;
  for(const trip of this.drives.values()){
   const {distance,station}=stationOn(trip,x,z,4.3);
   if(distance>=4.3||station>=trip.span-1.2)continue;
   if(!this.meta.regionOnly)return trip;
   if(trip===this.requestedTrip){best=trip;break}
   const points=new Float32Array(trip.tour.buffer);
   const j=Math.round((points.length/3-1)*station/trip.span)*3,k=Math.min(j+9,points.length-3);
   const facing=Math.atan2(points[k]-points[j],points[j+1]-points[k+1]);
   // A short drive can share every metre with a longer guide. Give the
   // actual selection priority after a takeover, while it still fits the
   // position and direction. A fresh arrival always chooses afresh.
   const along=Math.cos(facing-this.at.heading);
   if(!this.traveling&&trip===this.resumeTrip&&along>.2){best=trip;break}
   const rank=2*along-.37*distance+(station<10?1.5:0);
   if(rank>score){score=rank;best=trip}
  }
  // Map labels and the next-stop prompt also call roadGuide. Only an
  // actual driver request may remember a route.
  if(start)this.resumeTrip=best;
  return best;
 }
 async travel(x,z,heading=0,tour=false,signal=null){
  if(this.traveling||!this.inside(x,z))return false;
  if(tour){
   const trip=[...this.drives.values()].find(t=>Math.hypot(t.stop.x-x,t.stop.z-z)<1);
   if(trip){x=trip.position.x;z=trip.position.z;heading=trip.heading}
  }
  const seq=++this.seq,old=this.patch,oldLayer=this.tunnel;
  this.traveling=true;this.working=false;this.placed=false;
  try{
   const m=this.margin(x,z);
   if(m> -2150&&this.trailPending())await this.trailMesh.load();
   if(signal?.aborted)return false;
   if(this.hasRock&&areaGap(x,z)>-863)await this.rocks();
   if(signal?.aborted)return false;
   const inset=this.approachingRock(x,z);
   const next=(inset||m<=166)&&!same(this.patch,snap(x),snap(z))?await this.make(snap(x),snap(z),seq):null;
   if(signal?.aborted||seq!==this.seq)return false;
   if(next)this.patch=next;
   if(this.valley)this.tunnel=below(x,z,false,true);
   this.requestedTrip=tour?[...this.drives.values()].find(t=>Math.hypot(t.position.x-x,t.position.z-z)<1):null;
   try{window.parkControl('region',x,z,heading,!!tour)}
   finally{this.requestedTrip=null}
   if(this.placed){this.destination=null;if(!tour)this.resumeTrip=null}
   if(!this.placed){this.patch=old;this.tunnel=oldLayer;return false}
   this.departed=true;
   if(next)this.use(next);
   this.active=m<86;
   this.changeSite(x,z);
   return true;
  }catch(error){
   this.patch=old;this.tunnel=oldLayer;throw error;
  }finally{this.traveling=false}
 }
 confirm(x,z,h){
  this.placed=true;this.at={...this.at,x,z,heading:h};
 }
 draw(view,p,mode){
  if(this.intersection&&!this.active&&mode!==3)return this.stands.draw(view,p,mode);
  if(!this.active||!this.patch||(mode===2&&!view.boundary)||(mode===3&&!view.reflectLake))return [0,0];
  const [center,r]=mode===2?view.farBox:view.nearBox;
  let calls=0;
  const planted=this.stands.draw(view,p,mode);
  const forest=!mode&&view.silhouettes?[]:null;
  if(!mode)p.setPipeline(view.surveyPipe);
  p.setBindGroup(0,view.regionBase);p.setVertexBuffer(0,this.vb);p.setIndexBuffer(this.ib,'uint16');
  for(const [offset,level,x,y,z,a,b,c] of this.patch.blocks){
   if(!mode||mode===3){
    if(!inside(mode===3?view.waterView:view.cull,x-view.shift[0],y-view.shift[1],z-view.shift[2],a,b,c))continue;
   }else if(level>(mode===2?2:0)||Math.abs(center[0]+view.shift[0]-x)>a+2*r||Math.abs(center[2]+view.shift[2]-z)>c+2*r)continue;
   p.drawIndexed(this.indices,1,0,offset);calls++;
   if(forest&&level>=2&&level<=3)forest.push(offset);
  }
  let needles=0;
  if(forest?.length){
   p.setPipeline(view.silhouettes);
   for(const offset of forest){
    const blocks=(tile+1)**2;
    p.draw(6,blocks,0,offset);needles+=2*blocks;
   }
  }
  if(this.stands.towers){
   const [n,t]=this.stands.towers.draw(view,p,mode);
   planted[0]+=n;planted[1]+=t;
  }
  const water=mode?0:this.stands.waterfall(view,p);
  return [calls+planted[0]+(forest?.length||0)+Number(water>0),calls*this.indices/3+planted[1]+needles+water];
 }
 summary(){
  const {x,z,heading}=this.at;
  return {x,z,heading,trailReady:!this.trailPending(),tunnel:this.tunnel,lookout:this.buildQueue.resident.has('lookout'),garden:this.buildQueue.resident.has('garden'),skyline:this.buildQueue.resident.has('skyline')||this.buildQueue.resident.has('strait'),plants:this.stands.summary(),tour:this.at.tour,approach:this.at.approach,site:this.formation?.summary(),showRock:this.showRock,intersection:this.intersection,parked:!!this.parked,active:this.active,pages:this.memo.size,worker:this.buildQueue.resident.size,restarts:this.buildQueue.restarts,backfill:this.viewQueue.length+this.background,bytes:this.bytes,peak:this.peak,limit:this.limit,horizons:[...this.buildQueue.resident].filter(k=>typeof k==='string').length,vistaErrors:this.vistaErrors,
    gpu:(this.vbBytes||0)+maskSide**2*5+(radius*2+1)**2*4+4*this.sight**2,loaded:this.loaded,changes:this.changes,retired:this.evicted,awaiting:this.requests.size,
    failed:this.failed,error:this.error||'',geometryMs:this.ms||0,center:this.patch?[this.patch.x,this.patch.z]:[]};
 }
}
