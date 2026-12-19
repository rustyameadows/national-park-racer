// Enter the crossing at both sills and leave it under manual throttle.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='garden'}=process.env;
const dir='qa/'+label;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,200))});
 try{
  await p.goto(base+'?park=joshua-tree&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:70000});
  await require('./renderer.cjs')(p);
  const go=(x,z,h)=>p.evaluate(([x,z,h])=>parkScene.roam.travel(x,z,h),[x,z,h]);
  const status=()=>p.evaluate(()=>{
   const r=parkScene.roam,{x,z,garden,failed,pages,limit}=r.summary();
   return {x,z,garden,surface:r.surface(x,z),air:parkScene.stats().air,failed,pages,limit};
  });
  const results=[];
  for(const [tag,x,z,h,wood] of [
   ['from-the-north',22501.5,9723,Math.PI,false],
   ['from-the-south',22495.31,9761.63,.538,false],
   ['exit-north',22501.5,9730,0,true],
   ['exit-south',22498.39,9756.47,.538-Math.PI,true]
  ]){
   assert(await go(x,z,h));
   await p.waitForTimeout(290);
   const start=await status();
   assert(start.garden);
   assert.equal(start.surface===2,wood,tag);
   await p.keyboard.down('w');
   await p.waitForFunction(([x,z])=>{
    const r=parkScene.roam.at;
    return Math.hypot(x-r.x,z-r.z)>5.2;
   },[x,z],{timeout:4900});
   await p.keyboard.up('w');
   const end=await status();
   assert.equal(end.surface===2,!wood,JSON.stringify({tag,start,end}));
   assert.equal(end.air,0);
   assert.equal(end.failed,0);
   assert(end.pages<=end.limit);
   results.push({tag,end});
   await shot(tag);
  }
  const stop=i=>p.evaluate(i=>{
   const r=parkScene.roam,{x,z,heading}=r.waypoints[i];
   return r.travel(x,z,heading);
  },i);
  assert(await stop(3));
  await p.waitForFunction(()=>!parkScene.roam.summary().garden,null,{timeout:15000});
  assert(await stop(4));
  await p.waitForTimeout(440);
  assert((await status()).garden);
  await shot('return');
  assert.deepEqual(errors,[]);
  console.log('PASS boardwalk from both ends, sand, release and return',JSON.stringify(results));
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{await b.close()}
})();
