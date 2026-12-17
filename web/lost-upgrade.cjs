// Pre-existing local journal fixtures in clean offscreen contexts. Never
// change progress in the player's browser. Only use real inputs after load.
const {chromium}=require('playwright-core'), assert=require('node:assert/strict');
const base=process.env.URL||'http://127.0.0.1:8176/';
const origin=new URL(base).origin;
const cases=[
 ['JOTR',113,1,2,false,[1,0,0]], // hat on shelf and both other finds in bag
 ['OLYM',967,3,0,true,[1,1,1]], // all returned, muted
 ['YOSE',448,3,0,false,[1,1,1]], // replay with all patches
];
const key=tag=>'pb.lost2.'+tag;
async function migrate(browser){
 const ctx=await browser.newContext({viewport:{width:1280,height:720},storageState:{
  cookies:[],origins:[{origin,localStorage:cases.map(([tag,flags])=>({name:'pb.lost.'+tag,value:String(flags)}))}]
 }});
 const p=await ctx.newPage(),issues=[];
 p.on('pageerror',e=>issues.push(e.message.slice(0,180)));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))issues.push(e.text().slice(0,160))});
 const read=tag=>p.evaluate(k=>JSON.parse(localStorage.getItem(k)),key(tag));
 try{
  for(const [tag,flags,returned,bag,quiet,patches] of cases){
   await p.goto(base+'?park='+tag);
   await p.locator('#launch').click();
   await p.waitForFunction(()=>window.live?.[0]==='drive',null,{timeout:120000});
   const b=await read(tag);
   assert.equal(b.version,2);
   assert.equal(b.returned,returned);assert.deepEqual(b.awards,patches);
   assert.equal(b.pockets.reduce((n,v)=>n+v,0),bag);assert.equal(b.quiet,quiet);
   assert.equal(b.turns.filter(x=>x<0).length,flags===448?0:3);
   assert.equal(await p.evaluate(t=>localStorage.getItem('pb.lost.'+t),tag),String(flags));
   if(bag){
    assert.deepEqual(b.recent,[1,2]);
    await p.keyboard.press('l');
    await p.waitForFunction(()=>window.live?.[0]==='map');
    await p.keyboard.press('i');
    await p.waitForFunction(()=>window.live?.[0]==='drive');
    await p.keyboard.down('w');
    try{await p.waitForFunction(k=>JSON.parse(localStorage.getItem(k)).returned===3,key(tag),{timeout:8000})}
    finally{await p.keyboard.up('w')}
    const after=await read(tag);
    assert.deepEqual(after.shelf,[0,1,2]);
    assert.equal(after.best,2);
    assert.equal(after.bonuses,0);
   }else{
    await p.keyboard.press('l');
    await p.waitForFunction(()=>window.live?.[0]==='map');
    await p.keyboard.press('i');
    await p.waitForFunction(()=>window.live?.[0]==='drive');
    await p.keyboard.down('w');
    try{await p.waitForFunction(k=>JSON.parse(localStorage.getItem(k)).recent.length===1,key(tag),{timeout:8000})}
    finally{await p.keyboard.up('w')}
    assert.equal((await read(tag)).returned,3);
   }
   console.log('PASS',tag,'previous',flags,'restored',returned,'returns',bag,'carried','quiet',quiet,'still playable');
  }
  assert.deepEqual((await read('JOTR')).shelf,[0,1,2]);
  assert.deepEqual(issues,[]);
 }finally{await ctx.close()}
}
(async()=>{
 const browser=await chromium.launch(require('./probe.cjs'));
 try{await migrate(browser)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
