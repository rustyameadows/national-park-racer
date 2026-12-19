// Hold the close mesh in transit. Tires and chase camera must still clear
// the arch, and the full model must be in the same place on the way back.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L:label='twin'}=process.env;
const dir='qa/'+label;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=s=>p.screenshot({path:dir+'/'+s+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.text().includes('ERROR:')||e.type()==='error')errors.push(e.text().slice(0,200))});
 let grant;
 const gate=new Promise(r=>grant=r);
 try{
  const kit=await (await p.request.get(base+'gpu/JOTR-kit.json')).json();
  const paths=Object.values(kit.focus.files).flatMap(a=>a.chunks.map(c=>new URL('gpu/'+c[0],base).href));
  let requests=0;
  for(const url of paths)await p.route(url,async r=>{requests++;await gate;r.continue().catch(()=>{})});
  await p.goto(base+'?park=joshua-tree&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:70000});
  await require('./renderer.cjs')(p);
  const go=(x,z,h)=>p.evaluate(([x,z,h])=>parkScene.roam.travel(x,z,h),[x,z,h]);
  const status=()=>p.evaluate(()=>{
   const s=parkScene,r=s.roam,{x,z,failed,plants}=r.summary();
   return {x,z,failed,detail:plants.focal,loads:plants.loads,fps:s.stats().fps};
  });
  assert.equal(requests,0);
  for(const dir of [1,-1]){
   const which=dir===1?'approach':'return';
   assert(await go(14431-6*dir,3036.87-.41*dir,dir*Math.PI*.5+.069));
   await p.waitForTimeout(620);
   const first=await status();
   assert.equal(first.detail,dir<0);
   assert(requests>0);
   await shot(which);
   await p.keyboard.down('w');
   const cross=x=>p.waitForFunction(([dir,x])=>dir*(parkScene.roam.at.x-x)>.01,[dir,x],{timeout:6500});
   await cross(14431-.74*dir);
   await shot(which+'-under');
   await cross(14431+4.81*dir);
   await p.keyboard.up('w');
   const last=await status();
   assert.equal(last.failed,0);
   assert(Math.abs(last.z-3036.87)<1.68);
   console.log(which,JSON.stringify({first,last}));
   if(dir===1){
    grant();
    await p.waitForFunction(()=>!!parkScene.roam.stands.close,null,{timeout:15000});
   }
  }
  assert(await go(14620.81,2824.64,.404));
  await p.waitForTimeout(820);await shot('heart');
  const end=await status();
  assert(end.detail&&end.loads===1);
  assert.deepEqual(errors,[]);
  console.log('PASS both ways under Arch Rock and on to Heart Rock',end);
 }catch(e){console.error(e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{grant();await b.close()}
})();
