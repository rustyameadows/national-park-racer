// Record the actual WebGPU view for each departure. The first lens in
// each array is an establishing view. The rest follow itineraries.js.
// Run against a local game. OUT points at a review folder, not the checkout.
const {chromium}=require('playwright-core');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const sets=require('./lenses.json');
const {URL:base='http://127.0.0.1:8216/',OUT='qa/desert-cards',TAG}=process.env;
const pages=path.join(OUT,'places');

async function capture(browser,code,poses){
 const p=await browser.newPage({viewport:{width:1440,height:810},serviceWorkers:'block'});
 const errors=[];
 p.on('pageerror',e=>errors.push(String(e)));
 p.on('console',e=>{if(e.type()==='error'||e.text().includes('ERROR:'))errors.push(e.text().slice(0,184))});
 await p.addInitScript(()=>{
  localStorage.setItem('pb.quality','high');
  localStorage.setItem('pb.mute','1');
 });
 await p.goto(base+'?park='+code+'&renderer=gpu');
 await p.locator('#launch').click();
 await p.waitForFunction(()=>window.ready&&window.parkScene?.frames>3,null,{timeout:75000});
 await require('../../tests/renderer.cjs')(p);
 const stops=await p.evaluate(()=>{
  const s=window.parkScene,v=s.views[0],draw=v.render.bind(v);
  v.render=function(packet){
   if(window.tripod){
    const [x,z,u,w,height,pitch,fov]=window.tripod;
    const f=packet.screens[0],h=Math.atan2(u-x,z-w),t=pitch*Math.PI/180;
    const a=Math.sin(h),b=Math.cos(h),c=Math.sin(t),d=Math.cos(t);
    f[28]=0;f[1]=fov;
    f.set([b,-a*c,-a*d,f[35],0,d,-c,f[39]+height,a,b*c,b*d,f[43]],16);
   }
   return draw(packet);
  };
  return s.roam.waypoints.map(q=>q.name);
 });
 assert.equal(stops.length+1,poses.length);
 for(const [i,pose] of poses.entries()){
  const [x,z]=pose;
  assert(await p.evaluate(async pose=>{
   const [x,z,u,w]=pose;
   window.tripod=null;
   const ok=await parkScene.roam.travel(x,z,Math.atan2(u-x,z-w));
   window.tripod=pose;
   return ok;
  },pose),'Unsafe camera at '+x+', '+z);
  await p.waitForTimeout(630);
  await p.waitForFunction(()=>{
   const r=parkScene.roam;
   return !r.working&&!r.refreshAt&&r.background===0&&!r.viewQueue.length;
  },null,{timeout:11000});
  const data=await p.evaluate(async hero=>{
   const s=parkScene,r=s.roam,v=s.views[0],m=r.summary();
   if(m.failed||m.error||s.failed)throw Error(m.error||'Lost terrain');
   const frame=await new Promise((resolve,reject)=>{v.shot={resolve,reject}});
   const photo=await createImageBitmap(frame);
   const sizes=hero?[1280,384]:[1280];
   return sizes.map(width=>{
    const c=document.createElement('canvas');
    c.width=width;c.height=width*9/16;
    const g=c.getContext('2d');
    g.imageSmoothingQuality='high';
    g.drawImage(photo,0,0,c.width,c.height);
    return c.toDataURL('image/webp',.915);
   });
  },i===0);
  assert.deepEqual(errors,[]);
  for(const [j,url]of data.entries()){
   assert(url.startsWith('data:image/webp;base64,'));
   const file=i?path.join(pages,code+'-'+(i-1)+'.webp'):path.join(OUT,code+(j?'-thumb':'')+'.webp');
   fs.writeFileSync(file,Buffer.from(url.split(',')[1],'base64'));
  }
  console.log(code,i,stops[i-1]||'Establishing view');
 }
 await p.close();
}
(async()=>{
 fs.mkdirSync(pages,{recursive:true});
 const browser=await chromium.launch(require('../../../probe.cjs'));
 try{
  for(const k of (TAG?[TAG]:Object.keys(sets)))await capture(browser,k,sets[k]);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
