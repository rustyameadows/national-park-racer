// Two independent browser devices with a hole between their Gamepad slots.
// Exercise the rendered game, including the live HUD. No controller needed.
const fs=require('node:fs'),assert=require('node:assert/strict');
const {chromium}=require('playwright-core');
const base=process.env.URL||'http://127.0.0.1:8210/';
const dir='qa/'+(process.env.L||'split');
function pads(same=false){
 const devices=[];
 const hub={id:'Game Controller Hub (Vendor: 0000 Product: 0000)',mapping:'',rest:[0,0,-1,0,0,-1,0,0],count:11};
 const pro={id:'Nintendo Switch Pro Controller',mapping:'standard',rest:[0,0,0,0],count:17};
 for(const i of [0,2,3]){
  const spec=i===0&&!same?hub:pro;
  devices[i]={...spec,index:i,connected:i!==3};
 }
 window.hand=(i,b={},a=[])=>{
  const pad=devices[i];
  pad.buttons=Array.from({length:pad.count},(_,n)=>({value:b[n]||0,pressed:b[n]>.5,touched:b[n]>0}));
  pad.axes=pad.rest.map((x,n)=>a[n]??x);
 };
 for(const i of [0,2,3])window.hand(i);
 Object.defineProperty(navigator,'getGamepads',{value:()=>Array.from({length:4},(_,i)=>{
  const d=devices[i];if(!d?.connected)return null;
  d.timestamp=performance.now();return d;
 })});
 window.attach=(i,present)=>{
  const pad=devices[i];
  pad.connected=present;
  const e=new Event('gamepad'+(present?'connected':'disconnected'));
  Object.defineProperty(e,'gamepad',{value:pad});window.dispatchEvent(e);
 };
 localStorage.setItem('pb.mute','1');
}
async function check(browser,stage,format='full',same=false,code='joshua-tree'){
 fs.mkdirSync(dir,{recursive:true});
 const p=await browser.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',m=>{if(m.type()==='error'||m.text().includes('ERROR:'))errors.push(m.text().slice(0,180))});
 await p.addInitScript(pads,same);
 if(stage)await stage(p);
 const el=id=>p.locator('#'+id);
 const input=(i,b={},a=[])=>p.evaluate(([i,b,a])=>hand(i,b,a),[i,b,a]);
 const tap=async(i,n)=>{await input(i,{[n]:1});await p.waitForTimeout(155);await input(i);await p.waitForTimeout(130)};
 const wait=(t)=>p.waitForFunction(t=>window.live?.[0]==='race'&&window.live[2]>=t,t,{timeout:140000});
 async function frame(name,read=false){
  const png=await p.screenshot({path:dir+'/'+name+'.png'});
  if(!read)return;
  const result=await p.evaluate(async ([bytes,driving])=>{
   const img=new Image();img.src='data:image/png;base64,'+bytes;await img.decode();
   const c=document.createElement('canvas').getContext('2d');c.canvas.width=1280;c.canvas.height=720;
   c.drawImage(img,0,0,1280,720);
   const counter=(x,y,w,h,fn)=>{
    const {data}=c.getImageData(x,y,w,h);
    let n=0;
    for(let i=0;i<data.length;i+=4)if(fn(data[i],data[i+1],data[i+2]))n++;
    return n;
   };
   return {time:window.live?.[2],fps:window.live?.[1],sides:[25,1070].map(x=>({
    ready:counter(x+15,668,40,8,(r,g,b)=>r>233&&g>=168&&g<210&&b<97),
    gas:counter(x+30,driving?613:571,22,13,(r,g,b)=>r>220&&g>210&&b>183),
    burn:counter(x+9,684,161,4,(r,g,b)=>r>223&&g>=163&&g<210&&b<99)
   }))};
  },[png.toString('base64'),format==='driving']);
  console.log(name,JSON.stringify(result));return result.sides;
 }
 try{
  await p.goto(base+'?park='+code+'&race='+format);
  await p.waitForTimeout(350);
  await frame('desk');
  // Start side by side in the back row. On the usual middle row a
  // waiting player is pushed over the stripe by the oncoming karts.
  await el('options').click();await el('Grid').selectOption('back');await el('dismiss').click();
  await el('duo').click();await frame('lobby');
  assert.ok(await el('startPair').isDisabled());
  const left=same?1:0;
  await tap(0,left);
  await tap(0,left);
  assert.ok(await el('startPair').isDisabled(),'one controller cannot claim both seats');
  // A native pad and a bridge can mirror a button on the same frame.
  await p.evaluate(n=>{hand(0,{[n]:1});hand(2,{1:1})},left);
  await p.waitForTimeout(160);
  await p.evaluate(()=>{hand(0);hand(2)});
  await p.waitForTimeout(150);
  assert.ok(await el('startPair').isDisabled(),'a mirrored press cannot claim two seats');
  await tap(2,1);
  assert.ok(await el('startPair').isEnabled(),'two independent seats');
  await tap(2,15);
  assert.equal(await el('racer1').textContent(),'Gus');
  assert.equal(await el('racer0').textContent(),'Maple');
  await tap(2,14);
  assert.equal(await el('racer1').textContent(),'June');
  await frame('joined');
  await tap(0,same?2:3);
  assert.equal(await el('gas0').getAttribute('aria-pressed'),'true');
  assert.equal(await el('gas1').getAttribute('aria-pressed'),'false');
  await tap(0,same?2:3);
  await tap(2,9);
  await input(0,{[left]:1});
  await wait(.7);await frame('grid',true);
  await require('./gpu/tests/renderer.cjs')(p,2);
  await wait(4.3);
  let result=await frame('left-only',true);
  assert.ok(result[0].gas>37&&result[1].gas<26,'only left driver accelerated');
  if(format!=='driving'){
   assert.ok(result.every(s=>s.ready>245),'both opening charges');
   // Spend the moving kart's opening cell before drafting can fill
   // a second one. The stationary kart can't earn a road refill.
   if(same)await input(0,{1:1,6:1});else await input(0,{0:1},[0,0,1]);
   await p.waitForTimeout(315);
   result=await frame('left-boost',true);
   assert.ok(result[1].ready>245&&result[0].ready<100&&result[0].burn>120,'left trigger only spends left charge');
   await input(0,{[left]:1});
   await input(2,{1:1,7:1});await p.waitForTimeout(345);
   result=await frame('right-boost',true);
   assert.ok(result[1].ready<100&&result[1].burn>165,'right trigger spends right charge');
   await input(2,{1:1});
  }else{
   assert.ok(result.every(s=>s.ready<120));
   await input(2,{1:1});
  }
  await input(0,{[left]:1},[-.34]);await input(2,{1:1},[.35,0,.8,0]);
  await p.waitForTimeout(660);await frame('orbit');
  await input(0);await input(2);
  await tap(2,11);
  await tap(2,9);
  await el('resume').waitFor({timeout:6000});
  await el('SecondGas').selectOption('on');
  await frame('pause');await el('resume').click();
  await p.waitForTimeout(750);
  await p.evaluate(()=>attach(2,false));
  await el('stopPair').waitFor({timeout:4000});
  await p.keyboard.press('Escape');
  assert.ok(await el('startPair').isDisabled());
  await frame('missing');
  const held=await p.evaluate(()=>window.live[2]);
  await p.waitForTimeout(650);
  const after=await p.evaluate(()=>window.live[2]);
  assert.ok(after-held<.5,'unplug pauses both players');
  await p.evaluate(()=>attach(3,true));
  await tap(3,1);
  assert.ok(await el('startPair').isEnabled(),'reclaim a new slot');
  await el('startPair').click();
  await wait(after+.8);await frame('rejoined');
  await tap(0,same?9:7);
  await el('restart').waitFor({timeout:5000});
  await el('restart').click();
  await p.waitForFunction(()=>window.live?.[0]==='race'&&window.live[2]<2);
  await wait(4.9);
  result=await frame('right-only',true);
  assert.ok(result[0].gas<26&&result[1].gas>37,'right Auto gas only');
  await input(3,{7:1});await p.waitForTimeout(400);
  if(format!=='driving'){
   result=await frame('rebound-boost',true);
   assert.ok(result[0].ready>245&&result[1].ready<100&&result[1].burn>155,'replacement drives right side only');
  }
  await input(3);
  await p.setViewportSize({width:1440,height:900});
  await p.waitForTimeout(880);
  if(process.env.PARKBOUND_TEST_GPU==='1'){
   await p.waitForFunction(()=>parkScene.views.every(v=>v.hdr.width===720&&v.depth.height===810));
   assert.deepEqual(await p.evaluate(()=>Array.from(document.querySelectorAll('.park-world'),c=>[c.width,c.height])),[[720,810],[720,810]]);
  }
  await frame('resize');
  assert.deepEqual(errors,[]);
  console.log('Passed',code,format,same?'identical controllers':'Hub + Switch Pro');
 }finally{
  if(errors.length)console.error(errors.slice(0,6));
  await p.close();
 }
}
module.exports={pads,check};
if(require.main===module)(async()=>{
 const b=await chromium.launch(require('./probe.cjs'));
 try{await check(b,null,process.argv[2]||'full',process.argv.includes('same'),process.argv[3]||'joshua-tree')}finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
