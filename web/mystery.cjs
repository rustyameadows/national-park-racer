// Check what a player sees and can do in the unmodified WebGL export.
// A simulated Switch pad holds A through the first rows and taps L.
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {simulate}=require('./inputs.cjs');
const url=process.env.URL||'http://127.0.0.1:8210/';
const dir='qa/'+(process.env.L||'mystery');
fs.mkdirSync(dir,{recursive:true});

async function drive(browser,grid){
 const context=await browser.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'});
 await context.addInitScript(simulate,{id:'Nintendo Switch Pro Controller'});
 const page=await context.newPage(),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,180))});
 const wait=t=>page.waitForFunction(t=>window.live?.[0]==='race'&&window.live[2]>=t,t,{timeout:155000});
 const shot=async ()=>{
  const png=await page.screenshot();
  const counts=await page.evaluate(async bytes=>{
   const im=new Image();im.src='data:image/png;base64,'+bytes;await im.decode();
   const c=document.createElement('canvas').getContext('2d');
   c.canvas.width=1280;c.canvas.height=720;c.drawImage(im,0,0);
   const count=(x,y,w,h,test)=>{
    const p=c.getImageData(x,y,w,h).data;
    let n=0;
    for(let i=0;i<p.length;i+=4)if(test(p[i],p[i+1],p[i+2]))n++;
    return n;
   };
   // Look for a title, a dark action panel, and the colored button
   // under the title. The button disappears on activation.
   return {time:window.live[2],
    road:count(160,142,860,272,(r,g,b)=>b>118&&g>158&&g-r>49&&b-r>23&&g>=b-16),
    panel:count(111,473,131,42,(r,g,b)=>r<69&&g<69&&b>40&&b<90),
    title:count(111,474,132,21,(r,g,b)=>r>206&&g>190&&b>157),
    key:count(106,498,19,2,(r,g,b)=>Math.max(r,g,b)>148)+count(106,514,19,2,(r,g,b)=>Math.max(r,g,b)>148)};
  },png.toString('base64'));
  return {png,counts};
 };
 const save=(tag,frame)=>fs.writeFileSync(dir+'/'+grid+'-'+tag+'.png',frame.png);
 try{
  await page.goto(url+'?park=joshua-tree&race=full');
  await page.locator('#options').click();
  if(grid==='back')await page.locator('#Grid').selectOption('back');
  await page.locator('#dismiss').click();
  await page.locator('#race').click();
  const pad=use=>page.evaluate(use=>window.pad([],{1:1,4:use?1:0}),use);
  await pad(false);
  let offered=0,held=null;
  for(let t=7.3;t<17;t+=.39){
   await wait(t);
   const frame=await shot();
   const c=frame.counts;
   if(c.panel>2510&&c.title>70&&c.key>56){held=frame;save('held',frame);break}
   if(c.road>offered){offered=c.road;save('approach',frame)}
  }
  if(!held){await page.screenshot({path:dir+'/'+grid+'-empty.png'});throw Error('No usable item in the first rows')}
  await pad(true);
  await page.waitForTimeout(225);
  await pad(false);
  const spent=await shot();
  save('used',spent);
  console.log(grid,{offered,held:held.counts,used:spent.counts});
  assert.ok(offered>100,'visible teal pins on the approach');
  assert.ok(spent.counts.panel>2550&&spent.counts.key<held.counts.key*.55,'L uses the item while A remains down');
  assert.deepEqual(errors,[]);
 }finally{await context.close()}
}
(async()=>{
 const browser=await chromium.launch(require('./probe.cjs'));
 try{for(const grid of process.argv.length>2?process.argv.slice(2):['back'])await drive(browser,grid)}
 finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
