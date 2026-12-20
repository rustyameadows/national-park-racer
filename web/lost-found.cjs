// Real browser input only. A fresh browser context keeps the local journal
// separate from the player's saves. Never set a flag or change game state here.
const {chromium}=require('playwright-core'), options=require('./probe.cjs');
const {simulate}=require('./inputs.cjs'), fs=require('node:fs'), assert=require('node:assert/strict');
const base=process.env.URL||'http://127.0.0.1:8176/';
const dir='qa/'+(process.env.L||'lost-found');
fs.mkdirSync(dir,{recursive:true});

async function visit(browser,tag,control){
 const pad=control==='pad', touch=control==='touch';
 const ctx=await browser.newContext({viewport:touch?{width:920,height:430}:{width:1280,height:720},deviceScaleFactor:1,hasTouch:touch});
 await ctx.addInitScript(simulate,pad);
 const p=await ctx.newPage(), cdp=await ctx.newCDPSession(p);
 const key='pb.lost2.'+tag, errors=[];
 const wait=n=>p.waitForTimeout(n);
 const read=()=>p.evaluate(k=>JSON.parse(localStorage.getItem(k)||'null'),key);
 const check=(returned,bag,bonus,quiet=false)=>p.waitForFunction(([k,r,n,b,q])=>{
  const save=JSON.parse(localStorage.getItem(k)||'null');
  return save?.version===2&&save.returned===r&&save.bonuses===b&&save.quiet===q&&save.pockets.reduce((s,v)=>s+v,0)===n;
 },[key,returned,bag,bonus,quiet],{timeout:8800});
 const state=(s,timeout=5100)=>p.waitForFunction(v=>window.live?.[0]===v,s,{timeout});
 const shot=async id=>{
  await wait(210);
  const s=await read();
  console.log(tag,control,id,JSON.stringify(s&&[s.returned,s.pockets.reduce((n,v)=>n+v,0),s.bonuses,s.awards]),(await p.evaluate(()=>window.live))?.[0]);
  await p.screenshot({path:dir+'/'+tag+'-'+control+'-'+id+'.png'});
 };
 p.on('pageerror',e=>errors.push(e.message.slice(0,200)));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:')) errors.push(e.text().slice(0,240))});
 p.on('request',r=>{if(/^https?:/.test(r.url())&&new URL(r.url()).origin!==new URL(base).origin)errors.push('Unexpected request '+r.url().slice(0,100))});
 const press=(n,amount=1)=>p.evaluate(([i,a])=>window.pad([],{[i]:a}),[n,amount]);
 const lift=()=>p.evaluate(()=>window.pad());
 async function click(n){
  await press(n); await wait(145); await lift(); await wait(160);
 }
 const tap=async(x,y)=>{
  const b=await p.locator('#canvas').boundingBox();
  const s=Math.min(b.width/1280,b.height/720);
  await p.touchscreen.tap(b.x+b.width/2+(x-640)*s,b.y+b.height/2+(y-360)*s);
  await wait(130);
 };
 async function open(){
  if(pad){await press(13);await wait(735);await lift()} // Hold D-pad down for the ranger log.
  else if(touch)await tap(96,112);
  else await p.keyboard.press('l');
  await state('map'); await wait(165);
 }
 async function near(){
  if(pad)await click(2);
  else if(touch)await tap(1060,576);
  else await p.keyboard.press('i');
  await state('drive');await wait(240);
 }
 async function forward(...until){
  const go=p.locator('#touchbar button[data-key="W"]');
  if(pad)await press(0); // South face button on the standard pad.
  else if(touch){
   const b=await go.boundingBox();
   await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{id:1,x:b.x+b.width*.5,y:b.y+b.height*.5}]});
  }else await p.keyboard.down('w');
  try{await check(...until)}
  finally{
   if(pad)await lift();
   else if(touch)await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
   else await p.keyboard.up('w');
  }
 }
 async function enter(){
  await p.goto(base+'?park='+tag,{timeout:48000});
  if(pad){
   await wait(540);
   if(!await p.locator('#launch').evaluate(el=>el===document.activeElement))await click(13);
   assert.ok(await p.locator('#launch').evaluate(el=>el===document.activeElement));
   await click(0);
  }
  else if(touch)await p.locator('#launch').tap();
  else await p.locator('#launch').click();
  await state('drive',140000);await wait(610);
 }
 const sound=()=>pad?click(3):touch?tap(1112,641):p.keyboard.press('k');
 // Select one of the non-request hints, even when a return is available.
 async function hint(row,current){
  if(pad){
   for(let i=0;i<Math.abs(current-row);i++)await click(current<row?5:4);
  }else if(touch)await tap(900,242+row*64);
  else await p.keyboard.press(String(6+row));
 }
 try{
  await enter();
  assert.equal(await read(),null);
  await shot('radio');
  await forward(0,1,0);
  await shot('pickup');
  await forward(1,0,1);
  await wait(410);await shot('reward');
  await open();await shot('journal');
  if(!pad&&!touch){
   await sound();await check(1,0,1,true);
   await p.keyboard.press('Enter');await state('drive');
   await wait(6160);await shot('quiet-directions');
   await open();await sound();await check(1,0,1);
  }
  // The first two pickups are outside the ranger request. Keep going
  // even once the request has been filled and old three-item limit passed.
  for(let i=0;i<6;i++){
   if(i)await open();
   const row=[1,2,0,1,2,1][i];
   await hint(row,i===0?0:3);
   if(i===1)await shot('side-trip');
   await near();await check(1,i,1);
   if(i===2)await shot('requested');
   await forward(1,i+1,1);
   if(i===0||i===3)await shot('carry-'+(i+1));
  }
  const packed=await read();
  assert.equal(packed.recent.length,3);
  await enter();await check(1,6,1);
  assert.deepEqual(await read(),packed);
  await open();await shot('restored');
  await near();await check(1,6,1);
  await forward(7,0,2);await wait(530);
  await shot('batch');
  const result=await read();
  assert.equal(result.best,6);assert.deepEqual(result.shelf,packed.recent);
  await open();await sound();await check(7,0,2,true);
  await shot('patches');await sound();await check(7,0,2);
  // Another new request and reward without restarting a round.
  await near();await forward(7,1,2);
  await open();await near();await forward(8,0,3);await wait(500);
  await shot('next');
  assert.deepEqual((await read()).awards,[1,1,1]);
  await p.goto(base+'?park='+tag);
  assert.equal(await p.locator('[data-tag="'+tag+'"] .souvenirs i').count(),3);
  assert.equal(await p.locator('.placeCard .souvenirs i').count(),3);
  assert.match(await p.locator('.placeCard .souvenirs').getAttribute('aria-label'),/^8 returned/);
  await shot('trip-desk');
  assert.deepEqual(errors,[]);
 }catch(e){
  await shot('error').catch(()=>{});
  throw e;
 }finally{console.log(tag,control,'issues',errors.length,errors.slice(0,4)); await ctx.close()}
}

(async()=>{
 const b=await chromium.launch(options);
 const cases={JOTR:'keyboard',OLYM:'pad',YOSE:'touch'};
 const tags=process.argv.slice(2);
 try{
  for(const tag of (tags.length?tags:Object.keys(cases))){
   try{await visit(b,tag,process.env.CONTROL||cases[tag])}
   catch(e){console.error(tag,e.message.slice(0,460));process.exitCode=1}
  }
 }finally{await b.close()}
})();
