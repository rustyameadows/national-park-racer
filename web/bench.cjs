const {chromium}=require('playwright-core'),opt=require('./probe.cjs'),fs=require('fs'),{simulate}=require('./inputs.cjs');
const label=process.env.L||'bench',dir='qa/'+label,quality=process.env.QUALITY||'auto';
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(opt);
 const ctx=await b.newContext({viewport:{width:+process.env.W||1280,height:+process.env.H||720},deviceScaleFactor:1,serviceWorkers:'block'});
 await ctx.addInitScript(simulate,false);
 const p=await ctx.newPage();p.setDefaultTimeout(15000);
 let errors=[],mode,runs=[];
 p.on('pageerror',e=>errors.push(e.message.slice(0,170)));p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,170))});
 const ms=t=>p.waitForTimeout(t),shot=name=>p.screenshot({path:dir+'/'+name+'.png',timeout:19000});
 const pad=(arr,btn)=>p.evaluate(([a,b])=>window.pad(a,b),[arr,btn]);
 const click=async(n,t=140)=>{await pad([],{[n]:1});await ms(t);await pad();await ms(100)};
 async function run(item){
  const [tag,kind='drive',driver=0,w=0,n=0]=item.split('/');
  const name=item.replaceAll('/','-');
  await p.goto((process.env.URL||'http://127.0.0.1:8176/')+'?park='+tag,{waitUntil:'domcontentloaded',timeout:40000});
  await p.evaluate(s=>{quality=s.quality;weather=+s.w;night=!!(+s.n);chooseDriver(+s.driver)}, {quality,driver,w,n});
  const start=Date.now();
  await p.locator('[data-play='+kind+']').first().click();
  await p.waitForFunction(()=>window.ready&&window.live,null,{timeout:150000});const load=Date.now()-start;
  console.log('BEGIN',name,load);await ms(1600);
  await p.evaluate(()=>window.plug(true));await ms(400);
  if(kind==='race')await p.keyboard.press('Tab');
  await p.evaluate(()=>{
   window.perf={dt:[],fps:[],start:performance.now(),actual:[],running:true};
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
   await pad([.09,0],{7:.94});await ms(2260);await pad([-.19,0,.47,.06],{7:.91});await ms(1690);
   await pad([-.05],{7:1});await ms(2150);await pad([],{0:1});await ms(570);await pad();
  }else{ await ms(10000) }
  const data=await p.evaluate(()=>{perf.running=false;perf.total=performance.now()-perf.start;perf.px=[canvas.width,canvas.height];return perf});
  const sorted=data.dt.slice(1).sort((a,b)=>a-b);
  const summary={item,px:data.px,load,frames:data.dt.length,avg:+(data.dt.length*1000/data.total).toFixed(1),p50:+sorted[sorted.length>>1].toFixed(1),p95:+sorted[Math.floor(.95*sorted.length)].toFixed(1),worst:Math.round(sorted.at(-1)),slow100:sorted.filter(x=>x>100).length,states:[...new Set(data.actual.map(x=>x[1]))],last:windowOr(data.actual.at(-1))};
  runs.push({summary,data});console.log('END',JSON.stringify(summary));
  await shot(name);
  if(kind==='drive'){
   await click(2,620);await ms(3500);await shot(name+'-air');await click(1);
  }else{await ms(3500);await shot(name+'-later')}
 }
 function windowOr(r){return r?.[2]?.toFixed(2)}
 try{for(let item of process.argv.slice(2))await run(item)}
 catch(e){console.log('FAIL',e.message.slice(0,200));await shot('error').catch(()=>{});process.exitCode=1}
 finally{if(errors.length)process.exitCode=1;console.log('issues',errors.length,errors.slice(0,3));fs.writeFileSync(dir+'/report.json',JSON.stringify({runs,errors}));await b.close()}
})();
