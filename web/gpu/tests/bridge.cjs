// Cross both lanes of the river under normal throttle and test the rail.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='river'}=process.env;
const dir='qa/'+label;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const {riverX,riverZ}=await import('../runtime/mora.js');
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,200))});
 try{
  await p.goto(base+'?park=olympic&renderer=gpu&place=mora-road');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:70000});
  await require('./renderer.cjs')(p);
  const go=(t,s,h)=>p.evaluate(([x,z,yaw])=>parkScene.roam.travel(x,z,yaw),[riverX(t,s),riverZ(t,s),h]);
  const state=()=>p.evaluate(()=>{
   const r=parkScene.roam,s=r.summary(),a=s.x+51248.585,b=s.z+7341.893;
   const h=r.elevation(s.x,s.z)+r.datum;
   return {t:-a*.88402-b*.46744,c:b*.88402-a*.46744,h,water:r.water(s.x,s.z),air:parkScene.stats().air,
    kind:r.surface(s.x,s.z),failed:s.failed};
  });
  await p.waitForFunction(()=>parkScene.roam.at.x< -51120&&!parkScene.roam.working);
  const bearing=.4864085-Math.PI*.5;
  for(const dir of [1,-1]){
   assert(await go(-46*dir,-dir*1.3,bearing+(dir===1?0:Math.PI)));
   await p.waitForTimeout(340);
   const rows=[];
   await shot('entry'+dir);
   await p.keyboard.down('w');
   for(let i=0;i<111;i++){
    const s=await state();
    rows.push(s);
    if(i%4===0)console.log(dir,Math.round(s.t*10)/10,Math.round(s.c*10)/10,s.kind,s.air,s.water);
    if(dir*s.t>41)break;
    if(!rows.seen&&Math.abs(s.t)<2.5){await shot('crest'+dir);rows.seen=true}
    await p.waitForTimeout(102);
   }
   await p.keyboard.up('w');
   const peak=Math.max(...rows.map(s=>s.h));
   assert(dir*rows.at(-1).t>41&&peak>9.44&&peak<9.55);
   assert(rows.every(s=>s.kind===5&&!s.water&&!s.failed&&!s.air&&Math.abs(s.c)<2.25));
  }
  assert(await go(0,0,.4864085));
  await p.waitForTimeout(480);
  await p.keyboard.down('w');
  await p.waitForTimeout(2000);
  await p.keyboard.up('w');
  const edge=await state();
  await shot('river');
  assert(!edge.water&&edge.h>9.4&&Math.abs(edge.c)>2.8&&Math.abs(edge.c)<4.34);
  assert.deepEqual(errors,[]);
  console.log('PASS both directions on the deck and along the rail',edge);
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{await b.close()}
})();
