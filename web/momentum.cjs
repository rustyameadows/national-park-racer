// Verify race formats against the exported game without injecting game state.
// URL=http://127.0.0.1:8209/ node web/momentum.cjs [driving boosts full]
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const base=process.env.URL||'http://127.0.0.1:8209/';
const directory='qa/'+(process.env.L||'momentum');
fs.mkdirSync(directory,{recursive:true});
const modes={driving:'driving',boosts:'off',full:'on'};

async function check(browser,name){
 const format=modes[name],charged=name!=='driving',items=name==='full';
 const context=await browser.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const page=await context.newPage(),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,180))});
 const shot=state=>page.screenshot({path:directory+'/'+name+'-'+state+'.png'});
 const clock=t=>page.waitForFunction(t=>window.live?.[0]==='race'&&window.live[2]>=t,t,{timeout:145000});
 const gauge=async state=>{
  const png=await shot(state);
  return page.evaluate(async ([bytes,charged])=>{
   const img=new Image();img.src='data:image/png;base64,'+bytes;await img.decode();
   const ctx=document.createElement('canvas').getContext('2d');
   ctx.canvas.width=1280;ctx.canvas.height=720;ctx.drawImage(img,0,0);
   // The lower stack is reserved for boosts. With driving only the
   // five actual gear bars occupy that space instead.
   const y=charged?601:671;
   let completed=0;
   for(let i=0;i<5;i++){
    const [r,g,b]=ctx.getImageData(122+25*i,y+4,1,1).data;
    if(r<172&&g>182&&b>165&&g>r+37)completed++;
   }
   return {completed,time:window.live[2]};
  },[png.toString('base64'),charged]);
 };
 try{
  await page.goto(base+'?park=joshua-tree&race='+name);
  await page.locator('#options').click();
  assert.equal(await page.locator('#Items').inputValue(),format);
  assert.equal(await page.evaluate(()=>localStorage.getItem('pb.items')),null,'links leave preferences untouched');
  for(const key of ['full','boosts','driving',name]){
   await page.locator('#Items').selectOption(modes[key]);
   const hint=await page.locator('#formatHint').innerText();
   assert.ok(hint.includes({driving:'slipstreams',boosts:'No item pickups',full:'Sunburst'}[key]));
  }
  await page.locator('#Grid').selectOption('back');
  await page.locator('#AutoGas').selectOption('on');
  await shot('settings');
  await page.locator('#dismiss').click();
  await page.locator('#race').click();
  await clock(.18);
  const settings=await page.evaluate(()=>JSON.parse(window.parkSettings));
  assert.deepEqual([settings.items,settings.boosts,settings.rear_grid],[items,charged,true]);
  const grid=await gauge('grid');
  assert.equal(grid.completed,0,'start in first gear');
  await clock(6.2);
  const moving=await gauge('moving');
  assert.ok(moving.completed>=2,'Auto gas should reach third gear or higher '+JSON.stringify(moving));
  await page.keyboard.press('Shift',{delay:115});
  await page.keyboard.press('e',{delay:115});
  await clock(8.7);
  await shot('passing');
  await page.locator('#pause').click();
  await page.locator('#Touch').selectOption('yes');
  await page.locator('#keys').click();
  const labels=await page.locator('#body .controlGuide strong').allTextContents();
  assert.equal(labels.includes('Boost'),charged);
  assert.equal(labels.includes('Use an item'),items);
  const guide=await page.locator('#body').innerText();
  assert.equal(guide.includes('without boosts or items'),!charged);
  assert.equal(guide.includes('Sunburst'),items);
  assert.equal(guide.includes('random item'),items);
  assert.equal(guide.includes('Aurora Run'),items);
  assert.equal(guide.includes('earned boosts and no item pickups'),charged&&!items);
  await shot('guide');
  await page.locator('#toPause').click();
  await page.locator('#restart').click();
  await page.waitForFunction(()=>window.live?.[0]==='race'&&window.live[2]<2.5,null,{timeout:15000});
  await clock(.32);
  const pedals=await page.locator('#pedals [data-key]').evaluateAll(nodes=>nodes.map(n=>n.dataset.key));
  assert.equal(pedals.includes('Shift'),charged);
  assert.equal(pedals.includes('E'),items);
  assert.ok(['Space','W','S'].every(b=>pedals.includes(b)));
  await clock(5.2);
  await shot('touch');
  if(items){
   await page.setViewportSize({width:844,height:390});
   await clock(10.5);
   await shot('phone');
   const layout=await page.evaluate(()=>{
    const box=id=>document.getElementById(id).getBoundingClientRect();
    const {top,height}=box('frame');
    return {bottom:(box('steer').bottom-top)/height,gap:box('pedals').left-box('steer').right};
   });
   assert.ok(layout.bottom<.75&&layout.gap>0,'steering should stay clear of the speedometer and pedals');
  }
  assert.deepEqual(errors,[]);
  console.log(name,{grid,moving,pedals});
 }catch(e){
  console.error(name,errors,await page.evaluate(()=>[window.live,document.getElementById('message')?.innerText]).catch(()=>[]));
  await shot('error').catch(()=>{});
  throw e;
 }finally{await context.close()}
}
(async()=>{
 const browser=await chromium.launch(require('./probe.cjs'));
 try{
  for(const name of process.argv.length>2?process.argv.slice(2):Object.keys(modes))await check(browser,name);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
