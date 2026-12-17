// Corrupt a cached sector deliberately and simulate two failed transfers.
// Interception occurs in the test browser only, on its first visit.
const {chromium}=require('playwright-core');
const fs=require('node:fs'),assert=require('node:assert/strict');
const options=require('./probe.cjs');
const base=process.env.URL||'http://127.0.0.1:8176/',dir='qa/'+(process.env.L||'stream');
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const browser=await chromium.launch(options);
 const ctx=await browser.newContext({viewport:{width:1280,height:720},deviceScaleFactor:1,serviceWorkers:'block'});
 await ctx.addInitScript(()=>Object.defineProperty(navigator,'getGamepads',{value:()=>[]}));
 const p=await ctx.newPage();p.setDefaultTimeout(25000);
 const errors=[];
 const origin=new URL(base).origin;
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,188))});
 const count=new Map();let peak=0,active=0;
 let missing,damaged;
 await p.route('**/data/*.bin',async route=>{
  const link=new URL(route.request().url());assert.equal(link.origin,origin);
  const file=link.pathname.slice(1),times=(count.get(file)||0)+1;
  count.set(file,times);active++;peak=Math.max(peak,active);
  try{
   if(file===missing&&times===1){await route.fulfill({status:200,body:Buffer.alloc(0)});return}
   if(file===damaged&&times===1){await route.fulfill({status:200,body:Buffer.from('incomplete')});return}
   const response=await route.fetch({timeout:60000});await route.fulfill({response});
  }finally{active--}
 });
 const ms=t=>p.waitForTimeout(t);
 const shots=async k=>await p.screenshot({path:dir+'/'+k+'.png'});
 const segments=()=>Array.from(count.keys()).filter(f=>/\/JOTRz\d+-/.test(f));
 const play=async()=>{
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.ready&&window.live?.[0]==='drive',null,{timeout:155000});
  await ms(900);
 };
 const report={};
 try{
  await p.goto(base+'?park=joshua-tree');
  assert.equal(count.size,0,'Engine or course requested before launch');
  const specs=await p.evaluate(async()=>{
   const expected=parkFiles('JOTR',false).flatMap(k=>packParts(k));
   const cache=await caches.open('parkbound-sectors-1');
   const bad=packParts('caravan')[0];
   await cache.put(bad[0],new Response(new Uint8Array(bad[1])));
   return {bad,expected};
  });
  missing=specs.expected[0][0];damaged=specs.expected.find(s=>s[0].includes('/JOTRwalk'))[0];
  await play();await shots('arrival');
  const saved=await p.evaluate(async([key])=>{
   const store=await caches.open('parkbound-sectors-1');
   const result=await store.match(key);const content=await result.arrayBuffer();
   const bytes=new Uint8Array(await crypto.subtle.digest('SHA-256',content));
   return [...bytes].map(v=>v.toString(16).padStart(2,'0')).join('');
  },specs.bad);
  assert.equal(saved,specs.bad[2]);assert.equal(count.get(missing),2);assert.equal(count.get(damaged),2);
  assert.equal(count.get(specs.bad[0]),1);
  const expected=specs.expected.map(q=>q[0]).sort();
  const actual=Array.from(count.keys()).filter(f=>!segments().includes(f)).sort();
  assert.deepEqual(expected,actual);
  report.initial=segments();
  for(let n=1;n<=5;n++){
   await p.keyboard.press(String(n));await ms(1700);await shots('stop-'+n);
  }
  await ms(1350);
  report.after=segments();report.peak=peak;
  assert.ok(report.initial.length<16&&report.after.length>report.initial.length,'No change in nearby terrain sectors');
  assert.ok(report.after.every(v=>count.get(v)===1));
  assert.ok(peak<=6,'Exceeded loader concurrency');
  console.log('Recovered from two incomplete transfers and one bad cached file.',report.initial.length,'to',report.after.length,'zones. Peak requests',peak);
  await p.reload();count.clear();await play();await shots('second-arrival');
  report.secondVisit=Array.from(count.keys());console.log('Second visit requests',report.secondVisit.length);
  assert.equal(report.secondVisit.length,0);
  assert.deepEqual(errors,[]);
 }catch(e){console.log('FAIL',e.message.slice(0,470),errors);process.exitCode=1}
 finally{fs.writeFileSync(dir+'/report.json',JSON.stringify({report,errors},null,2));await browser.close()}
})();
