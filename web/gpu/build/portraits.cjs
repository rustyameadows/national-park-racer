// Optional art export. Start a local release, then run with CHROMIUM and URL.
// This pass visits the actual studio and intercepts the shaders for its private
// tab. We keep the 4x MSAA coverage, remove the studio sweep and tone map once.
// No photographic masks, compositing or separate geometry for the menu.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {chromium}=require('playwright-core');
const {URL:base='http://127.0.0.1:8216/'}=process.env;
const out=path.resolve(process.argv[2]||'portraits');
const clean=async(p,filename,changes)=>{
 await p.route('**/gpu/'+filename,async route=>{
  const response=await route.fetch();
  let body=await response.text();
  for(const [from,to] of changes){
   assert.ok(body.includes(from),'Studio shader changed, review '+from);
   body=body.replace(from,to);
  }
  await route.fulfill({response,body});
 });
};
async function portrait(face){
 const stage=window.parkScene,who=stage.status.driver,view=stage.views[0],actor=stage.assets.cast.drivers[who];
 if(!actor.head)throw Error('Rebuild cast.json to include head counts');
 const original=view.render;
 // Use the artist's seated pose. Face portraits exclude the kart and luggage.
 view.render=function(state){
  const f=state.screens[0];
  if(face)f.fill(0,220+(actor.start+actor.head)*12,220+(actor.start+actor.parts)*12);
  const span=face?[1.82,2.06,2.08,1.68,1.66,2.15,1.85,1.81,1.96,2.09,1.93,1.86][who]:1.04;
  f[1]=Math.atan(Math.tan(f[1]*Math.PI/360)*span)*360/Math.PI;
  if(face)f[23]+=[.12,.32,.16,.1,.06,.26,.12,.06,.08,.19,.17,.16][who];
  original.call(this,state);
 };
 let blob;
 try{blob=await new Promise((resolve,reject)=>{view.shot={resolve,reject}})}
 finally{view.render=original}
 const frame=await createImageBitmap(blob),w=frame.width,h=frame.height;
 const c=document.createElement('canvas');c.width=w;c.height=h;
 const ctx=c.getContext('2d');ctx.drawImage(frame,0,0);
 const pixels=ctx.getImageData(0,0,w,h).data;
 let top=h,bottom=0,left=w,right=0;
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  if(pixels[4*(w*y+x)+3]<24)continue;
  top=Math.min(top,y);bottom=Math.max(bottom,y);
  left=Math.min(left,x);right=Math.max(right,x);
 }
 if(top<2||bottom>=h-2||left<2||right>=w-2||bottom-top<128||right-left<128)
  throw Error('Clipped '+who+' '+face+' '+JSON.stringify({top,bottom,left,right,w,h}));
 const size=face?416:1152;
 const result=document.createElement('canvas');result.width=size;result.height=size;
 const lens=result.getContext('2d');
 lens.imageSmoothingQuality='high';
 const scale=size/(Math.max(right-left+1,bottom-top+1)*(face?1.033:1.047));
 lens.drawImage(frame,(size-scale*(left+right+1))*.5,(size-scale*(top+bottom+1))*.5,w*scale,h*scale);
 frame.close();
 return {url:result.toDataURL('image/webp',face?.948:.935),bounds:[left,top,right,bottom]};
}
async function main(){
 fs.mkdirSync(out,{recursive:true});
 const browser=await chromium.launch(require('../../probe.cjs'));
 try{
  const page=await browser.newPage({serviceWorkers:'block',viewport:{width:2560,height:1440}});
  page.on('pageerror',e=>console.error(e));
  page.on('console',m=>{if(m.type()==='error')console.error(m.text().slice(0,350))});
  await clean(page,'main.js',[
   ["alphaMode:'opaque'","alphaMode:'premultiplied'"],
   ['p[i+3]=255;',''],
   ['p.setPipeline(this.site||openSky?this.parkSky:this.pipes.sky);p.draw(3);',''],
   ['const visibleHome=!this.site','const visibleHome=!studio&&!this.site']
  ]);
  await clean(page,'post.wgsl',[
   ['let uv=p.xy/u.range.yz;',`let uv=p.xy/u.range.yz;
    let alpha=textureLoad(hdr,vec2i(p.xy),0).a;
    if(alpha<.001){return vec4f(0.);}`],
   ['x*=vec3f(ambient','x/=alpha; x*=vec3f(ambient'],
   ['vec3f(1.)),1.);','vec3f(1.)),alpha);']
  ]);
  await page.addInitScript(()=>{localStorage.setItem('pb.mute','1');localStorage.setItem('pb.quality','high')});
  await page.goto(base+'?park=joshua-tree&renderer=gpu');
  await page.evaluate(()=>{chooseDriver(0);start('studio')});
  await page.waitForFunction(()=>window.ready&&window.parkScene?.frames>3,null,{timeout:75000});
  await page.keyboard.press('h');
  for(let i=0;i<12;i++){
   await page.waitForFunction(i=>parkScene.status.driver===i&&parkScene.assets.ready.has(i),i,{timeout:18000});
   for(const face of [false,true]){
    await page.keyboard.press(face?'2':'1');
    await page.waitForFunction(k=>parkScene.frame[14]===k,Number(face));
    const {url,bounds}=await page.evaluate(portrait,face);
    assert.ok(url.startsWith('data:image/webp;base64,'));
    const file=(face?'face_':'kart_')+i+'.webp';
    fs.writeFileSync(path.join(out,file),Buffer.from(url.split(',')[1],'base64'));
    console.log(file,bounds);
   }
   if(i<11)await page.keyboard.press('ArrowRight');
  }
 } finally {await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1});
