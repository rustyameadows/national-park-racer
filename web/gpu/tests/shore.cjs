// Practice the beach landing on a slow connection and verify that only
// the nearby park uses the high resolution cliffs. The distant terrain,
// tires and camera must already work while the mesh request is suspended.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='coast'}=process.env;
const dir='qa/'+label;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,200))});
 let grant;
 const gate=new Promise(r=>grant=r);
 try{
  const survey=await (await p.request.get(base+'gpu/OLYM-kit.json')).json();
  const paths=Object.values(survey.focus.files).flatMap(a=>a.chunks.map(c=>new URL('gpu/'+c[0],base).href));
  let requests=0;
  for(const url of paths)await p.route(url,async r=>{requests++;await gate;r.continue().catch(()=>{})});
  await p.goto(base+'?park=olympic&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:70000});
  await require('./renderer.cjs')(p);
  const travel=i=>p.evaluate(async i=>{
   const r=parkScene.roam,{x,z,heading}=r.waypoints[i];
   return await r.travel(x,z,heading);
  },i);
  const report=()=>p.evaluate(()=>{
   const s=window.parkScene,v=s.views[0],r=s.roam,q=r.summary();
   return {x:q.x,z:q.z,close:q.plants.focal,loads:q.plants.loads,active:q.active,failed:q.failed,
    local:Math.max(Math.abs(v.frame[35]),Math.abs(v.frame[43])),frames:s.frames};
  });
  assert.equal(requests,0);
  assert.equal(await travel(8),true);
  await p.waitForTimeout(610);
  const a=await report();
  assert(Math.hypot(a.x+53429,a.z+9582)<1);
  assert(!a.close&&requests>0);
  assert(a.local<650);
  await shot('silhouette');
  await p.keyboard.down('w');await p.waitForTimeout(1800);
  const active=await report();
  assert(!active.close&&active.z>a.z+3);
  grant();
  await p.waitForFunction(()=>!!parkScene.roam.stands.close,null,{timeout:15000});
  await p.waitForFunction(()=>parkScene.roam.at.z> -9486,null,{timeout:24000});
  await p.keyboard.up('w');await shot('approach');
  const c=await report();
  assert.equal(c.loads,1);assert.equal(c.failed,0);
  assert.equal(await travel(2),true);await p.waitForTimeout(410);
  const lake=await report();assert(!lake.close);
  assert.equal(await travel(8),true);
  await p.waitForFunction(()=>!!parkScene.roam.stands.close,null,{timeout:15000});
  await p.waitForTimeout(540);
  const again=await report();
  await shot('return');
  assert.equal(again.loads,2);
  assert.equal(again.failed,0);
  assert.deepEqual(errors,[]);
  console.log('PASS delayed detail, beach drive, eviction and return',JSON.stringify({a,active,c,lake,again}));
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{grant();await b.close()}
})();
