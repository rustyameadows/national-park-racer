// Exercise the local controller setup through the real HTML, not a mock of
// the dialog. Run with FF=1 for Firefox. No real pads or Bluetooth access.
const {chromium,firefox}=require('playwright-core');
const {simulate}=require('./inputs.cjs');
const fs=require('node:fs'),assert=require('node:assert/strict');
const url=process.env.URL||'http://127.0.0.1:8206/';
const dir='qa/'+(process.env.L||'controller-setup'+(process.env.FF?'-ff':''));
fs.mkdirSync(dir,{recursive:true});
let failures=0;
async function run(b,name,boot,fn,opts={}){
 const ctx=await b.newContext({viewport:{width:1360,height:820},serviceWorkers:'block',...opts});
 if(typeof boot==='function')await ctx.addInitScript(boot);
 else await ctx.addInitScript(simulate,boot);
 const p=await ctx.newPage(),bad=[];
 p.setDefaultTimeout(5500);
 p.on('pageerror',e=>bad.push(e.stack||e.message));
 p.on('request',r=>{if(/^https?:/.test(r.url())&&new URL(r.url()).origin!==new URL(url).origin)bad.push('external request '+r.url())});
 p.on('response',r=>{if(r.status()>=400)bad.push([r.status(),r.url()])});
 const snap=async(label,selector='dialog')=>{
  await p.evaluate(()=>document.fonts.ready);
  await p.waitForTimeout(85);
  await p.locator(selector).screenshot({path:dir+'/'+label+'.png',animations:'disabled'});
  assert.ok(await p.evaluate(()=>{const d=document.querySelector('dialog');return d.scrollWidth<=d.clientWidth+1}),'horizontal overflow');
 };
 const key=i=>p.evaluate(v=>window.pad([],v<0?{}:{[v]:1}),i);
 try{
  await p.goto(url+'?park=joshua-tree&setup=controller');
  await p.locator('#sheet[open]').waitFor();
  await fn(p,snap,key);
  assert.equal(await p.locator('form').count(),0);
  assert.deepEqual(bad,[]);
  console.log('PASS',name);
 }catch(e){
  failures++;console.error('FAIL',name,e.message.slice(0,500),bad.slice(0,4));
  await p.screenshot({path:dir+'/'+name+'-error.png'}).catch(()=>{});
 }finally{await ctx.close()}
}
async function chooser(p,snap,key){
 const click=s=>p.locator(s).click();
 const select=(s,v)=>p.locator(s).selectOption(v);
 const models=async()=>p.locator('.padChoice image').evaluateAll(v=>v.map(e=>e.getAttribute('href').split('?')[0].split('/').pop()));
 assert.deepEqual(await models(),['xbox.jpg','dualsense.jpg','pro2.jpg','sn30.png']);
 await snap('picker');
 for(const [brand,versions] of Object.entries({xbox:['xbox'],ps5:['ps5','ps4'],switch:['switch','switch2'],bitdo:['bitdo','generic']})){
  await click('[data-model="'+brand+'"]');
  await select('#Device','windows');
  for(const device of versions){
   if(device!==brand)await click('#edition'+device);
   await click('#viabt');
   const guide=await p.textContent('.pairSteps');
   assert.ok(guide.includes('face button'));
   if(device==='switch2')assert.match(guide,/may not see/);
   else assert.equal(await p.getAttribute('.settingsLink','href'),'ms-settings:bluetooth');
   if(device==='bitdo'){
    for(const [os,button] of [['mac','A'],['ios','B'],['android','B'],['windows','X']]){
     await select('#Device',os);
     assert.ok((await p.textContent('.pairSteps')).includes(button+' + Start'));
    }
   }
   await snap('connect-'+device);
   await click('#viausb');assert.ok((await p.textContent('.pairSteps')).includes('USB'));
   await snap('usb-'+device);
  }
  await click('#pickAgain');
 }
 await click('[data-model=xbox]');
 await p.evaluate(()=>{window.pad([],{0:1});window.plug(true)});
 await p.locator('#lamp0.on').waitFor();await p.waitForTimeout(220);
 assert.ok(await p.isVisible('#checkDone'),'pairing press leaked');
 await key(-1);await p.waitForTimeout(150);
 await p.evaluate(()=>window.pad([.45,0,.24,-.53],{0:1,6:1,7:1}));
 await p.locator('#lamp7.on').waitFor();
 assert.equal(await p.locator('.livePlate [data-physical].lit').count(),3);
 assert.equal(await p.locator('.moving').count(),2);
 await snap('xbox-live');
 await key(-1);await click('#checkDone');
 assert.equal(await p.textContent('#padLabel'),'Xbox controller connected');
 await p.evaluate(()=>window.plug(false));await p.locator('#connectPad:not(.paired)').waitFor();
 assert.equal(await p.textContent('#padLabel'),'Connect controller');
 await p.keyboard.press('Tab');
 await click('#help');
 for(const f of ['switch','ps4','ps5','switch2','xbox','bitdo','generic']){
  await select('#PreviewButtons',f);
  assert.equal(await p.inputValue('#PreviewButtons'),f);
 }
 await click('#dismiss');assert.ok(await p.isVisible('#launch'));
}
async function remapping(p,snap,key){
 assert.equal(await p.textContent('#padLabel'),'DualSense connected');
 await p.locator('#editBindings').click();
 const choose=async()=>{
  await p.locator('[data-assign="3"]').click();
  await p.waitForFunction(()=>document.querySelector('#waiting')?.textContent==='Press the button you want to use.');
  await key(2);await p.locator('#swapKeys').waitFor();await key(-1);
 };
 await choose();await snap('confirm');await p.locator('#backEdit').click();
 const label=()=>p.locator('[data-assign="3"] [aria-label]').getAttribute('aria-label');
 assert.equal(await label(),'Triangle');
 await choose();await p.locator('#swapKeys').click();assert.equal(await label(),'Square');
 await p.reload();await p.locator('#lamp3 [aria-label="Square"]').waitFor();
 assert.deepEqual(await p.evaluate(()=>Object.keys(localStorage).filter(k=>k.startsWith('pb.layout'))),['pb.layout2.ps5.standard']);
 await p.locator('#editBindings').click();await p.locator('#defaults').click();await p.locator('#applyReset').click();
 assert.equal(await label(),'Triangle');
 await p.locator('#remapDone').click();
 for(const model of ['ps5','ps4','switch','switch2','bitdo','generic','xbox']){
  await p.selectOption('#PadStyle',model);
  await p.evaluate(()=>window.pad([.8,-.6,0,.75],{0:1,6:1,5:1}));
  await p.locator('#lamp0.on').waitFor();
  assert.equal(await p.locator('.livePlate [data-physical].lit').count(),3);
  await snap('live-'+model);await key(-1);
 }
 await p.locator('#editBindings').click();await p.locator('[data-assign="5"]').click();
 await p.evaluate(()=>window.plug(false));await p.locator('#openGuide').waitFor();
 assert.equal(await p.locator('#swapKeys').count(),0);
}
async function matchFace(p,snap,key){
 const test=async(first,second)=>{
  await p.locator('#matchFace').click();
  const text=t=>p.waitForFunction(message=>document.querySelector('#facePrompt')?.textContent===message,t);
  await text('Press A');await key(first);await text('Release A');await key(-1);
  await text('Press B');await key(second);await text('Release B');await key(-1);
 };
 await test(0,1);
 await p.waitForFunction(()=>document.querySelector('#backPad')?.textContent==='Done');
 assert.equal(await p.locator('#applyFace').isVisible(),false);
 await p.click('#backPad');
 await test(1,0);
 await p.locator('#applyFace').waitFor();await snap('match');
 await p.locator('#backPad').click();
 await key(0);await p.locator('#lamp0.on').waitFor();await key(-1);
 await test(1,0);await p.locator('#applyFace').click();
 await p.reload();await p.locator('#checkDone').waitFor();
 await key(1);await p.locator('#lamp0.on').waitFor();await key(-1);
 await p.selectOption('#PadStyle','switch2');
 await key(1);await p.locator('#lamp0.on').waitFor();await key(-1);
 await p.locator('#editBindings').click();
 await p.click('#defaults');await p.click('#applyReset');await p.click('#remapDone');
 await key(0);await p.locator('#lamp0.on').waitFor();await key(-1);
}
async function calibration(p,snap){
 await p.locator('#adjust summary').click();
 await p.locator('#rawTriggers').click();
 const axes=a=>p.evaluate(values=>window.pad(values),a);
 const left=[0,0,0,0,1,-1],right=[0,0,0,0,-1,1];
 const prompt=text=>p.waitForFunction(s=>document.querySelector('#waiting')?.textContent.includes(s),text);
 for(const [which,motion] of [['left',left],['right',right]]){
  await prompt('Press and release the '+which);
  await axes(motion);await prompt('Release the '+which);await axes([]);
 }
 await p.locator('#saveTriggers:visible').click();
 await axes(left);await p.locator('#lamp6.on').waitFor();
 assert.equal(await p.locator('#lamp7.on').count(),0);
 await axes(right);await p.locator('#lamp7.on').waitFor();
 assert.equal(await p.locator('#lamp6.on').count(),0);
 await snap('calibrated');await axes([]);await p.reload();
 await p.locator('#checkDone').waitFor();await axes(left);await p.locator('#lamp6.on').waitFor();
}
async function touch(p,snap){
 await snap('phone-picker');
 await p.locator('[data-model=switch]').tap();await p.locator('#editionswitch2').tap();await snap('phone-pair');
 await p.locator('#pickAgain').tap();await p.locator('#skipSetup').tap();
 assert.ok(await p.isVisible('#launch'));
 await p.locator('#connectPad').tap();await p.locator('[data-model=bitdo]').tap();await p.selectOption('#Device','mac');
 await snap('phone-sn30');
}
async function offline(p,snap){
 await p.waitForFunction(()=>!!navigator.serviceWorker.controller,null,{timeout:22000});
 await p.context().setOffline(true);
 await p.reload();
 await p.locator('#sheet[open] .padChoice').first().waitFor();
 const files=await p.evaluate(async()=>{
  const files=(await Promise.all((await caches.keys()).filter(k=>k.startsWith('pb-ui-')).map(async k=>(await caches.open(k)).keys()))).flat();
  const artwork=files.map(e=>e.url).filter(url=>url.includes('/art/pads/')||url.includes('/art/park-buttons.ttf'));
  const icons=artwork.filter(u=>!u.includes('.ttf'));
  for(const file of icons){const image=new Image();image.src=file;await image.decode()}
  return artwork;
 });
 assert.equal(files.length,12,'11 photos and the button font should be available offline');
 await p.click('[data-model=ps5]');await p.click('#editionps4');await p.click('#viausb');
 await snap('offline');
}
async function main(){
 const b=await (process.env.FF?firefox.launch({headless:true}):chromium.launch(require('./probe.cjs')));
 try{
  await run(b,'pairing',false,chooser);
  await run(b,'remap',{id:'Sony DualSense Wireless Controller'},remapping);
  await run(b,'hub-order',{id:'Game Controller Hub',mapping:'',buttons:11,rest:Array(8).fill(0)},matchFace);
  await run(b,'raw-triggers',{id:'USB Gamepad',mapping:'',rest:[0,0,0,0,-1,-1]},calibration);
  await run(b,'touch',false,touch,{hasTouch:true,viewport:{width:390,height:844}});
  await run(b,'unavailable',()=>Object.defineProperty(navigator,'getGamepads',{value:()=>{throw new DOMException('unavailable')}}),async p=>{
   assert.match(await p.textContent('.pairSignal'),/unavailable/);
   await p.locator('#skipSetup').click();assert.ok(await p.isVisible('#launch'));
  });
  if(!process.env.FF)await run(b,'offline',false,offline,{serviceWorkers:'allow'});
  await run(b,'storage',true,async p=>{
   await p.evaluate(()=>Object.defineProperty(window,'localStorage',{get(){throw new DOMException('blocked')}}));
   await p.selectOption('#PadStyle','switch2');
   assert.match(await p.textContent('#mapNotice'),/blocked/);
  });
 }finally{await b.close()}
 if(failures)process.exitCode=1;
}
main().catch(e=>{console.error(e);process.exitCode=1});
