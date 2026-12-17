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
 await client.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[point]});
 await p.waitForTimeout(2700);
 await client.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});await p.waitForTimeout(600);
 console.log('TOUCH',pos,await state(),errors.slice(-3));await screenshot('steered');assert.ok(Math.abs((await state())[2]-pos[2])>.5);
 await p.touchscreen.tap(550,26);await p.waitForTimeout(700);console.log('MAP',await state());
 if((await state())[0]!=='map')await p.keyboard.press('m');
 await p.waitForTimeout(680);await screenshot('map');await p.keyboard.press('m');await p.waitForTimeout(640);
 await click('pause');await screenshot('menu');await click('return');await p.waitForSelector('#desk:visible');
 await launch('YOSE','race');await p.waitForTimeout(1700);console.log('touch-race',await state());
}else if(process.argv[2]==='offline'){
 await p.goto(base);
 await click('options');await click('savePark');await p.waitForFunction(()=>/saved|couldn|requires/.test(document.querySelector('#cacheMsg').textContent),null,{timeout:190000});
 console.log('SAVE',await p.locator('#cacheMsg').textContent(),errors);assert.match(await p.locator('#cacheMsg').textContent(),/is saved/);await click('dismiss');
 await ctx.setOffline(true);await launch('JOTR','drive');await p.keyboard.press('v');await p.waitForTimeout(750);assert.equal((await state())[0],'walk');assert.equal(downloads,0);
 await p.keyboard.press('Tab');await p.waitForTimeout(850);assert.equal((await state())[0],'air');await screenshot('air');
 await p.keyboard.press('Tab');await p.keyboard.press('m');await p.waitForTimeout(740);assert.equal((await state())[0],'map');await screenshot('map');
 await p.keyboard.press('m');await p.keyboard.press('Escape');await p.waitForSelector('#desk:visible');console.log('EXITED');
 await launch('JOTR','race');assert.equal(downloads,0);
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
