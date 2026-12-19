// A pre-release check for the whole picker, including the smaller screens.
const {chromium}=require('playwright-core');
const fs=require('node:fs'),assert=require('node:assert/strict');
const {URL:base='http://127.0.0.1:8216/',L='paddock'}=process.env;
const dir='qa/'+L;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{
  for(const [width,height] of [[1536,864],[972,694],[390,844],[844,390],[360,640]]){
   const ctx=await browser.newContext({viewport:{width,height},hasTouch:width<=844});
   const p=await ctx.newPage();
   const errors=[];
   p.on('pageerror',e=>errors.push(e.message));
   p.on('response',r=>{if(!r.ok())errors.push(r.status()+' '+r.url())});
   const shot=name=>p.screenshot({path:dir+'/'+width+'-'+name+'.png'});
   const click=selector=>width<=844?p.tap(selector):p.click(selector);
   p.setDefaultTimeout(5800);
   try{
    await p.goto(base);
    for(let i=0;i<12;i++){
     await click('#driver');
     const opts=p.locator('[data-driver]');
     assert.equal(await opts.count(),12);
     if(i===0){
      await p.evaluate(()=>Promise.all([...document.querySelectorAll('[data-driver] img')].map(img=>img.decode())));
      assert.deepEqual(await p.locator('[data-driver] img').evaluateAll(els=>els.map(img=>img.naturalWidth)),Array(12).fill(416));
      await shot('drivers');
     }
     await click('[data-driver="'+i+'"]');
     const [current,face,kart,w,name]=await p.evaluate(async()=>{
      const a=document.getElementById('face'),b=document.getElementById('kart');
      await Promise.all([a.decode(),b.decode()]);
      return [driver,a.getAttribute('src'),b.getAttribute('src'),b.naturalWidth,document.getElementById('who').textContent];
     });
     assert.equal(i,current);
     assert.deepEqual([face,kart,w],['art/face_'+i+'.webp','art/kart_'+i+'.webp',1152]);
     assert.ok(name.length>2);
     const clashes=await p.evaluate(()=>{
      const r=document.getElementById('kart').getBoundingClientRect();
      const conflicts=[];
      if(Math.min(r.width,r.height)<110)conflicts.push('Invisible kart');
      for(const selector of ['header','#connectPad','.place','.modes','footer']){
       const b=document.querySelector(selector).getBoundingClientRect();
       if(Math.min(r.right,b.right)-Math.max(r.left,b.left)>1&&
          Math.min(r.bottom,b.bottom)-Math.max(r.top,b.top)>1)conflicts.push(selector);
      }
      return conflicts;
     });
     assert.deepEqual(clashes,[],name+' at '+width+' × '+height);
     if([0,4,6,10].includes(i))await shot(name);
    }
    assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth>window.innerWidth),false);
    assert.deepEqual(errors,[]);
    console.log(width,height,'all 12 drivers');
   }catch(e){await shot('problem');throw e}
   finally{await ctx.close()}
  }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
