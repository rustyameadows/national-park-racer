// End-to-end route regression for the actual game. No position writes, time
// scaling, camera overrides or direct navigation hooks. A run takes 2–41 min.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',TAG:park='JOTR',L:label='routes-'+park,QUALITY}=process.env;
const names=process.argv.slice(2);
const dir='qa/'+label;
const slug=s=>s.name.toLowerCase().replace(/’/g,'').replaceAll(' ','-');
const metres={bristol:529,craterRoad:841,village:414,crossing:990,dunesRoad:4674,fanBend:822,dunesTrail:360,paletteDrive:14150,firstHill:2052,highCut:2114,spur:201,knife:2230,esses:2187,valleyExit:1810,desolation:789,switchbacks:3079,dugway:5180,gods:26266,muley:8025,castle:3641,rooster:2892,sailors:5661,cedars:4766,ascent:4347,highways:16934,westGate:1136,northGate:927,southGate:814,grove:2691,giant:1188,tunnelTree:138,sol:12676,falls:1339,arch:1052,heart:315,valley:14705,skull:2752,bend:4390,garden:376,keys:2095,tenaya:3210,crescent:4030,pass:1385,mora:1630,wawona:1411,glacier:2815,hurricane:5403};
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
const med=a=>a.slice().sort((x,y)=>x-y)[a.length>>1];

async function test(browser,stop){
 const path=dir+'/'+slug(stop),loop=stop.mode==='skull';
 const district=['AMBO','KELS','ARTD','VOGS'].includes(park);
 const p=await browser.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const errors=[],samples=[];
 fs.mkdirSync(path,{recursive:true});
 const shot=s=>p.screenshot({path:path+'/'+s+'.png'});
 const persist=()=>fs.writeFileSync(path+'/telemetry.json',JSON.stringify({stop,errors,samples}));
 p.on('pageerror',e=>errors.push(e.message));
 p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),r.url()])});
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,220))});
 const read=()=>p.evaluate(()=>{
  const s=window.parkScene.stats(),q=s.region;
  return {x:q.x,z:q.z,lap:q.tour,approach:q.approach,frames:s.frames,time:s.time,fps:s.fps,speed:s.speed,
    loaded:q.loaded,retired:q.retired,resident:q.pages,limit:q.limit,changes:q.changes,restarts:q.restarts,skull:q.showRock,
    region:q.active,home:window.parkScene.roam.margin(q.x,q.z)>0,
    sectors:q.site?.detail?.active,failed:q.failed,error:q.error};
 });
 try{
  await p.addInitScript(q=>{if(q)localStorage.setItem('pb.quality',q);localStorage.setItem('pb.mute','1')},QUALITY);
  await require('./keyboard.cjs')(p);
  await p.goto(base+'?park='+park+'&renderer=gpu&place='+slug(stop));
  await p.locator('#guide').click({timeout:18000});
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive'&&window.parkScene?.roam?.at.tour>=0,null,{timeout:80000});
  await require('./renderer.cjs')(p);
  const trip=await p.evaluate(stop=>{
   const r=window.parkScene.roam,d=r.drives.get(stop.i);
   return d?{span:d.span,goal:d.last}:{span:2751.671,goal:{x:stop.x,z:stop.z}};
  },stop);
  assert.ok(Math.abs(metres[stop.mode]-trip.span)<5);
  console.log('START',park,stop.name,trip.span.toFixed(1),'m');
  const initial=await read();
  assert.ok(Math.hypot(initial.x-stop.x,initial.z-stop.z)<35,'Started away from the selected stop');
  if(stop.mode==='valley')assert.ok(initial.home&&!initial.skull,'Must begin inside Hidden Valley');
  if(loop)assert.ok(initial.approach,'Skipped the approach');
  let high=-Infinity,at=Date.now(),took=false,didLoop=false;
  const start=at;
  let section=0,meters=0;
  for(;;){
   const state=await read();
   samples.push(state);
   assert.equal(state.failed,0);
   assert.ok(!state.error,state.error);
   assert.deepEqual(errors,[]);
   const now=Date.now();
   assert.ok(now-start<Math.max(720000,trip.span*150),'Exceeded the drive time allowance');
   if(state.lap<0)break;
   if(!state.approach)didLoop=true;
   const distance=state.approach?state.lap-110:state.lap;
   if(distance>high+.25){high=distance;at=now}
   assert.ok(now-at<13000,'No progress after '+high.toFixed(1)+' m');
   if(distance>=meters||!section){
    ++section;
    await shot(String(section).padStart(2,'0'));
    persist();
    console.log('AT',stop.mode,distance.toFixed(1),'fps',state.fps,'builds',state.changes);
    meters=distance+Math.max(30,trip.span/(stop.mode==='valley'||park==='VOGS'?48:12));
   }
   // A loop restarts its lap when the wheel is handed back. Test manual
   // release on the point-to-point drives and one full lap at Skull.
   if(!loop&&!took&&distance>(stop.mode==='valley'?1110:50)){
    await p.keyboard.down('w');
    try{
     await wait(510);
     const manual=await read();
     assert.ok(manual.lap<0,'The guide still has control');
     assert.ok(Math.hypot(manual.x-state.x,manual.z-state.z)>.25,'No movement on W');
    }finally{await p.keyboard.up('w')}
    await wait(180);
    await p.keyboard.press('g');
    await p.waitForFunction(d=>window.parkScene.roam.at.tour>=d-1,distance,{timeout:3000});
    if(district){
     const resumed=await read();
     assert.ok(Math.abs(resumed.lap-distance)<23,'Guide switched route at takeover '+distance+' -> '+resumed.lap);
     const selected=await p.evaluate(()=>window.parkScene.roam.resumeTrip?.stop?.mode);
     assert.equal(selected,stop.mode,'Resumed a different guide');
    }
    took=true;
   }
   await wait(450);
  }
  const last=samples.at(-1),miss=Math.hypot(last.x-trip.goal.x,last.z-trip.goal.z);
  await shot('finish');
  assert.ok(high>trip.span-15,'Guide stopped early at '+high);
  assert.ok(miss<(loop?10:2.3),'Wrong finish '+miss.toFixed(2)+' m');
  assert.ok(didLoop&&(loop||took));
  assert.ok(last.frames>initial.frames+100&&last.changes>initial.changes);
  if(district){
   assert.ok(initial.resident>0&&last.limit>0&&last.limit<=27,'Unexpected district budget');
   for(const s of samples){
    assert.ok(s.resident<=s.limit&&s.resident>0,'Survey page budget');
    assert.equal(s.loaded-s.retired,s.resident,'Unaccounted survey page');
   }
   if(trip.span>3200)assert.ok(last.retired>0&&last.changes>trip.span/100,'Long drive did not stream');
  }
  if(stop.mode==='valley'){
   assert.ok(samples.some(q=>q.region&&!q.skull&&!q.home&&q.lap>3400&&q.lap<8700),'Skipped the regional road');
   // Check the actual LRU contract on every sample. Speculative fetch
   // timing and the smaller low-memory LRU affect absolute page counts.
   assert.ok(initial.resident===0&&last.limit>0&&last.limit<=23);
   assert.ok(last.loaded>last.limit&&last.retired>0&&last.changes>trip.span/100,
    'Expected repeated streaming and eviction across the park');
   for(const [i,s] of samples.entries()){
    assert.equal(s.loaded-s.retired,s.resident,'Lost track of a terrain page');
    assert.equal(s.limit,last.limit);
    assert.ok(s.resident>=0&&s.resident<=s.limit,'Budget exceeded');
    if(i>0)assert.ok(s.loaded>=samples[i-1].loaded&&s.retired>=samples[i-1].retired);
   }
   const finds=await p.evaluate(()=>JSON.parse(localStorage.getItem('pb.lost2.JOTR')||'null'));
   assert.ok(!finds||(!finds.returned&&finds.pockets.every(n=>n===0)),'Guide changed Lost & Found progress');
  }
  if(loop||stop.mode==='bend'||stop.mode==='valley')assert.ok(last.skull&&last.sectors>0,'Did not load the Skull Rock site');
  const connection={sol:'falls',grove:'giant',giant:'tunnelTree'}[stop.mode];
  if(connection){
   // The same kart should be able to take the trail without a map
   // jump or a second launch. Check the first change of surface too.
   const onward=await p.evaluate(()=>parkScene.roam.roadGuide(parkScene.roam.at.x,parkScene.roam.at.z)?.span);
   assert.ok(Math.abs(onward-metres[connection])<4,'Could not pick up the guide at the trail board');
   await p.keyboard.press('g');
   await wait(480);
   const pullingAway=await read();
   assert.ok(pullingAway.lap>=0&&pullingAway.lap<6);
   assert.ok(Math.hypot(pullingAway.x-last.x,pullingAway.z-last.z)<6,'Skipped the turnout');
   await p.waitForFunction(()=>window.parkScene.roam.at.tour>24,null,{timeout:18600});
   await shot('forest');
  }
  const result={route:stop.name,distance:Math.round(trip.span),miss:+miss.toFixed(2),seconds:Math.round((Date.now()-start)/1000),
   updates:last.changes,requests:last.loaded,evictions:last.retired,peak:Math.max(...samples.map(s=>s.resident)),
   fps:med(samples.map(s=>s.fps)),manual:took};
  console.log('PASS',JSON.stringify(result));
  fs.writeFileSync(path+'/result.json',JSON.stringify(result,null,2));
 }catch(e){
  await shot('failure').catch(()=>{});
  console.error(stop.name,samples.at(-1),errors.slice(0,4));
  throw e;
 }finally{persist();await p.close()}
}
(async()=>{
 const {stopsFor}=await import('../runtime/itineraries.js');
 const stops=stopsFor(park,{}).filter(s=>metres[s.mode]);
 const selected=names.length?names.map(name=>stops.find(s=>slug(s)===name||s.mode===name)):stops;
 assert.ok(selected.length&&selected.every(Boolean),'Select from '+stops.map(slug).join(', '));
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{for(const s of selected)await test(browser,s)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
