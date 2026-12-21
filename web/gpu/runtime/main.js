import {get,shader,bind,triangle,target,eye,planes,inside,norm,minus,dot,add,cross,origin,column} from './io.js';
import {skylight} from './skylight.js';
import {Underfoot} from './underfoot.js';
import {Grove} from './crowns.js';
import {globalFloats,supports,coating,groundIndex,brakeOffset,apronOffset,gateOffset} from './rolling.js';
import {TireMask} from './tracks.js';
import {EffectBatch} from './particles.js';

const format='rgba16float';
const text=async url=>(await get(url)).text();
const usage=GPUShaderStage.FRAGMENT,vs=GPUShaderStage.VERTEX;
const planIndex=k=>k===0?0:k<=3||k===11||k===13||k===14?1:k===5||k===6||k===12||k===15?3:2;
function layout(d,bindings) {
 return d.createBindGroupLayout({entries:bindings.map(([visibility,key,type,multi],binding)=>({
  binding,visibility,[key]:key==='texture'?{sampleType:type,multisampled:!!multi}:{type}
 }))});
}
const vbuf={arrayStride:32,attributes:[
 {shaderLocation:0,offset:0,format:'float32x3'},{shaderLocation:1,offset:12,format:'snorm8x4'},{shaderLocation:2,offset:16,format:'unorm8x4'},{shaderLocation:3,offset:20,format:'float32x2'},{shaderLocation:4,offset:28,format:'uint16x2'}]};
const hand={arrayStride:28,attributes:[...vbuf.attributes.slice(0,3),
 {shaderLocation:3,offset:20,format:'float16x2'},{shaderLocation:4,offset:24,format:'uint16x2'}]};
const codes='JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR VOGS AMBO KELS ARTD'.split(' ');
// The same authored surface families and snow lines as atlas/regions.gd.
// Last column is the vertical datum of each local game scene.
const ground={
 ACAD:['8c6d58','5d802f','c08672',1500,24],GRSM:['924929','96802e','897263',2200,612],
 ROMO:['978556','87a63d','989099',3570,2894],YOSE:['c39751','93a747','bab0a7',2720,1208],
 YELL:['e5c391','98a543','a7765e',3180,2381],WHSA:['f6e7d6','dad196','f3dfd6',2960,1219],
 MORA:['977347','679144','85818b',2030,1610],OLYM:['604526','729a28','696849',1850,189],
 REDW:['83432b','749734','775341',1600,400],LAVO:['b58351','869649','786456',2600,1799],
 AMBO:['74605a','8c8553','553a35',420,200],
 KELS:['dec08c','9e9a5e','eca875',1960,700],
 ARTD:['b47d67','827b4e','c8997d',2560,0],
 VOGS:['b95838','85834c','ab432a',3820,1500],
 SUCR:['534341','746e38','362c32',3110,2123]
};
function palette(code){
 const row=ground[code]||['c3956b','a29c57','ebc099',4950,0];
 return row.slice(0,3).flatMap((s,i)=>[...s.match(/../g).map(x=>(parseInt(x,16)/255)**2.2),i===2?row[3]-row[4]:0]);
}
const Signature=[4,2,3,6,6,5,7,8,9,10,6,11,12,4,12,4,4];
// Only allocate a readback buffer on a requested postcard. Copy after
// tone mapping, before presentation. The Godot surface contains the HUD.
function stagePhoto(device,cmd,image){
 const {width,height,format}=image;
 const stride=Math.ceil(width*4/256)*256;
 const buffer=device.createBuffer({label:'Postcard',size:stride*height,
  usage:GPUBufferUsage.COPY_DST|GPUBufferUsage.MAP_READ});
 cmd.copyTextureToBuffer({texture:image},{buffer,bytesPerRow:stride},[width,height]);
 return async()=>{
  const pixels=new ImageData(width,height);
  try{
   await buffer.mapAsync(GPUMapMode.READ);
   const bytes=new Uint8Array(buffer.getMappedRange());
   for(let y=0;y<height;y++)pixels.data.set(bytes.subarray(y*stride,y*stride+4*width),y*width*4);
  }finally{buffer.destroy()}
  const bgra=format==='bgra8unorm',p=pixels.data;
  for(let i=0;i<p.length;i+=4){
   if(bgra){const a=p[i];p[i]=p[i+2];p[i+2]=a}
   p[i+3]=255;
  }
  const sheet=document.createElement('canvas');
  sheet.width=width;sheet.height=height;
  sheet.getContext('2d').putImageData(pixels,0,0);
  return new Promise((resolve,reject)=>sheet.toBlob(file=>file?resolve(file):reject(Error('PNG encoding failed')),'image/png'));
 };
}

export async function createView(d,canvas,options,assets,side){
 const fmt=navigator.gpu.getPreferredCanvasFormat();
 let width=0,height=0,aspect=1;
 const studio=options.studio,explore=options.explore,split=options.split_driver>=0;
 const park=options.code,desert=['JOTR','WHSA','BRCA','SUCR','VOGS','AMBO','KELS','ARTD'].includes(park);
 const quality=options.quality==='high'||studio,fast=!!options.lite&&!studio,msaa=fast?1:4;
 const climate=studio?0:({JOTR:0,VOGS:0,AMBO:0,KELS:0,ARTD:0,BRCA:.03,OLYM:1,YOSE:.24,REDW:.8,GRSM:.61,WHSA:0,ACAD:.54,YELL:.16,MORA:.42,ROMO:.26,LAVO:.38,SUCR:.07}[park]??.2);
 const {world,map,inks,cast,detail,region}=assets;
 class View{
 // Godot can change the drawing buffer during fullscreen or rotation.
 // Only screen-sized targets change. Keep terrain, sun, tire masks, driver
 // rigs and pipeline state live, including on both sides of a split race.
 resize(w,h){
  if(!w||!h||(width===w&&height===h))return;
  for(const t of [this.ms,this.hdr,this.depth,this.canopy,this.reflectDepth])t?.destroy();
  if(canvas.width!==w)canvas.width=w;
  if(canvas.height!==h)canvas.height=h;
  width=w;height=h;aspect=w/h;
  this.ms=msaa>1?target(d,width,height,format,msaa,'MSAA'):null;
  this.hdr=target(d,width,height,format,1,'HDR resolved');
  this.depth=target(d,width,height,'depth32float',msaa,'Reversed camera depth');
  const rw=this.mirrors?Math.ceil(width*(quality?.67:.45)):2,rh=this.mirrors?Math.ceil(height*(quality?.67:.45)):2;
  this.canopy=target(d,rw,rh,format,1,'Road reflection');
  this.reflectDepth=target(d,rw,rh,'depth24plus',1,'Reflect depth');
  this.updateHalo();
  this.updatePost?.();
  this.fx?.setDepth(this.depth);
  this.stamp.size=[width,height];
 }
 async init(){
  this.d=d;this.stamp={};this.driverBinds=new Map();
  this.ctx=canvas.getContext('webgpu');
  this.ctx.configure({device:d,format:fmt,alphaMode:'opaque',usage:GPUTextureUsage.RENDER_ATTACHMENT|GPUTextureUsage.COPY_SRC});
  this.data={...world,tires:[],trace:{actors:[]}};
  this.sun=norm(world.sun);this.sx=norm(cross([0,1,0],this.sun));this.sy=cross(this.sun,this.sx);
  const survey=world.map;
  this.staticFocus=[survey[0]+survey[2]/2,survey[3]+survey[4]*.36,survey[1]+survey[2]/2];
  this.size0=quality?2560:fast?1024:split?1408:1792;
  this.size1=studio?512:fast?2048:4096;
  this.ns=target(d,this.size0,this.size0,'depth32float',1,'Contact shadows');
  this.fs=target(d,this.size1,this.size1,'depth32float',1,'Park shadows');

  const repeat=d.createSampler({minFilter:'linear',magFilter:'linear',mipmapFilter:'linear',maxAnisotropy:fast?1:quality?8:4,addressModeU:'repeat',addressModeV:'repeat'});
  const clamp=d.createSampler({minFilter:'linear',magFilter:'linear',mipmapFilter:'linear'});
  const pcf=d.createSampler({compare:'less-equal',minFilter:'linear',magFilter:'linear'});
  this.mirrors=!studio&&!fast;

  const commonLayout=layout(d,[[vs|usage,'buffer','uniform'],[vs,'buffer','read-only-storage'],[usage,'sampler','filtering'],[usage,'sampler','filtering'],...Array.from({length:7},()=>[usage,'texture','float']),[vs,'buffer','read-only-storage'],[vs|usage,'buffer','read-only-storage'],[usage,'texture','float'],[vs,'buffer','read-only-storage'],[usage,'texture','float'],[usage,'texture','float'],[usage,'texture','float'],[usage,'texture','float'],[vs,'texture','unfilterable-float']]);
  this.wakes=new TireMask(d,explore?region:null);
  const sunLayout=layout(d,[[usage,'texture','depth'],[usage,'texture','depth'],[usage,'sampler','comparison'],[usage,'texture','float'],[usage,'texture','float']]);
  this.updateHalo=()=>{this.halo=bind(d,null,[this.ns,this.fs,pcf,this.canopy,this.wakes.target],0,sunLayout)};
  this.resize(canvas.width,canvas.height);
  this.uniform=d.createBuffer({size:globalFloats*4,usage:GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST});
  this.value=new Float32Array(globalFloats);this.value.set(palette(park),272);
  this.poseData=new Float32Array(cast.actors*16);
  this.props=new Float32Array(88*16);
  this.weights=d.createBuffer({size:(cast.weights+144)*4,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});
  this.poses=d.createBuffer({size:this.poseData.byteLength,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});
  const empty=d.createBuffer({size:32,usage:GPUBufferUsage.STORAGE});
  this.binder=(models,shapes,images=inks,exposure=map.exposure)=>bind(d,null,[this.uniform,models,repeat,clamp,...images.slice(0,7),shapes,this.weights,images[7],exposure,...images.slice(8),region?(images[9]===region.texture?region.ribbon:region.texture):images[9],region?.heights||images[0]],0,commonLayout);
  this.empty=empty;this.shift=[0,0,0];this.bindLandscape();
  this.cover=world.underfoot?new Underfoot(this,world,empty,inks):null;
  this.grove=world.crowns?new Grove(world,fast,quality):null;
  this.scenes=Array.from({length:4},()=>[]);
  for(const dr of world.draws)this.scenes[planIndex(dr[0])].push(dr);
  this.frames=Array(146);
  this.history=0;
  await this.compile(d,fmt,commonLayout,sunLayout,clamp);
  return this;
 }

 async compile(d,fmt,commonLayout,sunLayout,clamp){
  const [common,shapes,optics,post,effects,coat,terrain]=await Promise.all(['frame','geometry','shading','post','fx','coat','terrain'].map(n=>text(n+'.wgsl')));
  const base='diagnostic(off, derivative_uniformity);\n'+common;
  const mojave=region?.meta.regionOnly&&region.meta.code!=='VOGS';
  const mod=await shader(d,'field',base+shapes+optics+coat+terrain+
   (region?await text('country.wgsl'):'')+(region?.hasRock?await text('boulders.wgsl'):'')+
   (region?.meta.regionOnly?await text('desert.wgsl')+await text(mojave?'mojave.wgsl':'cedar.wgsl'):''));
  const plan=d.createPipelineLayout({bindGroupLayouts:[commonLayout,sunLayout]});
  const mono=d.createPipelineLayout({bindGroupLayouts:[commonLayout]});
  const render=(part,vert='draw',shadow=false,sculpted=false)=>{
   let state={label:part,layout:shadow?mono:plan,vertex:{module:mod,entryPoint:vert,buffers:[sculpted?hand:vbuf]},fragment:{module:mod,entryPoint:part,targets:shadow?[]:[{format}]},primitive:{topology:'triangle-list',cullMode:'none'},depthStencil:{format:'depth32float',depthWriteEnabled:true,depthCompare:shadow?'less':'greater'},multisample:{count:shadow?1:msaa}};
   if((part==='rockGrove'||part==='foliage'||part==='mesaPlants')&&msaa===4)state.multisample.alphaToCoverageEnabled=true;
   if(part==='falls'||part==='crystal'||part==='marker'||part==='spray'||part==='campGlass'){
    state.depthStencil.depthWriteEnabled=false;
    state.fragment.targets[0].blend={color:{srcFactor:'src-alpha',dstFactor:'one-minus-src-alpha'},alpha:{srcFactor:'one',dstFactor:'one-minus-src-alpha'}};
   }
   if(shadow)Object.assign(state.depthStencil,{depthBias:1,depthBiasSlopeScale:1.35,depthBiasClamp:0});
   return d.createRenderPipelineAsync(state)
  };
  this.fx=new EffectBatch();
  this.reflected=await d.createRenderPipelineAsync({
   label:'wet canopy',layout:mono,vertex:{module:mod,entryPoint:'through',buffers:[vbuf]},
   fragment:{module:mod,entryPoint:'reflected',targets:[{format}]},primitive:{topology:'triangle-list',cullMode:'none'},
   depthStencil:{format:'depth24plus',depthWriteEnabled:true,depthCompare:'greater'}
  });
  let [near,far,sky,...scene]=await Promise.all([
    render('shadow','shadowNear',true),render('shadow','shadowFar',true),
    d.createRenderPipelineAsync({label:'sky',layout:plan,vertex:{module:mod,entryPoint:'heaven'},fragment:{module:mod,entryPoint:'clouds',targets:[{format}]},depthStencil:{format:'depth32float',depthCompare:'always',depthWriteEnabled:false},multisample:{count:msaa}}),
    ...['ridge','ground','grove','built','crew','crystal'].map(s=>render(s)),
    this.fx.init(d,base+effects,format,msaa,commonLayout,this.depth),
    this.postprocess(d,base,post,fmt,clamp),
    d.createRenderPipelineAsync({label:'Coat fibres',layout:plan,vertex:{module:mod,entryPoint:'comb',buffers:[{arrayStride:16,stepMode:'instance',attributes:[{shaderLocation:0,offset:0,format:'sint16x4'},{shaderLocation:1,offset:8,format:'snorm8x4'},{shaderLocation:2,offset:12,format:'unorm8x4'}]}]},fragment:{module:mod,entryPoint:'hair',targets:[{format}]},depthStencil:{format:'depth32float',depthCompare:'greater',depthWriteEnabled:true},multisample:{count:msaa}})
  ]);
  await this.wakes.init(d,base,mono);
  this.comb=scene.at(-1);[this.beacons,this.spray]=await Promise.all([render("marker"),render("spray")]);
  this.pipes={near,far,sky,scene:scene.slice(0,6)};
  if(region)[this.surveyPipe,this.canopyPipe,this.parkSky]=await Promise.all([render(mojave?'desertFloor':world.regionOnly?'redBeds':'country'),render(world.regionOnly?'mesaPlants':'foliage'),
    d.createRenderPipelineAsync({label:'Park sky',layout:plan,vertex:{module:mod,entryPoint:'heaven'},fragment:{module:mod,entryPoint:world.regionOnly?'highDesert':'rockSky',targets:[{format}]},depthStencil:{format:'depth32float',depthCompare:'always',depthWriteEnabled:false},multisample:{count:msaa}})
  ]);
  if(region?.valley||region?.meta.code==='OLYM')this.veil=await render('falls');
  if(region&&!region.hasRock&&!world.regionOnly){
   this.silhouettes=await d.createRenderPipelineAsync({
    label:'Far conifer stands',layout:plan,vertex:{module:mod,entryPoint:'peaks',buffers:[{...vbuf,stepMode:'instance'}]},
    fragment:{module:mod,entryPoint:'spires',targets:[{format}]},primitive:{topology:'triangle-list'},
    depthStencil:{format:'depth32float',depthWriteEnabled:true,depthCompare:'greater'},
    multisample:{count:msaa,alphaToCoverageEnabled:msaa===4}
   });
  }
  if(region?.hasRock){
   const [near,far,floor,flora,timber,windows]=await Promise.all([
    render('shadow','shadowNear',true,true),render('shadow','shadowFar',true,true),
    ...['rockGround','rockGrove','rockBuilt','campGlass'].map(s=>render(s,'draw',false,true)),
   ]);
   this.formationPipes={near,far,floor,flora,timber,windows};
  }
 }
 async postprocess(d,base,post,fmt,clamp) {
  const suffix=msaa>1?'multisampled_2d':'2d';
  const code=base+triangle+post.replace('DEPTH_KIND',suffix).replace('QUALITY_FLAG',quality?'2':fast?'0':'1');
  const module=await shader(d,'post',code);
  this.post=await d.createRenderPipelineAsync({layout:'auto',vertex:{module,entryPoint:'screen'},fragment:{module,entryPoint:'printImage',targets:[{format:fmt}]}});
  this.updatePost=()=>{this.postGroup=bind(d,this.post,[this.uniform,clamp,this.hdr,this.depth,this.fs])};
  this.updatePost();
 }
 partFrame(i){return this.frames[(i+146)%146]||this.frame}
 bindLandscape(){
  this.base=this.binder(map.models,this.empty);
  if(!region)return;
  this.plantInks=inks.slice();this.plantInks[9]=region.texture;
  this.parkMap=map.models;
  this.regionBase=this.binder(map.models,this.empty,this.plantInks);
  this.floraBase=this.hillSky=null;
  this.cover?.rebind(this.empty,inks);
 }
 groundContext(){
  if(map.surfaces&&this.surfaces!==map.surfaces){
   // Between frames, publish all survey textures together. Invalidate
   // the site's bind groups too, even on a jump straight from Skull Rock.
   this.surfaces=map.surfaces;
   [inks[4],inks[9],inks[10]]=map.surfaces;
   this.bindLandscape();this.site=undefined;
  }
  const rock=region?.showRock?region.formation:null;
  // Hidden Valley and Skull Rock each have hand-lit shadows. Move the
  // light between them out on the open road, independently of when the
  // landmark streams in. A new survey page invalidates the shadow cache.
  const f=park==='JOTR'&&region?Math.min(1,Math.max(0,(-region.margin(region.at.x,region.at.z)-600)/5700)):0;
  const blend=Math.round(f*f*(3-2*f)*1024)/1024;
  if(blend!==this.solarMix||this.site!==rock){
   this.solarMix=blend;
   const target=rock?.meta.sun||[-.87751025,.4304767,.21134263];
   this.sun=norm(world.sun.map((c,i)=>c+blend*(target[i]-c)));
   this.sx=norm(cross([0,1,0],this.sun));this.sy=cross(this.sun,this.sx);
   this.sunCache=false;
  }
  if(this.site===rock)return;
  this.site=rock;this.sunCache=false;this.driverBinds.clear();this.history=0;this.frames.fill(null);
  this.rockBase=this.rockFx=null;this.paint=inks;
  const site=rock?.meta||world;
  this.shift=rock?site.origin.map(q=>q*world.scale):[0,0,0];
  const survey=site.map;
  this.staticFocus=[survey[0]+survey[2]/2,survey[3]+survey[4]*.36,survey[1]+survey[2]/2];
  if(rock){
   const paints=this.paint=inks.slice();paints[3]=rock.crown;paints[4]=rock.lighting;paints[5]=rock.sky;paints[6]=rock.sign;
   this.rockBase=this.binder(rock.models,this.empty,paints);
   // The dust plume sits in the same light field as the granite. Keep
   // the game particle icons separate from the trail's sign sheet.
   const fx=inks.slice();fx[4]=rock.lighting;
   this.rockFx=this.binder(map.models,this.empty,fx);
  }
 }
 // A millimetre-wide hair cannot be placed in a float at 88 km. Rebase
 // driver bones, shadows, particles, reflections and camera together.
 // Retain the current anchor across several cells. The terrain and atlas
 // stay in the survey frame, independent of this presentation origin.
 alignAnchor(driver){
  if(!region||this.site||world.stage)return;
  const {x,z}=region.at;
  const far=region.active&&region.margin(x,z)<=-1800;
  const pivot=this.shift;
  if(far&&Math.max(Math.abs(x*world.scale-pivot[0]),Math.abs(z*world.scale-pivot[2]))<594)return;
  const focus=far?[Math.round(x*world.scale/512)*512,0,Math.round(z*world.scale/512)*512]:[0,0,0];
  const dx=pivot[0]-focus[0],dz=pivot[2]-focus[2];
  if(!dx&&!dz)return;
  this.shift=focus;this.sunCache=false;
  // A page change during a slide must not erase the last tyre marks
  // or leave an exhaust streak which spans the entire origin jump.
  for(const sample of this.frames){
   if(!sample)continue;
   for(const j of [16,32]){sample[j+3]+=dx;sample[j+11]+=dz}
   const info=cast.drivers[driver];
   for(let j=info.start;j<info.start+info.parts;j++){
    sample[223+12*j]+=dx;sample[231+12*j]+=dz;
   }
  }
 }
 globals(packet){
  this.groundContext();
  const scene=this.site?.meta||world;
  const {drivers,values,cues,events,night,weather}=packet;
  this.drivers=drivers;this.cues=cues;this.events=events;
  this.alignAnchor(drivers[0]);
  const fr=this.frame=region?packet.screens[side].slice():packet.screens[side];
  if(region&&!world.stage){
   const adjust=i=>{fr[i+3]-=this.shift[0];fr[i+7]-=this.shift[1];fr[i+11]-=this.shift[2]};
   adjust(16);adjust(32);
   const info=cast.drivers[drivers[0]];
   for(let j=info.start;j<info.start+info.parts;j++){
    const k=220+j*12;
    if(fr[15]<0){
     fr[k+3]+=fr[35];fr[k+7]+=fr[39];fr[k+11]+=fr[43];
    }else adjust(k);
   }
  }
  const now=fr[2];
  if(this.previousTime>now||now-this.previousTime>1.2||this.lastDriver!==drivers[0]){
   this.history=0;this.frames.fill(null);
  }
  const dt=this.history?Math.min(.15,Math.max(0,now-this.previousTime)):0;
  this.previousTime=now;this.lastDriver=drivers[0];
  const t=this.history++;this.frames[t%146]=fr;
  const vals=this.value;
  const cam=this.cam=eye(fr,0),[right,up,back,at,fov]=cam;
  const ortho=studio&&fov<0;
  const zoom=studio?(fr[14]===0?(fr[15]===6?1.49:1.72):1.69):1;
  const f=ortho?2*zoom/-fov:zoom/Math.tan(fov*Math.PI/360),near=studio?.036:explore?.053:.076;
  const state=weather===1?Signature[codes.indexOf(park)]:weather===3?6:weather;
  const wet=state===2?1:state===3?.73:0;
  const snow=+(state===6);
  this.weather=state;
  this.reflectRoad=!!(this.mirrors&&wet>0&&!explore);
  fr[12]=wet;
  vals.set([...right,f/aspect,...up,f,...back,near,...at,fr[3],fr[2],climate,fr[5],fr[6],...this.sun,fr[11],...scene.map.slice(0,4),scene.map[4],width,height,+studio]);
  vals.set([...this.sx,world.instances,...this.sy,+!studio,...this.sun,0],32);
  const radius=studio?4.5:explore?21:25.5;
  const position=studio?[0,.92,0]:add(at,back,-radius*.46);
  const cell=radius*2/this.size0;
  let center=add(position,this.sx,Math.round(dot(this.sx,position)/cell)*cell-dot(this.sx,position));
  center=add(center,this.sy,Math.round(dot(this.sy,position)/cell)*cell-dot(this.sy,position));
  this.nearBox=[center,radius];
  vals.set([...center,radius,...this.staticFocus,scene.map[2]*(this.site?.647:.705),1/this.size0,1/this.size1,fast?0:quality?2:1,Math.max(fr[15],1),fr[4],fr[7],t,+studio,0,0,0,0],44);
  vals.set(fr.subarray(28,220),64);
  vals.set([codes.indexOf(park),+studio,+explore,+night,wet,snow,state,world.scale,...(world.visit?.extent||[0,0,1,1]),drivers[0],packet.main[side],+ortho,fr[14]],256);
  if(region)vals.set([region.patch?.x||0,region.patch?.z||0,region.datum,region.active?msaa:region.intersection?-msaa:0,...this.shift,+!!this.site],284);
  if(region?.viewpoint)vals.set(region.viewpoint,292);
  if(region?.stands?.plates){
   // Select the surveyed lay-bys within reach of this camera. Local to
   // each split view, so the second car can be in another parking lot.
   let next=apronOffset;
   const {x,z}=region.at;
   for(const box of region.stands.plates){
    if(x<box[0]-307||x>box[0]+box[2]+307||z<box[1]-307||z>box[1]+box[3]+307)continue;
    vals.set(box,next);next+=8;
    if(next>=gateOffset)break;
   }
   vals.fill(0,next,gateOffset);
  }
  if(world.stage&&region?.meta.gates)vals.set(region.meta.gates,gateOffset);
  if(this.site)vals[63]=msaa;
  // In the wide park the second cascade travels with the terrain page.
  // It is still cached across frames. No change to the authored sun maps.
  this.reflectLake=false;
  const edge=region?.active&&!this.site?region.margin(region.at.x,region.at.z):1000;
  const ratio=Math.min(1,Math.max(0,(84-edge)/234));
  const mix=ratio*ratio*(3-2*ratio);
  vals[275]=this.site?1:mix;
  skylight(region,region?.at.x,region?.at.z,mix,vals);
  this.boundary=edge< -50;
  if(mix>0){
   const h=region.elevation(region.at.x,region.at.z)+region.datum;
   const target=park==='OLYM'?Math.max(.21,.505-Math.max(h-678,0)*.00033):park==='YOSE'?.143:climate;
   vals[17]=climate+mix*(target-climate);
  }
  const epoch=this.boundary?region.changes+(region.stands.towers?.serial||0):-1;
  if(map.vb!==this.lastGeometry){this.sunCache=false;this.lastGeometry=map.vb}
  if(epoch!==this.shadowPage){this.sunCache=false;this.shadowPage=epoch}
  if(this.boundary){
   const {x,z}=region.patch,s=world.scale;
   vals.set([x*s-this.shift[0],region.elevation(x,z)*s-this.shift[1],z*s-this.shift[2],182*s],48);
   this.farBox=[Array.from(vals.subarray(48,51)),vals[51]];
   this.reflectLake=this.mirrors&&Number.isFinite(region.patch.level)&&at[1]>region.patch.level+.025;
   if(this.reflectLake){
    const y=region.patch.level;
    vals.set([0,1,0,y],60);
    const mirror=(a,alt=0)=>[a[0],alt*2-a[1],a[2]];
    this.waterView=planes([mirror(right),mirror(up),mirror(back),mirror(at,y),fov+5],aspect);
   }
  }
  if(this.reflectRoad){
   const rider=origin(fr,32+16*packet.main[side]);
   let slope=[0,.001,0];
   for(let j=0;j<12&&j<=t;j+=2)slope=add(slope,column(this.partFrame(t-j),33+16*packet.main[side]));
   slope=norm(add(norm(slope),[0,.607,0]));
   let height=dot(rider,slope)-.008;
   vals.set([...slope,height],60);
   const mirror=(p,pt=false)=>add(p,slope,-2*(dot(p,slope)-(pt?height:0)));
   this.waterView=planes([mirror(right),mirror(up),mirror(back),mirror(at,true),fov+6],aspect);
  }
  const queue=d.queue;
  this.cull=studio?[]:planes(cam,aspect);
  this.racers=[];
  for(let slot=0;slot<drivers.length;slot++){
   const id=drivers[slot],info=cast.drivers[id];
   this.data.trace.actors[slot]=info.parts;
   this.data.tires[slot]=info.tires;
   if(!fr[28+16*slot])continue;
   supports(vals,fr,slot,info);
   const ground=groundIndex(fr,slot);
   vals[brakeOffset+slot]=fr[ground+3];
   const surface=explore?fr[13]:fr[ground+2]>.32?6:5;
   if(!studio)coating(vals,slot,dt,fr[29+16*slot],surface,fr[ground],wet,snow,fr[ground+1],t===0);
   const part=assets.ready.get(id);
   if(!part)continue;
   if(!this.driverBinds.has(id))this.driverBinds.set(id,this.binder(this.poses,part.morph,this.paint));
   const [x,y,z]=origin(fr,32+16*slot);
   const dist=Math.hypot(at[0]-x,at[1]-y,at[2]-z);
   const visible=inside(this.cull,x,y+.8,z,1.98,2.24,2.12);
   if(!visible&&dist>68)continue;
   this.racers.push({id,slot,part,dist,visible,group:this.driverBinds.get(id)});
   const end=info.start+info.parts;
   for(let j=info.start;j<end;j++){
    const src=220+12*j,dest=j*16;
    for(let k=0;k<12;k++)this.poseData[dest+k]=fr[src+k];
    this.poseData[dest+12]=id;this.poseData[dest+13]=slot;
    // The first two face nodes share one comb field across the moving
    // cheek. Positive tags still correspond to wheel hubs.
    this.poseData[dest+14]=fr[29+16*slot];
    this.poseData[dest+15]=j<info.start+2?-1:j<info.start+info.head?-2:1+info.tires.indexOf(j);
   }
  }
  this.finds=[];
  if(!studio){
   this.props.fill(0);
   if(explore){
    let id=40;
    for(const item of packet.finds){
     const def=world.finder[item[0]];
     if(!def||id>=88)continue;
     this.props.set(item.subarray(1),16*id);

     this.finds.push([...def,id++,1]);
    }
   }else{
    for(let j=0,k=fr.length-480;j<40;j++,k+=12){
     this.props.set(fr.subarray(k,k+12),j*16);
     this.props.set([1,1,1,1],j*16+12);
    }
   }
   queue.writeBuffer(map.models,0,this.props);
  }
  queue.writeBuffer(this.weights,0,values);
  queue.writeBuffer(this.uniform,0,vals);
  queue.writeBuffer(this.poses,0,this.poseData);
  return t;
 }
 list(pass,mode){
  let calls=0,triangles=0;
  const eyePos=this.cam[3],light=mode===1,far=mode===2;
  const stand=this.grove;
  const crowns=stand&&mode===0?(this.stamp.crowns=[0,0,0]):null;
  const [probe,r]=this.nearBox;
  const sx=this.sx,sy=this.sy;
  const original=()=>{if(!map.vb)return;pass.setVertexBuffer(0,map.vb);pass.setIndexBuffer(map.ib,'uint32')};
  pass.setBindGroup(0,this.base);original();
  const item=(a,isSpray=false)=>{
   const k=a[0],x=a[6],y=a[7],z=a[8],ex=a[9],ey=a[10],ez=a[11];
   if((k===13||k===14)&&!isSpray)return;
   if(mode===3&&(k<=3||k===11||k===12||k===14||k===15))return;
   if(mode!==0&&(k===11||k===12||k===13||k===14||k===15))return;
   if(k!==12){
    const dx=x-eyePos[0],dy=y-eyePos[1],dz=z-eyePos[2];
    let rr=dx*dx+dy*dy+dz*dz;
    if(!far){
     if(rr<a[12]*a[12]||a[13]&&rr>a[13]*a[13])return;
     if(park==='OLYM'&&rr>(425+ex+ey+ez)**2)return;
     if(k===7&&rr>(134+ex+ez)**2||k===9&&rr>(125+ex+ez)**2)return;
    }
    if(!mode&&!inside(this.cull,x,y,z,ex,ey,ez))return;
    if(mode===3&&(!inside(this.waterView,x,y,z,ex,ey,ez)||rr>(125+ex+ez+ey)**2))return;
    if(light){
     let px=x-probe[0],py=y-probe[1],pz=z-probe[2];
     if(Math.abs(px*sx[0]+pz*sx[2])>r+Math.abs(sx[0])*ex+Math.abs(sx[2])*ez)return;
     if(Math.abs(px*sy[0]+py*sy[1]+pz*sy[2])>r+Math.abs(sy[0])*ex+Math.abs(sy[1])*ey+Math.abs(sy[2])*ez)return;
     if(px*this.sun[0]+py*this.sun[1]+pz*this.sun[2]<-55-ex-ey-ez)return;
    }
   }
   if(stand&&a[15]!==undefined){
    const tier=stand.tier(eyePos,a,far);
    if(crowns)crowns[tier]+=a[5];
    const mesh=stand.meshes[a[15]][tier];
    pass.drawIndexed(mesh[0],a[5],mesh[1],mesh[2],a[4]);triangles+=mesh[0]*a[5]/3;
   }else{
    pass.drawIndexed(a[1],a[5],a[2],a[3],a[4]);triangles+=a[1]*a[5]/3;
   }
   calls++;
  };
  const outside=region?.active&&(!far||this.boundary);
  if(outside||region?.intersection){
   const emitted=region.draw(this,pass,mode);
   calls+=emitted[0];triangles+=emitted[1];this.stamp.rings=emitted[0];
   pass.setBindGroup(0,this.base);original();
  }
  if(this.site){
   const emitted=this.site.draw(this,pass,mode);calls+=emitted[0];triangles+=emitted[1];
   if(light)pass.setPipeline(this.pipes.near);
   pass.setBindGroup(0,this.base);original();
  }
  const visibleHome=!!map.vb&&!this.site&&(world.stage||!outside||region.margin(region.at.x,region.at.z)>-1800);
  for(let id=mode>0||outside?1:0;visibleHome&&id<4;id++){
   if(!mode)pass.setPipeline(this.pipes.scene[id]);
   for(const row of this.scenes[id]){
    if(!far&&row[14]&&detail.live.has(row[14]))continue;
    item(row);
   }
   if(id===2&&this.cover&&(light||!mode)){
    const [n,tris]=this.cover.draw(pass,light,eyePos,this.cull);
    if(n)pass.setBindGroup(0,this.base);
    calls+=n;triangles+=tris;
   }
   if(id===1&&!far&&mode!==3){
    for(const page of detail.live.values()){
     if(!mode&&!page.draws.some(a=>inside(this.cull,...a.slice(6,12))))continue;
     pass.setVertexBuffer(0,page.vb);pass.setIndexBuffer(page.ib,'uint32');
     for(const a of page.draws)item(a);
    }
    original();
   }
  }
  if(far)return [calls,triangles];
  if(!mode&&this.cover)this.stamp.cover=this.cover.report();
  if(!mode)pass.setPipeline(this.pipes.scene[3]);
  if(visibleHome)for(const a of this.finds)if(a[0]!==15){pass.drawIndexed(a[1],1,a[2],a[3],a[4]);calls++;triangles+=a[1]/3}
  if(!mode)pass.setPipeline(this.pipes.scene[4]);
  for(const {part,dist,visible,group} of this.racers){
   if(!mode&&!visible||light&&dist>65||mode===3&&dist>40)continue;
   pass.setBindGroup(0,group);pass.setVertexBuffer(0,part.vb);pass.setIndexBuffer(part.ib,'uint32');
   pass.drawIndexed(part.opaque);calls++;triangles+=part.opaque/3;
  }
  if(mode)return [calls,triangles];
  let guides=0;
  pass.setPipeline(this.comb);
  for(const {part,dist,visible,group,moving} of this.racers){
   if(!part.guides||!visible||dist>21)continue;
   const density=studio?1:Math.min(1,11/Math.max(.1,dist*dist))*(fast?.44:quality?1:.84);
   const count=Math.ceil(part.guides*density);
   pass.setBindGroup(0,group);pass.setVertexBuffer(0,part.coats);
   pass.draw(studio?9:3,count);guides+=count;calls++;
   if(moving){
    pass.setVertexBuffer(0,part.fuzz.roots);
    pass.draw(studio?9:3,moving);guides+=moving;calls++;
   }
  }
  this.stamp.guides=guides;
  pass.setPipeline(this.pipes.scene[5]);
  for(const {part,visible,group} of this.racers){
   if(!part.glass||!visible)continue;
   pass.setBindGroup(0,group);pass.setVertexBuffer(0,part.vb);pass.setIndexBuffer(part.ib,'uint32');
   pass.drawIndexed(part.glass,1,part.opaque);calls++;triangles+=part.glass/3;
  }
  if(visibleHome&&this.scenes[1].some(a=>a[0]===13||a[0]===14)){
   pass.setPipeline(this.spray);pass.setBindGroup(0,this.base);original();
   for(const row of this.scenes[1])if(row[0]===13||row[0]===14)item(row,true);
  }
  if(visibleHome&&this.finds.length){
   pass.setPipeline(this.beacons);pass.setBindGroup(0,this.base);original();
   for(const a of this.finds)if(a[0]===15){pass.drawIndexed(a[1],1,a[2],a[3],a[4]);calls++}
  }
  return [calls,triangles];
 }
 render(packet){
  const t=this.globals(packet);
  if(!studio)this.fx.update(this,t,0);
  const cmd=d.createCommandEncoder();
  this.wakes.draw(cmd,this,t);
  // The short fur needs skinning only for close drivers. A sparse
  // prefix stays uniform over the mouth and both hands as distance grows.
  let groom=null;
  for(const rider of this.racers){
   const {part,dist,visible}=rider;
   if(!part.fuzz||!visible||dist>12)continue;
   const density=studio?1:Math.min(1,8/Math.max(.1,dist*dist))*(fast?.28:quality?1:.74);
   rider.moving=Math.ceil(part.moving*density);
   groom??=cmd.beginComputePass({label:'Face and finger fur'});
   part.fuzz.update(groom,this.weights,rider.moving);
  }
  groom?.end();

  if(!this.sunCache){
   const p=cmd.beginRenderPass({label:'static',colorAttachments:[],depthStencilAttachment:{view:this.fs.createView(),depthClearValue:1,depthLoadOp:'clear',depthStoreOp:'store'}});
   p.setPipeline(this.pipes.far);this.stamp.sun=this.list(p,2);p.end();this.sunCache=true;
  }
  if(this.reflectRoad||this.reflectLake){
   const refl=cmd.beginRenderPass({label:'canopy reflection',colorAttachments:[{view:this.canopy.createView(),clearValue:[.91,1.22,1.58,this.reflectLake?0:1],loadOp:'clear',storeOp:'store'}],depthStencilAttachment:{view:this.reflectDepth.createView(),depthClearValue:0,depthLoadOp:'clear',depthStoreOp:'discard'}});
   refl.setPipeline(this.reflected);this.stamp.reflections=this.list(refl,3);refl.end()
  }
  {
   const p=cmd.beginRenderPass({label:'contact',colorAttachments:[],depthStencilAttachment:{view:this.ns.createView(),depthClearValue:1,depthLoadOp:'clear',depthStoreOp:'store'}});
   p.setPipeline(this.pipes.near);this.stamp.fine=this.list(p,1);p.end()
  }
  {
   const p=cmd.beginRenderPass({label:'land',colorAttachments:[{view:(this.ms||this.hdr).createView(),resolveTarget:this.ms?this.hdr.createView():undefined,loadOp:'clear',storeOp:this.ms?'discard':'store'}],depthStencilAttachment:{view:this.depth.createView(),depthClearValue:0,depthLoadOp:'clear',depthStoreOp:'store'}});
   p.setBindGroup(0,this.base);p.setBindGroup(1,this.halo);
   if(this.site)p.setBindGroup(0,this.rockBase);
   const openSky=region?.active&&!this.site&&region.stands.sky&&this.hillSky;
   if(openSky)p.setBindGroup(0,this.hillSky);
   p.setPipeline(this.site||openSky||region?.meta.regionOnly?this.parkSky:this.pipes.sky);p.draw(3);
   this.stamp.view=this.list(p,0);
   p.end()
  }
  if(this.fx.n){
   const ep=cmd.beginRenderPass({label:'weather and effects',colorAttachments:[{view:this.hdr.createView(),loadOp:'load',storeOp:'store'}]});
   ep.setBindGroup(0,this.rockFx||this.base);this.fx.draw(ep);ep.end()
  }
  const image=this.ctx.getCurrentTexture(),screen=image.createView();
  const p=cmd.beginRenderPass({label:'output',colorAttachments:[{view:screen,loadOp:'clear',storeOp:'store'}]});
  p.setPipeline(this.post);p.setBindGroup(0,this.postGroup);p.draw(3);p.end();

  const shot=this.shot;
  const encode=shot?stagePhoto(d,cmd,image):null;
  d.queue.submit([cmd.finish()]);
  if(shot){this.shot=null;encode().then(shot.resolve,shot.reject)}
 }
 }
 return new View().init();
}
