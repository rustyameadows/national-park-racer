// Travel between the Park Boulevard pullouts, cross real parking bays with
// the throttle, and check both approach and reverse at the foot of Cap Rock.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='boulevard'}=process.env;
const dir='qa/'+label;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('response',r=>{if(r.status()>=400)errors.push([r.url(),r.status()])});
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,235))});
 const state=()=>p.evaluate(()=>{
  const r=parkScene.roam,{x,z,failed,loaded}=r.summary();
  return {x,z,name:r.nameAt(x,z),kind:r.surface(x,z),y:r.elevation(x,z),failed,loaded};
 });
 async function go(x,z,h){
  assert(await p.evaluate(([x,z,h])=>parkScene.roam.travel(x,z,h),[x,z,h]));
  await p.waitForTimeout(720);
  const a=await state();
  assert(Math.hypot(a.x-x,a.z-z)<1,JSON.stringify(a));
  return a;
 }
 try{
  await p.goto(base+'?park=joshua-tree&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:80000});
  await require('./renderer.cjs')(p);
  for(const [name,x,z,h] of [['Cap Rock',733,2842,-.15],['Hall of Horrors',2455,1773,.70],
       ['Ryan Mountain Trailhead',3257,1318,1.63]]){
   const a=await go(x,z,h);
   assert.equal(a.kind,5,name+' start surface');
   assert.equal(a.name,name);
   await p.keyboard.down('w');
   await p.waitForFunction(([x,z])=>{
    const r=parkScene.roam.at;
    return Math.hypot(r.x-x,r.z-z)>9;
   },[x,z],{timeout:5000});
   await p.keyboard.up('w');
   const c=await state();
   console.log('CROSS',name,a,c);
   assert.equal(c.kind,5);
   assert.equal(c.name,name);
   assert(!c.failed&&Math.abs(a.y-c.y)<.7);
   await shot(name.split(' ')[0]);
  }
  await go(773,2794,0);
  await p.keyboard.down('w');
  await p.waitForTimeout(3250);
  const d=await state();
  await p.keyboard.up('w');
  console.log('STOP',d);
  assert(Math.abs(d.x-773)<.21&&Math.abs(d.z-2780.74)<.25);
  await shot('granite');
  await p.keyboard.down('s');
  await p.waitForTimeout(1900);
  await p.keyboard.up('s');
  const e=await state();
  assert(e.z>d.z+3&&!e.failed,JSON.stringify(e));
  await shot('clear');
  assert.deepEqual(errors,[]);
  console.log('PASS Park Boulevard, three turnouts, stone contact and reverse',e);
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{await b.close()}
})();
