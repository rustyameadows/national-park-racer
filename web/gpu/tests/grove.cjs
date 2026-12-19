// Test the original loops at ground level, then use free camera and
// cross-park travel. No writes to player state, plant buffers or the clock.
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict'),fs=require('node:fs');
const {URL:base='http://127.0.0.1:8216/',TAG:park='JOTR',L='grove-'+park}=process.env;
const dir='qa/'+L;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({serviceWorkers:'block',viewport:{width:1280,height:720}});
 const errors=[];
 const shot=name=>p.screenshot({path:dir+'/'+name+'.png'});
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,235))});
 p.on('response',r=>{if(r.status()>=400)errors.push([r.url(),r.status()])});
 const state=()=>p.evaluate(()=>{
  const s=parkScene.stats(),{crowns,cover}=s.views[0];
  const {x,z,parked,failed}=s.region;
  const slots=Array.from(parkScene.views[0].cover.entries.values(),e=>
    [e.x,e.z,...e.groups.map(g=>g[2])].join(',')).sort();
  return {x,z,parked,failed,frames:s.frames,cover,crowns,slots};
 });
 async function moved(slot){
  assert(await p.evaluate(async slot=>{
   const r=parkScene.roam,s=r.waypoints[slot];
   return r.travel(s.x,s.z,s.heading);
  },slot));
  await p.waitForTimeout(1600);
 }
 async function fill(){
  await p.waitForFunction(()=>parkScene.stats().views[0].cover.live>=27,null,{timeout:5200});
  await p.waitForTimeout(870);
 }
 try{
  await p.addInitScript(()=>localStorage.setItem('pb.mute','1'));
  await p.goto(base+'?park='+park+'&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive'&&window.parkScene?.frames>15,null,{timeout:85000});
  await require('./renderer.cjs')(p);
  await fill();
  const initial=await state();
  console.log('AT',park,initial.x,initial.z,initial.crowns,initial.cover);
  assert(initial.cover.visible>60);
  await shot('loop');
  await p.keyboard.press('Tab');
  await p.waitForFunction(()=>parkScene.stats().region.parked,null,{timeout:3900});
  await p.keyboard.down('Shift');await p.keyboard.down('w');
  await p.waitForTimeout(2400);
  await p.keyboard.up('w');await p.keyboard.up('Shift');await p.waitForTimeout(860);
  const far=await state();
  console.log('SURVEY',far.x,far.z,far.cover,far.crowns);
  assert(Math.hypot(initial.x-far.x,initial.z-far.z)>50);
  assert(far.cover.removed>10&&far.cover.live<=49);
  await shot('free');
  await p.keyboard.press('Tab');
  await p.waitForFunction(()=>!parkScene.stats().region.parked,null,{timeout:5000});
  await fill();
  const back=await state();
  assert(Math.hypot(initial.x-back.x,initial.z-back.z)<.5);
  assert(initial.slots.every(x=>back.slots.includes(x)),'Different habitat after camera return');
  if(park==='JOTR'){
   await moved(11);
   const road=await state();
   assert(road.crowns.every(n=>n>0),'Missing tree geometry tier');
   await shot('road');
  }
  await moved(park==='JOTR'?4:park==='OLYM'?8:10);
  const away=await state();
  assert.equal(away.cover.live,0);
  assert.equal(away.crowns.reduce((a,b)=>a+b),0);
  await shot('away');
  await moved(0);
  await fill();
  const last=await state();
  assert(last.cover.live<=49&&last.cover.added>initial.cover.added);
  assert.equal(last.cover.live,last.cover.added-last.cover.removed);
  assert.equal(last.failed,0);assert.deepEqual(errors,[]);
  await shot('return');
  console.log('PASS',park,last.cover,last.crowns,last.frames);
 }catch(e){await shot('failure').catch(()=>{});console.error(e,errors.slice(0,4));process.exitCode=1}
 finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
