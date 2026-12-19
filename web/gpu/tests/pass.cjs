// Tioga Pass east entrance. The boundary is behind the visitor on arrival.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='tioga'}=process.env;
const dir='qa/'+label;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,200))});
 try{
  await p.goto(base+'?park=yosemite&renderer=gpu&place=tioga-pass');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:70000});
  await require('./renderer.cjs')(p);
  const go=(x,z,h)=>p.evaluate(([x,z,h])=>parkScene.roam.travel(x,z,h),[x,z,h]);
  const state=()=>p.evaluate(()=>{
   const r=parkScene.roam,s=r.summary();
   return {x:s.x,z:s.z,eye:r.edgeAhead(),gap:r.gap(s.x,s.z),air:parkScene.stats().air,
    kind:r.surface(s.x,s.z),visible:r.patch.inset.length,failed:s.failed};
  });
  await p.waitForFunction(()=>parkScene.roam.at.x>29810&&!parkScene.roam.working);
  await p.waitForTimeout(640);
  const a=await state();
  assert(!a.eye&&a.gap>2&&a.gap<9&&a.kind===5);
  assert.equal(a.visible,257*257*4);
  await shot('inbound');
  await p.keyboard.down('w');
  await p.waitForFunction(()=>parkScene.roam.at.z>-17582,null,{timeout:6700});
  await p.keyboard.up('w');
  const b=await state();
  assert(b.gap>23&&!b.air&&b.kind===5);
  await shot('in-the-park');
  assert(await go(29832.6,-17579,.057));
  await p.waitForTimeout(380);
  await p.keyboard.down('w');
  await p.waitForFunction(()=>{
   const r=parkScene.roam;
   return r.gap(r.at.x,r.at.z)<15&&r.edgeAhead();
  },null,{timeout:6000});
  const c=await state();await shot('turn-back');
  assert(c.eye);
  await p.waitForTimeout(2300);
  await p.keyboard.up('w');
  const d=await state();
  assert(d.gap>0&&d.gap<5&&!d.air&&!d.failed);
  await shot('edge');
  assert.deepEqual(errors,[]);
  console.log('PASS inbound and outbound lanes, warning ahead only, boundary held',JSON.stringify({a,b,c,d}));
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{await b.close()}
})();
