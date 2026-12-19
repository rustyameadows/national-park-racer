// Stop the real thread silently and then signal a crash on its replacement.
// The GPU should keep drawing the last patch, then repopulate from memory.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L='worker',TAG='JOTR',QUALITY='auto'}=process.env;
const [park,place]={
 JOTR:['joshua-tree','skull-rock'],OLYM:['olympic','rialto-beach'],YOSE:['yosemite','wawona-tunnel']
}[TAG];
const dir='qa/'+L;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,200))});
 const settled=()=>p.waitForFunction(()=>{
  const r=parkScene.roam;
  return r.active&&!r.working&&!r.traveling&&!r.refreshAt&&!r.regenerate&&!r.background&&!r.error;
 },null,{timeout:28000});
 const state=()=>p.evaluate(()=>{
  const r=parkScene.roam,s=r.summary();
  const {x,z,loaded,changes,failed,worker,pages,limit,restarts}=s;
  // Compare the worker output itself, including paths and vegetation.
  const finger=data=>{
   const b=new Uint8Array(data.buffer,data.byteOffset,data.byteLength);
   let a=0x625;
   for(let i=0;i<b.length;i++)a=(Math.imul(a,31)+b[i])|0;
   return a;
  };
  const {alt,vb,mask,junctions,vegetation}=r.patch;
  return {x,z,loaded,changes,failed,worker,pages,limit,restarts,frames:parkScene.frames,
   height:r.elevation(x,z),checks:[alt,vb,mask,junctions,vegetation.actors,vegetation.colliders].map(finger)};
 });
 try{
  await p.addInitScript(q=>{localStorage.setItem('pb.mute','1');localStorage.setItem('pb.quality',q)},QUALITY);
  await p.goto(base+'?park='+park+'&renderer=gpu&place='+place);
  await p.waitForFunction(()=>!document.getElementById('startHere').hidden);
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:90000});
  await require('./renderer.cjs')(p);
  await settled();await p.waitForTimeout(620);await settled();
  const a=await state();
  for(const kind of ['silent','error']){
   const count=kind==='silent'?1:2;
   await p.evaluate(kind=>{
    const r=parkScene.roam,w=r.buildQueue.thread;
    if(kind==='silent')w.terminate();
    r.request(r.patch.x,r.patch.z);
    if(kind==='error'){
     const check=()=>{
      if(!r.buildQueue.job){setTimeout(check,2);return}
      w.dispatchEvent(new ErrorEvent('error',{cancelable:true,message:'Test terrain interruption'}));
     };
     queueMicrotask(check);
    }
   },kind);
   if(kind==='silent'){
    await p.waitForTimeout(2070);
    const mid=await state();
    assert(mid.frames>a.frames+10&&mid.changes===a.changes);
    assert.deepEqual(mid.checks,a.checks);
    await shot('held');
   }
   await p.waitForFunction(n=>parkScene.roam.summary().restarts===n,count,{timeout:14500});
   await settled();
   const c=await state();
   assert.equal(c.changes,a.changes+count);
   assert.equal(c.failed,0);
   assert(c.pages<=c.limit&&c.worker<=c.limit);
   assert.equal(c.loaded,a.loaded);
   assert.equal(c.height,a.height);
   assert.deepEqual(c.checks,a.checks);
   console.log('Rebuilt',kind,c);
  }
  await p.keyboard.down('w');
  await p.waitForFunction(([x,z])=>Math.hypot(parkScene.roam.at.x-x,parkScene.roam.at.z-z)>6,[a.x,a.z],{timeout:6100});
  await p.keyboard.up('w');await shot('moving');
  await p.keyboard.press('m');
  await p.locator('.atRows button').nth(2).click();
  await p.locator('[data-tool=start]').click({timeout:4100});
  await p.waitForFunction(()=>!document.getElementById('sheet').open);
  await settled();
  const d=await state();
  assert(Math.hypot(a.x-d.x,a.z-d.z)>500);
  assert.equal(d.failed,0);
  await shot('travel');
  assert.deepEqual(errors,[]);
  console.log('PASS',park,'two recoveries, no duplicated page loads, drive and atlas jump');
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{await b.close()}
})();
