// Inspect rendered motion from the player's perspective without a test-only
// camera or a connection to the game's internal simulation.
const {chromium}=require('playwright-core');
const {simulate}=require('./inputs.cjs');
const fs=require('node:fs'),assert=require('node:assert/strict');
const base=process.env.URL||'http://127.0.0.1:8176/';
const tag=process.env.TAG||'JOTR',dir='qa/'+(process.env.L||'camera-'+tag);
fs.mkdirSync(dir,{recursive:true});

(async()=>{
 const browser=await chromium.launch(require('./probe.cjs'));
 const ctx=await browser.newContext({viewport:{width:1280,height:720},deviceScaleFactor:1});
 await ctx.addInitScript(simulate,false);
 const p=await ctx.newPage();
 p.setDefaultTimeout(24000);
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error')errors.push(e.text().slice(0,200))});
 const pause=t=>p.waitForTimeout(t);
 const pad=(axes=[],buttons={})=>p.evaluate(([a,b])=>window.pad(a,b),[axes,buttons]);
 const click=async(i,duration=170)=>{await pad([],{[i]:1});await pause(duration);await pad();await pause(160)};
 const place=()=>p.evaluate(()=>window.live[2]);
 const sample=async(name)=>{
  const shot=await p.screenshot({path:dir+'/'+name+'.png',timeout:21000});
  return p.evaluate(async bytes=>{
   const image=new Image();
   image.src='data:image/png;base64,'+bytes;
   await image.decode();
   const surface=document.createElement('canvas'),w=96,h=44;
   surface.width=w;surface.height=h;
   const c=surface.getContext('2d');
   c.imageSmoothingQuality='high';
   c.drawImage(image,48,142,1184,372,0,0,w,h);
   const pixels=c.getImageData(0,0,w,h).data,values=[];
   for(let i=0;i<pixels.length;i+=4)values.push(.2126*pixels[i]+.7152*pixels[i+1]+.0722*pixels[i+2]);
   return values;
  },shot.toString('base64'));
 };
 const delta=(a,b)=>+(a.reduce((v,n,i)=>v+Math.abs(n-b[i]),0)/a.length).toFixed(2);
 const report={};
 try{
  await p.goto(base+'?park='+tag);
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:155000});
  await require('./gpu/tests/renderer.cjs')(p);
  await pause(1250);
  const start=await place();
  await p.evaluate(()=>window.plug(true));await pause(350);
  const rear=await sample('rear');
  await pad([0,0,.7,-.1]);await pause(720);await pad();await pause(385);
  const orbit=await sample('orbit');
  await pause(1370);
  const held=await sample('held');
  await click(11);await pause(1180);
  const center=await sample('center');
  await click(12);await pause(470);
  const seat=await sample('seat');
  await click(12);await pause(570);
  Object.assign(report,{parkedPan:delta(rear,orbit),parkedDrift:delta(orbit,held),afterRecenter:delta(rear,center),switchView:delta(center,seat),movedWhileParked:Math.abs(await place()-start)});
  console.log('Parked',report);
  assert.ok(report.parkedPan>6&&report.parkedDrift<report.parkedPan*.3,'Stationary view should hold');
  assert.ok(report.afterRecenter<report.parkedPan*.35&&report.switchView>5,'Camera recenter or switch failed');
  assert.ok(report.movedWhileParked<.06,'Looking should never steer the car');
  // Standard controller A and B. Either trigger fires a boost.
  await pad([.11,0,-.65,.02],{0:1});await pause(1180);
  await sample('turn');report.driveDelta=Math.abs(await place()-start);
  await pad([],{1:1});await pause(720);await pad();
  assert.ok(report.driveDelta>.1,'Kart did not move while looking');
  // Separate the effect of the right stick from forward motion. The
  // orbit from the moving shot should still be visible after braking.
  await pause(400);
  const stopped=await sample('braked'),at=await place();
  await click(11);await pause(1260);
  const straight=await sample('braked-center');
  report.drivingOrbit=delta(stopped,straight);
  report.recenterMovement=Math.abs(await place()-at);
  assert.ok(report.drivingOrbit>6,'The camera did not orbit independently of driving');
  assert.ok(report.recenterMovement<.18,'Recentring after the turn moved the kart');
  // Disconnect during active camera input. A stale axis would leave
  // the camera spinning until the next controller connects.
  await pad([0,0,.74,.06]);await pause(440);
  await p.evaluate(()=>window.plug(false));await pause(610);
  await p.locator('#sheet[data-page="recover"][open]').waitFor();
  await sample('recovery');
  await p.locator('#keepPlaying').click();
  await p.locator('#sheet').waitFor({state:'hidden'});
  await pause(570);
  const unplugged=await sample('unplugged');
  await pause(790);
  report.afterDisconnect=delta(unplugged,await sample('unplugged-hold'));
  assert.ok(report.afterDisconnect<4,'Unplugging the controller left a camera input held');
  await p.keyboard.press('r');await pause(1110);
  await p.mouse.move(460,311);await p.mouse.down();await p.mouse.move(903,341,{steps:20});
  await p.mouse.up();await pause(320);
  const drag=await sample('drag');
  await p.mouse.move(238,390,{steps:12});await pause(270);
  report.afterMouseUp=delta(drag,await sample('release'));
  assert.ok(report.afterMouseUp<5,'Camera followed the mouse after release');
  await p.keyboard.down('w');await p.keyboard.down('ArrowRight');await pause(620);
  await p.locator('#pause').click();await p.keyboard.up('w');await p.keyboard.up('ArrowRight');await pause(550);
  const frozen=await place();await pause(550);
  assert.equal(await place(),frozen,'Position changed while paused');
  await p.locator('#resume').click();await pause(2700);
  const rest=await place();const still=await sample('resume');
  await pause(890);
  report.afterResumeMotion=Math.abs(await place()-rest);
  report.afterResumePan=delta(still,await sample('idle'));
  assert.ok(report.afterResumeMotion<.25&&report.afterResumePan<4,'A movement or camera input stayed held after the menu closed');
  await p.keyboard.down('ArrowLeft');await pause(350);
  await p.evaluate(()=>window.dispatchEvent(new Event('blur')));
  await p.keyboard.up('ArrowLeft');await p.evaluate(()=>window.dispatchEvent(new Event('focus')));await pause(640);
  const previous=await sample('focus');await pause(720);
  report.afterFocusPan=delta(previous,await sample('refocus'));
  assert.ok(report.afterFocusPan<4,'Lost focus left a camera input held');
  // Reconnect after a blur without the host forwarding its focus event.
  // A click inside the game must restore input and leave the kart parked.
  await p.evaluate(()=>window.dispatchEvent(new Event('blur')));
  await pad();await p.evaluate(()=>window.plug(true));await pause(240);
  await p.mouse.click(680,370);await pause(420);
  const before=await sample('reconnected'),parked=await place();
  await pad([0,0,-.9,0]);await pause(570);await pad();await pause(520);
  report.afterReconnect=delta(before,await sample('reconnected-pan'));
  assert.ok(report.afterReconnect>6,'Camera locked after reconnecting and refocusing the game');
  assert.ok(Math.abs(await place()-parked)<.03,'Reconnected right stick moved the kart');
  assert.equal(errors.length,0);
  console.log('PASS',tag,report);
 }catch(e){console.error('FAIL',e.message,errors.slice(0,4));process.exitCode=1}
 finally{fs.writeFileSync(dir+'/checks.json',JSON.stringify({tag,errors,report},null,2));await browser.close()}
})();
