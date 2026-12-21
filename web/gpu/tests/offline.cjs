// Save using the player-facing controls, start a fresh offline document,
// then load a distant place we never drove to during the online session.
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {URL:base='http://127.0.0.1:8216/',TAG:park='JOTR',L:label='offline-'+park}=process.env;
const folder='qa/'+label;
const index={JOTR:1,YOSE:1,OLYM:2,AMBO:9,KELS:1,ARTD:1,VOGS:2}[park];
fs.mkdirSync(folder,{recursive:true});
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 const ctx=await browser.newContext({viewport:{width:1280,height:720}});
 const errors=[];
 function watch(page){
  page.setDefaultTimeout(16000);
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',e=>{if(e.type()==='error'&&!e.text().includes('ERR_INTERNET_DISCONNECTED'))errors.push(e.text().slice(0,160))});
  page.on('requestfailed',r=>{if(!r.url().startsWith('blob:'))errors.push(r.url().slice(-85))});
 }
 let p=await ctx.newPage();
 try{
  watch(p);
  const url=base+'?park='+park;
  await p.goto(url);
  await p.locator('#options').click();
  await p.locator('#savePark').click();
  let last='';
  for(let i=0;i<350;i++){
   const [text,busy]=await p.evaluate(()=>[document.querySelector('#cacheMsg').innerText,document.querySelector('#savePark').disabled]);
   if(last!==text&&(!busy||i%10===0))console.log('Saving',i,text);
   last=text;
   if(!busy)break;
   await p.waitForTimeout(900);
  }
  assert.match(last,/is saved/);
  console.log('Cached',await p.evaluate(async()=>[(await(await caches.open('parkbound-sectors-1')).keys()).length,Math.round((await navigator.storage.estimate()).usage/1e6)+' MB']));
  await ctx.setOffline(true);
  await p.close();p=await ctx.newPage();watch(p);
  await p.goto(url);
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:75000});
  await require('./renderer.cjs')(p);
  const initial=await p.evaluate(()=>window.parkScene.stats().region);
  await p.keyboard.press('m');
  await p.locator('.atRows button').nth(index).click();
  await p.locator('[data-tool=tour]').click();
  await p.waitForFunction(()=>!document.querySelector('#sheet').open&&window.parkScene.stats().region?.tour>9,null,{timeout:40000});
  await p.waitForTimeout(1400);
  const state=await p.evaluate(()=>{
   const {renderer,frames,fps,region:r}=parkScene.stats();
   return {renderer,frames,fps,failed:r.failed,errors:r.error,tour:r.tour,changes:r.changes,showRock:r.showRock,site:r.site?.ready};
  });
  console.log('Offline',state);
  assert.ok(state.changes>initial.changes);
  assert.equal(state.renderer,'WebGPU');
  if(park==='JOTR')assert.ok(state.showRock&&state.site);
  assert.ok(!state.failed&&!state.errors&&state.frames>10);
  await p.screenshot({path:folder+'/visit.png'});
  if(park==='VOGS'){
   assert.deepEqual(errors,[]);
   console.log('PASS',park,'offline Explore and guided drive');
   return;
  }
  await p.locator('#pause').click();
  await p.locator('#return').click();
  await p.locator('#desk:visible').waitFor();
  await p.locator('#race').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='race',null,{timeout:75000});
  await require('./renderer.cjs')(p);
  await p.keyboard.down('w');
  await p.waitForFunction(()=>window.live?.[2]>10,null,{timeout:24000});
  await p.keyboard.up('w');
  await p.screenshot({path:folder+'/race.png'});
  assert.deepEqual(errors,[]);
  console.log('PASS',park,'offline Explore, guided drive and race');
 }catch(e){
  console.error('FAIL',park,e.message.slice(0,480),errors.slice(0,8));
  await p.screenshot({path:folder+'/error.png'}).catch(()=>{});
  process.exitCode=1;
 }finally{await browser.close()}
})();
