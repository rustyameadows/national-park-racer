const {chromium}=require('playwright-core'),opt=require('./probe.cjs'),fs=require('fs'),{simulate}=require('./inputs.cjs');
const label=process.env.L||'bench',dir='qa/'+label,quality=process.env.QUALITY||'auto';
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(opt);
 const ctx=await b.newContext({viewport:{width:+process.env.W||1280,height:+process.env.H||720},deviceScaleFactor:1,serviceWorkers:'block'});
 await ctx.addInitScript(simulate,false);
 // Observe program links only during timed play. The loader is expected to
 // compile materials. First-use effects during a lap can cause a visible hitch.
 await ctx.addInitScript(()=>{
  const gl=WebGL2RenderingContext.prototype;
  const link=gl.linkProgram;
  gl.linkProgram=function(program){
   const t=window.perf;
   if(t?.running)t.links.push(Math.round(performance.now()-t.start));
   return link.call(this,program);
  };
 });
 const p=await ctx.newPage();p.setDefaultTimeout(15000);
 const fullRace=process.env.FINISH==='1';
 const errors=[],runs=[];
 p.on('pageerror',e=>errors.push(e.message.slice(0,170)));p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,170))});
 const ms=t=>p.waitForTimeout(t),shot=name=>p.screenshot({path:dir+'/'+name+'.png',timeout:19000});
 const pad=(arr,btn)=>p.evaluate(([a,b])=>window.pad(a,b),[arr,btn]);
 const click=async(n,t=140)=>{await pad([],{[n]:1});await ms(t);await pad();await ms(100)};
 async function run(item){
  const [tag,kind='drive',driver=0,w=0,n=0]=item.split('/');
  const name=item.replaceAll('/','-');
  await p.goto((process.env.URL||'http://127.0.0.1:8176/')+'?park='+tag,{waitUntil:'domcontentloaded',timeout:40000});
  await p.locator('#driver').click();
  await p.locator('[data-driver="'+driver+'"]').click();
  const selected=await p.evaluate(s=>{
   quality=s.quality;weather=+s.w;night=!!(+s.n);
   if(driver!==+s.driver)throw Error('Driver selection did not take effect');
   return {park:document.querySelector('#name').textContent,racer:document.querySelector('#who').textContent};
  }, {quality,driver,w,n});
  const start=Date.now();
  await p.locator('[data-play='+kind+']').first().click();
  await p.waitForFunction(()=>window.ready&&window.live,null,{timeout:150000});const load=Date.now()-start;
  await require('./gpu/tests/renderer.cjs')(p);
  console.log('BEGIN',name,load);await ms(1600);
  await p.evaluate(()=>window.plug(true));await ms(400);
  if(kind==='race'){
   if(fullRace){await click(13);await ms(200)}
   else await p.keyboard.press('g');
  }
  await p.evaluate(()=>{
   window.perf={dt:[],fps:[],start:performance.now(),actual:[],links:[],running:true};
   let t=performance.now(),last=0;
   function sample(){
    let now=performance.now();
    perf.dt.push(now-t);t=now;
    if(now-last>=160){perf.fps.push(live[1]);perf.actual.push([+(now-perf.start).toFixed(1),live[0],live[2]]);last=now}
    if(perf.running)requestAnimationFrame(sample);
   }
   requestAnimationFrame(sample);
  });
  if(kind==='drive'){
   await pad([0,0,.64,0]);await ms(2290);await pad();await click(11);await ms(580);
   await pad([.09,0],{0:1});await ms(2260);await pad([-.19,0,.47,.06],{0:1});await ms(1690);
   await pad([-.05],{0:1,7:1});await ms(2150);await pad([],{5:1});await ms(570);await pad();
  }else if(fullRace){
   const limit=Number(process.env.LIMIT||420)*1000;
   // Keep screenshots out of this timed interval. The controller's D-pad down
   // button switched on Auto Drive before the countdown finished.
   const startRace=Date.now();let clock=0,finished=false,previous=0;
   while(!finished&&Date.now()-startRace<limit){
    await ms(1150);
    const [stage,fps,t]=await p.evaluate(()=>window.live);
    finished=stage==='finish';clock=t;
    if(clock>=previous+20){
     previous=clock;
     console.log('LIVE',name,stage,Math.round(clock),'s',fps,'fps');
    }
   }
   if(!finished)throw Error('Did not reach results, race clock '+clock);
  }else{await ms(10000)}
  const data=await p.evaluate(()=>{perf.running=false;perf.total=performance.now()-perf.start;perf.px=[canvas.width,canvas.height];return perf});
  const sorted=data.dt.slice(1).sort((a,b)=>a-b);
  if(sorted.length<2)throw Error('Too few browser frames to measure');
  const reported=data.fps.slice(7);
  const engineAvg=reported.length?+(reported.reduce((a,b)=>a+b,0)/reported.length).toFixed(1):null;
  const summary={item,engineAvg,px:data.px,load,frames:data.dt.length,avg:+(data.dt.length*1000/data.total).toFixed(1),p50:+sorted[sorted.length>>1].toFixed(1),p95:+sorted[Math.floor(.95*sorted.length)].toFixed(1),worst:Math.round(sorted.at(-1)),slow100:sorted.filter(x=>x>100).length,states:[...new Set(data.actual.map(x=>x[1]))],last:windowOr(data.actual.at(-1))};
  summary.links=data.links.length;
  if(process.env.PARKBOUND_TEST_GPU==='1'){
   const q=await p.evaluate(()=>{
    const stage=window.parkScene;
    const {renderer,frames,actors,driver,stream,views}=stage.stats();
    return {renderer,frames,actors,driver,stream,views,failed:!!stage.failed};
   });
   summary.webgpu=q;
   if(q.failed||q.stream.missed||q.stream.peak>q.stream.limit)throw Error('GPU residency failed');
   if(q.driver!==+driver||q.actors.length!==(kind==='race'?12:1))throw Error('Incorrect driver or grid');
  }
  runs.push({summary,data});console.log('END',JSON.stringify(summary));
  await shot(name);
  if(kind==='drive'){
   await p.keyboard.press('Tab');await ms(3500);await shot(name+'-air');await p.keyboard.press('Tab');
  }else{
   await ms(3500);await shot(name+'-later');
   if(fullRace){
    await p.keyboard.press('F2');
    await p.waitForFunction(()=>window.live[0]==='race'&&window.live[2]<4,null,{timeout:4500});
    await shot(name+'-restart');
    await click(9);await p.locator('#return').click();
    // The launcher shell can be visible before its deferred scripts run.
    // Check the actual return selection and wait for the artwork to decode.
    await p.locator('#desk:visible').waitFor();
    await p.waitForFunction(({park,racer})=>{
     const text=id=>document.getElementById(id)?.textContent;
     return text('name')===park&&text('who')===racer&&document.querySelectorAll('#places [data-tag]').length===3;
    },selected);
    await p.evaluate(async()=>{
     const panorama=new Image();
     panorama.src=JSON.parse(document.querySelector('#panorama').style.backgroundImage.slice(4,-1));
     await document.fonts.ready;
     await Promise.all([panorama,...Array.from(document.images).filter(i=>i.offsetWidth)].map(i=>i.decode()));
    });
    console.log('RETURN',selected.park,selected.racer);
    await shot(name+'-menu');
   }
  }
 }
 function windowOr(r){return r?.[2]?.toFixed(2)}
 try{for(let item of process.argv.slice(2))await run(item)}
 catch(e){console.log('FAIL',e.message.slice(0,200));await shot('error').catch(()=>{});process.exitCode=1}
 finally{if(errors.length)process.exitCode=1;console.log('issues',errors.length,errors.slice(0,3));fs.writeFileSync(dir+'/report.json',JSON.stringify({runs,errors}));await b.close()}
})();
