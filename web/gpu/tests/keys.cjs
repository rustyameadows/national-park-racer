// Stall the background peaks. The lookout and physics must be ready even
// while the second layer of scenery is still on the network.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='lookout'}=process.env;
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
  const survey=await (await p.request.get(base+'gpu/JOTR-kit.json')).json();
  const layer=k=>survey.heights.find(h=>h.name===k).files.chunks.map(c=>new URL('gpu/'+c[0],base).href);
  const requests={lookout:0,skyline:0};
  for(const key in requests)for(const u of layer(key))await p.route(u,async r=>{
   requests[key]++;
   if(key==='skyline')await gate;
   r.continue().catch(()=>{});
  });
  await p.goto(base+'?park=joshua-tree&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:70000});
  await require('./renderer.cjs')(p);
  const travel=i=>p.evaluate(async i=>{
   const r=parkScene.roam,{x,z,heading}=r.waypoints[i];
   return await r.travel(x,z,heading);
  },i);
  const report=()=>p.evaluate(()=>{
   const s=window.parkScene,v=s.views[0],r=s.roam,q=r.summary();
   return {x:q.x,z:q.z,height:r.elevation(q.x,q.z)+r.datum,skyline:q.skyline,lookout:q.lookout,
    frames:s.frames,failed:q.failed,gpu:q.gpu,overview:r.viewpoint,cache:q.pages,limit:q.limit};
  });
  assert.deepEqual(requests,{lookout:0,skyline:0});
  assert(await travel(10));
  await p.waitForFunction(()=>parkScene.roam.summary().backfill<=1,null,{timeout:17000});
  await p.waitForTimeout(440);
  const a=await report();
  assert(!a.skyline&&a.lookout&&requests.skyline>0);
  assert(Math.abs(a.height-1581.48)<.36);
  await shot('near');
  grant();
  await p.waitForFunction(()=>parkScene.roam.viewpoint[3]===7,null,{timeout:15000});
  await p.waitForTimeout(310);
  const b=await report();await shot('valley');
  assert(b.skyline&&b.lookout&&b.frames>a.frames&&b.gpu>a.gpu);
  assert(Math.abs(a.height-b.height)<.01);
  assert(await travel(3));
  await p.waitForTimeout(600);
  const c=await report();
  assert(!c.skyline&&!c.lookout);
  assert(await travel(2));
  await p.waitForFunction(()=>parkScene.roam.viewpoint[3]===5,null,{timeout:15000});
  await p.keyboard.down('w');await p.waitForTimeout(2500);await p.keyboard.up('w');
  const d=await report();
  assert(d.skyline&&!d.lookout&&d.z>9120);
  assert(await travel(10));
  await p.waitForFunction(()=>parkScene.roam.viewpoint[3]===7,null,{timeout:15000});
  const e=await report();
  assert.equal(e.failed,0);assert(e.cache<=e.limit);
  await shot('return');
  assert.deepEqual(errors,[]);
  console.log('PASS delayed skyline, ground continuity, exit, drive and return',JSON.stringify({a,b,c,d,e,requests}));
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{grant();await b.close()}
})();
