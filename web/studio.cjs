// Cycle all twelve models in a single engine session. Measure selection and
// playback separately so a model build isn't mistaken for the animation rate.
const {chromium,firefox}=require('playwright-core');
const fs=require('node:fs');
const assert=require('node:assert/strict');
const family=process.env.BROWSER||'chromium';
assert.ok(['chromium','firefox'].includes(family));
const base=process.env.URL||'http://127.0.0.1:8176/';
const dir='qa/'+(process.env.L||('studio-'+family));
fs.mkdirSync(dir,{recursive:true});

async function sample(page){
 return page.evaluate(()=>new Promise(resolve=>{
  const gaps=[];
  let last=performance.now(),start=last;
  function frame(){
   const now=performance.now();
   gaps.push(now-last);
   last=now;
   if(now-start<2100){requestAnimationFrame(frame);return}
   gaps.sort((a,b)=>a-b);
   resolve({fps:+(1000*gaps.length/(now-start)).toFixed(1),p95:+gaps[Math.floor(.95*gaps.length)].toFixed(1),
    worst:Math.round(gaps.at(-1)),engine:window.live[1],driver:window.live[2]});
  }
  requestAnimationFrame(frame);
 }));
}
async function run(){
 const browser=family==='firefox'
  ?await firefox.launch({headless:process.env.HEADED!=='1'})
  :await chromium.launch(require('./probe.cjs'));
 const report={browser:family,version:browser.version(),runs:[],issues:[],hostWarnings:0};
 try{
  const p=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  p.setDefaultTimeout(20000);
  p.on('pageerror',e=>report.issues.push(e.message.slice(0,180)));
  p.on('console',msg=>{
   if(msg.type()!=='error'&&!msg.text().includes('ERROR:'))return;
   if(family==='firefox'&&msg.text().includes('Cookie “__cf_bm” has been rejected for invalid domain.')){
    report.hostWarnings++;return;
   }
   report.issues.push(msg.text().slice(0,180));
  });
  await p.goto(base+'?park=joshua-tree',{waitUntil:'domcontentloaded',timeout:45000});
  await p.locator('#driver').click();
  const roster=await p.locator('button[data-driver]').evaluateAll(nodes=>nodes.map(button=>
   Array.from(button.childNodes).find(n=>n.nodeType===Node.TEXT_NODE)?.textContent.trim()));
  assert.equal(new Set(roster).size,12);
  assert.ok(roster.every(Boolean));
  await p.locator('[data-driver="0"]').click();
  await p.locator('#driver').click();
  await p.locator('[data-play="studio"]').click();
  const confirmed=driver=>window.ready&&window.live?.[0]==='studio'&&window.live[2]===driver;
  await p.waitForFunction(confirmed,0,{timeout:150000});
  await require('./gpu/tests/renderer.cjs')(p);
  await p.waitForTimeout(700);
  await p.keyboard.press('h');
  for(let j=1;j<=roster.length;j++){
   const id=j%roster.length;
   const start=Date.now();
   await p.keyboard.press('ArrowRight');
   await p.waitForFunction(confirmed,id);
   const switchMs=Date.now()-start;
   await p.keyboard.press('e');
   await p.waitForTimeout(620);
   const stats=await sample(p);
   assert.equal(stats.driver,id);
   if(process.env.PARKBOUND_TEST_GPU==='1'){
    const actor=await p.evaluate(()=>{
     const s=window.parkScene,q=s.stats();
     return [q.driver,q.actors,s.assets.ready.has(q.driver),!!s.failed];
    });
    assert.deepEqual(actor,[id,[id],true,false]);
   }
   const row={name:roster[id],switchMs,...stats};
   report.runs.push(row);
   console.log(family,row.name,switchMs,'ms',stats.fps,'fps',stats.engine,'engine');
   await p.screenshot({path:dir+'/pose-'+id+'.png'});
  }
  // Rapid reselection must detach the old driver before the next packet.
  for(let i=0;i<5;i++)await p.keyboard.press('ArrowRight');
  await p.waitForFunction(confirmed,5);
  for(let i=0;i<6;i++)await p.keyboard.press('ArrowLeft');
  await p.waitForFunction(confirmed,roster.length-1);
  console.log('Leaving',roster.at(-1));
  await p.keyboard.press('z');
  await p.waitForFunction(r=>document.getElementById('desk')?.hidden===false&&
    document.getElementById('who')?.textContent===r&&document.getElementById('name')?.textContent==='Joshua Tree',roster.at(-1));
  report.returned=await p.locator('#who').textContent();
  console.log('Return',report.returned,'Hosting warnings',report.hostWarnings);
  assert.deepEqual(report.issues,[]);
 }catch(error){
  report.issues.push(error.message.slice(0,200));
  throw error;
 }finally{
  fs.writeFileSync(dir+'/report.json',JSON.stringify(report,null,2));
  await browser.close();
 }
}
run().catch(e=>{console.error(e);process.exitCode=1});
