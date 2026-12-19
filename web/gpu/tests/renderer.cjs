// The old renderer can successfully run the same physics and menu tests.
// In a hardware job require independent evidence of active WebGPU views.
const assert=require('node:assert/strict');
module.exports=async(page,views=1)=>{
 if(process.env.PARKBOUND_TEST_GPU!=='1')return;
 const read=()=>page.evaluate(()=>{
  const s=window.parkScene?.stats();
  return [s?.renderer,s?.views.length,document.querySelectorAll('canvas.park-world').length,
   s?.frames??0,!!window.parkScene?.failed];
 });
 const a=await read();
 assert.deepEqual(a.slice(0,3),['WebGPU',views,views],'The browser did not initialize the requested 3D surface');
 assert.equal(a[4],false);
 await page.waitForFunction(before=>window.parkScene.frames>before,a[3],{timeout:4000});
 if(views===2){
  // A single physics packet feeds these views, regardless of which player
  // supplies the camera. Test simultaneous contact and film on the grid.
  const wheels=await page.evaluate(async()=>{
   const {supportOffset,stainOffset,groundIndex,brakeOffset}=await import('./gpu/rolling.js');
   const [a,b]=parkScene.views;
   const snapshots=[];
   for(let i=0;i<12;i++){
    if(!a.frame[28+16*i]||!b.frame[28+16*i])continue;
    const at=supportOffset+16*i,layer=stainOffset+4*i,base=groundIndex(a.frame,i);
    const read=v=>[...v.value.subarray(at,at+16),...v.value.subarray(layer,layer+4),...v.frame.subarray(base,base+4),v.value[brakeOffset+i]];
    snapshots.push([read(a),read(b)]);
   }
   return snapshots;
  });
  assert(wheels.length>=10,'missing shared starting-grid racers');
  for(const [a,b] of wheels){
   assert(a.every(Number.isFinite));
   assert.deepEqual(a,b,'contact changed with the camera');
   assert.equal(a[19],a[20],'wrong airborne state');
   assert.equal(a[23],a[24],'wrong brake state');
   for(let k=3;k<16;k+=4)assert(a[k]>.025&&a[k]<.296,'invalid hub width '+a[k]);
  }
 }
 console.log('WebGPU active',views,'views',a[3],'frames');
};
