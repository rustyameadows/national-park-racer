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
 console.log('WebGPU active',views,'views',a[3],'frames');
};
