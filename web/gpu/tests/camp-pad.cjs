// Pan and select a drawn campsite number using only a simulated pad.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core'),{simulate}=require('../../inputs.cjs');
const {URL:base='http://127.0.0.1:8216/',L='camp-pad',QUALITY}=process.env;
const dir='qa/'+L;
(async()=>{
 fs.mkdirSync(dir,{recursive:true});
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 const shot=id=>p.screenshot({path:dir+'/'+id+'.png'});
 const pad=(axes=[],buttons={})=>p.evaluate(([a,b])=>window.pad(a,b),[axes,buttons]);
 const press=async i=>{await pad([],{[i]:1});await p.waitForTimeout(123);await pad();await p.waitForTimeout(211)};
 try{
  await p.addInitScript(q=>{if(q)localStorage.setItem('pb.quality',q);localStorage.setItem('pb.mute','1')},QUALITY);
  await p.addInitScript(simulate,{id:'Nintendo Switch Pro Controller'});
  await p.goto(base+'?park=JOTR&renderer=gpu&place=white-tank');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:97000});
  await require('./renderer.cjs')(p);
  await p.waitForTimeout(520);
  await press(8);
  await p.locator('#sheet[open][data-atlas-pad]').waitFor({timeout:5500});
  await p.waitForTimeout(404);await shot('held');
  await pad([0,0,0,-1]);
  await p.waitForFunction(()=>fieldAtlas.scale>3.95,null,{timeout:4000});
  await pad();await p.waitForTimeout(212);await shot('zoom');
  await p.evaluate(async()=>{
   const a=fieldAtlas,plot=a.sites.find(t=>t.camp==='white'&&t.id==='6');
   for(let i=0;i<157;i++){
    const u=(plot.x-a.cx)*a.scale,v=(plot.z-a.cz)*a.scale,d=Math.hypot(u,v);
    if(d<3)break;
    const mag=Math.min(.68,.29+d*.007);
    window.pad([u*mag/d,v*mag/d]);
    await new Promise(requestAnimationFrame);
   }
   window.pad();
  });
  await p.waitForTimeout(265);await shot('aim');
  const aim=await p.evaluate(()=>{const a=fieldAtlas;return [a.cursor,a.numbers.find(n=>n.site.id==='6'),a.w,a.h]});
  console.log('Target',JSON.stringify(aim));assert.ok(aim[0]&&aim[1]);
  assert.equal(await p.locator('.atDesc strong').innerText(),'White Tank · Site 6');
  // Standard Switch Pro has its A on the east face, raw button 1.
  await press(1);await shot('chosen');
  assert.equal(await p.locator('.atDesc strong').innerText(),'White Tank · Site 6');
  const arrival=await p.evaluate(()=>fieldAtlas.chosen);
  await press(1);await p.locator('#sheet').waitFor({state:'hidden',timeout:25000});
  await p.waitForTimeout(561);await shot('drive');
  const miss=await p.evaluate(t=>{const q=parkScene.roam.at;return Math.hypot(t.x-q.x,t.z-q.z)},arrival);
  assert(miss<1.25,'missed White Tank 6 approach by '+miss);
  assert.deepEqual(errors,[]);
  console.log('PASS pad map zoom, pan, campsite selection and roadside arrival');
 }catch(e){await shot('failed').catch(()=>{});console.error(errors.slice(0,4));throw e}
 finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
