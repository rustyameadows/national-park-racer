// Examine the exact vertex records handed to the wheel-history pass.
// No change to the world, packet, pose, controls or render result.
const assert=require('node:assert/strict'),fs=require('node:fs');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',L='prints'}=process.env;
const dir='qa/'+L;
fs.mkdirSync(dir,{recursive:true});
(async()=>{
 const b=await chromium.launch(require('../../probe.cjs'));
 const p=await b.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const shot=name=>p.screenshot({path:dir+'/'+name+'.png'});
 const errors=[];
 p.on('pageerror',e=>errors.push(e.message));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,211))});
 try{
  await p.addInitScript(()=>localStorage.setItem('pb.mute','1'));
  await require('./keyboard.cjs')(p);
  await p.goto(base+'?park=joshua-tree&renderer=gpu&place=skull-rock');
  await p.evaluate(()=>{chooseDriver(0);weather=0;start('drive')});
  await p.waitForFunction(()=>window.ready&&parkScene?.frames>30,null,{timeout:75000});
  await require('./renderer.cjs')(p);
  await p.evaluate(async()=>{
   const {stainOffset,supportOffset,brakeOffset,groundIndex}=await import('./gpu/rolling.js');
   const v=parkScene.views[0],draw=v.wakes.draw,queue=parkScene.device.queue,write=queue.writeBuffer;
   window.footSamples=[];
   let records=null,weathered=0;
   queue.writeBuffer=function(target,offset,vertices,begin,size){
    if(target===v.wakes.buffer&&records){
     for(let i=begin;i<begin+size;i+=8){
      if(vertices[i+4]===0)records.push(vertices[i+7]);
      else if(vertices[i+4]<0)weathered++;
     }
    }
    return write.apply(this,arguments);
   };
   v.wakes.draw=function(){
    records=[];weathered=0;
    const result=draw.apply(this,arguments);
    const airborne=v.frame[7],widths=Array.from(v.value.slice(supportOffset,supportOffset+16));
    const sample={time:v.frame[2],speed:v.frame[4],surface:v.frame[13],airborne,records,weathered,widths,brake:v.value[brakeOffset],signal:v.frame[groundIndex(v.frame,0)+3],
     coat:Array.from(v.value.slice(stainOffset,stainOffset+4))};
    window.footSamples.push(sample);
    records=null;
    return result;
   };
  });
  await p.keyboard.down('w');
  await p.waitForFunction(()=>footSamples.filter(s=>s.records.length===2).length>12,null,{timeout:15000});
  await shot('takeoff');
  await p.keyboard.down('Space');
  await p.waitForTimeout(90);
  await p.keyboard.up('Space');
  await p.waitForFunction(()=>footSamples.at(-1)?.airborne>.16,null,{timeout:3000});
  await shot('hop');
  await p.waitForFunction(()=>footSamples.at(-1)?.airborne<.02,null,{timeout:5000});
  await p.waitForTimeout(645);
  await p.keyboard.up('w');
  await shot('landing');
  await p.keyboard.down('s');
  await p.waitForFunction(()=>footSamples.at(-1)?.brake>.69,null,{timeout:4000});
  await shot('braking');
  await p.keyboard.up('s');
  await p.waitForFunction(()=>footSamples.at(-1)?.brake<.05,null,{timeout:4000});
  // Turn to look back at the prints after the old 144-frame window.
  await p.mouse.move(130,273);await p.mouse.down();
  await p.mouse.move(1080,384,{steps:32});await p.mouse.up();
  await p.waitForFunction(()=>footSamples.at(-1)?.speed<1,null,{timeout:20000});
  const count=await p.evaluate(()=>footSamples.length);
  await p.waitForFunction(n=>footSamples.length>=n+187,count,{timeout:30000});
  await shot('return');
  const log=await p.evaluate(()=>footSamples);
  assert(log.slice(-157).every(r=>r.records.length===0),'stationary wheel laid ink');
  assert(log.at(-1).weathered>12,'tracks vanished while parked');
  fs.writeFileSync(dir+'/contacts.json',JSON.stringify(log));
  const air=log.filter(s=>s.airborne>.087);
  assert(air.length>4);
  const first=log.indexOf(air[0]),last=log.indexOf(air.at(-1));
  assert(air.every(s=>!s.records.length),'new print while unsupported');
  assert(!log[last+1].records.length,'skid across landing gap');
  assert(log.slice(last+2).some(s=>s.records.length===2),'no print after landing');
  for(const s of log){
   assert(s.widths.every(Number.isFinite));
   assert.equal(s.airborne,s.coat[3]);
   assert.equal(s.signal,s.brake);
   for(let j=0;j<4;j++){
    const [x,y,z,w]=s.widths.slice(j*4,j*4+4);
    assert(Math.abs(x)>.44&&Math.abs(x)<.82&&Math.abs(z)>.55&&Math.abs(z)<1);
    assert(Math.abs(y)<.38&&w>.039&&w<.21);
   }
  }
  assert.deepEqual(errors,[]);
  console.log('PASS same-frame wheel centres, separate hub widths, airborne gap, resumed prints',first,air.length,log.length-last-1,
   Math.max(...air.map(s=>s.airborne)),log[0].coat,log.at(-1).coat);
 }catch(e){console.error('FAIL',e.stack,errors.slice(0,3));await shot('failed').catch(()=>{});process.exitCode=1}
 finally{await b.close()}
})();
