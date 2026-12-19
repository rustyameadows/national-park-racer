// Use the public controls to leave the trail, visit the survey grid and take
// a full-size postcard. Downloads and measurements stay in this test profile.
const {chromium}=require('playwright-core');
const options=require('./probe.cjs'),fs=require('node:fs'),assert=require('node:assert/strict');
const dir='qa/'+(process.env.L||'roam'),base=process.env.URL||'http://127.0.0.1:8176/';
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(options);
 const ctx=await b.newContext({viewport:{width:1280,height:720},deviceScaleFactor:1,acceptDownloads:true});
 await ctx.addInitScript(()=>Object.defineProperty(navigator,'getGamepads',{value:()=>[]}));
 const p=await ctx.newPage(),errors=[],parks={};
 p.setDefaultTimeout(15000);
 const wait=n=>p.waitForTimeout(n),key=k=>p.keyboard.press(k);
 const shot=name=>p.screenshot({path:dir+'/'+name+'.png'});
 const live=()=>p.evaluate(()=>window.live);
 const state=(name,timeout=3800)=>p.waitForFunction(q=>window.live?.[0]===q,name,{timeout});
 p.on('pageerror',e=>errors.push(e.message.slice(0,160)));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,160))});
 async function postcard(tag){
  await key('h');await wait(430);
  const reference=await shot(tag+'-preview');
  const [download]=await Promise.all([p.waitForEvent('download'),key('o')]);
  const output=dir+'/'+tag+'-postcard.png';
  await download.saveAs(output);
  assert.equal(download.suggestedFilename(),'PARKBOUND-'+tag+'.png');
  const comparison=await p.evaluate(async frames=>{
   const pictures=[];
   for(const data of frames){
    const image=new Image();
    image.src='data:image/png;base64,'+data;await image.decode();
    const copy=document.createElement('canvas'),w=120,h=66;
    copy.width=w;copy.height=h;
    const c=copy.getContext('2d');
    c.imageSmoothingQuality='high';c.drawImage(image,0,0,w,h);
    const rgb=c.getImageData(0,0,w,h).data,luma=[];
    for(let i=0;i<rgb.length;i+=4)luma.push(.2126*rgb[i]+.7152*rgb[i+1]+.0722*rgb[i+2]);
    pictures.push({size:[image.width,image.height],luma});
   }
   const [a,b]=pictures;
   return {size:b.size,delta:a.luma.reduce((s,v,i)=>s+Math.abs(v-b.luma[i]),0)/a.luma.length,
    range:Math.max(...b.luma)-Math.min(...b.luma)};
  },[reference.toString('base64'),fs.readFileSync(output).toString('base64')]);
  console.log('Postcard',tag,comparison);
  assert.deepEqual(comparison.size,[1280,720]);
  assert.ok(comparison.range>60&&comparison.delta<8,'Postcard did not match the view');
  await key('h');return comparison;
 }
 async function trailGuide(){
  await key('m');
  if(await p.evaluate(()=>!!window.parkScene?.roam)){
   await p.locator('#sheet [data-tool="local"]').click({timeout:5000});
  }
  await state('map');
 }
 async function visit(tag){
  const record=parks[tag]={landed:[],sectors:[]};
  await p.goto(base+'?park='+tag,{waitUntil:'load',timeout:42000});
  await p.locator('#launch').click();await state('drive',150000);await wait(800);
  record.photo=await postcard(tag);
  const gpu=await p.evaluate(()=>!!window.parkScene?.roam);
  if(process.env.PARKBOUND_TEST_GPU)assert.ok(gpu,'Expected WebGPU');
  if(gpu)record.stream=[];
  for(let i=0;i<16;i++){
   // The north-up full extent on a 1280 x 720 viewport is 600 pixels square.
   const x=119+(i%4)*150,y=121+Math.floor(i/4)*150;
   await trailGuide();
   let dest=null;
   for(const [dx,dy] of [[0,0],[42,26],[-35,45],[26,-34],[-38,-22]]){
    await p.mouse.click(x+dx,y+dy,{button:'right',delay:58});
    try{await state('drive',1050);dest=[x+dx,y+dy];break}catch(e){
     if(e.name!=='TimeoutError')throw e; // River, cliff or blocked terrain.
    }
   }
   if(!dest){await key('m');await state('drive');console.log('Blocked',tag,i);continue}
   await wait(510);const at=await live();
   assert.equal(at[0],'drive');assert.ok(Number.isFinite(at[2]));
   record.landed.push([i,...dest,at[2]]);
   if(gpu){
    // In WebGPU a region of the trail guide can span multiple spatial
    // mesh pages. Confirm the actual working set and the cached buffers.
    await p.waitForFunction(()=>{
     const d=window.parkScene.assets.detail;
     return !d.queue.length&&!d.inFlight.size&&d.live.size>0;
    },null,{timeout:9200});
    const info=await p.evaluate(async()=>{
     const d=window.parkScene.assets.detail;
     const s=d.summary();
     const disk=await caches.open('parkbound-sectors-1');
     const cached=new Set((await disk.keys()).map(k=>new URL(k.url).pathname));
     const ok=b=>Object.values(b.files).every(f=>f.chunks.every(([path])=>cached.has('/gpu/'+path)));
     return {...s,ids:[...d.live.keys()],verified:[...d.live.values()].every(ok)};
    });
    assert.equal(info.missed,0);assert.ok(info.bytes<=info.limit);assert.ok(info.verified);
    record.stream.push(info);record.sectors.push(i);
   }
   await shot(tag+'-field-'+String(i).padStart(2,'0'));
   if(i%4===0){
    await p.mouse.move(385,291);await p.mouse.down();
    await p.mouse.move(672,323,{steps:11});await p.mouse.up();await wait(280);
    // Travel preserves the camera bearing. Wait for the pan to
    // settle before measuring a new point on the next map square.
    await key('r');await wait(1400);
   }
  }
  const sectors=async()=>p.evaluate(async code=>{
   const store=await caches.open('parkbound-sectors-1'),urls=await store.keys();
   const keys=new Set(urls.map(k=>new URL(k.url).pathname));
   return Array.from({length:16},(_,i)=>i).filter(i=>packParts(code+'z'+i).every(s=>keys.has('/'+s[0])));
  },tag);
  if(!gpu)for(let retry=0;retry<=35;retry++){
   record.sectors=await sectors();
   if(record.sectors.length===16)break;
   await wait(220);
  }
  console.log(tag,record.landed.length,'landings, sectors',record.sectors.join(','));
  assert.equal(record.sectors.length,16);
  if(gpu){
   const seen=new Set(record.stream.flatMap(s=>s.ids));
   console.log(tag,seen.size,'distinct mesh pages',record.stream.at(-1).retired,'retired');
   assert.ok(seen.size>=16&&record.stream.at(-1).retired>0);
  }
  assert.ok(new Set(record.landed.map(row=>Math.round(row[3]))).size>=10,'Repeated map position');
  await trailGuide();await p.mouse.click(860,541);await state('drive');
  await wait(850);await shot(tag+'-return');
  await p.keyboard.down('w');await p.keyboard.down('ArrowLeft');await wait(1550);
  await p.keyboard.up('w');await p.keyboard.up('ArrowLeft');await wait(520);
  await shot(tag+'-steer');
  await p.locator('#pause').click();await p.locator('#return').click();await p.locator('#desk:visible').waitFor();
 }
 try{
  for(const tag of (process.argv.length>2?process.argv.slice(2):['JOTR','OLYM','YOSE']))await visit(tag);
  assert.deepEqual(errors,[]);
 }catch(e){console.error('FAIL',e.message.slice(0,230),errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{fs.writeFileSync(dir+'/report.json',JSON.stringify({parks,errors},null,2));await b.close()}
})();
