// Compare the offline world reader with complete patches used by the live renderer.
// Run against a local build of the same revision. No captures or network data needed.
const assert=require('node:assert/strict');
const {createHash}=require('node:crypto');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/'}=process.env;
const cases={JOTR:[1,20,23],OLYM:[1,5],YOSE:[10,12],VOGS:[0,1,3,6],
 AMBO:[0,3,4,6,9,10,11],KELS:[0,3,8,9,10],ARTD:[0,2,5,8,9]};

async function visit(page,code,indices){
 const {world,sample,atlas,load}=await import('../build/world-sample.mjs');
 const w=world(code);
 await page.addInitScript(()=>{localStorage.setItem('pb.mute','1');localStorage.setItem('pb.quality','high')});
 await require('./keyboard.cjs')(page);
 await page.goto(base+'?park='+code+'&renderer=gpu');
 await page.locator('#launch').click();
 await page.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:90000});
 await require('./renderer.cjs')(page);
 const positions=await page.evaluate(()=>parkScene.roam.waypoints);
 const map=atlas(w);
 assert.equal(map.stops.length,positions.length);
 for(const s of map.stops){
  const q=positions[s.i];
  assert(q.name===s.name&&Math.hypot(s.x-q.x,s.z-q.z)<.001&&Math.abs(s.heading-q.heading)<.0001,
   s.name+' arrival '+JSON.stringify([q,s]));
 }
 console.log(code,map.stops.length,'arrivals',map.guides.length,'guides',map.camps.length,'camp locations');
 const stops=indices.map(id=>w.region.waypoints[id]);
 if(w.meta.regionOnly){
  // In a desert the water channel holds the extra road width. Include
  // a bridge where that would otherwise make the road appear wet.
  if(code==='AMBO')stops.push({name:'Bristol Ditch',x:1656,z:-1897,heading:-1.2});
  const journal=await page.evaluate(async()=>{
   const h=await crypto.subtle.digest('SHA-256',parkScene.roam.circuit());
   return Array.from(new Uint8Array(h),x=>x.toString(16).padStart(2,'0')).join('');
  });
  assert.equal(journal,createHash('sha256').update(w.region.station).digest('hex'),code+' station line');
 }
 if(code==='JOTR'){
  const live=await page.evaluate(async()=>{
   const {campSites,laneFor}=await import('./gpu/camp-index.js');
   const r=parkScene.roam;
   return campSites(r.meta).map(s=>{
    const u=laneFor(r,s);
    return {camp:s.camp,id:s.id,label:[s.x,s.z],arrival:[u.x,u.z,u.heading]};
   });
  });
  assert.equal(live.length,map.camps.length);
  let turnError=0;
  for(const [i,camp] of live.entries()){
   const ref=map.camps[i],label=ref.camp+' '+ref.id;
   assert.equal(camp.camp,ref.camp);
   assert.equal(camp.id,ref.id);
   assert.deepEqual(camp.label,ref.label,label+' site coordinates');
   assert.deepEqual(camp.arrival.slice(0,2),ref.arrival.slice(0,2),label+' lane coordinates');
   // Math.atan2 can differ by a last bit between JS engines.
   turnError=Math.max(turnError,Math.abs(camp.arrival[2]-ref.arrival[2]));
   assert(turnError<1e-12,label+' arrival heading');
  }
  console.log(code,live.length,'camps match, largest heading difference',turnError);
  for(const number of ['14','75','118','122']){
   const {arrival:[x,z,heading]}=map.camps.find(c=>c.camp==='jumbo'&&c.id===number);
   stops.push({x,z,heading,name:'Jumbo Rocks '+number});
  }
  stops.push({x:10135.27,z:2326.13,heading:.75,name:'Skull Rock steps'});
 }
 let checkedFormation=false;
 for(const {x,z,name,heading} of stops){
  assert(await page.evaluate(s=>parkScene.roam.travel(...s),[x,z,heading]),name+' landing failed');
  const p=await w.prepare(x,z);
  const keys=[...w.field.pages.keys()];
  await page.waitForFunction(({x,z,keys})=>{
   const r=parkScene.roam;
   return !r.working&&!r.refreshAt&&r.patch?.x===x&&r.patch.z===z&&keys.every(k=>r.buildQueue.resident.has(k));
  },{x:p.x,z:p.z,keys},{timeout:44000});
  if(!checkedFormation&&w.region.onRock(x,z)){
   // The regional patch can be correct while the detailed insert is
   // missing. Check the full collision fields and the actual map paths.
   const {bed,types,lookup,tops,meta}=w.region.formation;
   const visible=await page.evaluate(async()=>{
    const s=parkScene.roam.formation;
    const hashes=[];
    for(const a of [s.bed,s.types,s.lookup,s.tops]){
     const digest=await crypto.subtle.digest('SHA-256',a);
     hashes.push(Array.from(new Uint8Array(digest),b=>b.toString(16).padStart(2,'0')).join(''));
    }
    return {hashes,course:s.course};
   });
   const expected=[bed,types,lookup,tops].map(a=>createHash('sha256').update(a).digest('hex'));
   assert.deepEqual(visible.hashes,expected,'Skull Rock surface fields');
   assert.deepEqual(visible.course,JSON.parse(new TextDecoder().decode(load(meta.files.draws)))[2]);
   checkedFormation=true;
   console.log(code,'Skull Rock bed, surfaces, rock tops, lookup and map match the game');
  }
  const checks=[];
  for(let i=-2;i<=2;i++)for(let j=-2;j<=2;j++){
   const q=sample(w.region,x+i*12.12,z+j*10.52);
   if(w.meta.flares)assert.equal(q.water,0,name+' dry road');
   if(q.y!==undefined)checks.push([q.x,q.z,q.y,q.surface,q.water,q.supportBelowStep,q.supportFromAbove]);
  }
  assert(checks.length);
  const result=await page.evaluate(async list=>{
   const r=parkScene.roam,p=r.patch;
   const points=list.map(([x,z])=>{
    const h=r.elevation(x,z);
    return [x,z,h,r.surface(x,z,0),r.water(x,z),r.summit(x,z,h,h+.22),r.summit(x,z,h,1e6)];
   });
   const hashes={};
   for(const [key,value] of Object.entries({alt:p.alt,type:p.type,mask:p.mask,vb:p.vb,...p.vegetation})){
    const bytes=await crypto.subtle.digest('SHA-256',value);
    hashes[key]=Array.from(new Uint8Array(bytes),v=>v.toString(16).padStart(2,'0')).join('');
   }
   return {points,hashes};
  },checks);
  result.points.forEach((row,i)=>row.forEach((v,j)=>assert(Math.abs(v-checks[i][j])<.00001,name+' height or contact '+[i,j,v,checks[i][j]])));
  for(const [key,sha] of Object.entries(result.hashes))
   assert.equal(createHash('sha256').update(p[key]??p.vegetation[key]).digest('hex'),sha,name+' '+key);
  console.log(code,name,checks.length,'sample points',keys.length,'resident layers',p.vegetation.actors.length/10,'instances match the game');
 }
 if(code==='JOTR')assert(checkedFormation,'Never entered the detailed Skull Rock layer');
}
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{
  const codes=process.argv.length>2?process.argv.slice(2):Object.keys(cases);
  for(const code of codes){
   const page=await browser.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
   const errors=[];
   page.on('pageerror',e=>errors.push(e.message));
   try{await visit(page,code,cases[code]);assert.deepEqual(errors,[])}
   finally{await page.close()}
  }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
