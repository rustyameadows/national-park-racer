// Real-time drive long enough to cross the old 640-point window. Exercise
// the minimap, main index, pan, fit, keyboard toggle and large layout without
// altering game time, location, direction, data or drawing functions.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',TAG:park='JOTR',L:label='paper-drive'}=process.env;
const path='qa/'+label;
fs.mkdirSync(path,{recursive:true});
const drive=process.argv[2]||'skull-rock';
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 const p=await browser.newPage({viewport:{width:1440,height:900}});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,145))});
 const wait=ms=>p.waitForTimeout(ms);
 const shot=name=>p.screenshot({path:path+'/'+name+'.png'});
 const key=k=>p.keyboard.press(k);
 const sheet=p.locator('#sheet[open][data-page=atlas]');
 const state=()=>p.evaluate(()=>{
  const {journey:j,at,failed}=parkScene.roam;
  // The first active leg may follow a hidden boot position in the home park.
  const f=j.pieces.find(q=>q.n>3);
  return {x:at.x,z:at.z,tour:at.tour,count:j.count,metres:j.metres,legs:j.legs,
    failed,first:f?[f.xy[0],f.xy[1]]:null};
 });
 try{
  await p.goto(base+'?park='+park+'&place='+drive+'&renderer=gpu');
  await p.locator('#guide').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive'&&parkScene.roam.at.tour>=0,null,{timeout:97000});
  await require('./renderer.cjs')(p);
  const born=Date.now();
  let first,next=0;
  for(;;){
   const s=await state();
   assert.deepEqual(errors,[]);assert(!s.failed);
   if(s.first)first??=s.first;
   if(s.metres>=next){
    console.log('metres',s.metres.toFixed(1),'points',s.count,'legs',s.legs,'tour',s.tour);
    next+=225;
   }
   if(s.metres>2140||s.tour<0)break;
   assert(Date.now()-born<650000,'tour not progressing');
   await wait(1350);
  }
  const s=await state();
  console.log('At map',s);
  assert(s.count>800&&s.metres>1800);
  assert.deepEqual(s.first,first);
  await shot('inset');
  await key('m');await sheet.waitFor();await wait(760);await shot('here');
  const frozen=await state();
  await key('-');await wait(580);await shot('plotted');
  await key('Home');await wait(240);await shot('entire');
  await key('r');await wait(470);await shot('driver');
  for(const [width,height] of [[1024,600],[844,390],[390,844],[320,568],[1440,900]]){
   await p.setViewportSize({width,height});await wait(320);await shot('width-'+width);
   const measure=await p.evaluate(()=>{
    const panel=document.querySelector('#sheet');
    const blocks=['.chart','.atRows','.atAction','.atFoot','#dismiss'];
    return blocks.map(k=>{
     const el=panel.querySelector(k),r=el.getBoundingClientRect();
     return [k,r.width|0,r.height|0,r.right-window.innerWidth,r.bottom-window.innerHeight,el.scrollWidth-el.clientWidth];
    });
   });
   console.log('layout',width,measure);
   assert(measure.every(m=>m[1]>0&&m[2]>0&&m[3]<1&&m[4]<1&&m[5]<2),'layout overflow');
  }
  assert.deepEqual(await state(),frozen,'map input moved kart');
  await key('m');await sheet.waitFor({state:'hidden'});await wait(1460);
  assert((await state()).metres>s.metres,'guide did not resume');
  assert.deepEqual(errors,[]);
  console.log('PASS',drive,'retained first metres, map paused, layouts and resume');
 }catch(e){
  console.error(e,errors);process.exitCode=1;await shot('failure').catch(()=>{});
 }finally{await browser.close()}
})();
