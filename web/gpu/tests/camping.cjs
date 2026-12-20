// Read the drawn map's hit list. Only the public buttons and canvas
// clicks change the view, car or destination.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L='camping',QUALITY}=process.env;
const dir='qa/'+L,atlas='#sheet[open][data-page=atlas]';
(async()=>{
 fs.mkdirSync(dir,{recursive:true});
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1366,height:768},serviceWorkers:'block'});
 const errors=[];
 p.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+r.url())});
 p.on('pageerror',e=>errors.push(e.message));
 const shot=id=>p.screenshot({path:dir+'/'+id+'.png'});
 const sheet=p.locator(atlas),canvas=p.locator(atlas+' .chart canvas');
 async function visit(){
  await p.keyboard.press('m');await sheet.waitFor();await p.waitForTimeout(340);
 }
 try{
  p.setDefaultTimeout(18000);
  await p.addInitScript(q=>{if(q)localStorage.setItem('pb.quality',q);localStorage.setItem('pb.mute','1')},QUALITY);
  await require('./keyboard.cjs')(p);
  await p.goto(base+'?park=JOTR&renderer=gpu&place=white-tank');
  await p.locator('#startHere').click();
  const cards=p.locator('.departure:has(.tentGlyph)');
  assert.equal(await cards.count(),10);
  await p.waitForFunction(()=>[...document.querySelectorAll('.departure img')].every(i=>i.complete&&i.naturalWidth>0));
  await cards.last().scrollIntoViewIfNeeded();
  await p.waitForTimeout(510);await shot('cards');
  await p.locator('.departure[data-place="22"]').click();
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:100000});
  await require('./renderer.cjs')(p);
  await p.waitForTimeout(440);await visit();
  assert.equal(await p.locator('.atRows .atCamp').count(),10);
  assert.equal(await p.locator('.atRows .atGate').count(),3);
  assert.equal(await p.locator('.atDesc strong').innerText(),'White Tank');
  assert.equal(await p.evaluate(()=>fieldAtlas.numbers.length),0);
  await shot('nearby');
  for(let i=0;i<4;i++)await p.locator('[data-tool=in]').click();
  for(const [i,camp,fave] of [[22,'white','6'],[21,'belle','5'],[17,'hidden','9'],[18,'ryan','1'],
   [19,'sheep','G2'],[20,'jumbo','118'],[23,'cotton','G2'],[3,'indian','G2'],[5,'black','53']]){
   await p.locator('.atRows button').nth(i).click();
   await p.waitForTimeout(300);
   assert.equal(await sheet.evaluate(d=>d.scrollHeight-d.clientHeight),0,'offscreen map controls');
   await shot(camp);
   const list=await p.evaluate(()=>fieldAtlas.numbers.map(({site,u,v})=>({camp:site.camp,id:site.id,x:u,y:v})));
   const current=list.filter(t=>t.camp===camp);
   assert.ok(current.length,camp+' has no readable numbers');
   const site=current.find(t=>t.id===fave)||current[0];
   await canvas.click({position:{x:site.x,y:site.y}});
   await p.waitForTimeout(175);
   const chosen=await p.evaluate(()=>fieldAtlas.chosen);
   console.log(camp,current.length,site.id,chosen.name);
   assert.equal(chosen.site?.id,site.id,camp+' landed on the wrong approach');
   assert.equal(chosen.site?.camp,camp);
   assert.ok(await p.evaluate(()=>fieldAtlas.numbers.some(n=>n.site===fieldAtlas.chosen.site)),camp+' lost its label');
   if(['white','jumbo','cotton','black'].includes(camp)){
    await shot(camp+'-selected');
    await p.locator('[data-tool=start]').click();
    await sheet.waitFor({state:'hidden',timeout:45000});
    await p.waitForFunction(t=>{const q=parkScene.roam.at;return Math.hypot(q.x-t.x,q.z-t.z)<4},chosen);
    await p.waitForTimeout(444);await shot(camp+'-arrival');
    if(camp==='jumbo'){
     const place=await p.evaluate(()=>{const r=parkScene.roam;return r.nameAt(r.at.x,r.at.z)});
     assert.equal(place,'Jumbo Rocks');
    }
    await visit();
   }
  }
  await p.keyboard.press('Home');await p.waitForTimeout(500);await shot('park');
  assert.equal(await p.evaluate(()=>fieldAtlas.numbers.length),0);
  assert.deepEqual(errors,[]);
  console.log('PASS ten camp starts, nine numbered campgrounds, road arrivals and overview');
 }catch(e){await shot('failed').catch(()=>{});console.error(errors.slice(0,4));throw e}
 finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
