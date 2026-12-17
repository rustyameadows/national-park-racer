const {chromium}=require('playwright-core'),assert=require('node:assert/strict'),opts=require('./probe.cjs');
require('node:fs').mkdirSync('qa',{recursive:true});
const prefix=process.env.L||process.env.SUITE||'local',base=process.env.URL||'http://localhost:8176/';
(async()=>{
const b=await chromium.launch(opts);
const mobile=process.argv[2]==='touch';
const ctx=await b.newContext({viewport:mobile?{width:844,height:390}:{width:1136,height:639},isMobile:mobile,hasTouch:mobile,deviceScaleFactor:1});
await ctx.addInitScript(()=>Object.defineProperty(navigator,'getGamepads',{value:()=>[]}));
const p=await ctx.newPage();p.setDefaultTimeout(25000);
let errors=[],zones=0,downloads=0;
p.on('console',e=>{if(['error','warning'].includes(e.type())&&!e.text().includes("preloaded")&&!e.text().includes("Canvas2D")&&errors.length<25)errors.push(e.text().slice(0,220))});
p.on('pageerror',e=>errors.push(e.message.slice(0,180)));p.on('response',r=>{if(r.url().includes('/data/'))downloads++;if(/z\d+-/.test(r.url()))zones++;if(!r.ok()&&r.status()!==304)console.log('HTTP',r.status(),r.url().slice(0,126))});
const click=async id=>await p.locator('#'+id).click();
const screenshot=async name=>await p.screenshot({path:'qa/'+prefix+'-'+name+'.jpg',quality:80});
const state=async()=>p.evaluate(()=>window.live);
async function launch(tag,kind,op,nav=true){
  zones=0;downloads=0;errors=[];
  if(nav)await p.goto(base+'?park='+tag);
  if(op)await op();
  const start=Date.now();await p.locator('[data-play="'+kind+'"]').click();
  await p.waitForFunction(()=>window.ready&&window.live,null,{timeout:155000});
  const d=Date.now()-start;await p.waitForTimeout(1450);
  console.log('RUN',tag,kind,d,'ms',await state(),'files',downloads,'zones',zones,'errors',errors.slice(0,5));
  assert.equal((await state())[0],kind==='guided'?'tour':kind);
  if(errors.length>0)process.exitCode=1;
  await screenshot(tag+kind);
}
try{
if(mobile){
 await launch('JOTR','drive',async()=>{
  await click('driver');await p.locator('[data-driver="10"]').click();assert.equal(await p.locator('#who').innerText(),'Scout');
 });
 const pos=await state(),r=await p.locator('[data-key=W]').boundingBox();
 const client=await ctx.newCDPSession(p);
 const point={x:r.x+r.width/2,y:r.y+r.height/2,id:0};
 // Measure the scene, excluding the status bars and touch controls.
 const view=async name=>p.evaluate(async data=>{
  const pic=new Image();pic.src='data:image/png;base64,'+data;await pic.decode();
  const c=document.createElement('canvas').getContext('2d');
  c.drawImage(pic,175,89,494,212,0,0,64,30);
  return Array.from(c.getImageData(0,0,64,30).data);
 },(await p.screenshot({path:'qa/'+prefix+'-'+name+'.png'})).toString('base64'));
 const delta=(a,b)=>a.reduce((n,v,i)=>n+Math.abs(v-b[i]),0)/a.length;
 const touch=(type,...touchPoints)=>client.send('Input.dispatchTouchEvent',{type,touchPoints});
 const drag=async(held=[])=>{
  const finger={x:312,y:172,id:1};
  await touch('touchStart',...held,finger);
  for(let i=1;i<=12;i++)await touch('touchMove',...held,{...finger,x:finger.x+i*15,y:finger.y+i});
  await touch('touchEnd');
 };
 const rear=await view('rear');
 const rearButton=await p.locator('[data-key=X]').boundingBox();
 await touch('touchStart',{x:rearButton.x+rearButton.width/2,y:rearButton.y+rearButton.height/2,id:0});
 await p.waitForTimeout(450);
 assert.ok(delta(rear,await view('rear-glance'))>6,'Touch look back did not change the view');
 await touch('touchEnd');await p.waitForTimeout(800);
 assert.ok(delta(rear,await view('release'))<4,'Touch look back stuck on release');
 await drag();await p.waitForTimeout(570);
 const orbit=await view('orbit');await p.waitForTimeout(870);
 const hold=await view('hold');
 console.log('PAN',delta(rear,orbit),'DRIFT',delta(orbit,hold));
 assert.ok(delta(rear,orbit)>6&&delta(orbit,hold)<4,'Touch pan must change the camera and hold');
 assert.equal((await state())[2],pos[2],'Dragging moved the parked driver');
 await p.locator('#pause').tap();await p.locator('#center').tap();await p.waitForTimeout(1200);
 assert.ok(delta(rear,await view('center'))<4,'Touch recenter did not restore the view');
 await touch('touchStart',point);
 await p.waitForTimeout(1450);
 await drag([point]);await p.waitForTimeout(600);
 console.log('TOUCH',pos,await state(),errors.slice(-3));await screenshot('steered');assert.ok(Math.abs((await state())[2]-pos[2])>.5);
 await p.touchscreen.tap(550,26);await p.waitForTimeout(700);console.log('MAP',await state());
 assert.equal((await state())[0],'map','The map must open using touch alone');
 await p.waitForTimeout(680);await screenshot('map');await p.touchscreen.tap(701,36);await p.waitForTimeout(810);assert.equal((await state())[0],'drive','Back from map by touch');
 await click('pause');await screenshot('menu');await click('return');await p.waitForSelector('#desk:visible');
 await launch('YOSE','race');await p.waitForTimeout(1700);console.log('touch-race',await state());
 await p.touchscreen.tap(711,345);await p.waitForTimeout(740);
 assert.equal((await state())[0],'map','Race minimap should respond to touch');await screenshot('race-map');
 await p.touchscreen.tap(406,207);await p.waitForTimeout(740);
 assert.equal((await state())[0],'race','Tap to return to the race');
}else if(process.argv[2]==='offline'){
 const saved=process.argv[3]||'JOTR';
 assert.ok(['JOTR','OLYM','YOSE'].includes(saved),'Choose JOTR, OLYM or YOSE');
 await p.goto(base+'?park='+saved);
 assert.equal(await p.evaluate(()=>tag),saved);
 await click('options');await click('savePark');await p.waitForFunction(()=>/saved|couldn|requires/.test(document.querySelector('#cacheMsg').textContent),null,{timeout:190000});
 console.log('SAVE',await p.locator('#cacheMsg').textContent(),errors);assert.match(await p.locator('#cacheMsg').textContent(),/is saved/);await click('dismiss');
 const attempts=[];
 p.on('request',r=>{if(new URL(r.url()).pathname.startsWith('/data/'))attempts.push(r.url())});
 await ctx.setOffline(true);await launch(saved,'drive');await p.keyboard.press('v');await p.waitForTimeout(750);assert.equal((await state())[0],'walk');assert.equal(downloads,0);
 await p.keyboard.press('Tab');await p.waitForTimeout(850);assert.equal((await state())[0],'air');await screenshot('air');
 await p.keyboard.press('Tab');await p.keyboard.press('m');await p.waitForTimeout(740);assert.equal((await state())[0],'map');await screenshot('map');
 await p.keyboard.press('m');await p.keyboard.press('Escape');await p.locator('#return').click();await p.waitForSelector('#desk:visible');console.log('EXITED');
 await launch(saved,'guided');assert.equal(downloads,0);
 await launch(saved,'race');assert.equal(downloads,0);
 await launch(saved,'studio',()=>click('driver'));assert.equal(downloads,0);
 assert.deepEqual(attempts,[],'External game file requested while offline');
}else{
 const items=process.argv.slice(2);
 if(!items.length)items.push('JOTR/drive','OLYM/guided','YOSE');
 for(const item of items){
  const [tag,kind='race']=item.split('/');
  await launch(tag,kind);
 }
}
} catch(e){console.log('FAILED',e.message,errors.slice(-4));await screenshot('failure').catch(()=>{});process.exitCode=1}
finally{await b.close()}
})().catch(e=>{console.log(e);process.exitCode=1})
