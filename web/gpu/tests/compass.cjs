// Drive the packaged build through the browser Gamepad API. Use a simulated
// local Hub too, including the two-bit trigger signal used on Linux.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {chromium}=require('playwright-core');
const {simulate}=require('../../inputs.cjs');
const {URL:base='http://127.0.0.1:8216/',TAG:park='JOTR',L:label='compass-'+park}=process.env;
const path='qa/'+label;
fs.mkdirSync(path,{recursive:true});
const mode=process.argv[2]||'switch',hub=mode==='hub',nintendo=mode==='switch';
const options=hub?{id:'Game Controller Hub',mapping:'',buttons:11,rest:Array(8).fill(0)}:
 {id:nintendo?'Nintendo Switch Pro Controller':mode==='ps'?'Sony DualSense Wireless Controller':'Xbox Wireless Controller'};
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 const ctx=await browser.newContext({viewport:{width:1366,height:768}});
 await ctx.addInitScript(simulate,options);
 if(hub){
  await ctx.addInitScript(()=>{
   // No device access. Emulate only the local trigger wire format.
   window.EventSource=class{
    constructor(){window.link=this;setTimeout(()=>this.onmessage?.({data:'0'}),20)}
    close(){if(window.link===this)window.link=null}
   };
   addEventListener('DOMContentLoaded',()=>{
    const m=document.createElement('meta');m.name='parkbound-local-hub';m.content='/unit-bit';document.head.append(m);
   });
  });
  await ctx.route('**/index.html*',async r=>{
   const res=await r.fetch();
   await r.fulfill({response:res,body:(await res.text()).replace('<head>', '<head><meta name="parkbound-local-hub" content="/unit-bit">')});
  });
 }
 const p=await ctx.newPage(),errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,180))});
 p.setDefaultTimeout(9500);
 const wait=ms=>p.waitForTimeout(ms);
 const shot=name=>p.screenshot({path:path+'/'+name+'.png'});
 const input=async (axes=[],keys=[])=>{
  const b={};
  if(hub)axes=[axes[0]||0,axes[1]||0,0,axes[2]||0,axes[3]||0,0,+keys.includes(15)-keys.includes(14),+keys.includes(13)-keys.includes(12)];
  for(const n of keys){
   if(hub&&n>=12||hub&&[6,7].includes(n))continue;
   const phys=hub?({8:6,9:7,10:9,11:10}[n]??n):nintendo&&n<4?n^1:n;
   b[phys]=1;
  }
  await p.evaluate(([axes,b,bits])=>{
   window.pad(axes,b);
   if(window.link&&window.lastBits!==bits){link.onmessage({data:String(bits)});window.lastBits=bits}
  },[axes,b,+keys.includes(6)+2*keys.includes(7)]);
 };
 const press=async (key,ms=151)=>{await input([],[key]);await wait(ms);await input();await wait(188)};
 const info=()=>p.evaluate(()=>{
  const {x,z,heading}=parkScene.roam.at,j=parkScene.roam.journey;
  const state={x,z,heading,metres:j.metres,count:j.count,legs:j.legs};
  if(!fieldAtlas)return state;
  const a=fieldAtlas;
  return {...state,cx:a.cx,cz:a.cz,scale:a.scale,zoom:a.zoom,cursor:a.cursor,selected:a.chosen?.i};
 });
 const sheet=p.locator('#sheet[open][data-page=atlas]');
 const open=async()=>{await press(8);await sheet.waitFor();await wait(380)};
 const close=async()=>{await press(1);await sheet.waitFor({state:'hidden'});await wait(160)};
 try{
  await p.goto(base+(hub?'index.html':'')+'?park='+park);
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:105000});
  await wait(700);await require('./renderer.cjs')(p);
  if(hub)await p.waitForFunction(()=>window.link);
  await open();
  const initial=await info();
  console.log(mode,initial);
  assert(Math.hypot(initial.x-initial.cx,initial.z-initial.cz)<1,'map must open on the player');
  await shot('near');
  await input([0,0,0,-.92]);await wait(480);
  const z1=await info();
  assert(z1.scale>1.45*initial.scale,'right stick did not zoom in');
  await input([0,0,0,.92]);await wait(404);await input();await wait(130);
  const z2=await info();
  assert(z2.scale<z1.scale*.8,'right stick did not zoom out');
  await input([],[7]);await wait(270);
  const z3=await info();await wait(330);const z4=await info();
  assert(z3.scale>z2.scale&&z4.scale>z3.scale,'right trigger should zoom continuously');
  await shot('zoom');
  await press(6,400);
  const moved=await info();
  assert(moved.scale<z4.scale*.72,'left trigger did not zoom out');
  await input([.88,-.51]);await wait(630);await input();await wait(150);
  const cross=await info();
  assert(cross.cx>moved.cx+45&&cross.cz<moved.cz-20&&cross.cursor,'left stick pan');
  assert.equal(cross.selected,initial.selected,'pan changed the places list');
  assert.deepEqual([cross.x,cross.z,cross.heading],[initial.x,initial.z,initial.heading]);
  await shot('pan');
  await press(0);
  const spot=await info();assert(spot.scale&&!spot.cursor,'select before travel');
  await press(10);
  const home=await info();
  assert(Math.hypot(home.x-home.cx,home.z-home.cz)<1,'lost player');
  await press(11);assert.equal((await info()).zoom,1);
  await shot('park');
  await press(10);await press(13);
  const stop=await info();
  assert.notEqual(stop.selected,home.selected,'D-pad did not browse stops');
  await shot('stop');await press(10);
  const before=await info();
  await input([.84,0,0,-.8],[7]);await wait(280);
  await input([.84,0,0,-.8],[7,1]);await sheet.waitFor({state:'hidden'});
  await wait(320);
  await input([.84,0,0,-.8],[7]);await wait(230);
  const after=await info();
  assert(Math.hypot(after.x-before.x,after.z-before.z)<.08&&Math.abs(after.heading-before.heading)<.01,'map controls leaked into driving');
  await input();await wait(270);await shot('back');
  // Still on throttle when the map opens. A must not choose a destination.
  await input([],[0]);await wait(2600);
  await input([],[0,8]);await sheet.waitFor();await wait(320);
  await input([],[0]);await wait(480);
  const held=await info();assert(held.scale&&held.metres>2&&held.count>2,'held throttle or route recording');
  await input([],[0,1]);await sheet.waitFor({state:'hidden'});await input();
  await wait(290);await open();
  await shot('ink');
  const logged=await info();
  await press(13);await press(0);await sheet.waitFor({state:'hidden',timeout:45000});await wait(930);
  const jumped=await info();
  assert(jumped.legs>logged.legs&&jumped.metres-logged.metres<10&&jumped.metres>=logged.metres,'teleport crossed the trail');
  await open();await shot('landing');await close();
  await p.keyboard.press('m');await sheet.waitFor();await wait(205);await p.keyboard.press('m');
  await sheet.waitFor({state:'hidden'});
  assert.deepEqual(errors,[]);
  console.log('PASS',mode,park,'continuous zoom',z2.scale,z4.scale,'route',jumped);
 }catch(e){
  console.error(e,errors,await info().catch(()=>null));
  await shot('failure').catch(()=>{});process.exitCode=1;
 }finally{await browser.close()}
})();
