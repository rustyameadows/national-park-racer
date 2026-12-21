// Drive the shipped game from the public menu with keyboard or two
// synthetic standard controllers. Only the controls are substituted.
// The engine runs on its normal clock. Each camera must stream its own road.
// URL=http://127.0.0.1:8216/ TAG=KELS PAIR=1 node web/gpu/tests/relay.cjs
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',TAG='KELS',QUALITY='high',PAIR='',L='relay',DELAY='12'}=process.env;
const seats=PAIR==='1'?2:1;
const dir='qa/'+L+'/'+TAG+'-'+seats;
// Race._cross uses the front bumper, while the WebGPU packet reports the
// kart origin in game units. Pause only after both noses have crossed.
const nose=1.21;
const tick=ms=>new Promise(resolve=>setTimeout(resolve,ms));
const lengths={AMBO:4323,ARTD:14083,KELS:3249};

async function race(browser){
 assert(lengths[TAG],'Choose a stage');
 const page=await browser.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const errors=[],rows=[];
 fs.mkdirSync(dir,{recursive:true});
 const snap=id=>page.screenshot({path:dir+'/'+id+'.jpg',quality:91});
 const store=()=>fs.writeFileSync(dir+'/samples.json',JSON.stringify({errors,rows}));
 page.on('pageerror',e=>errors.push(e.message));
 page.on('response',r=>{if(r.status()>=400&&!r.url().includes('/favicon'))errors.push([r.status(),r.url()])});
 page.on('console',m=>{if(m.type()==='error'||m.text().includes('ERROR:'))errors.push(m.text().slice(0,240))});
 await page.addInitScript(([quality,seats])=>{
  localStorage.setItem('pb.quality',quality);
  localStorage.setItem('pb.mute','1');
  window.stations=seats===1?[]:[0,1].map(index=>({
   id:'Xbox Wireless Controller',connected:true,index,mapping:'standard',timestamp:1,axes:[0,0,0,0],
   buttons:Array.from({length:17},()=>({touched:false,value:0,pressed:false}))
  }));
  Object.defineProperty(navigator,'getGamepads',{value:()=>stations});
 },[QUALITY,seats]);
 const tap=async (slot,button)=>{
  for(const pressed of [true,false]){
   await page.evaluate(([slot,button,pressed])=>{
    const pad=stations[slot];
    pad.buttons[button]={touched:pressed,pressed,value:+pressed};
    pad.timestamp=performance.now();
   },[slot,button,pressed]);
   await tick(215);
  }
 };
 const state=()=>page.evaluate(()=>{
  const s=window.parkScene;
  const t=s.stats();
  return {clock:t.time,n:s.frame[3],length:s.frame[15],frames:t.frames,fps:t.fps,
   regions:s.assets.regions.map((r,i)=>{
    const a=r.summary(),[x,,z]=t.positions[i],m=r.meta;
    const [u,v]=m.gates.slice(4);
    return {code:m.code,x:a.x,z:a.z,last:Math.hypot(a.x-u,a.z-v),
     diff:Math.hypot(a.x-x/r.scale,a.z-z/r.scale),
     edge:Math.max(Math.abs(a.x-r.patch.x),Math.abs(a.z-r.patch.z)),
     resident:a.pages,limit:a.limit,loaded:a.loaded,retired:a.retired,
     changes:a.changes,restarts:a.restarts,error:a.error,failed:a.failed};
   })
  };
 });
 try{
  await page.goto(base+'?park='+TAG+'&renderer=gpu');
  if(seats===2){
   await page.locator('#duo').click();
   await tick(320);
   await tap(0,0);await tap(1,0);
   await page.locator('#startPair').click({timeout:9000});
  }else await page.locator('#race').click({timeout:9000});
  await page.waitForFunction(()=>window.ready&&window.parkScene?.assets?.world.stage,null,{timeout:51000});
  await require('./renderer.cjs')(page,seats);
  await tick(355);
  await snap('grid');
  if(seats===1)await page.keyboard.press('g');
  else await tap(0,13); // D-pad down, the game's own driving assist
  let second=false,last=-1,maxGap=0,lag=0,lastStep=0,previous=-1000;
  const since=Date.now();
  for(;;){
   await tick(387);
   const q=await state();rows.push(q);
   const parts=q.regions;
   assert.equal(parts.length,seats);
   assert(q.length>lengths[TAG]*1.61&&q.length<lengths[TAG]*1.7);
   for(const a of parts){
    assert.equal(a.code,TAG);
    assert(a.diff<.03&&a.edge<125,'Lost terrain contact');
    assert(!a.error&&!a.failed&&a.restarts===0,'Terrain load or worker failure');
    assert(a.resident<=a.limit+4,'Page cache over budget');
    lag=Math.max(lag,a.edge);
   }
   assert.equal(errors.length,0,JSON.stringify(errors.slice(0,4)));
   assert(Date.now()-since<(lengths[TAG]/9+90)*1000,'Time allowance');
   if(seats===2){
    maxGap=Math.max(maxGap,Math.hypot(parts[0].x-parts[1].x,parts[0].z-parts[1].z));
    if(!second&&q.clock>=+DELAY){second=true;await tap(1,13)}
   }
   const away=parts.at(-1).last;
   if(q.n>previous+1||q.n+nose+.005>=q.length){previous=q.n;lastStep=Date.now()}
   if(rows.length>36&&Date.now()-lastStep>24000)assert.fail('No driving progress');
   if(seats===2&&second&&rows.length>=6&&q.clock>+DELAY+6){
    const earlier=rows[Math.max(0,rows.length-13)].regions[1];
    assert(Math.hypot(parts[1].x-earlier.x,parts[1].z-earlier.z)>2||away<10,'Second driver stopped');
   }
   const portion=Math.floor(q.n/q.length*16);
   if(portion>last||last<0&&rows.length===1){
    if(portion>=0)last=portion;
    console.log('AT',TAG,seats,q.clock.toFixed(1),'s',Math.round(q.n),'/',Math.round(q.length),
     parts.map(a=>a.changes+' updates '+Math.round(a.last)+'m to gate').join(' | '));
    store();
    if(portion>=0)await snap('stage-'+portion);
   }
   if(q.n+nose+.005>=q.length&&parts.every(a=>a.last<5.1)){
    await tick(1440);
    const end=await state();
    if(end.regions.some(a=>a.last>=5.1)||Math.abs(end.clock-q.clock)>.001)continue;
    await snap('finish');
    if(seats===2)assert(maxGap>100,'Split cameras never separated');
    assert(parts.every(a=>a.changes>30&&a.loaded>14));
    // The start area is several kilometres away. Restart must replace
    // both decks without retaining a camera on the old finish patch.
    if(seats===2)await tap(0,0);
    else await page.keyboard.press('Enter');
    await tick(1061);
    const fresh=await state();
    await snap('again');
    assert(fresh.n<80&&fresh.clock<5,'Restart did not reset the stage');
    for(let i=0;i<seats;i++){
     const a=fresh.regions[i],first=rows[0].regions[i];
     assert(Math.hypot(a.x-first.x,a.z-first.z)<32&&a.edge<95&&!a.error);
    }
    const fps=rows.map(q=>q.fps).sort((a,b)=>a-b);
    const result={code:TAG,seats,seconds:+q.clock.toFixed(2),fps:fps[fps.length>>1],
     gap:Math.round(maxGap),lag:Math.round(lag),views:parts.map(a=>[a.loaded,a.changes,a.retired]),restart:true};
    console.log('PASS',JSON.stringify(result));
    fs.writeFileSync(dir+'/result.json',JSON.stringify(result,null,2));
    break;
   }
  }
 }catch(e){
  await snap('failure').catch(()=>{});
  console.error('LAST',rows.at(-1),errors.slice(0,3));
  throw e;
 }finally{store();await page.close()}
}
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{await race(browser)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
