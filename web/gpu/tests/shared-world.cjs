// Compare the offline world reader with complete patches used by the live renderer.
// Run against a local build of the same revision. No captures or network data needed.
const assert=require('node:assert/strict');
const {createHash}=require('node:crypto');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/'}=process.env;
const cases={JOTR:[1,20,23],OLYM:[1,5],YOSE:[10,12]};

async function visit(page,code,indices){
 const {world,sample,atlas}=await import('../build/world-sample.mjs');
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
 for(const id of indices){
  const {x,z,name,heading}=w.region.waypoints[id];
  assert(await page.evaluate(s=>parkScene.roam.travel(...s),[x,z,heading]),name+' landing failed');
  const p=await w.prepare(x,z);
  const keys=[...w.field.pages.keys()];
  await page.waitForFunction(({x,z,keys})=>{
   const r=parkScene.roam;
   return !r.working&&!r.refreshAt&&r.patch?.x===x&&r.patch.z===z&&keys.every(k=>r.buildQueue.resident.has(k));
  },{x:p.x,z:p.z,keys},{timeout:44000});
  const checks=[];
  for(let i=-2;i<=2;i++)for(let j=-2;j<=2;j++){
   const q=sample(w.region,x+i*12.12,z+j*10.52);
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
