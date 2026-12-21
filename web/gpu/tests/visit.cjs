// Run against the packaged game. Drive the public interface. The checks
// read the same positions the renderer gets, without replacing the physics.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {chromium}=require('playwright-core');
const {simulate}=require('../../inputs.cjs');
const {URL:base='http://127.0.0.1:8216/',TAG:park='JOTR',L:label='visit-'+park}=process.env;
const path='qa/'+label;
fs.mkdirSync(path,{recursive:true});
const districts={AMBO:'North Rim',KELS:'High Crest',ARTD:'Artists Palette',VOGS:'Moki Dugway'};
const regional=park in districts;
const defaults={...districts,JOTR:'Skull Rock',OLYM:'Hurricane Ridge',YOSE:'Tenaya Lake'};
const counts={AMBO:12,KELS:11,ARTD:10,VOGS:10,JOTR:25,OLYM:12,YOSE:15};
const [kind='keyboard']=process.argv.slice(2);
const pad=kind==='pad',touch=kind==='touch',gl=kind==='fallback';
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 const ctx=await browser.newContext({viewport:touch?{width:844,height:390}:{width:1280,height:720},hasTouch:touch,acceptDownloads:true});
 if(pad)await ctx.addInitScript(simulate,{id:'Nintendo Switch Pro Controller'});
 if(gl)await ctx.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}));
 const p=await ctx.newPage();
 const errors=[],bytes=new Map();
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,172))});
 p.on('response',r=>{
  if(!r.ok()&&r.status()!==304)errors.push(r.status()+' '+r.url().slice(-92));
  if(r.url().includes('/gpu/pages/'))bytes.set(r.url(),Number(r.headers()['content-length']||0));
 });
 p.setDefaultTimeout(14000);
 const wait=t=>p.waitForTimeout(t);
 const shot=name=>p.screenshot({path:path+'/'+name+'.png'});
 const key=k=>p.keyboard.press(k);
 const control=(a=[],b={})=>p.evaluate(([axes,buttons])=>window.pad(axes,buttons),[a,b]);
 const press=async i=>{await control([],{[i]:1});await wait(140);await control();await wait(195)};
 const sheet=p.locator('#sheet[open][data-page=atlas]');
 const close=()=>p.locator('#sheet').waitFor({state:'hidden',timeout:35000});
 const stop=()=>p.locator('.atDesc strong').innerText();
 async function atlas(){
  if(pad)await press(8);
  else if(touch){await p.locator('#pause').tap();await p.locator('#allPlaces').tap()}
  else await key('m');
  await sheet.waitFor();await wait(320);
 }
 try{
  await p.goto(base+(process.env.DEFAULT_PARK?'':'?park='+park+(gl?'&place=skull-rock':'')));
  if(gl&&!process.env.DEFAULT_PARK){
   await p.locator('#startNotice:visible').waitFor();
   assert.match(await p.locator('#startNotice').innerText(),/needs WebGPU/);
   assert.ok(!await p.locator('#startHere').isVisible());
  }
  await shot('menu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:100000});
  await wait(590);
  await shot('entrance');
  if(gl){
   assert.ok(!await p.evaluate(()=>!!window.parkScene));
   assert.equal(bytes.size,0);
   await key('m');
   await p.waitForFunction(()=>window.live[0]==='map');
   await shot('local');
   await key('m');
   await p.waitForFunction(()=>window.live[0]==='drive');
   await p.keyboard.down('w');await wait(1620);await p.keyboard.up('w');
   assert.deepEqual(errors,[]);
   console.log('PASS',park,'compatibility renderer, trail guide, drive');
   return;
  }
  await require('./renderer.cjs')(p);
  assert.equal(await p.evaluate(()=>window.parkScene.o.code),park);
  const before=bytes.size;
  console.log('Start',park,kind,before,'GPU pages',Math.round([...bytes.values()].reduce((n,c)=>n+c,0)/1e6)+' MB');
  await atlas();
  assert.equal(await p.locator('.atRows button').count(),counts[park]);
  assert.equal(await stop(),defaults[park]);
  if(['AMBO','KELS','ARTD'].includes(park)){
   const label=await p.locator('.atDesc').innerText();
   const elev=await p.evaluate(()=>{
    const r=parkScene.roam;
    return Math.round(r.elevation(r.at.x,r.at.z)+r.datum);
   });
   assert.ok(label.includes('Elev. '+elev+' m'),label+' differs from '+elev+' m');
  }
  await shot('atlas');
  if(pad){
   assert.ok(await p.locator('.atFoot .padGlyph').count()>3);
   await press(13);assert.notEqual(await stop(),defaults[park]);
   await press(5);await press(5);
   await control([0,0,.65,.4]);await wait(310);
   await shot('cursor');await control();await wait(270);
   await press(11);await press(8);await close();
   if(!regional){await atlas();await press(9);await close()}
  }else if(touch){
   await p.locator('[data-tool=in]').tap();
   await p.locator('[data-tool=fit]').tap();
   if(regional)await p.locator('[data-tool=you]').tap();
   else await p.locator('[data-tool=local]').tap();
  }else{
   await key('ArrowDown');assert.notEqual(await stop(),defaults[park]);
   await key('ArrowUp');assert.equal(await stop(),defaults[park]);
   await key('=');await key('=');await wait(350);await shot('zoom');
   if(regional)await key('r');else await key('t');
  }
  if(regional){
   if(pad)await atlas();
   assert.ok(await p.locator('[data-tool=local]').isHidden());
  }else{
   await p.waitForFunction(()=>window.live?.[0]==='map');await shot('local');
   if(pad)await press(0);else await key('m');
   await p.waitForFunction(()=>window.live?.[0]==='drive');
   await atlas();
  }
  if(pad)await press(3);
  else if(touch)await p.locator('[data-tool=pin]').tap();
  else await key('p');
  await close();await wait(360);
  assert.ok(await p.evaluate(()=>window.parkScene.roam.destination));
  await atlas();
  // The California landing cards lead to viewpoints. The first drivable
  // tour starts on the highway, one row down.
  if(['AMBO','KELS','ARTD'].includes(park)){
   const second=p.locator('.atRows button').nth(1);
   if(touch)await second.tap();else await second.click();
   await wait(210);
  }
  if(pad)await press(2);
  else if(touch)await p.locator('[data-tool=tour]').tap();
  else await key('g');
  await close();
  await p.waitForFunction(()=>parkScene.stats().region?.tour>6,null,{timeout:21000});
  await shot('drive');
  if(pad)await control([],{1:1});
  else if(touch){
   const button=p.locator('#pedals [data-key=W]');
   const b=await button.boundingBox();
   assert.ok(b&&await button.evaluate(e=>{
    const r=e.getBoundingClientRect();return e.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2));
   }),'Touch Go must be above the game surface');
   const cdp=await ctx.newCDPSession(p);
   await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:b.x+b.width/2,y:b.y+b.height/2}]});
   await wait(670);
   await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  }else await p.keyboard.down('w');
  await p.waitForFunction(()=>parkScene.stats().region?.tour<0);
  await wait(750);
  if(pad)await control();else if(!touch)await p.keyboard.up('w');
  await shot('takeover');
  const toggleGuide=async()=>{
   if(pad)return press(13);
   if(!touch)return key('g');
   // Hit the native HUD control through the touch layer on a wide phone.
   const frame=await p.locator('#canvas').boundingBox();
   await p.touchscreen.tap(frame.x+1196*frame.width/1280,frame.y+665*frame.height/720);
  };
  assert.equal(await p.evaluate(()=>{
   const r=parkScene.roam;
   return r.guideAction(r.at.x,r.at.z);
  }),'Guide');
  await toggleGuide();
  await p.waitForFunction(()=>parkScene.roam.at.tour>=0);
  await wait(650);
  await shot('resumed');
  await toggleGuide();
  await p.waitForFunction(()=>parkScene.roam.at.tour<0);
  if(!touch){
   const download=p.waitForEvent('download');
   await key('o');
   const file=await download;
   const image=path+'/postcard.png';
   await file.saveAs(image);
   const png=fs.readFileSync(image);
   assert.equal(png.readUInt32BE(0),0x89504e47);
   assert.ok(png.readUInt32BE(16)>=960&&png.readUInt32BE(20)>=540&&png.length>40000);
   await wait(920);
  }
  await atlas();
  const target=await p.evaluate(touch=>{
   const r=parkScene.roam,current=Array.from(document.querySelectorAll('.atRows button')).findIndex(b=>b.getAttribute('aria-pressed')==='true');
   const point=r.waypoints[touch?0:(current+1)%r.waypoints.length];
   return [point.x,point.z];
  },touch);
  if(pad){await press(13);await press(1)}
  else if(touch){await p.locator('.atRows button').nth(0).tap();await p.locator('[data-tool=start]').tap()}
  else{await key('ArrowDown');await key('Enter')}
  await close();await wait(1220);
  await shot('second');
  const result=await p.evaluate(()=>{
   const s=parkScene.stats(),q=s.region;
   return [s.renderer,s.frames,q.loaded,q.retired,q.changes,q.failed,q.error,parkScene.failed,q.x,q.z,q.tour];
  });
  console.log('End',result,'GPU pages',bytes.size);
  assert.equal(result[0],'WebGPU');
  // Returning to an already resident trail can reuse its geometry.
  assert.ok(result[1]>45&&result[4]>=1&&bytes.size>before);
  assert.ok(Math.hypot(result[8]-target[0],result[9]-target[1])<3,'Missed the selected landing');
  assert.ok(!result[5]&&!result[6]&&!result[7]&&result[10]<0);
  assert.deepEqual(errors,[]);
  console.log('PASS',park,kind,'map, pin, drive, takeover and travel');
 }catch(e){
  console.error('FAIL',e.stack.slice(0,700),errors.slice(0,5));
  await shot('error').catch(()=>{});
  process.exitCode=1;
 }finally{await browser.close()}
})();
