// The original starter ground, an authored inset, the streaming boundary,
// and an out-of-district destination must coexist within one Explore session.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='intersection',QUALITY='auto'}=process.env;
const path='qa/'+label;
fs.mkdirSync(path,{recursive:true});
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{
  const page=await browser.newPage({viewport:{width:1366,height:768}});
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,200))});
  await page.addInitScript(q=>{
   localStorage.setItem('pb.quality',q);
   localStorage.setItem('pb.mute','1');
   Object.defineProperty(navigator,'getGamepads',{value:()=>[]});
  },QUALITY);
  await page.goto(base+'?park=JOTR&renderer=gpu');
  await page.locator('#launch').click();
  await page.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:75000});
  await require('./renderer.cjs')(page);
  const shot=s=>page.screenshot({path:path+'/'+s+'.png'});
  const read=()=>page.evaluate(()=>{
   const scene=window.parkScene,r=scene.roam,{x,z}=r.at;
   return {x,z,ready:r.intersection,outer:r.active,patch:[r.patch?.x,r.patch?.z],failed:r.failed,
     resident:r.memo.size,budget:r.limit,frames:scene.frames,fps:scene.stats().fps,
     height:r.intersection?r.obstacle(764.6,-44.42)+r.datum:null};
  });
  async function visit(x,z,heading,title,inside,outer=false){
   const ok=await page.evaluate(v=>window.parkScene.roam.travel(...v),[x,z,heading]);
   assert(ok,'Could not land at '+title);
   await page.waitForTimeout(473);
   const q=await read();
   console.log(title,JSON.stringify(q));
   await shot(title);
   assert(Math.hypot(q.x-x,q.z-z)<2,'Arrival displaced at '+title);
   assert.equal(q.ready,inside,'Wrong ground at '+title);
   assert.equal(q.outer,outer,'Wrong district at '+title);
   if(inside)assert(Math.abs(q.height-1320.6)<.45,'No granite at the summit');
   assert(!q.failed&&q.resident<=q.budget);
   return q;
  }
  const a=await visit(696,-107.4,1.531,'approach',true);
  await page.keyboard.down('w');
  await page.waitForFunction(x=>window.parkScene.roam.at.x>x+33,a.x,{timeout:8000});
  await shot('into-loop');
  await page.keyboard.up('w');
  const b=await read();
  assert(b.ready&&b.frames>a.frames);
  await visit(803,-125,-2.737,'lot',true);
  await visit(774.8,-136,.541,'vault',true);
  await visit(824,-110,-2.569,'loop',true);
  const c=await visit(774,-87,-2.817,'foot',true);
  // Aim into the exposed face with uninterrupted drive input.
  await page.keyboard.down('w');await page.waitForTimeout(4370);await shot('toe');
  await page.keyboard.up('w');
  const d=await read();
  console.log('toe',JSON.stringify(d));
  const roll=Math.hypot(c.x-d.x,c.z-d.z);
  assert(d.ready&&roll>5&&roll<40,'Drove through rock or failed to approach');
  await visit(10323.76,1783.71,2.157,'away',false,true);
  await visit(668,-7.6,1.21,'boulevard',true);
  await visit(12388.62,-7173.58,3.133,'entrance',false,true);
  await visit(833,-115,-2.214,'return',true);
  assert.deepEqual(errors,[]);
  console.log('PASS Intersection Rock. Local approach, surface contact, Skull Rock and entrance re-entry.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
