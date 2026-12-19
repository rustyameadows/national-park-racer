// Long-distance residency fixture. Keep the actual unloading timer intact.
// We only transfer with the same atlas landing code that a player uses.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L='return',QUALITY='lite'}=process.env;
const dir='qa/'+L;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,250))});
 try{
  await p.addInitScript(q=>{localStorage.setItem('pb.quality',q);localStorage.setItem('pb.mute','1')},QUALITY);
  await p.goto(base+'?park=joshua-tree&renderer=gpu&place=skull-rock');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:75000});
  await require('./renderer.cjs')(p);
  const travel=i=>p.evaluate(i=>{
   const r=parkScene.roam,{x,z,heading}=r.waypoints[i];
   return r.travel(x,z,heading);
  },i);
  const state=async label=>{
   const s=await p.evaluate(()=>({q:parkScene.roam.summary(),frames:parkScene.frames,site:!!parkScene.views[0].site,buffer:!!parkScene.views[0].rockBase}));
   console.log(label,s.q.x,s.q.z,s.q.pages,s.q.bytes,s.q.retired,s.site,s.q.site?.detail,s.frames);
   assert.ok(s.q.pages<=s.q.limit);
   const detail=s.q.site?.detail;
   if(detail)assert.ok(detail.bytes<=detail.limit);
   assert.equal(s.q.failed,0);
   return s;
  };
  const wait=()=>p.waitForFunction(()=>parkScene.roam.formation?.ready&&parkScene.roam.showRock&&parkScene.roam.summary().site.detail.active>0,null,{timeout:18000});
  await wait();
  await p.evaluate(()=>window.oldRock=parkScene.roam.formation);
  const a=await state('Skull Rock');
  await shot('rock');
  assert.ok(a.site&&a.buffer);
  assert.ok(await travel(8));
  await p.waitForFunction(()=>!parkScene.views[0].site&&!parkScene.views[0].rockBase);
  await p.keyboard.down('w');await p.waitForTimeout(4500);await p.keyboard.up('w');
  assert.equal((await state('Cottonwood')).site,false);
  for(const id of [4,2,3,7,5,8]){
   assert.ok(await travel(id));
   await p.waitForTimeout(720);
   await state('Visit '+id);
  }
  await p.waitForFunction(()=>!parkScene.roam.formation,null,{timeout:32500});
  await shot('away');
  const b=await state('Evicted');
  assert.ok(b.q.retired>0);
  assert.ok(await p.evaluate(()=>!oldRock.nodes.length&&!oldRock.ready&&oldRock.detail.dead&&oldRock.detail.live.size===0));
  assert.ok(await travel(1));
  await wait();
  const c=await state('Returned');
  assert.ok(c.site&&c.buffer&&c.frames>b.frames);
  assert.ok(Math.hypot(c.q.x-a.q.x,c.q.z-a.q.z)<1);
  assert.equal(await p.evaluate(()=>oldRock===parkScene.roam.formation),false);
  await p.keyboard.down('w');await p.waitForTimeout(1900);await p.keyboard.up('w');
  await shot('back');
  const d=await state('Drive');
  assert.ok(Math.hypot(d.q.x-c.q.x,d.q.z-c.q.z)>2);
  assert.deepEqual(errors,[]);
 }catch(e){console.error(errors.slice(0,5));await shot('problem');throw e}
 finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
