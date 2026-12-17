// Cover the non-gameplay screens and reallocate the 3D viewport mid-drive.
const {chromium}=require('playwright-core'),fs=require('node:fs'),assert=require('node:assert/strict');
const options=require('./probe.cjs');
const base=process.env.URL||'http://127.0.0.1:8176/',dir='qa/'+(process.env.L||'screens');
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const browser=await chromium.launch(options);
 const ctx=await browser.newContext({viewport:{width:1280,height:720},deviceScaleFactor:1});
 await ctx.addInitScript(()=>Object.defineProperty(navigator,'getGamepads',{value:()=>[]}));
 const p=await ctx.newPage();p.setDefaultTimeout(16000);
 const issues=[];
 const note=t=>{issues.push(t);if(issues.length<=4)console.log('ISSUE',t)};
 p.on('pageerror',err=>note(err.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))note(e.text().slice(0,180))});
 p.on('response',r=>{if(r.status()>=400&&!r.url().includes('favicon'))note('HTTP '+r.status()+' '+r.url())});
 const ms=t=>p.waitForTimeout(t),size=(width,height)=>p.setViewportSize({width,height});
 const shot=async(name,t=220)=>{await ms(t);await p.evaluate(async()=>{await document.fonts.ready;await Promise.all(Array.from(document.images).filter(i=>i.offsetWidth).map(i=>i.decode()))});await p.screenshot({path:dir+'/'+name+'.png'})};
 const click=id=>p.locator('#'+id).click(),change=(id,value)=>p.selectOption('#'+id,value);
 const play=async(mode,q,w,h)=>{
  await size(w,h);await p.goto(base+'?park=joshua-tree');
  await click('options');await change('Graphics',q);await click('dismiss');
  if(mode==='studio')await click('driver');
  await p.locator('[data-play="'+mode+'"]').first().click();
  await shot(q+'-'+mode+'-load',150);
  await p.waitForFunction(()=>window.ready&&window.live,null,{timeout:160000});
  const [kind,width,height]=await p.evaluate(()=>[window.live[0],canvas.width,canvas.height]);
  console.log(q,mode,kind,width,height);
  assert.equal(kind,mode);
  assert.equal(width,q==='lite'?960:q==='high'?Math.min(Math.max(1920,w),2560):Math.max(1280,Math.min(w,1920)));
  assert.equal(height,width*9/16);
  await shot(q+'-'+mode);
 };
 try{
  await p.goto(base+'?park=joshua-tree');await shot('welcome');
  await click('options');await shot('settings');
  await change('Items','off');await change('Rivals','2');await change('Time','1');await change('Weather','1');await change('Touch','yes');
  await shot('settings-edited');
  await change('Items','on');await change('Touch','auto');
  await click('about');await shot('about');await click('dismiss');await click('help');await shot('controls');await click('dismiss');
  await click('more');await shot('races');await click('dismiss');
  await click('driver');await shot('drivers');await click('dismiss');
  for(let i=0;i<12;i++){
   await click('driver');await p.locator('[data-driver="'+i+'"]').click();
   const name=await p.innerText('#who');
   console.log('PICK',i,name);
   await shot('pick-'+i);
  }
  for(const id of ['joshua-tree','olympic','yosemite','bryce-canyon','redwood','yellowstone','great-smoky-mountains','rocky-mountain','mount-rainier','acadia','white-sands','lassen-volcanic','sunset-crater-volcano']){
   await p.goto(base+'?park='+id);
   assert.equal(await p.evaluate(()=>slug(tag)),id);
   await shot('park-'+id);
  }
  for(const [w,h] of [[390,844],[844,390],[360,760],[1024,768],[1920,1080]]){
   await size(w,h);await p.goto(base+'?park=joshua-tree');
   await shot('screen-'+w);await click('driver');await shot('crew-'+w);await click('dismiss');
   await click('options');await shot('settings-'+w);await click('dismiss');
  }
  await play('drive','auto',1280,720);
  for(const [w,h] of [[1920,1080],[920,580],[1600,900]]){
   await size(w,h);await ms(650);
   const target=await p.evaluate(()=>[canvas.width,canvas.height]);
   console.log('RESIZE',w,target);
   assert.equal(target[0],Math.max(1280,w));
   await shot('resize-'+w);
  }
  await click('pause');await shot('drive-menu');await click('perspective');await shot('driver-view',950);
  await click('pause');await click('center');await shot('center',720);
  await play('race','lite',1280,720);await click('pause');await shot('race-menu');
  await play('drive','lite',1280,720);
  await play('studio','high',2560,1440);await p.keyboard.press('h');await p.keyboard.press('2');await shot('max-face',630);
  await play('race','high',1920,1080);await p.keyboard.press('Tab');await shot('high-motion',6700);
  console.log('DONE',issues.length);
 }catch(e){console.log('FAIL',e.message.slice(0,390));await shot('error').catch(()=>{});process.exitCode=1}
 finally{fs.writeFileSync(dir+'/issues.json',JSON.stringify(issues));if(issues.length)process.exitCode=1;await browser.close()}
})();
