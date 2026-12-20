// Visit all the Joshua Tree entrance markers from the public UI. Use
// the shipping camera and keyboard path, never set the pose.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='entry-map',QUALITY}=process.env;
const dir='qa/'+label;
const sheet='#sheet[open][data-page=atlas]';
(async()=>{
 const {stopsFor}=await import('../runtime/itineraries.js');
 const stops=stopsFor('JOTR',{}).filter(p=>p.mode?.endsWith('Gate'));
 assert.equal(stops.length,3);
 fs.mkdirSync(dir,{recursive:true});
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{
  const p=await browser.newPage({viewport:{width:1366,height:768},serviceWorkers:'block'});
  p.setDefaultTimeout(16000);
  const shot=key=>p.screenshot({path:dir+'/'+key+'.png'});
  const bad=[];
  p.on('pageerror',e=>bad.push(e.message));
  p.on('response',r=>{if(r.status()>=400)bad.push(r.status()+' '+r.url())});
  await p.addInitScript(q=>{if(q)localStorage.setItem('pb.quality',q);localStorage.setItem('pb.mute','1')},QUALITY);
  await require('./keyboard.cjs')(p);
  await p.goto(base+'?park=JOTR&renderer=gpu&place=west-entrance');
  await p.locator('#startHere').click();
  const cards=p.locator('button.departure:has(.gateGlyph)');
  await cards.first().waitFor();
  assert.equal(await cards.count(),3);
  await cards.last().scrollIntoViewIfNeeded();
  await p.waitForFunction(()=>Array.from(document.querySelectorAll('button.departure:has(.gateGlyph) img')).every(i=>i.complete&&i.naturalWidth>0));
  await shot('start');
  await cards.first().click();
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive'&&window.parkScene?.roam?.at,null,{timeout:80000});
  await require('./renderer.cjs')(p);
  for(let i=0;i<stops.length;i++){
   const stop=stops[i];
   await p.waitForTimeout(1600);
   await shot(stop.mode+'-drive');
   const miss=await p.evaluate(stop=>{
    const a=window.parkScene.roam.at;
    return Math.hypot(a.x-stop.x,a.z-stop.z);
   },stop);
   assert.ok(miss<1.2,stop.name+' wrong arrival '+miss);
   await p.keyboard.press('m');
   await p.locator(sheet).waitFor();
   await p.waitForTimeout(337);
   assert.equal(await p.locator('.atRows .atGate').count(),3);
   assert.equal(await p.locator('.atRows button[aria-pressed=true] .atLoc').innerText().then(s=>s.split('Entrance')[0].trim()),stop.name.split(' Entrance')[0]);
   await p.keyboard.press('Home');
   await p.waitForTimeout(591);
   await shot(stop.mode+'-park');
   const next=stops[(i+1)%stops.length];
   await p.locator('.atRows button').nth(next.i).click();
   assert.equal(await p.locator('.atDesc strong').innerText(),next.name);
   for(let k=0;k<3;k++)await p.keyboard.press('=');
   await p.waitForTimeout(590);
   await shot(next.mode+'-focus');
   // A centred zoom from a fitted park must preserve the chosen gate.
   // Click the actual canvas center to test hit detection after zooming.
   await p.locator(sheet+' .chart canvas').click();
   assert.equal(await p.locator('.atDesc strong').innerText(),next.name,'zoom lost the arrival');
   if(i===stops.length-1){
    await p.keyboard.press('m');
   }else{
    await p.locator('[data-tool=start]').click();
   }
   await p.locator('#sheet').waitFor({state:'hidden',timeout:45000});
   await p.waitForFunction(()=>window.live[0]==='drive');
   console.log('ARRIVED',stop.name,miss.toFixed(2));
  }
  assert.deepEqual(bad,[]);
  console.log('PASS',stops.length,'entrance cards, map, arrivals and return');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
