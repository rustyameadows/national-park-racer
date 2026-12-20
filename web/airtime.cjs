// Exercise the unmodified export. An airborne driver must stay seated
// during a step-out request, then be able to leave the kart when parked.
const {chromium}=require('playwright-core'),options=require('./probe.cjs'),{simulate}=require('./inputs.cjs');
const fs=require('node:fs'),assert=require('node:assert/strict');
const base=process.env.URL||'http://127.0.0.1:8176/';
const out='qa/'+(process.env.L||'airtime');
fs.mkdirSync(out,{recursive:true});
async function test(b,tag,kind){
 const ctx=await b.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const pad=kind!=='keyboard',nintendo=kind==='switch';
 await ctx.addInitScript(simulate,!pad?false:nintendo?{id:'Nintendo Switch Pro Controller'}:true);
 const p=await ctx.newPage(),errors=[];
 const set=(buttons={},stick=[])=>p.evaluate(([buttons,stick])=>window.pad(stick,buttons),[buttons,stick]);
 const wait=t=>p.waitForTimeout(t);
 const state=(q,t=5800)=>p.waitForFunction(s=>window.live?.[0]===s,q,{timeout:t});
 const read=()=>p.evaluate(()=>window.live.slice());
 const snap=name=>p.screenshot({path:out+'/'+tag+'-'+kind+'-'+name+'.png'});
 p.on('pageerror',e=>errors.push(e.message.slice(0,230)));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,230))});
 try{
  await p.goto(base+'?park='+tag);
  await p.locator('#launch').click();
  await state('drive',145000);
  await require('./gpu/tests/renderer.cjs')(p);
  await wait(900);
  const origin=await read();
  await snap('start');
  const gas={[nintendo?1:0]:1};
  if(pad)await set(gas);else await p.keyboard.down('w');
  await wait(510);
  if(pad)await set({...gas,5:1});else await p.keyboard.down('Space');
  await wait(140);
  if(pad)await set(gas);else await p.keyboard.up('Space');
  await wait(135); // Hop starts on release. Request a dismount at actual airtime.
  if(pad)await set({...gas,10:1});else await p.keyboard.press('v');
  await wait(132);
  if(pad)await set(gas);
  await snap('jump');
  await wait(530);
  if(pad)await set();else await p.keyboard.up('w');
  await wait(1750);
  const after=await read();
  await snap('land');
  assert.equal(after[0],'drive','attempting to step out in midair should not place a walker');
  assert.ok(Math.abs(after[2]-origin[2])>.15,'the kart should have left the starting point');
  async function toggle(){
   if(pad){await set({10:1});await wait(117);await set()}
   else await p.keyboard.press('v');
  }
  await toggle();await state('walk');
  await wait(370);
  await toggle();await wait(390);await snap('remount');await state('drive');
  await snap('back');
  assert.deepEqual(errors,[]);
  console.log(tag,kind,'ok',origin,after);
 }catch(e){
  await snap('failed').catch(()=>{});
  console.error(tag,kind,errors.slice(0,6),e.message,await read());
  process.exitCode=1;
 }finally{await ctx.close()}
}
(async()=>{
 const b=await chromium.launch(options);
 try{
  for(const pair of (process.argv.length>2?process.argv.slice(2):['JOTR:switch','OLYM:keyboard','YOSE:standard'])){
   const [tag,kind]=pair.split(':');
   await test(b,tag,kind);
  }
 }finally{await b.close()}
})();
