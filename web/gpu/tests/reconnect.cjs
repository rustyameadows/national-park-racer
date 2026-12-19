// Interrupt just the GPU device. Godot, its WebGL HUD, and the page survive.
// This is an injected device loss, not a physical adapter being disconnected.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L='reconnect'}=process.env;
const [mode='drive',place='skull-rock']=process.argv.slice(2);
const dir='qa/'+L;
fs.mkdirSync(dir,{recursive:true});
function interrupt(){
 localStorage.setItem('pb.mute','1');
 // The real device's lost promise produces 'destroyed' on a deliberate
 // destroy(). Remap that one diagnostic reason to the external-loss reason.
 const desc=Object.getOwnPropertyDescriptor(GPUDevice.prototype,'lost');
 Object.defineProperty(GPUDevice.prototype,'lost',{...desc,get(){
  const device=this;
  return desc.get.call(device).then(s=>device===window.losing?{reason:'unknown',message:'Simulated disconnection'}:s);
 }});
}
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{
  if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,220));
  if(e.type()==='warning')console.log(e.text().slice(0,205));
 });
 const state=()=>p.evaluate(()=>{
  const g=parkScene,s=g.stats(),q=s.region;
  return {frames:s.frames,driver:s.driver,x:q?.x,z:q?.z,tunnel:q?.tunnel,site:q?.showRock,
   clock:s.time,center:q?.center,where:window.live[0],actor:s.positions[0]};
 });
 try{
  await p.addInitScript(interrupt);
  const {stopsFor}=await import('../runtime/itineraries.js');
  const code=['JOTR','OLYM','YOSE'].find(k=>stopsFor(k,{}).some(s=>s.name.toLowerCase().replace(/’/g,'').replaceAll(' ','-')===place));
  assert(code,'Unknown test departure '+place);
  const park={JOTR:'joshua-tree',OLYM:'olympic',YOSE:'yosemite'}[code];
  await p.goto(base+'?park='+park+'&renderer=gpu&place='+place);
  await p.waitForFunction(()=>!document.getElementById('startHere').hidden);
  await p.evaluate(m=>{chooseDriver(4);start(m)},mode);
  await p.waitForFunction(()=>window.ready&&window.parkScene?.frames>5&&window.live,null,{timeout:95000});
  await require('./renderer.cjs')(p);
  for(const w of [1600,1920,1280]){
   await p.setViewportSize({width:w,height:w*9/16});
   await p.waitForFunction(w=>{
    const v=parkScene.views[0],a=document.querySelector('canvas.park-world');
    return a.width===w&&a.height===w*9/16&&v.hdr.width===w&&v.ms.width===w&&v.depth.height===w*9/16;
   },w,{timeout:5000});
  }
  if(mode==='race')await p.waitForFunction(()=>window.live?.[2]>3.75);
  if(mode!=='studio'){
   await p.keyboard.down('w');await p.waitForTimeout(1550);await p.keyboard.up('w');
  }else{
   await p.keyboard.press('ArrowRight');await p.keyboard.press('2');
   await p.waitForFunction(()=>parkScene.status.driver===5);
  }
  if(mode==='drive')await p.evaluate(()=>parkScene.roam.destination={x:481,z:382});
  await shot('last');
  await p.evaluate(()=>{window.losing=parkScene.device;losing.destroy()});
  await p.locator('#reconnectGPU').waitFor({timeout:5000});
  const last=await state();
  console.log('Paused',last);
  await shot('lost');
  await p.waitForTimeout(660);
  assert.equal((await state()).frames,last.frames);
  if(mode==='drive'){
   // Verify that an unsuccessful attempt leaves the game paused and retryable.
   await p.evaluate(()=>navigator.gpu.requestAdapter=async()=>null);
   await p.locator('#reconnectGPU').click();
   await p.waitForFunction(()=>document.getElementById('message').textContent.includes('Still paused'));
   await p.evaluate(()=>delete navigator.gpu.requestAdapter);
  }
  await p.locator('#reconnectGPU').click();
  await p.waitForFunction(()=>window.ready&&parkScene.device!==losing&&parkScene.frames>3,null,{timeout:23000});
  const back=await state();
  console.log('Returned',back);
  assert.equal(last.driver,back.driver);
  assert.equal(back.site,last.site);
  assert.equal(back.tunnel,last.tunnel);
  assert.equal(back.where,last.where);
  if(mode!=='studio')assert.ok(Math.abs(back.clock-last.clock)<.66,'session clock changed');
  if(mode==='drive'){
   assert.ok(Math.hypot(back.x-last.x,back.z-last.z)<7,'unexpected relocation');
   assert.deepEqual(await p.evaluate(()=>parkScene.roam.destination),{x:481,z:382});
  }
  await p.keyboard.down('w');await p.waitForTimeout(1200);await p.keyboard.up('w');
  await shot('new');
  const newer=await state();
  if(mode==='drive'&&place==='hidden-valley'){
   const {crowns,cover}=await p.evaluate(()=>parkScene.stats().views[0]);
   assert(crowns[1]>0&&cover.visible>0&&cover.live>20,'Missing regrowth after restoring graphics');
  }
  if(mode==='drive')assert.ok(Math.hypot(back.x-newer.x,back.z-newer.z)>3);
  if(mode==='race')assert.ok(newer.clock-back.clock>.75);
  if(mode==='studio')assert.equal(await p.evaluate(()=>parkScene.frame[14]),1);
  assert.ok(newer.frames>back.frames);
  assert.deepEqual(errors,[]);
 }catch(e){console.error(errors.slice(0,5));await shot('problem').catch(()=>{});throw e}
 finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
