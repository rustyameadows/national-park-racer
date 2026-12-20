// node web/hub.cjs path/to/export. Reproduce a Chromium Gamepad with
// both trigger axes pinned at 0. Only the launcher's virtual ABS channels
// can activate the two trigger lamps, race charge or Explore boost.
const {chromium}=require('playwright-core');
const {spawn}=require('node:child_process'),{once}=require('node:events');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {simulate}=require('./inputs.cjs'),{race,profiles}=require('./racing.cjs');
const out='qa/'+(process.env.L||'hub-test');
fs.mkdirSync(out,{recursive:true});

async function explore(browser,hub){
 const ctx=await browser.newContext({viewport:{width:1280,height:720}});
 await ctx.addInitScript(simulate,profiles.hub);
 await ctx.addInitScript(()=>localStorage.setItem('pb.mute','1'));
 const p=await ctx.newPage(),errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',m=>{if(m.type()==='error'||m.text().includes('ERROR:'))errors.push(m.text().slice(0,160))});
 const wait=t=>p.waitForTimeout(t);
 const pad=(buttons={},axes=[])=>p.evaluate(([a,b])=>window.pad(a,b),[axes,buttons]);
 const lamps=async value=>{
  hub.write(value);
  await p.waitForFunction(mask=>[6,7].every((i,j)=>document.getElementById('lamp'+i).classList.contains('on')===!!(mask&(1<<j))),value,{timeout:3500});
 };
 const shot=async(label,expectBoost)=>{
  const png=await p.screenshot({path:out+'/explore-'+label+'.png'});
  const result=await p.evaluate(async encoded=>{
   const img=new Image();img.src='data:image/png;base64,'+encoded;await img.decode();
   const c=document.createElement('canvas');c.width=1280;c.height=720;
   const g=c.getContext('2d');g.drawImage(img,0,0);
   const {data}=g.getImageData(1164,602,80,25);
   let gold=0;
   for(let i=0;i<data.length;i+=4)if(data[i]>206&&data[i+1]>140&&data[i+1]<224&&data[i+2]<118)gold++;
   return {gold,position:window.live[2],state:window.live[0]};
  },png.toString('base64'));
  assert.equal(result.state,'drive');
  assert.equal(result.gold>780,expectBoost,label+' '+JSON.stringify(result));
  console.log('Explore',label,result);return result.position;
 };
 try{
  await p.goto(hub.url+'?park=joshua-tree');
  await p.waitForFunction(()=>navigator.serviceWorker?.controller);
  await p.reload();
  // A trigger already held when opening the test must be released first.
  hub.write(3);
  await p.locator('#help').click();await p.locator('#checkPad').click();
  await p.waitForFunction(()=>document.getElementById('padStatus').textContent.includes('via local Hub'));
  assert.equal(await p.locator('.padLights .on').count(),0);
  await lamps(0);await wait(100);
  for(const i of [1,3,2,0,2,1,0])await lamps(i);
  // The live diagrams must continue to read the Hub even when the browser
  // sends two stuck axes. Expect the printed Switch labels in each view.
  await p.click('#showDiagram');
  for(const angle of ['top','back']){
   await p.click('#angle'+angle);
   for(const [mask,legend] of [[1,'ZL'],[3,'ZL,ZR'],[2,'ZR'],[0,'']]){
    hub.write(mask);
    await p.waitForFunction(want=>Array.from(document.querySelectorAll('#detailArt .lit text'),
     node=>node.textContent).join(',')===want,legend,{timeout:3500});
   }
  }
  await p.click('#shrinkPad');
  await lamps(0);
  console.log('PASS Hub ZL and ZR in top and rear views');
  await pad({0:1,4:1,5:1},[.25,0,0,-.67,.75]);await lamps(3);
  assert.deepEqual(await p.locator('.padLights .on').evaluateAll(els=>els.map(e=>e.id)),['lamp0','lamp4','lamp5','lamp6','lamp7']);
  await pad();await lamps(0);
  await p.evaluate(()=>window.plug(false));await p.waitForFunction(()=>!document.getElementById('padStatus').classList.contains('good'));
  await p.evaluate(()=>window.plug(true));await p.waitForFunction(()=>document.getElementById('padStatus').textContent.includes('via local Hub'));
  await lamps(1);await lamps(0);
  await p.locator('#checkDone').click();await p.locator('#dismiss').click();
  await p.locator('#launch').click();
  await p.waitForFunction(()=>window.live?.[0]==='drive'&&window.parkGamepads()[0].localHub,null,{timeout:150000});
  const start=await shot('parked',false);
  for(const bit of [1,2]){hub.write(bit);await wait(720);hub.write(0);await wait(430)}
  assert.ok(Math.abs(await shot('triggers-only',false)-start)>.3,'the triggers must launch a parked kart');
  // Steer away from the ranger station before the first burst.
  await pad({0:1},[.72]);await wait(730);await shot('throttle',false);
  hub.write(1);await wait(55);hub.write(0);await wait(280);await pad({0:1});await shot('ZL-tap',true);
  await wait(1850);await shot('tap-ended',false);
  hub.write(2);await wait(2300);await shot('ZR-held',true);
  await pad({0:1,1:1});await wait(380);await shot('brake',false);
  hub.write(0);await pad();await wait(300);
  await pad({0:1,3:1});await wait(560);await shot('Y',true);
  await pad();await p.locator('#pause').click();await p.locator('#resume').waitFor();
  hub.write(1);await wait(330);await p.locator('#resume').click();await wait(680);
  await pad({0:1});await wait(390);await shot('resume-held',false);
  hub.write(0);await wait(210);hub.write(1);await wait(350);await shot('rearmed',true);
  assert.deepEqual(errors,[]);
 }finally{hub.write(0);await ctx.close()}
}
(async()=>{
 const game=path.resolve(process.argv[2]||path.join(__dirname,'dist'));
 assert.ok(fs.existsSync(path.join(game,'index.html')),'Pass the web export directory');
 const child=spawn('python3',['-B',path.join(__dirname,'test_local.py'),'--fixture',game],{stdio:['pipe','pipe','inherit']});
 let browser;
 try{
  const url=String((await once(child.stdout,'data'))[0]).trim();
  const hub={url,write:state=>child.stdin.write(state+'\n')};
  browser=await chromium.launch(require('./probe.cjs'));
  await explore(browser,hub);
  await race(browser,'hub',hub);
 }finally{child.stdin.end();await browser?.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
