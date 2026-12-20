// node web/flick.cjs game. Full event stream to actual kart physics, no user hardware.
'use strict';
const {chromium}=require('playwright-core'),{spawn}=require('node:child_process'),{once}=require('node:events');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {simulate}=require('./inputs.cjs'),{profiles}=require('./racing.cjs');
const out='qa/'+(process.env.L||'flick-test');
fs.mkdirSync(out,{recursive:true});
(async()=>{
 const game=path.resolve(process.argv[2]||path.join(__dirname,'dist'));
 const child=spawn('python3',['-B',path.join(__dirname,'test_motion.py'),'--fixture',game],{stdio:['pipe','pipe','inherit']});
 let browser;
 try{
  const url=String((await once(child.stdout,'data'))[0]).trim();
  browser=await chromium.launch(require('./probe.cjs'));
  const p=await browser.newPage({viewport:{width:1280,height:720}});
  await p.addInitScript(simulate,profiles.hub);
  await p.addInitScript(()=>{localStorage.setItem('pb.mute','1');localStorage.setItem('pb.quality','lite')});
  const errors=[],streams=[];
  p.on('pageerror',e=>errors.push(e.message));
  p.on('request',r=>{if(r.url().includes('/_parkbound/flick/'))streams.push(r.url())});
  const wait=t=>p.waitForTimeout(t);
  const flick=()=>child.stdin.write('flick\n');
  const shot=k=>p.screenshot({path:out+'/'+k+'.png'});
  const read=()=>p.locator('#flickStatus').textContent();
  const buttons=(keys={})=>p.evaluate(held=>pad([],held),keys);
  const until=fn=>p.waitForFunction(fn,null,{timeout:4600});
  await p.goto(url+'?park=joshua-tree&renderer=gpu');
  await p.waitForFunction(()=>navigator.serviceWorker?.controller);
  await p.reload();
  await p.click('#help');await p.click('#checkPad');await wait(300);
  assert.equal(streams.length,0);
  await shot('off');
  await p.click('#flickSwitch');
  await until(()=>$('flickStatus').textContent.startsWith('Ready'));
  assert.equal(streams.length,1);
  flick();await until(()=>$('flickStatus').textContent.startsWith('Flick detected'));await shot('test');
  await wait(1100);assert.match(await read(),/1 flick detected/);
  await p.click('#checkDone');await p.click('#dismiss');await p.click('#launch');
  await p.waitForFunction(()=>window.live?.[0]==='drive'&&window.ready,null,{timeout:145000});
  await require('./gpu/tests/renderer.cjs')(p);
  await wait(1300);
  assert.ok(streams.length>=2&&streams.every(u=>u===url+'_parkbound/flick/hub'));
  await p.evaluate(()=>{
   window.heights=[];
   function record(){
    window.heights.push(parkScene.frame[7]);
    requestAnimationFrame(record);
   }
   requestAnimationFrame(record);
  });
  const peak=()=>p.evaluate(()=>Math.max(...heights.splice(0)));
  await wait(210);assert.ok(await peak()<.01);
  flick();await until(()=>parkScene.frame[7]>.42);await shot('air');await wait(945);
  const height=await peak();assert.ok(height>.73&&height<.94,'height '+height);
  await buttons({4:1});await wait(520);flick();await wait(420);
  assert.ok(await peak()<.01,'motion stole a held charge');
  await buttons();await until(()=>parkScene.frame[7]>1.8);flick();
  await until(()=>parkScene.frame[7]>3.12);await shot('trick');
  await wait(1720);const big=await peak();assert.ok(big>3.4&&big<3.7);
  await p.click('#pause');await p.locator('#resume').waitFor();await wait(110);
  flick();await wait(600);await p.click('#resume');await wait(1400);
  assert.ok(await peak()<.01,'a paused gesture escaped into play');
  assert.deepEqual(errors,[]);
  console.log('PASS controller test, foreground Hub motion, launch, charge priority, trick and pause',height,big);
 }finally{child.stdin.end();await browser?.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
