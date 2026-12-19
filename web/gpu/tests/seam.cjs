// Hold the throttle across a 2,048 m terrain edge during a real drive.
// Delay one page past the request watchdog, then return HTTP 503 for it.
// Other, distant scenery is deliberately slow too. Verify supported ground,
// automatic recovery and motion across the line without a reset.
const {chromium}=require('playwright-core'),assert=require('node:assert/strict'),fs=require('node:fs');
const {URL:base='http://127.0.0.1:8216/',TAG='JOTR',L='seam-'+TAG}=process.env;
const crossing={
 JOTR:[12385.261726136017,-7612,3.128886211311546,'Utah Trail'],
 OLYM:[-49760,-6918.132617619198,-1.4976714980691963,'Mora Road'],
 YOSE:[3136,-6666.27025862069,1.7859441604358763,'Tioga Road']
}[TAG];
const output='qa/'+L;
fs.mkdirSync(output,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=name=>p.screenshot({path:output+'/'+name+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,200))});
 try{
  await p.goto(base+'?park='+TAG+'&renderer=gpu');
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:75000});
  await require('./renderer.cjs')(p);
  const initial=await p.evaluate(async([x,z,h])=>{
   const r=parkScene.roam,dx=Math.sin(h),dz=-Math.cos(h);
   const key=r.cell(x+dx*122,z+dz*122);
   const urls=r.meta.cells[key].chunks.map(row=>row[0]);
   const extra=Object.values(r.meta.horizon).flatMap(data=>data.chunks.map(row=>row[0]));
   const original=window.fetch.bind(window);
   window.test={calls:0,timeout:false,blocked:true,hills:0,events:[]};
   window.fetch=async (link,...args)=>{
    const url=String(link?.url||link);
    if(test.blocked&&urls.some(path=>url.endsWith(path))){
     if(++test.calls===1)await new Promise((resolve,reject)=>{
      const timer=setTimeout(resolve,17000);
      args[0]?.signal?.addEventListener('abort',()=>{
       clearTimeout(timer);test.timeout=true;reject(Error('Stalled'));
      },{once:true});
     });
     if(test.blocked)return new Response('Unavailable',{status:503});
    }
    if(extra.some(path=>url.endsWith(path))&&test.hills++<2)await new Promise(resolve=>setTimeout(resolve,6300));
    return original(link,...args);
   };
   const ok=await r.travel(x-dx*433,z-dz*433,h);
   if(!ok)return false;
   test.timer=setInterval(()=>{
    const q=r.at,s=parkScene.stats();
    test.events.push({s:(q.x-x)*dx+(q.z-z)*dz,alt:s.positions[0][1],speed:s.speed,
     frames:s.frames,pending:r.pendingEdge(q.x,q.z),failed:r.failed,changes:r.changes});
   },75);
   return {ok,key,patch:r.changes};
  },crossing);
  assert.ok(initial&&initial.ok);
  await p.waitForTimeout(520);
  await p.keyboard.down('w');
  await p.waitForFunction(()=>{
   const e=test.events.at(-1);
   return e&&e.s> -328&&e.pending&&Math.abs(e.speed)<.5&&test.timeout&&e.failed>=2;
  },null,{timeout:55000});
  await p.waitForTimeout(2500);
  await shot('waiting');
  const hold=await p.evaluate(()=>{
   const tail=test.events.slice(-16);
   test.blocked=false;
   return {span:Math.abs(tail.at(-1).s-tail[0].s),running:tail.at(-1).frames-tail[0].frames,
    station:tail.at(-1).s,attempts:test.calls};
  });
  console.log('Held',crossing[3],hold);
  assert.ok(hold.station<0&&hold.span<.5&&hold.running>2&&hold.attempts>=3);
  await p.waitForFunction(()=>test.events.at(-1)?.s>38,null,{timeout:81000});
  await p.keyboard.up('w');
  await shot('across');
  const result=await p.evaluate(()=>{
   clearInterval(test.timer);
   return {events:test.events,summary:parkScene.roam.summary()};
  });
  fs.writeFileSync(output+'/crossing.json',JSON.stringify(result));
  const {events,summary}=result;
  assert.ok(!summary.error&&summary.changes>initial.patch+2);
  assert.ok(events.at(-1).s>38);
  for(let i=1;i<events.length;i++){
   const a=events[i-1],d=events[i];
   assert.ok(Math.abs(a.alt-d.alt)<1.2,'Unexpected change in wheel elevation');
   assert.ok(d.s>=a.s-1,'Unexpected reset');
  }
  assert.deepEqual(errors,[]);
  console.log('PASS',TAG,crossing[3],events.at(-1).s.toFixed(1),'m across',summary.changes,'updates');
 }catch(e){await shot('failure').catch(()=>{});console.error(errors.slice(0,3));throw e}
 finally{await b.close()}
})().catch(e=>{console.error(e.stack);process.exitCode=1});
