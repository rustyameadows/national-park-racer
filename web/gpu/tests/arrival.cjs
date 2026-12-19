// A remote start must be able to reach the road without the original
// loop's meshes. Hold these pages on the way back, then verify a revisit.
const {chromium}=require('playwright-core'),assert=require('node:assert/strict'),fs=require('node:fs');
const {URL:base='http://127.0.0.1:8216/',TAG='JOTR',L='arrival-'+TAG}=process.env;
const path='qa/'+L,baseline=!!process.env.EAGER;
const [slug,num]={
 JOTR:['skull-rock',1],OLYM:['rialto-beach',8],YOSE:['wawona-tunnel',10]
}[TAG];
fs.mkdirSync(path,{recursive:true});
const via=process.argv[2]||'atlas';
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({serviceWorkers:'block',viewport:{width:1280,height:720}});
 const errors=[],hits=[],responded=[];
 const shot=name=>p.screenshot({path:path+'/'+name+'.png'});
 const state=()=>p.evaluate(()=>{
  const s=window.parkScene.stats(),r=parkScene.roam,q=s.region;
  return {frames:s.frames,place:r.locality(),x:q.x,z:q.z,loaded:q.trailReady,
   margin:r.margin(q.x,q.z),stream:s.stream.loaded,changes:q.changes,failed:q.failed,error:q.error,view:s.views[0].view,
   maps:[4,9,10].map(k=>[parkScene.assets.inks[k].width,parkScene.assets.inks[k].format])};
 });
 try{
  const index=await (await p.request.get(base+'gpu/'+TAG+'-walk.json')).json();
  const reserved=new Map();
  for(const k of ['vb','ib','objects','exposure','light'])for(const c of index.files[k].chunks)reserved.set(c[0],c[4]);
  for(const layer of [index.visit.field,index.visit.trail])for(const c of layer.chunks)reserved.set(c[0],c[4]);
  p.on('pageerror',e=>errors.push(e.message));
  p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,250))});
  p.on('response',e=>{
   if(e.status()>=400)errors.push([e.status(),e.url()]);
   if(e.url().endsWith('.bin'))responded.push(+e.headers()['content-length']);
  });
  let allow=false,release;
  const gate=new Promise(resolve=>{release=resolve});
  await p.route('**/*.bin',async route=>{
   const key=route.request().url().slice(base.length).replace(/^gpu\//,'');
   if(reserved.has(key)){
    hits.push(key);
    if(!allow&&!baseline)return route.abort();
    if(!baseline)await gate;
   }
   await route.continue();
  });
  await p.goto(base+'?park='+TAG+'&renderer=gpu&place='+slug);
  const launch=p.locator('#launch');
  await launch.waitFor();
  const extra=await p.evaluate(tag=>packParts(tag+'floor'),TAG);
  for(const [name,bytes] of extra)reserved.set(name,bytes);
  const t=Date.now();
  await launch.click();
  await p.waitForFunction(()=>window.ready||document.querySelector('#progress').hidden,null,{timeout:72000});
  assert.ok(await p.evaluate(()=>!!window.ready),await p.locator('#message').innerText());
  const elapsed=Date.now()-t;
  await require('./renderer.cjs')(p);
  await p.waitForTimeout(2400);
  const a=await state();
  await shot('arrival');
  const cold={elapsed,pages:responded.length,bytes:responded.reduce((a,b)=>a+b,0),hidden:reserved.size,held:[...reserved.values()].reduce((a,b)=>a+b,0)};
  console.log('COLD',JSON.stringify(cold),a);
  fs.writeFileSync(path+'/arrival.json',JSON.stringify({cold,a},null,2));
  assert.ok(a.margin< -3000&&!a.failed&&!a.error);
  if(!baseline){
   assert.equal(hits.length,0);assert.equal(a.loaded,false);
   assert.equal(await p.evaluate(()=>window.parkFloorPending),true);
   assert.ok(a.maps.every(([width])=>width<=2),'Allocated the original landscape early');
  }
  allow=true;
  const map=async i=>{
   await p.keyboard.press('m');
   await p.locator('.atRows button').nth(i).click();
   await p.locator('[data-tool=start]').click();
  };
  if(via==='atlas')await map(0);
  else await p.keyboard.press(via);
  if(!baseline){
   await p.waitForTimeout(1350);
   await shot('waiting');
   const blocked=await state();
   assert.ok(hits.length&& !blocked.loaded,'Expected the return to wait for the original trail');
   if(via==='atlas'){
    assert.ok(await p.locator('#sheet').isVisible());
    assert.ok(Math.hypot(blocked.x-a.x,blocked.z-a.z)<2,'Moved onto unavailable scenery');
   }else assert.ok(await p.locator('#load').isVisible());
  }
  release();
  await p.waitForFunction(([last,baseline])=>{
   const r=parkScene.roam;
   return !document.querySelector('#sheet').open&&document.querySelector('#desk').hidden&&
     (baseline||r.summary().trailReady)&&r.margin(r.at.x,r.at.z)>0&&parkScene.frames>last+8;
  },[a.frames,baseline],{timeout:36000});
  await p.waitForTimeout(1850);
  const back=await state();
  console.log('HOME',back);
  assert.equal(await p.evaluate(()=>window.parkFloorPending),false);
  assert.equal(back.failed,0);
  assert.deepEqual(back.maps,[[2048,'rgba8unorm'],[index.visit.size,'rgba8unorm'],[2048,'r8unorm']]);
  await shot('home');
  assert.equal(hits.length,reserved.size);
  assert.equal(new Set(hits).size,reserved.size);
  if(via!=='1'){
   await p.keyboard.down('w');await p.waitForTimeout(1200);await p.keyboard.up('w');
   const driven=await state();
   assert.ok(Math.hypot(driven.x-back.x,driven.z-back.z)>2,'No movement after the original mesh arrived');
  }
  await map(num);
  await p.waitForFunction(t=>{
   const q=parkScene.roam.at;
   return !document.querySelector('#sheet').open&&Math.hypot(t.x-q.x,t.z-q.z)<2;
  },a,{timeout:25000});
  await p.waitForTimeout(1600);await shot('revisit');
  assert.equal(hits.length,reserved.size);
  assert.deepEqual(errors,[]);
  console.log('PASS',TAG,via,baseline?'eager':'deferred',cold.held,'bytes of scenery');
 }catch(e){
  await shot('failure').catch(()=>{});
  console.error(errors.slice(0,3),await state().catch(()=>null));
  throw e;
 }finally{await b.close()}
})().catch(e=>{console.error(e.stack);process.exitCode=1});
