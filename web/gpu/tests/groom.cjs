// Compare the real driver's one-time GPU dispatch with an independent JS
// evaluation on the actual triangle and root buffers. Run on a whole grid.
const assert=require('node:assert/strict');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/',TAG='JOTR'}=process.env;
(async()=>{
 const browser=await chromium.launch(require('../../probe.cjs'));
 const page=await browser.newPage({viewport:{width:1280,height:720},serviceWorkers:'block'});
 const errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,200))});
 try{
  await page.addInitScript(()=>localStorage.setItem('pb.mute','1'));
  await page.goto(base+'?park='+TAG+'&renderer=gpu');
  await page.evaluate(()=>{chooseDriver(8);start('race')});
  await page.waitForFunction(()=>window.ready&&parkScene?.frames>30,null,{timeout:85000});
  await require('./renderer.cjs')(page);
  const result=await page.evaluate(async()=>{
   const {loadBlock}=await import('./gpu/io.js');
   const scene=parkScene,device=scene.device;
   const scramble=x=>{
    x=Math.imul(x^(x>>>16),0x7feb352d);
    x=Math.imul(x^(x>>>15),0x846ca68b);
    return (x^(x>>>16))>>>0;
   };
   const rows=[];
   for(let id=0;id<12;id++){
    const {guides,name,parts,files,start,coats}=scene.assets.ready.get(id);
    if(!guides){
     if(coats||id!==8)throw Error('unexpected smooth coat '+name);
     continue;
    }
    const read=device.createBuffer({size:guides*16,usage:GPUBufferUsage.MAP_READ|GPUBufferUsage.COPY_DST});
    const cmd=device.createCommandEncoder();
    cmd.copyBufferToBuffer(coats,0,read,0,guides*16);
    device.queue.submit([cmd.finish()]);
    const [vertices,indices,table]=await Promise.all(['vb','ib','roots'].map(k=>loadBlock(device,files[k],0,k)));
    await read.mapAsync(GPUMapMode.READ);
    const data=read.getMappedRange(),xyz=new Int16Array(data),colors=new Uint8Array(data),normal=new Int8Array(data);
    const runs=new Uint32Array(table.buffer),ib=new Uint32Array(indices.buffer),p=new Float32Array(vertices.buffer);
    let checked=0,worst=0;
    if(runs[0]!==guides||runs[1]!==start||runs[2]!==id)throw Error('bad root table '+name);
    for(let i=0;i<guides;i++){
     const pose=xyz[8*i+3];
     const j=i*16+8;
     const axis=normal[j]**2+normal[j+1]**2+normal[j+2]**2;
     if(pose<start||pose>=start+parts||normal[j+3]<5||axis<15600||axis>16600||colors[j+7]<41)
      throw Error('invalid fibre '+[name,i,pose,axis,normal[j+3],colors[j+7]]);
     if(i%101!==0&&i!==guides-1)continue;
     checked++;
     const k=i*runs[3]%guides;
     let run=2,high=runs.length/3;
     while(run+1<high){
      const m=(run+high)>>1;
      if(runs[3*m]>k)high=m;else run=m;
     }
     const t=runs[3*run+1],seed=runs[3*run+2]+k-runs[3*run],bits=scramble(seed);
     let x=((bits&65535)+.5)/65536,y=((bits>>>16)+.5)/65536;
     if(x+y>1){x=1-x;y=1-y}
     const triangle=[ib[t],ib[t+1],ib[t+2]];
     if(triangle.some(a=>vertices[32*a+28]!==21||vertices[32*a+30]+256*vertices[32*a+31]!==pose))
      throw Error('wrong body '+[name,i]);
     const interpolate=f=>x*f(triangle[0])+y*f(triangle[1])+(1-x-y)*f(triangle[2]);
     for(let a=0;a<3;a++)worst=Math.max(worst,Math.abs(xyz[8*i+a]-interpolate(v=>p[8*v+a])*16384));
     for(let a=0;a<4;a++)if(Math.abs(colors[j+4+a]-interpolate(v=>vertices[32*v+16+a]))>.508)throw Error('wrong color '+[name,i]);
    }
    read.unmap();read.destroy();
    rows.push({name,guides,checked,worst});
   }
   return rows;
  });
  assert.equal(result.length,11);
  const guides=result.reduce((a,r)=>a+r.guides,0),checked=result.reduce((a,r)=>a+r.checked,0);
  const worst=Math.max(...result.map(r=>r.worst));
  assert(worst<.51,'root coordinates diverged by '+worst+' units');
  assert(guides>1_300_000);
  assert.deepEqual(errors,[]);
  console.log('PASS',guides,'fibres,',checked,'triangle and color checks, max position error',worst/16384);
 }catch(e){console.error(e,errors.slice(0,4));process.exitCode=1}
 finally{await browser.close()}
})();
