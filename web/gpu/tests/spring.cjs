// Exercise the shipping Explore input path, including a release during
// the atlas. No position injection or changes to the physics clock.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core'),{simulate}=require('../../inputs.cjs');
const {URL:base='http://127.0.0.1:8216/',TAG='JOTR',L='spring'}=process.env;
const path='qa/'+L;
fs.mkdirSync(path,{recursive:true});
const mode=process.argv[2]||'switch',nintendo=mode==='switch';
const id=nintendo?'Nintendo Switch Pro Controller':mode==='ps'?'DualSense Wireless Controller':'Xbox Wireless Controller';
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{
  const page=await browser.newPage({viewport:{width:1366,height:768},serviceWorkers:'block'});
  await page.addInitScript(simulate,{id});
  await page.addInitScript(q=>{localStorage.setItem('pb.mute','1');if(q)localStorage.setItem('pb.quality',q)},process.env.QUALITY);
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  const shot=key=>page.screenshot({path:path+'/'+key+'.png'});
  const wait=t=>page.waitForTimeout(t),key=(...ids)=>page.evaluate(keys=>pad([],Object.fromEntries(keys.map(i=>[i,1]))),ids.map(k=>nintendo&&k<4?k^1:k));
  const until=fn=>page.waitForFunction(fn,null,{timeout:5500});
  const read=()=>page.evaluate(()=>{const f=parkScene.frame;return [f[2],f[4],f[5],f[7],parkScene.roam.at.x,parkScene.roam.at.z]});
  await page.goto(base+'?park='+TAG+'&renderer=gpu');
  await page.locator('#launch').click();
  await page.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:110000});
  await require('./renderer.cjs')(page);
  await page.evaluate(()=>{
   window.samples=[];
   function tick(){
    const f=parkScene.frame;
    samples.push([f[2],f[4],f[5],f[7]]);
    requestAnimationFrame(tick);
   }
   requestAnimationFrame(tick);
  });
  const peak=()=>page.evaluate(()=>Math.max(0,...samples.splice(0).map(s=>s[3])));
  const settle=async()=>{await until(()=>parkScene.frame[7]<.01);await wait(550)};
  const start=await read();
  await key(4);await wait(88);await key();
  await until(()=>parkScene.frame[7]>.42);
  await shot('tap');await settle();
  const tap=await peak();
  assert(tap>.72&&tap<.94,'tap '+tap);
  await key(5);await wait(570);await shot('charge');
  await key(4,5);await wait(300);await key(4);await wait(156);
  assert((await peak())<.01,'the second shoulder must not launch a second kart impulse');
  await shot('ready');await key();await until(()=>parkScene.frame[7]>1.46);
  await key(4);await wait(92);await key();
  await until(()=>parkScene.frame[7]>3.12);await shot('pose');
  await settle();
  const full=await peak();
  assert(full>3.41&&full<3.68,'full '+full);
  // Holding R while opening the map must never jump on return.
  await key(5);await wait(420);await key(5,8);
  const sheet=page.locator('#sheet[open][data-page=atlas]');
  await sheet.waitFor({timeout:4000});await key();await wait(310);
  await key(1);await wait(135);await key();await sheet.waitFor({state:'hidden'});
  await wait(630);
  assert((await peak())<.01,'stale charge released after map');
  const parked=await read();
  assert(Math.hypot(parked[4]-start[4],parked[5]-start[5])<.09,'jump changed horizontal position');
  for(const trigger of [6,7]){
   await key(trigger);await until(()=>parkScene.frame[5]>.5&&parkScene.frame[4]>3.);
   await shot('trigger-'+trigger);
   await key(trigger,1);
   await until(()=>parkScene.frame[5]<.5&&Math.abs(parkScene.frame[4])<.32);
   await wait(335);
   assert(Math.abs((await read())[1])<.46,'brake must beat boost');
   await key();await wait(197);
  }
  assert.deepEqual(errors,[]);
  console.log('PASS',mode,TAG,'tap',tap,'full',full,'air pose, no second impulse, map cancellation and both boost starts');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
