const {chromium}=require('playwright-core'),opt=require('./probe.cjs'),fs=require('fs'),{simulate}=require('./inputs.cjs');
const label=process.env.L||'pad',dir='qa/'+label,tag=process.env.TAG||'JOTR';
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(opt);
 const ctx=await b.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
 await ctx.addInitScript(simulate,true);
 const p=await ctx.newPage();p.setDefaultTimeout(13000);
 const ms=t=>p.waitForTimeout(t);
 let errors=[];p.on('pageerror',e=>errors.push(e.message.slice(0,176)));p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,150))});
 const shot=name=>p.screenshot({path:dir+'/'+name+'.png',timeout:20000});
 const pad=(arr,btn)=>p.evaluate(([a,b])=>window.pad(a,b),[arr,btn]);
 const log=async(s,t=220)=>{await ms(t);const x=await p.evaluate(()=>[document.activeElement?.id||document.activeElement?.dataset?.driver||'-',document.getElementById('sheet').open?activeSheet:'closed',tag,driver,window.live?.[0],window.live?.[1]]);console.log(s,...x);return x};
 const click=async(n,t=130)=>{await pad([],{[n]:1});await ms(t);await pad();await ms(140)};
 const state=desired=>p.waitForFunction(v=>window.live?.[0]===v,desired,{timeout:9400});
 try{
  await p.goto((process.env.URL||'http://127.0.0.1:8176/')+'?park='+tag);await ms(480);
  await click(3);await log('driverModal');await click(15);await click(0);await log('choose');await click(2);await log('options');
  await click(13);await click(12);await click(1);await log('close');
  await click(5);await click(4);await log('bumpers');await shot('launch');
  await click(0);await p.waitForFunction(()=>window.live?.[0]==='drive',null,{timeout:140000});await log('parked',620);await shot('parked');
  await pad([0,0,.28,-.13]);await log('gentlePan',980);await pad([0,0,.68,.05]);await log('pan',650);await pad();await ms(250);await shot('pan');
  await click(11);await log('rear',720);await shot('rear');
  await click(11,660);await log('seat',510);await shot('seat');await click(11,640);await ms(480);
  await pad([.18,0,-.44,-.11],{7:.78});await ms(880);await shot('turn');await pad([],{0:1});await ms(760);await pad();
  await click(9);await state('map');await shot('map');await click(9);await state('drive');
  await click(10);await state('walk');await shot('walk');await click(10);await state('drive');
  await click(2,710);await state('air');await pad([0,0,.4,0],{5:1});await ms(920);await pad();await shot('air');await click(1);await state('drive');
  await click(8);await log('gameMenu');await shot('menu');await click(1);await log('resume');
  await click(3);await state('tour');await log('guided');await shot('guide');await click(0);await log('takeover');
 }catch(e){console.log('FAIL',e.message.slice(0,200));await log('failed');await shot('error').catch(()=>{});process.exitCode=1}
 finally{if(errors.length)process.exitCode=1;console.log('issues',errors.length,errors.slice(0,4));await b.close()}
})();
