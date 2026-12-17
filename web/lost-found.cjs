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
 const key='pb.lost.'+tag, errors=[];
 const wait=n=>p.waitForTimeout(n);
 const flags=()=>p.evaluate(k=>Number(localStorage.getItem(k)),key);
 const change=n=>p.waitForFunction(([k,v])=>localStorage.getItem(k)===String(v),[key,n],{timeout:7600});
 const state=(s,timeout=5100)=>p.waitForFunction(v=>window.live?.[0]===v,s,{timeout});
 const shot=async id=>{
  await wait(210);
  console.log(tag,control,id,await flags(),(await p.evaluate(()=>window.live))?.[0]);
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
  if(pad){await click(8); await state('map'); await click(15)}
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
 async function forward(until){
  const go=p.locator('#touchbar button[data-key="W"]');
  if(pad)await press(7,.78);
  else if(touch){
   const b=await go.boundingBox();
   await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{id:1,x:b.x+b.width*.5,y:b.y+b.height*.5}]});
  }else await p.keyboard.down('w');
  try{await change(until)}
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
 try{
  await enter(); assert.equal(await flags(),0);
  await shot('radio');
  await forward(8);
  await shot('pickup');
  await forward(65);
  await wait(410);
  await shot('reward');
  await open(); await shot('journal');
  if(!pad&&!touch){
   await sound();await change(577);
   await p.keyboard.press('Enter');await state('drive');
   await wait(7990);await shot('quiet-directions');
   await open();await sound();await change(65);
  }
  await near(); assert.equal(await flags(),65);
  await forward(81); await shot('second');
  await open();
  if(pad)await click(4);
  else if(touch)await tap(935,336);
  else await p.keyboard.press('q');
  await shot('side-trip');
  await near(); await forward(113); await shot('both');
  await enter(); assert.equal(await flags(),113);
  await open();await shot('restored');
  await near(); assert.equal(await flags(),113);
  await forward(455);await wait(720);
  await shot('finished');
  await open(); await sound(); await change(967);
  await shot('patches'); await sound(); await change(455);
  if(pad)await click(0);
  else if(touch)await tap(850,575);
  else await p.keyboard.press('Enter');
  await change(448);
  await shot('replay');
  await p.goto(base+'?park='+tag);
  assert.equal(await p.locator('[data-tag="'+tag+'"] .souvenirs i').count(),3);
  assert.equal(await p.locator('.placeCard .souvenirs i').count(),3);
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
