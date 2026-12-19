// Both ends on real controls, the upper grade and the lower road in the
// same patch, flight, the parked kart, wall contact and the overlook.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='wawona'}=process.env;
const dir='qa/'+label;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,200))});
 const {length,invert,across}=await import('../runtime/wawona.js');
 const drive=(t,v=1.35,h=1.64002)=>p.evaluate(pt=>parkScene.roam.travel(...pt),[...invert(t,v),h]);
 const state=()=>p.evaluate(()=>{
  const r=parkScene.roam,{x,z}=r.at;
  return {x,z,y:r.elevation(x,z),tunnel:r.tunnel,failed:r.failed,
   parked:!!r.parked,active:r.active,frames:parkScene.frames};
 });
 const wait=(a)=>p.waitForTimeout(a);
 try{
  await p.goto(base+'?park=yosemite&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:70000});
  await require('./renderer.cjs')(p);
  const tests=[];
  assert(await drive(-37,-6.64));
  await wait(720);await shot('pullout');
  const shoulder=await state();
  await p.keyboard.down('w');await wait(2230);await p.keyboard.up('w');
  const rest=await state();
  assert(!rest.tunnel&&rest.x>shoulder.x+6&&Math.abs(across(rest.x,rest.z)+6.64)<1.3,JSON.stringify(rest));
  for(const sign of [1,-1]){
   const h=1.64002+(sign>0?0:Math.PI),name=sign>0?'west':'east';
   const t=sign>0?0:length;
   assert(await drive(t-sign*23,1.35*sign,h));
   await wait(420);
   const start=await state();
   assert(!start.tunnel);
   await shot(name+'-outside');
   await p.keyboard.down('w');await wait(5600);
   await p.keyboard.up('w');await wait(1100);
   const a=await state();
   assert(a.tunnel&&(a.x-start.x)*sign>35,JSON.stringify(a));
   await shot(name+'-under');
   assert(await drive(t+sign*28,1.35*sign,h+Math.PI));
   await p.keyboard.down('w');await wait(5670);await p.keyboard.up('w');
   const outer=await state();
   assert(!outer.tunnel&&sign*(outer.x-a.x)<0,JSON.stringify(outer));
   await shot(name+'-return');
   tests.push([start,a,outer]);
  }
  assert(await drive(368));
  await wait(330);
  const road=await state();
  assert(road.tunnel);
  const locationName=()=>p.evaluate(()=>{const r=parkScene.roam;return r.nameAt(r.at.x,r.at.z)});
  assert.equal(await locationName(),'Wawona Tunnel');
  assert(Math.abs(road.y-(201.53-368*.05))<.2);
  await shot('chisel');
  await p.keyboard.press('Tab');await wait(620);
  const high=await state();
  assert(high.parked&&!high.tunnel&&high.y>road.y+45,JSON.stringify(high));
  await shot('above');
  await p.keyboard.press('Tab');await wait(640);
  const resumed=await state();
  assert(resumed.tunnel&&!resumed.parked&&Math.abs(resumed.y-road.y)<.08,JSON.stringify(resumed));
  assert(await drive(573,0,2.41));
  await p.keyboard.down('w');await wait(2900);
  await p.keyboard.up('w');await wait(300);
  const barrier=await state(),offset=across(barrier.x,barrier.z);
  assert(barrier.tunnel&&offset>2.4&&offset<3.84,JSON.stringify({barrier,offset}));
  await shot('wall');
  assert(await p.evaluate(()=>{const r=parkScene.roam,w=r.waypoints[9];return r.travel(w.x,w.z,w.heading)}));
  await wait(1260);await shot('view');
  const lookout=await state();
  assert.equal(await locationName(),'Tunnel View');
  assert(lookout.active&&!lookout.tunnel&&lookout.failed===0);
  assert.deepEqual(errors,[]);
  console.log('PASS both portals, camera return, two elevations, wall and overlook',JSON.stringify({tests,road,high,resumed,barrier,offset,lookout}));
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{await b.close()}
})();
