// Drive the first long left at Hidden Valley on a simulated Switch pad.
// Measure the actual pips on the WebGL HUD. No game-state overrides.
const {chromium}=require('playwright-core');
const {simulate}=require('./inputs.cjs');
const fs=require('node:fs');
const assert=require('node:assert/strict');
const url=process.env.URL||'http://127.0.0.1:8210/';
const dir='qa/'+(process.env.L||'drift');
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const browser=await chromium.launch(require('./probe.cjs'));
 try{
  const ctx=await browser.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
  await ctx.addInitScript(simulate,{id:'Nintendo Switch Pro Controller'});
  const page=await ctx.newPage(),errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,180))});
  const wait=t=>page.waitForFunction(t=>window.live?.[0]==='race'&&window.live[2]>=t,t,{timeout:150000});
  const pad=(turn,held)=>page.evaluate(([x,r])=>window.pad([x],{1:1,5:r?1:0}),[turn,held]);
  async function frame(label){
   const png=await page.screenshot({path:dir+'/'+label+'.png'});
   const state=await page.evaluate(async bytes=>{
    const im=new Image();im.src='data:image/png;base64,'+bytes;await im.decode();
    const c=document.createElement('canvas').getContext('2d');
    c.canvas.width=1280;c.canvas.height=720;c.drawImage(im,0,0);
    const lit=(x,y,w,h)=>{
     const v=c.getImageData(x,y,w,h).data;
     let n=0;
     for(let j=0;j<v.length;j+=4){
      const [r,g,b]=[v[j],v[j+1],v[j+2]];
      if((r>215&&g>103&&g<221&&b<136)||(r<155&&g>203&&b>224))n++;
     }
     return n;
    };
    // At this resolution the word DRIFT starts 7px left of KICK.
    // A late GPU frame can still show the charge after R is released.
    return {t:window.live[2],drift:lit(187,569,7,12),label:lit(195,569,49,12),pips:[0,1,2].map(i=>lit(180+21*i,586,19,3)),bank:lit(50,655,44,20)};
   },png.toString('base64'));
   console.log(label,state);
   return state;
  }
  await page.goto(url+'?park=joshua-tree&race=boosts');
  await page.locator('#options').click();
  assert.equal(await page.inputValue('#Rivals'),'1');
  await page.locator('#Rivals').selectOption('0');
  await page.locator('#dismiss').click();
  await page.locator('#race').click();await pad(0,false);
  await wait(11.1);const before=await frame('before');
  await wait(12);await pad(-.50,true);
  await wait(12.39);await pad(0,true);
  await wait(12.69);const first=await frame('charge');
  await wait(13.32);const held=await frame('hold');
  await wait(13.57);await pad(0,false);
  const release=await page.evaluate(()=>window.live[2]);
  await wait(release+.29);
  let kick=await frame('kick');
  if(kick.drift>=12){
   await wait(release+.45);
   kick=await frame('kick');
  }
  await wait(14.9);const after=await frame('exit');
  assert.deepEqual(errors,[]);
  assert.ok(Math.max(first.pips[0],held.pips[0])>=39,'charge a drift');
  assert.ok(held.pips[1]>=35,'hold into a higher charge');
  assert.ok(held.drift>=12&&held.label>=60,'see DRIFT before release');
  assert.ok(kick.drift<12&&kick.label>=60&&kick.pips[0]>=20,'see KICK on release');
  assert.ok([before,held,kick,after].every(f=>f.bank>=400),'no trigger boost consumed');
  assert.ok(after.pips[0]<20,'return to ordinary driving');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
