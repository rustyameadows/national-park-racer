// Measure cold-start transfer through the first moving frame using a new profile.
// Counts actual response bodies, including GPU pages, separately from page chrome.
const {chromium}=require('playwright-core'),fs=require('node:fs'),assert=require('node:assert/strict');
const {URL:base='http://127.0.0.1:8216/',L='starts',TAG='JOTR',BACK='gpu'}=process.env;
const dir='qa/'+L;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 const results=[];
 try{
  for(const mode of process.argv.slice(2).length?process.argv.slice(2):['drive','race']){
   const ctx=await browser.newContext({serviceWorkers:'block',viewport:{width:1280,height:720}});
   const p=await ctx.newPage();
   const errors=[],bodies=[];
   p.on('response',r=>{
    const url=new URL(r.url()),path=url.pathname;
    if(r.status()>=400)errors.push([r.status(),path]);
    if(!path.endsWith('.bin'))return;
    const group=path.includes('/data/')?path.split('/').pop().split('-')[0]:'webgpu';
    bodies.push([group,+r.headers()['content-length']]);
   });
   p.on('pageerror',e=>errors.push(e.message.slice(0,260)));
   p.on('console',e=>{if(e.type()==='error'||/ERROR:|Could not (open|load|start)|SCRIPT ERROR/.test(e.text()))errors.push(e.text().slice(0,260))});
   try{
    await p.goto(base+'?park='+TAG+'&renderer='+BACK);
    if(mode==='studio')await p.click('#driver');
    const target=p.locator('[data-play='+mode+']').first();
    await target.waitFor();
    const start=Date.now();
    await target.click();
    await p.waitForFunction(()=>window.ready&&window.live||(!window.ready&&document.querySelector('#progress').hidden),null,{timeout:90000});
    assert.ok(await p.evaluate(()=>!!window.ready),await p.locator('#message').textContent());
    if(BACK==='gpu')await require('./renderer.cjs')(p);
    const elapsed=Date.now()-start;
    const snapshot=await p.evaluate(()=>({mode:live[0],code:JSON.parse(parkSettings).code,status:window.parkScene?.status}));
    const groups={};
    let bytes=0;
    for(const [group,n] of bodies){assert.ok(n>0);groups[group]=(groups[group]||0)+n;bytes+=n}
    console.log(mode,elapsed+' ms',bytes,'bytes',JSON.stringify(groups),JSON.stringify(snapshot));
    results.push({elapsed,bytes,groups,...snapshot});
    fs.writeFileSync(dir+'/starts.json',JSON.stringify(results,null,2));
    assert.equal(snapshot.code,TAG);
    if(mode!=='studio')assert.equal(snapshot.mode,mode);
    if(BACK==='gl')assert.equal(snapshot.status,undefined);
    if(mode==='drive')await p.keyboard.down('w');
    await p.waitForTimeout(1250);
    await p.screenshot({path:dir+'/'+mode+'.png'});
    if(mode==='drive'&&BACK==='gpu')assert.ok(await p.evaluate(()=>window.parkScene.status.speed>1));
    assert.deepEqual(errors.slice(0,8),[]);
   }finally{
    if(errors.length)console.error(errors.slice(0,8));
    await ctx.close();
   }
  }
 }finally{await browser.close()}
})().catch(e=>{console.error(e.stack);process.exitCode=1});
