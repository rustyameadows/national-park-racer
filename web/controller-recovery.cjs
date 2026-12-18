// Drive the real local export through the browser's keyboard and Gamepad
// interfaces. The simulated Switch 2 Pro Hub sends printed A as raw slot 0.
const {chromium}=require('playwright-core'),{simulate}=require('./inputs.cjs');
const fs=require('node:fs'),assert=require('node:assert/strict');
const base=process.env.URL||'http://127.0.0.1:8206/';
const dir='qa/'+(process.env.L||'pad-recovery');
fs.mkdirSync(dir,{recursive:true});
async function exercise(browser,mode){
 const profile={id:'Game Controller Hub (Vendor: 0000 Product: 0000)',mapping:'',buttons:11,rest:Array(8).fill(0)};
 const ctx=await browser.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
 await ctx.addInitScript(simulate,profile);
 await ctx.addInitScript(()=>{localStorage.setItem('pb.mute','1')});
 const p=await ctx.newPage(),issues=[];
 const race=mode==='race';
 p.setDefaultTimeout(12000);
 p.on('pageerror',e=>issues.push((e.stack||e.message).slice(0,340)));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))issues.push(e.text().slice(0,200))});
 const wait=t=>p.waitForTimeout(t);
 const metric=()=>p.evaluate(()=>window.live[2]);
 const pad=(n=-1)=>p.evaluate(i=>window.pad([],i<0?{}:{[i]:1}),n);
 const unplug=()=>p.evaluate(()=>window.plug(false));
 const shot=label=>p.screenshot({path:dir+'/'+mode+'-'+label+'.png',timeout:30000});
 const launch=async style=>{
  await p.goto(base+'?park=joshua-tree&setup=controller');
  await p.locator('#PadStyle').selectOption(style);
  await p.locator('#checkDone').click();
  await p.locator(race?'#race':'#launch').click();
  await p.waitForFunction(v=>window.live?.[0]===v&&window.live[2]>(v==='race'?4:0),mode,{timeout:140000});
  await wait(640);
 };
 const moved=async from=>{
  await p.waitForFunction(m=>Math.abs(window.live[2]-m)>.08,from);
  return await metric()-from;
 };
 try{
  if(!race){
   // Each trial starts at the exact same position and heading. Compare
   // the first displacement with the usual keyboard accelerator.
   const signs={};
   for(const [key,style] of [['W','auto'],['B','switch'],['A','switch2']]){
    await launch(style);const start=await metric();
    if(key==='W')await p.keyboard.down('w');else await pad(key==='A'?0:1);
    const delta=await moved(start);
    signs[key]=Math.sign(delta);
    console.log('Joshua Tree',key,style,'start',start,'first displacement',delta);
    if(key==='W')await p.keyboard.up('w');else if(key==='B')await pad();
   }
   assert.equal(signs.A,signs.W,'A must move forward like W');
   assert.equal(signs.B,-signs.W,'B must reverse from rest');
  }else{
   await launch('switch2');await pad(0);await wait(850);
  }
  // Pull the plug under power. First release, then fresh confirmation.
  await unplug();await p.locator('#keepPlaying').waitFor();await wait(780);
  const frozen=await metric();await shot('disconnected');
  await wait(900);assert.equal(await metric(),frozen,'movement or race time while disconnected');
  await p.evaluate(()=>{window.pad([],{0:1});window.plug(true)});
  await p.locator('#backGame').waitFor();await wait(770);
  assert.equal(await metric(),frozen,'wake-up press accidentally resumed play');
  await shot('reconnected');await pad();await wait(300);
  await pad(0);await wait(225);assert.ok(await p.isVisible('#backGame'));
  await pad();await p.locator('#sheet').waitFor({state:'hidden'});
  if(!race){await wait(540);await pad(0)}
  await moved(frozen);await pad(0);await wait(540);await unplug();
  await p.locator('#keepPlaying').click();await p.locator('#sheet').waitFor({state:'hidden'});
  await wait(580);const restarted=await metric();
  await p.keyboard.down('w');await moved(restarted);await p.keyboard.up('w');
  await shot('keyboard');
  await p.evaluate(()=>{window.pad();window.plug(true)});
  await p.locator('#deviceToast').waitFor({timeout:3900});
  assert.match(await p.textContent('#deviceToast'),/Switch 2 Pro connected/);
  await p.keyboard.press('Escape');await p.locator('#resume').waitFor();
  assert.deepEqual(issues,[]);
  console.log('PASS',mode,'unplug while moving, freeze, held-button reconnect, resume, keyboard fallback');
 }catch(err){
  await shot('failure').catch(()=>{});console.error('FAIL',mode,issues.slice(0,4),err.message);process.exitCode=1;
 }finally{await ctx.close()}
}
(async()=>{
 const b=await chromium.launch(require('./probe.cjs'));
 try{for(const name of process.argv.length>2?process.argv.slice(2):['drive','race'])await exercise(b,name)}
 finally{await b.close()}
})();
