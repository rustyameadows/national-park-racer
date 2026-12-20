// Read actual WebGPU cheek and paw roots. Compare to CPU interpolation
// through every mouth and grip pose in the shipped compressed cast.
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
  await page.evaluate(()=>{chooseDriver(2);start('race')});
  await page.waitForFunction(()=>window.ready&&parkScene?.frames>12&&parkScene.assets.ready.size===12,null,{timeout:85000});
  await require('./renderer.cjs')(page);
  const rows=await page.evaluate(async()=>{
   const {loadBlock}=await import('./gpu/io.js');
   const {groomPipeline,fineCoat}=await import('./gpu/groom.js');
   const {device,assets}=parkScene;
   const pipe=(await groomPipeline(device)).follow;
   const scramble=x=>{
    x=Math.imul(x^(x>>>16),0x7feb352d);
    x=Math.imul(x^(x>>>15),0x846ca68b);
    return (x^(x>>>16))>>>0;
   };
   const result=[];
   const weights=new Float32Array(assets.cast.weights);
   const buf=device.createBuffer({size:weights.byteLength,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});
   for(let id=0;id<12;id++){
    const info=assets.ready.get(id);
    const {name,files,moving,start,shapes,vb,ib,morph}=info;
    if(!moving){
     if(![2,8].includes(id)||info.fuzz)throw Error('missing roots on '+name);
     continue;
    }
    const [vertex,index,delta,nap]=await Promise.all(['vb','ib','morph','nap'].map(k=>loadBlock(device,files[k],0,k)));
    const refs=new Uint32Array(nap.buffer),pos=new Float32Array(vertex.buffer),tri=new Uint32Array(index.buffer),shift=new Float32Array(delta.buffer);
    if(refs.length!==moving*2||!info.fuzz)throw Error('invalid dynamic coat '+name);
    const src=device.createBuffer({size:nap.byteLength,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});
    device.queue.writeBuffer(src,0,nap);
    // A second output keeps this test independent of concurrent race draws.
    const motion=fineCoat(device,pipe,info,vb,ib,morph,src);
    const read=device.createBuffer({size:moving*16,usage:GPUBufferUsage.MAP_READ|GPUBufferUsage.COPY_DST});
    let worst=0,checks=0;
    const seen=new Set(),changed=new Set();
    const full=Math.max(...shapes.filter(s=>[1,3,8].includes(s[2])).map(s=>s[2]));
    for(let j=0;j<=full;j++){
     weights.fill(0);
     if(j)for(const [,offset,n] of shapes){
      if(n===8||n===3)weights[offset+(j-1)%n]=1;
      else if(n===1)weights[offset]=1;
     }
     device.queue.writeBuffer(buf,0,weights);
     const cmd=device.createCommandEncoder();
     const pass=cmd.beginComputePass();
     motion.update(pass,buf,moving);
     pass.end();
     cmd.copyBufferToBuffer(motion.roots,0,read,0,moving*16);
     device.queue.submit([cmd.finish()]);
     await read.mapAsync(GPUMapMode.READ);
     const bytes=read.getMappedRange(),xyz=new Int16Array(bytes),signed=new Int8Array(bytes),color=new Uint8Array(bytes);
     for(let k=0;k<moving;k++){
      const index=16*k+8,actor=xyz[8*k+3];
      const l2=signed[index]**2+signed[index+1]**2+signed[index+2]**2;
      if(l2<15600||l2>16600||signed[index+3]!==refs[2*k+1]>>>24||color[index+7]<61)
       throw Error('bad normal, shade or length '+[name,k,j,l2]);
      if(k%13!==0&&k!==moving-1)continue;
      const t=refs[2*k],bits=scramble(refs[2*k+1]&0xffffff);
      let a=((bits&65535)+.5)/65536,b=((bits>>>16)+.5)/65536;
      if(a+b>1){a=1-a;b=1-b}
      const v=[tri[t],tri[t+1],tri[t+2]],mix=[a,b,1-a-b];
      const sums=[0,0,0];
      for(let m=0;m<3;m++){
       const p=8*v[m],h=pos[p+6],n=h%16,offset=Math.floor(h/16);
       if(vertex[p*4+28]!==21||vertex[p*4+30]+256*vertex[p*4+31]!==actor||![1,3,8].includes(n))throw Error('wrong actor on '+name);
       seen.add(actor);
       for(let c=0;c<3;c++){
        let move=0;
        for(let i=0;i<n;i++)move+=shift[8*(pos[p+5]+i)+c]*weights[offset+i];
        sums[c]+=(pos[p+c]+move)*mix[m];
        if(Math.abs(move)>.0001)changed.add(actor);
       }
      }
      for(let i=0;i<3;i++)worst=Math.max(worst,Math.abs(xyz[8*k+i]-sums[i]*16384));
      checks++;
     }
     read.unmap();
    }
    if(worst>.51||!seen.size||seen.size!==changed.size)throw Error('detached hair on '+[name,worst,seen.size,changed.size]);
    result.push({name,moving,checks,parts:seen.size,worst});
    motion.roots.destroy();src.destroy();read.destroy();
   }
   buf.destroy();
   return result;
  });
  assert.equal(rows.length,10);
  assert.deepEqual(errors,[]);
  const total=k=>rows.reduce((s,r)=>s+r[k],0);
  console.log('PASS',total('moving'),'moving fibres,',total('checks'),'attachments across',total('parts'),'meshes. Max position error',Math.max(...rows.map(r=>r.worst))/16384);
 }catch(e){console.error(e,errors.slice(0,4));process.exitCode=1}
 finally{await browser.close()}
})();
