// Play the real export through the browser Gamepad API. Compare rendered
// views, including after recovering focus, without a debug camera or cheats.
const {chromium}=require('playwright-core'),{simulate}=require('./inputs.cjs');
const fs=require('node:fs'),assert=require('node:assert/strict');
const base=process.env.URL||'http://127.0.0.1:8176/',tag=process.env.TAG||'JOTR';
const dir='qa/'+(process.env.L||'controls-'+tag);
fs.mkdirSync(dir,{recursive:true});
const profiles={
 dualsense:{id:'DualSense Wireless Controller',pan:[0,1,.76,-.12],a:0,b:1,x:2,y:3},
 sn30:{id:'8BitDo SN30 Pro',pan:[0,-1,.76,-.12],a:1,b:0,x:3,y:2},
 standard:{rest:[0,0,0,0,.99,.97],pan:[0,1,.76,-.12],a:0,b:1,x:2,y:3},
 nintendo:{id:'Nintendo Switch Pro Controller',pan:[0,-1,.76,-.12],a:1,b:0,x:3,y:2},
 // The physical Linux hub has two unsigned triggers that may start at zero.
 hub:{id:'Game Controller Hub (Vendor: 0000 Product: 0000)',mapping:'',buttons:11,rest:Array(8).fill(0),pan:[0,0,0,1,0],a:0,b:1,x:2,y:3},
 linux:{mapping:'',rest:[0,0,-1,0,0,-1],pan:[0,-1,-1,.76,-.12,-1],a:0,b:1,x:2,y:3},
 detect:{id:'Unmapped gamepad',mapping:'',buttons:11,rest:Array(8).fill(0),pan:[0,-1,0,0,.76,-.12],a:0,b:1,x:2,y:3}
};
async function exercise(browser,mode,layout){
 const profile=profiles[layout];
 const ctx=await browser.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
 await ctx.addInitScript(simulate,profile);
 const p=await ctx.newPage(),issues=[],report={};
 p.setDefaultTimeout(13000);
 p.on('pageerror',e=>issues.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))issues.push(e.text().slice(0,230))});
 const wait=t=>p.waitForTimeout(t);
 const hub=layout==='hub';
 let triggersReady=false;
 const pad=(a=[],b={})=>{
  if(profile.buttons===11){
   a=[...a];
   if(triggersReady){a[2]??=-1;a[5]??=-1}
   const buttons={};
   for(const [i,value] of Object.entries(b)){
    if(i==='12'||i==='13')a[7]=i==='12'?-value:value;
    else buttons[({8:6,9:7,10:9,11:10})[i]??i]=value;
   }
   b=buttons;
  }
  return p.evaluate(([axes,buttons])=>window.pad(axes,buttons),[a,b]);
 };
 const press=async(i,t=155)=>{await pad([],{[i]:1});await wait(t);await pad();await wait(180)};
 const state=value=>p.waitForFunction(v=>window.live?.[0]===v,value,{timeout:155000});
 const place=()=>p.evaluate(()=>window.live[2]);
 const name=mode+'-'+layout;
 const shot=s=>p.screenshot({path:dir+'/'+name+'-'+s+'.png'});
 const frame=async s=>p.evaluate(async b=>{
  const image=new Image();image.src='data:image/png;base64,'+b;await image.decode();
  const c=document.createElement('canvas').getContext('2d');
  c.drawImage(image,240,155,800,390,0,0,100,46);
  return Array.from(c.getImageData(0,0,100,46).data);
 },(await shot(s)).toString('base64'));
 const delta=(a,b)=>+(a.reduce((v,x,i)=>v+Math.abs(x-b[i]),0)/a.length).toFixed(2);
 const race=mode==='race';
 try{
  await p.goto(base+'?park='+tag);
  await p.locator('#help').click();await shot('layout');await p.locator('#checkPad').click();
  if(layout==='detect'){
   for(const [x,y] of [[1,0],[0,1],[-1,0],[0,-1],[0,0]]){
    await pad([0,0,0,0,x,y]);await wait(120);
   }
   await p.locator('#useStick:visible').waitFor();await shot('detect');
   assert.equal(await p.locator('#Axes').inputValue(),'auto','detection should wait for approval');
   await press(8);
   assert.equal(await p.locator('#Axes').inputValue(),'45');
   await p.reload();await p.locator('#help').click();await p.locator('#checkPad').click();
   assert.equal(await p.locator('#Axes').inputValue(),'45','chosen stick should survive a reload');
  }
  await pad(profile.pan);await wait(230);await shot('sticks');
  const lamps=()=>p.locator('.padLights .on').evaluateAll(nodes=>nodes.map(x=>x.id));
  assert.deepEqual(await lamps(),[],'camera activates a button');
  // Check the rendered stick travel against the radius of this model's
  // actual thumb cap. The Xbox and DualSense use different illustration scales.
  const sticks=()=>p.locator('[data-axis]').evaluateAll(nodes=>nodes.map(n=>{
   const css=getComputedStyle(n).transform;
   const t=css==='none'?null:new DOMMatrix(css);
   return [t?.e||0,t?.f||0].map(value=>Math.round(value/Number(n.dataset.reach)*100));
  }));
  assert.ok((await sticks())[1][0]>55,'right stick marker should travel right');
  if(hub){
   assert.equal(await p.locator('#Axes').inputValue(),'34');
   assert.deepEqual(await sticks(),[[0,0],[100,0]],'right is horizontal at cold start');
   await pad([0,0,0,0,-1]);await wait(150);
   assert.deepEqual(await sticks(),[[0,0],[0,-100]],'up is vertical');
   assert.deepEqual(await lamps(),[],'vertical look does not press a button');
  }
  await pad([],{[profile.a]:1,5:1});await wait(130);
  assert.deepEqual(await lamps(),['lamp0','lamp5'],'accelerate and drift');
  await pad();await press(9);await p.locator('#checkPad').waitFor();
  await p.locator('#dismiss').click();
  await p.locator(race?'#race':'#launch').click();
  // The A that chose the park should never start a parked kart.
  await pad([],{[profile.a]:1});await state(mode);
  await require('./gpu/tests/renderer.cjs')(p);
  if(!race){
   const parked=await place();await wait(1000);
   assert.equal(await place(),parked,'button held through loading began driving');
  }
  await pad();
  // Clear the grid first. An idle player can be bumped by the pack.
  if(race)await p.waitForFunction(()=>window.live[2]>12,null,{timeout:36000});
  await wait(880);
  const start=await place(),baseView=await frame('center');
  await pad(profile.pan);await wait(hub?490:710);await pad();await wait(306);
  const pan=await frame('orbit');
  await wait(950);
  report.orbit=delta(baseView,pan);report.parked=delta(pan,await frame('hold'));
  await press(11,640);await wait(1010);
  report.center=delta(baseView,await frame('recenter'));
  if(!race)assert.equal(await place(),start,'looking around or holding R3 moved the player');
  assert.ok(report.orbit>7&&report.parked<report.orbit*.32&&report.center<report.orbit*.35,'pan should hold and then recenter to original view');
  if(hub){
   // The first two trigger samples must never change the camera binding.
   triggersReady=true;
   await pad();await wait(450);
   assert.ok(delta(baseView,await frame('triggers'))<6,'trigger initialization rotated the camera');
   await pad([0,0,-1,-1,0,-1]);await wait(490);await pad();await wait(360);
   const left=await frame('left');
   report.left=delta(baseView,left);
   assert.ok(report.left>7&&delta(left,pan)>7,'left and right must show different sides');
   await press(11);await wait(680);
   await pad([0,0,-1,0,.78,-1]);await wait(445);await pad();await wait(345);
   report.pitch=delta(baseView,await frame('tilt'));
   assert.ok(report.pitch>5,'camera tilt missing');
   await press(11);await wait(720);
   if(!race)assert.equal(await place(),start,'camera axes moved the kart');
  }
  await pad([],{[profile.x]:1});await wait(365);
  report.rear=delta(baseView,await frame('rear'));await pad();await wait(565);
  report.release=delta(baseView,await frame('release'));
  assert.ok(report.rear>6&&report.release<report.rear*.36,'X should be a momentary rear view');
  await pad([0,-1]);await wait(780);await pad();await wait(650);
  report.leftY=delta(baseView,await frame('vertical'));
  assert.ok(report.leftY<6,'left stick forward should not drive the kart');
  if(!race){
   assert.equal(await place(),start);
   await press(13,730);await state('map');await shot('reports');await press(11);await wait(520);
   assert.equal(await place(),start,'R3 moved the kart on the map');
   await press(profile.b);await state('drive');
   await press(8);
   const fullPark=await p.evaluate(()=>!!window.parkScene?.roam);
   if(fullPark)await p.locator('#sheet[open][data-page=atlas]').waitFor();
   else await state('map');
   await press(8);
   if(fullPark)await p.locator('#sheet[open]').waitFor({state:'hidden'});
   await state('drive');
   await press(12,730);await state('air');await press(profile.b);await state('drive');
   await wait(630);assert.equal(await place(),start,'map, menu or free camera changed the parked position');
  }else{
   await press(8);await state('map');await shot('map');
   const t=await place();await press(11);await wait(640);
   assert.equal(await place(),t,'race clock ran on the map');
   await press(profile.b);await state('race');
  }
  await press(9);await p.locator('#resume').waitFor();await shot('pause');
  const paused=await place();await wait(660);assert.equal(await place(),paused,'game not paused');
  await press(9);
  await p.locator('#sheet').waitFor({state:'hidden',timeout:2600});
  if(hub){
   await pad([.23,0,-1,1,0,-1],{[profile.a]:1});await wait(490);
   await pad([.23,0],{[profile.a]:1});await wait(1350);await shot('moving-side');
  }else{
   await pad([.23,0],{[profile.a]:1});await wait(1020);await shot('gas');
  }
  await pad([],{[profile.a]:1,[profile.b]:1});await wait(1190);await shot('stop');
  await pad();await wait(620);
  report.driving=delta(baseView,await frame('stopped'));
  const stopped=await place();
  if(hub){
   const angled=await frame('stopped-side');
   await press(11);await wait(710);
   report.heldThroughTurn=delta(angled,await frame('behind'));
   assert.ok(report.heldThroughTurn>7,'camera centered itself while driving');
  }
  if(!race)assert.ok(Math.abs(stopped-start)>.1,'A never drove');
  assert.ok(report.driving>6,'drive and turn had no visible effect');
  const beforeBack=await frame('before-reverse');
  await pad([],{[profile.b]:1});await wait(1550);
  report.reverse=delta(await frame('backing'),beforeBack);
  assert.ok(report.reverse>5,'B did not move the kart backwards');
  await pad();await wait(970);
  if(!race)assert.ok(Math.abs(await place()-stopped)>.1,'B never reversed');
  if(race){
   await press(13);await wait(1500);await shot('auto');await press(13);
   await pad(hub?[-.61,0,-1,.44]:layout==='detect'?[-.61,0,0,0,.44]:[-.61,0,.44],{[profile.a]:1,5:1});await wait(520);await shot('drift');await pad();
  }
  await p.keyboard.press('Escape');await p.locator('#resume').waitFor();
  await p.locator('#return').click();await p.locator('#desk:visible').waitFor();
  assert.deepEqual(issues,[]);
  console.log('PASS',name,JSON.stringify(report));
 }catch(e){
  console.error('FAIL',name,e.message,report,issues.slice(0,4));
  await shot('error').catch(()=>{});process.exitCode=1;
 }finally{await ctx.close()}
}
(async()=>{
 const browser=await chromium.launch(require('./probe.cjs'));
 try{
  for(const job of process.argv.length>2?process.argv.slice(2):['race','drive']){
   const [mode,layout='standard']=job.split('/');
   await exercise(browser,mode,layout);
  }
 }finally{await browser.close()}
})();
