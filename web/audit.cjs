// Matched browser captures. All game frames come from the running Godot Web export.
// Freeze on the first real race frame with the same pause hook used by the menu.
const {chromium}=require('playwright-core'),fs=require('node:fs'),path=require('node:path');
const opt=require('./probe.cjs');
const args=process.argv.slice(2),parks='JOTR OLYM YOSE BRCA REDW ACAD MORA YELL ROMO SUCR WHSA GRSM LAVO'.split(' ');
const base=process.env.URL||'http://127.0.0.1:8176/',dir=path.join('qa',process.env.L||(args.includes('cast')?'cast':'audit'));
const width=+(process.env.W||1280),height=+(process.env.H||720),quality=process.env.QUALITY||'auto';
const report={url:base,viewport:[width,height],quality,runs:[],issues:[],captures:[]};
const fresh=!process.env.CONTINUE;
fs.mkdirSync(dir,{recursive:true});
const file=id=>path.join(dir,id+'.png'),skip=id=>!fresh&&fs.existsSync(file(id));
(async()=>{
 const browser=await chromium.launch(opt);
 const context=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,serviceWorkers:'block'});
 await context.addInitScript(()=>{Object.defineProperty(navigator,'getGamepads',{value:()=>[]})});
 const p=await context.newPage();p.setDefaultTimeout(18000);
 const wait=t=>p.waitForTimeout(t),press=k=>p.keyboard.press(k);
 let tag='launcher',count=0;
 const note=e=>{if(report.issues.length<100){report.issues.push({tag,message:e.slice(0,480)});console.log('ISSUE',tag,e.slice(0,150))}};
 p.on('console',msg=>{if(!['error','warning'].includes(msg.type())||/registration blocked|Canvas2D|preloaded/.test(msg.text()))return;note(msg.text())});
 p.on('pageerror',err=>note(err.message));
 p.on('response',r=>{if(r.status()>=400&&!r.url().includes('favicon'))note('HTTP '+r.status()+' '+r.url())});
 const status=()=>fs.writeFileSync(path.join(dir,'report.json'),JSON.stringify(report,null,1));
 async function capture(id,frames=3){
  if(skip(id))return;
  await p.evaluate(n=>new Promise(done=>{function step(){if(--n<=0)done();else requestAnimationFrame(step)}requestAnimationFrame(step)}),frames);
  const bytes=await p.screenshot({path:file(id),timeout:20000});
  if(bytes.length<70000&&width>=1000)note('Unexpectedly sparse frame '+id+' '+bytes.length);
  report.captures.push(id);if(++count%16===0)status();
 }
 async function launch(id,kind,weather=0,night=false,driver=0){
  tag=[id,kind,weather,night?'dark':'day',driver].join('/');
  const entry=Date.now();
  await p.goto(base+'?park='+id,{waitUntil:'domcontentloaded',timeout:35000});
  await p.evaluate(args=>{
   weather=args.weather;night=args.night;quality=args.quality;
   if(!args.pick)chooseDriver(args.driver);
   if(args.kind==='race'&&!args.moving){
    const fn=window.parkReady;
    window.parkReady=()=>{fn();window.parkControl('pause',true)};
   }
  },{weather,night,driver,kind,quality,pick:args.includes('cast'),moving:!!process.env.MOVING});
  if(args.includes('cast')){
   await p.locator('#driver').click();
   await p.locator('[data-driver="'+driver+'"]').click();
   if(!await p.evaluate(n=>document.getElementById('who').textContent===crew[n],driver))throw Error('Wrong driver in launcher');
  }
  if(kind==='studio')await p.locator('#driver').click();
  await p.locator('[data-play="'+kind+'"]').first().click();
  await p.waitForFunction(()=>window.ready&&window.live,null,{timeout:105000});
  const load=Date.now()-entry;
  const details=await p.evaluate(()=>[window.live,document.querySelector('canvas').width,document.querySelector('canvas').height]);
  console.log('READY',tag,load,details[1],details[0][0],details[0][2].toFixed(2));
  report.runs.push({tag,load,details});status();
 }
 async function studio(){
  await launch('JOTR','studio');
  await capture('studio-menu');await press('h');
  for(let i=0;i<12;i++){
   const n=String(i).padStart(2,'0');
   if(i){await press('ArrowRight');await wait(130)}
   if(process.env.SHORT){await capture('driver-'+n+'-0');continue}
   for(let j=0;j<8;j++){
    await press(String(j+1));await capture('driver-'+n+'-'+j);
   }
   for(let j=1;j<=7;j++){
    await press('v');await capture('angle-'+n+'-'+j);
   }
   await press('r');await press('1');
   console.log('DRIVER',n,count);
  }
  await press('h');await press('e');await wait(335);await capture('studio-action');await press('q');await wait(300);await capture('studio-reaction');
 }
 async function visit(id){
  await launch(id,'drive');
  await wait(780);await capture(id+'-drive');
  for(let k of [1,2,3,0]){
   await press('f');if(k===0)await press('n');
   await wait(245);await capture(id+'-drive'+k);
  }
  await press('n');await press('v');await wait(400);await capture(id+'-walk');await press('v');await wait(300);
  await press('Tab');await wait(3160);await capture(id+'-air');await press('Tab');await wait(240);
  await press('m');await wait(420);await capture(id+'-map');await press('m');await wait(330);
  for(let j=0;j<5;j++){await press(String(j+1));await wait(990);await capture(id+'-guide'+j)}
  await press('Enter');await wait(350);await press('z');await wait(480);await capture(id+'-driver-view');
 }
 async function lineup(){
  // Verify the driver selected in the actual picker reaches the playable scene.
  const grid=parks.filter(id=>id!=='SUCR');
  for(let i=0;i<12;i++){
   if(process.env.DRIVER_ID!==undefined&&i!==Number(process.env.DRIVER_ID))continue;
   const key='cast-'+String(i).padStart(2,'0')+'-';
   for(const id of parks.slice(0,3)){
    if(skip(key+id)&&(id!=='JOTR'||skip(key+'seat')))continue;
    await launch(id,'drive',0,false,i);await wait(780);await capture(key+id);
    if(id==='JOTR'){await press('z');await wait(530);await capture(key+'seat')}
   }
   if(!skip(key+'grid')){
    await launch(grid[i],'race',0,false,i);await wait(225);await capture(key+'grid');
   }
  }
 }
 async function races(id){
  for(let k of (process.env.SHORT?['']:['',1,2,3,0])){
   const key=id+'-race'+k;
   if(skip(key))continue;
   await launch(id,'race',+k,k===0);await wait(225);await capture(key);
  }
 }
 try{
  for(const part of (args.length?args:['studio','visits',...parks])){
   if(part==='cast')await lineup();
   else if(part==='studio')await studio();
   else if(part==='visits'){for(const id of parks.slice(0,3))await visit(id)}
   else if(part.endsWith('-'))await visit(part.slice(0,-1));
   else await races(part);
  }
 }catch(e){
  note(e.message);await p.screenshot({path:file('failure')}).catch(()=>{});
 }finally{
  console.log('DONE',count,'ISSUES',report.issues.length);
  status();await browser.close();
 }
 if(report.issues.length)process.exitCode=1;
})();
