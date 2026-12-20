// Manual departures. Select each named stop through the live atlas, release
// the guide and measure travel from rest with the same forward key as a player.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',TAG='JOTR',L='starts-'+TAG}=process.env;
const selected=process.argv.slice(2).map(Number);
const out='qa/'+L;
fs.mkdirSync(out,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const errors=[],results=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,196))});
 const shot=name=>p.screenshot({path:out+'/'+name+'.png'});
 const state=()=>p.evaluate(()=>{
  const s=parkScene.stats(),q=s.region,f=parkScene.frame;
  return {x:q.x,z:q.z,t:s.time,h:q.heading,yaw:Math.atan2(-f[18],f[26]),frames:s.frames,speed:s.speed,loaded:q.pages,max:q.limit,
   failed:q.failed,error:q.error,fps:window.live[1],ground:s.positions[0][1],map:parkScene.roam.locality()};
 });
 try{
  await require('./keyboard.cjs')(p);
  await p.goto(base+'?park='+TAG+'&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:87000});
  await require('./renderer.cjs')(p);
  const starts=await p.evaluate(()=>parkScene.roam.waypoints);
  for(const stop of starts){
   if(selected.length&&!selected.includes(stop.i))continue;
   if(stop.i){
    await p.keyboard.press('m');
    await p.locator('.atRows button').nth(stop.i).click();
    await p.locator('[data-tool=start]').click();
    await p.waitForFunction(t=>{
     const q=parkScene.roam.at;
     return !document.querySelector('#sheet').open&&Math.hypot(t.x-q.x,t.z-q.z)<4;
    },stop,{timeout:48000});
   }
   await p.waitForTimeout(1050);
   const name=String(stop.i).padStart(2,'0');
   await shot(name+'-start');
   const first=await state();
   assert(Math.hypot(first.x-stop.x,first.z-stop.z)<4);
   await p.keyboard.down('w');
   try{await p.waitForFunction(t=>parkScene.stats().time>t,first.t+2.25,{timeout:8200})}
   finally{await p.keyboard.up('w')}
   const last=await state(),distance=Math.hypot(last.x-first.x,last.z-first.z);
   await shot(name+'-moving');
   const report={stop:stop.name,meters:+distance.toFixed(2),first,last};
   results.push(report);
   console.log(stop.i,stop.name,report.meters+' m',last.fps+' fps',last.loaded+'/'+last.max);
   if(stop.view!=null){
    assert(Math.cos(first.yaw-stop.view)>.997,stop.name+' missed the overlook');
    assert(Math.cos(last.yaw-last.h)>.994,stop.name+' did not release the camera');
    assert(distance>10,stop.name+' blocked at the rail');
   }
   assert(!last.failed&&!last.error&&last.loaded<=last.max&&last.frames>first.frames);
   assert(Number.isFinite(last.ground));
   assert.deepEqual(errors,[]);
  }
  assert(results.length);
  assert.deepEqual(results.filter(t=>t.meters<9).map(t=>t.stop),[],'A departure is blocked');
  console.log('PASS',TAG,results.length,'manual launches');
 }catch(error){
  await shot('stopped').catch(()=>{});
  console.error(errors.slice(0,4));throw error;
 }finally{
  fs.writeFileSync(out+'/runs.json',JSON.stringify(results,null,2));
  await b.close();
 }
})().catch(e=>{console.error(e);process.exitCode=1});
