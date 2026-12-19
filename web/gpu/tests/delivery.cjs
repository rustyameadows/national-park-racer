// Exercise the production download/verification/cache path. Chromium applies a
// shared wire budget to an isolated profile without changing the host network.
const fs=require('node:fs'),assert=require('node:assert/strict');
const {chromium}=require('playwright-core');
const {L='delivery',URL:base='http://127.0.0.1:8216/',TAG='JOTR'}=process.env;
const dir='qa/'+L;
const [purpose='race',place='',rate='25',latency='65']=process.argv.slice(2);
const url=new URL(base);
url.searchParams.set('park',TAG);
url.searchParams.set('renderer','gpu');
if(place&&place!=='home')url.searchParams.set('place',place);
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({serviceWorkers:'block',viewport:{width:1280,height:720}});
 const session=await p.context().newCDPSession(p);
 const errors=[],records=[],shots=[];
 p.on('pageerror',e=>errors.push(e.message.slice(0,160)));
 p.on('console',e=>{if(e.type()==='error'||/SCRIPT ERROR/.test(e.text()))errors.push(e.text().slice(0,170))});
 await session.send('Network.enable');
 // Bypass the browser HTTP cache. Keep the game's own verified page store.
 await session.send('Network.setCacheDisabled',{cacheDisabled:true});
 await session.send('Network.emulateNetworkConditions',{offline:false,latency:+latency,downloadThroughput:+rate*125000,uploadThroughput:1250000});
 let t0=0,stage='shell';
 const starts=new Map();
 session.on('Network.requestWillBeSent',m=>starts.set(m.requestId,{path:new URL(m.request.url).pathname,when:Date.now()-t0,stage}));
 session.on('Network.loadingFinished',m=>{
  const item=starts.get(m.requestId);
  if(item)records.push({...item,bytes:m.encodedDataLength,done:Date.now()-t0});
 });
 async function run(label){
  stage='enter-'+label;
  t0=Date.now();
  await p.goto(url.href,{waitUntil:'domcontentloaded',timeout:85000});
  await p.waitForFunction(()=>typeof start==='function');
  await p.evaluate(()=>{localStorage.setItem('pb.mute','1');chooseDriver(0)});
  const enter=Date.now()-t0;
  stage=label;
  await p.evaluate(purpose=>start(purpose),purpose);
  await p.waitForFunction(()=>window.parkScene?.failed||window.ready&&window.live&&parkScene.frames>6,null,{timeout:Math.ceil(210000*(25/+rate))});
  assert.equal(await p.evaluate(()=>!!window.ready),true);
  await require('./renderer.cjs')(p);
  const first=Date.now()-t0;
  const groups={};
  for(const {bytes,path} of records.filter(x=>x.stage===label)){
   const key=path.includes('/data/')?'godot':path.endsWith('.bin')?'gpu':'other';
   groups[key]=(groups[key]||0)+bytes;
  }
  const stats=()=>p.evaluate(()=>parkScene.stats());
  const before=await stats();
  console.log(label,rate+' Mbps',latency+' ms',first-enter+' ms',JSON.stringify(groups));
  stage='moving-'+label;
  await p.keyboard.down('w');
  await p.waitForTimeout(purpose==='race'?8600:2900);
  await p.screenshot({path:dir+'/'+label+'.png'});
  const after=await stats();
  await p.keyboard.up('w');
  shots.push({label,groups,first,enter,before,after});
  fs.writeFileSync(dir+'/delivery.json',JSON.stringify({rate,latency,shots,records},null,1));
  assert.equal(after.renderer,'WebGPU');
  assert(after.frames>before.frames+48);
  const movement=Math.hypot(...after.positions[0].map((x,i)=>x-before.positions[0][i]));
  assert(movement>4,'kart did not move '+movement);
  assert.deepEqual(errors,[]);
 }
 try{
  await run('cold');
  await run('warm');
  const size=x=>(x.groups.gpu||0)+(x.groups.godot||0);
  assert(size(shots[1])<size(shots[0])*.12,'game downloaded the same blocks on the second start');
  console.log('PASS',TAG,purpose,place,'cold start and verified cache');
 }catch(e){
  console.error('FAIL',e,errors.slice(0,5));
  await p.screenshot({path:dir+'/fail.png'}).catch(()=>{});
  process.exitCode=1;
 }finally{await b.close()}
})();
