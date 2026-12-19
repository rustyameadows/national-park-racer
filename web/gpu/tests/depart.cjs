// Verify a selected start and its link, without teleporting from a test hook.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',TAG:park='JOTR',L:label='start-'+park}=process.env;
const dir='qa/'+label;
const [index=park==='OLYM'?2:1,kind='guided']=process.argv.slice(2);
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 const ctx=await browser.newContext({viewport:{width:1280,height:720}});
 const p=await ctx.newPage();
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:')||e.text().includes('Could not start'))errors.push(e.text().slice(0,220))});
 p.setDefaultTimeout(12000);
 try{
  await p.goto(base+'?park='+park);
  const current=()=>p.locator('#atName').innerText();
  await p.locator('#startHere').waitFor();
  await shot('home');
  await p.locator('#startHere').click();
  await p.waitForFunction(()=>[...document.querySelectorAll('[data-place] img')].every(i=>i.complete));
  assert.ok(await p.locator('[data-place] img').evaluateAll(images=>images.every(i=>i.naturalWidth>0)));
  await shot('picker');
  const choice=p.locator('[data-place="'+index+'"]');
  const name=await choice.locator('b').innerText();
  const guide=await choice.locator('em').count();
  await choice.click();
  assert.ok(p.url().includes('&place='));
  const address=p.url();
  await p.reload();await p.locator('#startHere').waitFor();
  assert.equal(await current(),name);
  assert.equal(await p.locator('#guide').isVisible(),!!guide);
  console.log('Trip',park,index,name,new URL(address).search);
  await p.waitForTimeout(235);
  await shot('selected');
  await p.locator(kind==='guided'?'#guide':'#launch').click();
  await p.waitForFunction(()=>window.ready||document.querySelector('#progress').hidden,null,{timeout:70000});
  assert.ok(await p.evaluate(()=>!!window.ready),await p.locator('#message').textContent());
  await require('./renderer.cjs')(p);
  await p.waitForFunction(()=>window.live?.[0]==='drive');
  await shot('arrival');
  const read=()=>p.evaluate(i=>{
   const s=window.parkScene,r=s.roam,q=r.summary(),point=r.waypoints[i];
   return {distance:Math.hypot(point.x-q.x,point.z-q.z),angle:Math.abs(Math.sin((point.heading-q.heading)*.5)),t:q.tour,bad:q.failed,error:q.error,frames:s.frames};
  },+index);
  const at=await read();
  console.log('Arrival',at);
  assert.ok(at.distance<(kind==='guided'?30:3)&&!at.bad&&!at.error);
  await p.waitForTimeout(2350);
  const last=await read();
  if(kind==='guided')assert.ok(last.t>at.t+2);
  else assert.ok(last.t<0&&last.distance<3&&last.angle<.06);
  await shot('drive');
  await p.locator('#pause').click();
  const details=await p.locator('#sheet p.subtle').first().innerText();
  assert.ok(details.includes('WebGPU')&&details.includes(name),'Wrong location in pause menu '+details);
  await p.locator('#return').click();
  await p.locator('#startHere:visible').waitFor();
  assert.equal(await current(),name);
  assert.deepEqual(errors,[]);
  console.log('PASS',park,name,kind);
 }catch(e){
  console.error('FAIL',e.stack.slice(0,580),errors.slice(0,5));
  await shot('error').catch(()=>{});process.exitCode=1;
 }finally{await browser.close()}
})();
