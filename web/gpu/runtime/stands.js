import {Towers} from './towers.js';
import {loadBlock,get,inside,textures} from './io.js';
import {Granite} from './stone-contacts.js';
import {stones} from './boulevard.js';
const MAX=65536;
const metric=(x,z)=>Math.floor(x/6)+32768*Math.floor(z/6);
export class Contacts{
 constructor(data,granite=null){
  this.granite=granite;
  this.data=data;this.grid=new Map();
  for(let i=0;i<data.length;i+=5){
   const x=data[i],z=data[i+1],r=data[i+2]+1.12;
   const west=Math.floor((x-r)/6),east=Math.floor((x+r)/6);
   for(let j=Math.floor((z-r)/6);j<=Math.floor((z+r)/6);j++)for(let k=west;k<=east;k++){
    const key=k+32768*j;
    let list=this.grid.get(key);if(!list)this.grid.set(key,list=[]);list.push(i);
   }
  }
 }
 push(x,z,r,base,chip,region){
  const d=this.data,near=this.grid.get(metric(x,z));
  if(near)for(const i of near){
   if(d[i+3]<(base+(d[i+4]?chip:0)))continue;
   const dx=x-d[i],dz=z-d[i+1],gap=r+d[i+2],rr=dx*dx+dz*dz;
   if(rr>=gap*gap)continue;
   if(rr<1e-10){x+=gap;continue}
   const m=gap/Math.sqrt(rr)-1;x+=dx*m;z+=dz*m;
  }
  if(this.granite)return this.granite.push(x,z,r,base,chip,region);
  region.clipZ=z;return x;
 }
 top(x,z,low,high=1e6,tires=false,eye=Infinity){
  const d=this.data,near=this.grid.get(metric(x,z));
  if(near)for(const i of near){
   const top=d[i+3];
   if(top<low||top>high||tires&&!d[i+4])continue;
   const dx=d[i]-x,dz=d[i+1]-z;
   if(dx*dx+dz*dz<d[i+2]*d[i+2])low=top;
  }
  if(this.granite){
   if(tires)return this.granite.support(x,z,low,high);
   low=Math.max(low,this.granite.height(x,z,eye+.15));
  }
  return low;
 }
}
function thresholds(k){
 if(k==='blackHouse'||k==='blackWall')return [83,465];
 if(k==='blackPole'||k==='blackReuse')return [43,274];
 if(k.startsWith('pitchLetter'))return [38];
 if(k.startsWith('pitch'))return [42,214];
 if(k==='arch'||k==='spur'||k==='heart')return [43,138,553];
 if(k==='bridalveil')return [11000];
 if(k.startsWith('bore'))return [2060];
 if(k.startsWith('ridge'))return [57,216];
 if(k.startsWith('point'))return [410];
 if(k==='gateEntry'||k==='gateExit')return [19,331];
 if(k.startsWith('horse'))return [56,463];
 if(k.startsWith('west')||k.startsWith('north')||k.startsWith('station'))return [61,426];
 if(k.startsWith('gate'))return [29,364];
 if(k.startsWith('pass'))return [365];
 if(k.startsWith('grove'))return [238];
 if(k.startsWith('sequoia'))return [69,198,677];
 if(k.startsWith('sol'))return [271];
 if(k==='dickey')return [516];
 if(k.startsWith('crossing'))return [135];
 if(k.startsWith('twin'))return [234];
 if(k.startsWith('lookout'))return [392];
 if(k.startsWith('blade'))return [115,432,2450];
 if(k==='rock28'||/^rock(4\d|5[0-2])$/.test(k))return [59,102,395];
 if(k.startsWith('rock'))return [23,73,395];
 if(k.startsWith('pebble'))return [13,51,0];
 if(k.startsWith('pine')||k.startsWith('maple'))return [38,96,207,714];
 if(k.startsWith('joshua'))return [24,81,277];
 if(k.startsWith('log'))return k==='log0'||k==='log1'?[16,46,103]:[24,72,239];
 if(k.startsWith('sword'))return [9,21,53];
 if(k.startsWith('salal'))return [11,25,68];
 if(k.startsWith('petals'))return [14,27,58];
 if(k.startsWith('litter'))return [10,20,32];
 if(k.startsWith('fern'))return [32,0,0];
 if(k==='smoke'||k==='verde')return [28,81,241];
 if(k==='whip')return [28,59,162];
 if(k==='poppy'||k==='lupine')return [11,24,53];
 if(k.startsWith('ocotillo'))return [9,42,137];
 if(k.startsWith('yard'))return [33,193];
 if(k==='dagger')return [16,46,152];
 if(k.startsWith('hillside'))return [23,55,149];
 if(k==='juniper')return [27,52,160];
 if(k.startsWith('cholla'))return [16,39,103];
 if(k==='pear')return [8,21,46];
 if(k.startsWith('tuft')||k==='straw'||k==='bloom'||k==='phacelia')return [9,19,38];
 return [14,37,99];
}
export class Stands{
 constructor(r){
  this.r=r;this.d=r.d;this.ready=false;
  this.serial=0;this.prevX=Infinity;this.prevZ=Infinity;
 }
 async start(){
  if(!this.preparing)this.preparing=this.load().catch(e=>{this.preparing=null;throw e});
  return await this.preparing;
 }
 async load(){
  const d=this.d,r=this.r,code=r.meta.code;
  const read=async n=>await (await get(code+'-'+n+'.json')).json();
  const [kit,plots]=await Promise.all([read('kit'),read('stands')]);
  if(kit.code!==code||plots.code!==code||kit.version!==1||plots.version!==1)throw Error('Mismatched habitat data');
  const keys=Object.keys(kit.meshes);
  this.plates=kit.plates;
  let ok=false;
  try{
   const read=async(name,usage=0)=>loadBlock(d,kit.files[name],usage,name);
   const sites=[];
   if(r.hasRock){
    const [profiles,twin]=await Promise.all([read('stoneCaps'),read('arches')]);
    this.granite=new Granite(profiles,stones,r.datum,twin);
   }
   for(const v of plots.sites){
    const [samples,centers]=await Promise.all([loadBlock(d,v.samples,0,v.name),loadBlock(d,v.centers,0,v.name)]);
    sites.push({...v,samples,centers});
   }
   for(const [key,flag] of [['vb',GPUBufferUsage.VERTEX],['ib',GPUBufferUsage.INDEX]])this[key]=await read(key,flag);
   for(const [key,name] of [['leaves','crown'],['sky','sky'],['inscriptions','inscriptions'],['waysides','waysides'],['fractures','waysides'],['scree','scree'],['landform','scree'],['paving','paving']])if(kit.files[key]){
    const b=await createImageBitmap(new Blob([await read(key)],{type:key==='waysides'?'image/jpeg':key==='landform'?'image/webp':'image/png'}),{colorSpaceConversion:'none',premultiplyAlpha:'none'});
    this[name]=await textures(d)(name,b,0,0,key==='waysides');
    b.close();
   }
   this.models=d.createBuffer({label:'Park plant instances',size:MAX*64,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});
   this.blockers=d.createBuffer({label:'Granite neighbours',size:32768*32,usage:GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST});
   this.shade=d.createTexture({label:'Terrain occlusion',size:[512,512],format:'rgba8unorm',usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST});
   this.names=keys;this.focus=kit.focus;
   this.lists=keys.map(key=>{
    const lod=kit.meshes[key].slice();
    const far=kit.meshes['haze'+key];if(far)lod.push(far[0]);
    const distances=kit.lods?.[key]||thresholds(key);
    const extra=this.focus?.meshes[key];
    if(extra){
     // Every group can fall back to its coarse shape while a landmark
     // streams in. Never block a wheel contact on the detail buffers.
     const shell=lod[0];lod.unshift(...extra.map(()=>shell));
    }
    return lod.map((shape,i)=>({shape,inset:extra?.[i],blade:key.startsWith('blade'),stone:key.startsWith('rock'),prone:key==='groveRail'||key.startsWith('crossing')||key.startsWith('log')&&key!=='log0',end:distances[i]*(r.lite?.742:1),offset:0,count:0,
     cap:Math.min(27,distances[i]*.6),angle:0,low:[0,0,0],high:[0,0,0]}));
   });
   this.fall=this.lists[keys.indexOf('bridalveil')]?.[0]||this.lists[keys.indexOf('solSpray')]?.[0];
  this.all=this.lists.flat().sort((a,b)=>a.end-b.end);
   this.instances=new Float32Array(MAX*16);
   const banks=plots.banks?await loadBlock(d,plots.banks,0,'Waterlines'):null;
   if(kit.towers?.length){
    this.towers=new Towers(r,kit.towers);
    await this.towers.start();
   }
   const heights=kit.heights||[];
   this.surveys=heights.filter(e=>e.step===1);
   this.relief=Object.fromEntries(heights.map(e=>[e.name,e.files]));
   const clasts=plots.clasts?await loadBlock(d,plots.clasts,0,'Bedding and scree'):null;
   const crowns=plots.crowns?await loadBlock(d,plots.crowns,0,'High desert canopy'):null;
   r.buildQueue.nursery({keys,sites,lite:r.lite,banks,crowns,heights,clasts,fixtures:plots.fixtures,arms:kit.arms,faces:kit.towers?.filter(p=>!p.backdrop).map(p=>p.box),skyline:kit.towers?.some(p=>p.backdrop)});
   this.ready=true;ok=true;
  }finally{
   if(!ok)for(const k of ['vb','ib','crown','sky','inscriptions','waysides','scree','paving','models','shade','blockers'])this[k]?.destroy();
  }
 }
 prep(patch){
  if(patch.vegetation)patch.contacts=new Contacts(patch.vegetation.colliders,this.granite);
 }
 swap(patch){
  // The previous location is still drawn while a new page is prepared.
  // Commit its resource lifetime in sync with the visible geometry.
  this.focusAt(patch.x,patch.z);
  this.towers?.request(patch.x,patch.z);
  this.current=patch.vegetation;
  if(!this.current)return;
  const {blockers}=this.current;
  if(blockers.length)this.d.queue.writeBuffer(this.blockers,0,blockers);
  this.d.queue.writeTexture({texture:this.shade},this.current.shadows,{bytesPerRow:2048},[512,512]);
  this.prevX=Infinity;
  this.scratch=new Array(this.current.actors.length/10);
 }
 focusAt(x,z){
  const detail=this.focus;
  if(!detail)return;
  const delta=Math.max(Math.abs(x-detail.x),Math.abs(z-detail.z));
  if(delta>detail.range+470){
   if(this.close){this.close.vb.destroy();this.close.ib.destroy();this.close=null}
   return;
  }
  if(this.close||this.inFlight||delta>detail.range||this.retry>performance.now())return;
  const d=this.d,read=async(key,usage)=>loadBlock(d,detail.files[key],usage,'Landmark detail '+key);
  this.inFlight=Promise.allSettled([read('vb',GPUBufferUsage.VERTEX),read('ib',GPUBufferUsage.INDEX)]).then(([v,i])=>{
   if(v.status==='fulfilled'&&i.status==='fulfilled'){
    this.close={vb:v.value,ib:i.value};
    this.loads=(this.loads||0)+1;
   }else{
    v.value?.destroy();i.value?.destroy();
    this.retry=performance.now()+4500;
   }
   this.inFlight=null;
  });
 }
 update(cx,cz){
  this.focusAt(cx,cz);
  if((this.prevX-cx)**2+(this.prevZ-cz)**2<4.2**2)return;
  const poses=this.instances,a=this.current.actors,groups=this.lists,all=this.all;
  this.prevX=cx;this.prevZ=cz;
  for(const g of all){g.count=0;g.low.fill(1e9);g.high.fill(-1e9)}
  const q=this.scratch;
  // An authored skyline may carry thin ribs much farther than a roadside
  // rock. Keep these overrides independent of the contact shadow list.
  const horizon=this.current.horizon;
  let num=0,cursor=0;
  for(let i=0;i<a.length;i+=10){
   let visible=0;
   if(horizon[cursor]===i){visible=horizon[cursor+1];cursor+=2}
   const x=a[i+1],z=a[i+3],distance=(x-cx)*(x-cx)+(z-cz)*(z-cz);
   const lod=groups[a[i]];
   // A 20 m granite slab needs a much longer view distance than a pebble.
   const extra=lod[0].stone?Math.max(1,Math.min(3.86,Math.max(a[i+4],a[i+5],a[i+6])*.218)):1;
   q[i/10]=null;
   for(let j=0;j<lod.length;j++){
    const g=lod[j];
    const end=j===lod.length-1?Math.max(g.end*extra,visible):g.end*extra;
    if(distance<end*end){g.count++;q[i/10]=g;break}
   }
  }
  for(const g of all){
   g.offset=num;g.count=Math.min(g.count,MAX-num);
   num+=g.count;g.angle=g.offset;
  }
  for(let i=0;i<a.length;i+=10){
   const group=q[i/10];if(!group||group.angle>=group.offset+group.count)continue;
   const x=a[i+1],y=a[i+2],z=a[i+3],w=a[i+4],h=a[i+5],l=a[i+6],theta=a[i+7],m=a[i+8];
   let n=group.angle++*16;
   const c=Math.cos(theta),s=Math.sin(theta);
   poses[n]=w*c;poses[n+1]=0;poses[n+2]=-l*s;poses[n+3]=x;
   poses[n+4]=0;poses[n+5]=h;poses[n+6]=0;poses[n+7]=y;
   poses[n+8]=w*s;poses[n+9]=0;poses[n+10]=l*c;poses[n+11]=z;
   if(group.prone){
    const v=Math.sin(a[i+9]),t=Math.cos(a[i+9]);
    poses[n]*=t;poses[n+1]=-h*v*c;
    poses[n+4]=w*v;poses[n+5]=h*t;
    poses[n+8]*=t;poses[n+9]=-h*v*s;
   }
   poses[n+12]=m;poses[n+13]=.22+m*.78;poses[n+14]=.28+m*.72;poses[n+15]=a[i+9];
   const lo=group.low,hi=group.high;
   lo[0]=Math.min(lo[0],x);lo[1]=Math.min(lo[1],y);lo[2]=Math.min(lo[2],z);
   hi[0]=Math.max(hi[0],x);hi[1]=Math.max(hi[1],y);hi[2]=Math.max(hi[2],z);
  }
  this.live=num;this.omitted=this.scratch.length-num;this.serial++;
  if(num)this.d.queue.writeBuffer(this.models,0,poses.buffer,0,num*64);
 }
 waterfall(view,pass){
  const g=this.fall;
  if(!g?.count||!view.veil)return 0;
  pass.setPipeline(view.veil);pass.setBindGroup(0,view.floraBase);
  pass.setVertexBuffer(0,this.vb);pass.setIndexBuffer(this.ib,'uint32');
  pass.drawIndexed(g.shape[0],g.count,g.shape[1],g.shape[2],g.offset);
  return g.shape[0]*g.count/3;
 }
 draw(view,pass,mode){
  if(!this.current||!this.ready)return [0,0];
  const r=this.r;
  const x=r.at.x,z=r.at.z;
  this.update(x,z);
  if(!view.floraBase){
   const ink=view.plantInks.slice();
   // The region has no fur draw. Exhibit panels can reuse that slot
   // without adding another binding on the WebGPU minimum device.
   if(this.waysides)ink[1]=this.waysides;
   if(this.crown)ink[3]=this.crown;
   if(this.inscriptions)ink[6]=this.inscriptions;
   if(this.sky){
    // The sky draw does not need the survey field. Bind the second sky
    // there so the home sky can dissolve into it on a through drive.
    const sky=ink.slice();sky[4]=this.sky;
    view.hillSky=view.binder(this.models,view.empty,sky);
    ink[5]=this.sky;
   }
   ink[10]=this.shade;
   view.floraBase=view.binder(this.models,this.blockers,ink);
   // Ground has no signs. Reuse their texture slot for the distant
   // granite material instead of allocating another WebGPU binding.
   if(this.scree)ink[6]=this.scree;
   if(this.paving)ink[3]=this.paving;
   view.regionBase=view.binder(view.parkMap,view.empty,ink);
  }
  if(!mode)pass.setPipeline(view.canopyPipe);
  pass.setBindGroup(0,view.floraBase);pass.setVertexBuffer(0,this.vb);pass.setIndexBuffer(this.ib,'uint32');
  let calls=0,triangles=0,source=this;
  const scale=r.scale;
  for(const g of this.all){
   if(g.count<1||g===this.fall)continue;
   const a=g.low,b=g.high;
   if(mode===2){
    if(g.end>575||a[0]>x+380||b[0]<x-380||a[2]>z+380||b[2]<z-380)continue;
   }else if(mode===1){
    if(g.end>135&&g.shape[0]<400)continue;
    if((a[0]>x+100||b[0]<x-100||a[2]>z+100||b[2]<z-100))continue;
   }else if(!inside(mode===3?view.waterView:view.cull,(a[0]+b[0])*.5*scale-view.shift[0],(a[1]+b[1])*.5*scale-view.shift[1],(a[2]+b[2])*.5*scale-view.shift[2],
    (b[0]-a[0])*.5*scale+(g.blade?42:27),(b[1]-a[1])*.5*scale+(g.blade?90:65),(b[2]-a[2])*.5*scale+(g.blade?42:27)))continue;
   const bank=g.inset&&this.close||this;
   if(source!==bank){
    pass.setVertexBuffer(0,bank.vb);pass.setIndexBuffer(bank.ib,'uint32');source=bank;
   }
   const [count,first,base]=bank===this?g.shape:g.inset;
   pass.drawIndexed(count,g.count,first,base,g.offset);calls++;triangles+=g.count*count/3;
  }
  return [calls,triangles];
 }
 summary(){return {ready:this.ready,towers:this.towers?.stats(),live:this.live,focal:!!this.close,loads:this.loads||0,updates:this.serial,solids:(this.current?.colliders.length||0)/5}}
}
