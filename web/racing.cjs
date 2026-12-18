// Controller acceptance test against the exported game. Read the actual
// charge cells and active-boost bar on screen, without any game hooks.
// Run with URL=http://127.0.0.1:8196/ node web/racing.cjs [nintendo hub standard]
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {chromium}=require('playwright-core'),{simulate}=require('./inputs.cjs');
const base=process.env.URL||'http://127.0.0.1:8196/';
const dir='qa/'+(process.env.L||'racing');
fs.mkdirSync(dir,{recursive:true});
const profiles={
 nintendo:{id:'Nintendo Switch Pro Controller',a:1},
 hub:{id:'Game Controller Hub (Vendor: 0000 Product: 0000)',mapping:'',buttons:11,rest:Array(8).fill(0),a:0},
 standard:{a:0}
};
async function race(browser,layout,local=null){
 const profile=profiles[layout];
 const ctx=await browser.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
 await ctx.addInitScript(simulate,profile);
 await ctx.addInitScript(()=>localStorage.setItem('pb.mute','1'));
 const page=await ctx.newPage(),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,160))});
 const frame=async label=>{
  const png=await page.screenshot({path:dir+'/'+layout+'-'+label+'.png'});
  return page.evaluate(async encoded=>{
   const img=new Image();img.src='data:image/png;base64,'+encoded;await img.decode();
   const canvas=document.createElement('canvas');
   canvas.width=1280;canvas.height=720;
   const c=canvas.getContext('2d');c.drawImage(img,0,0);
   const gold=(x,y,w,h)=>{
    const {data}=c.getImageData(x,y,w,h);
    let count=0;
    for(let i=0;i<data.length;i+=4)if(data[i]>208&&data[i+1]>138&&data[i+1]<224&&data[i+2]<116)count++;
    return count;
   };
   // The top of the second speed digit is blank for 0 km/h. A
   // live two-digit reading before boost proves A survived loading.
   const {data}=c.getImageData(62,548,24,20);
   let moving=0;
   for(let i=0;i<data.length;i+=4)if(data[i]>220&&data[i+1]>210&&data[i+2]>181)moving++;
   return {cell:gold(50,654,42,20),burn:gold(43,681,180,5),moving,time:window.live?.[2]};
  },png.toString('base64'));
 };
 const wait=(t)=>page.waitForFunction(t=>window.live?.[0]==='race'&&window.live[2]>=t,t,{timeout:140000});
 const pad=(button,gas=true,rest=false)=>{
  const axes=[],b=gas?{[profile.a]:1}:{};
  if(local){
   local.write(button===6?1:button===7?2:0);
  }else if(layout==='hub'){
   // Simulate the first full squeeze directly from the ambiguous cold
   // zero, followed by the calibrated Linux released value of -1.
   if(rest)axes[2]=axes[5]=-1;
   if(button)axes[button===6?2:5]=1;
  }else if(button)b[button]=1;
  return page.evaluate(([a,b])=>window.pad(a,b),[axes,b]);
 };
 try{
  await page.goto((local?.url||base)+'?park=joshua-tree');
  await page.locator('#driver').click();await frame('drivers');await page.locator('#dismiss').click();
  await page.locator('#help').click();await frame('controls');await page.locator('#dismiss').click();
  await page.locator('#options').click();
  await page.locator('#Grid').selectOption('back');
  // Start clear of the pack for the isolated recharge check.
  if(layout==='nintendo'){
   await page.locator('#Grid').selectOption('front');
   await page.locator('#Rivals').selectOption('0');
  }
  await page.locator('#Items').selectOption('off');
  await frame('settings');await page.locator('#dismiss').click();
  await page.locator('#race').click();
  await pad(0,true);
  for(const [j,key] of [6,7].entries()){
   if(j){
    await pad(0,false,true);
    await page.locator('#pause').click();
    await page.locator('#AutoGas').selectOption('on');
    await frame('pause');await page.locator('#restart').click();
    await page.waitForFunction(()=>window.live?.[0]==='race'&&window.live[2]<2);
   }
   await wait(1.05);
   const before=await frame(key+'-before');
   assert.ok(before.cell>400&&before.burn<75,'need one ready charge on grid '+JSON.stringify(before));
   await wait(3.99);
   const launch=await frame(key+'-gas');
   assert.ok(launch.moving>28&&launch.cell>400&&launch.burn<75,'need throttle before boost '+JSON.stringify(launch));
   await pad(key,!j,!!j);
   await page.waitForTimeout(270);
   const active=await frame(key+'-fire');
   assert.ok(active.burn>110&&active.cell<200,'a trigger should burn its charge '+JSON.stringify(active));
   // A busy GPU can delay the readback of the launch frame.
   // Time the hold from the visible burst rather than from green.
   await wait(active.time+1.58);
   const held=await frame(key+'-held');
   assert.ok(held.burn<75,'held trigger kept firing '+JSON.stringify(held));
   if(layout==='nintendo'){
    // Leave the trigger depressed. A recharged cell must stay banked
    // until a fresh pull, both on A and with automatic gas.
    await wait(held.time+6.1);
    const ready=await frame(key+'-ready');
    assert.ok(ready.cell>400&&ready.burn<75,'road driving should refill the charge '+JSON.stringify(ready));
    await pad(0,!j);
    await wait(ready.time+.45);
    await pad(key,!j);
    await page.waitForTimeout(300);
    const next=await frame(key+'-next');
    assert.ok(next.burn>110&&next.cell<200,'repull should burn the new charge '+JSON.stringify(next));
    console.log(layout,'refill',JSON.stringify({ready,next}));
   }
   console.log(layout,key===6?'ZL + gas':'ZR + Auto gas',JSON.stringify({before,launch,active,held}));
  }
  assert.deepEqual(errors,[]);
 }finally{await ctx.close()}
}
module.exports={race,profiles};
if(require.main===module)(async()=>{
 const browser=await chromium.launch(require('./probe.cjs'));
 try{for(const l of (process.argv.length>2?process.argv.slice(2):Object.keys(profiles)))await race(browser,l)}
 finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
