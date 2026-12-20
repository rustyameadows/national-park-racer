import {clamp,unpack} from './land.js';
import {OX,OZ} from './formation.js';
const stone=[245,231,201],green=[189,204,165],lake=[116,182,186];
function heightColor(c,h,code){
 if(c===80)return lake;
 if(c===70)return [242,245,234];
 if(code==='JOTR')return c===10?[184,190,131]:h>1550?[226,185,134]:h>1040?[236,204,158]:h>500?[241,219,176]:stone;
 if(code==='VOGS')return h>1920?[213,204,159]:h>1770?[232,181,128]:h>1640?[219,146,98]:
  h>1530?[227,166,122]:h>1430?[236,186,136]:h>1360?[240,205,159]:[241,216,174];
 if(c===10)return h>1850?[124,167,143]:[138,182,141];
 if(h>(code==='YOSE'?2950:1850))return [224,225,205];
 if(c===60)return [205,192,157];
 return green;
}
function shaded(grid,step,code){
 const {width:w,q,c}=grid,h=q.length/w;
 const sheet=new OffscreenCanvas(w,h),ctx=sheet.getContext('2d'),out=ctx.createImageData(w,h);
 for(let j=0,k=0;j<h;j++)for(let i=0;i<w;i++,k++){
  const height=q[k],kind=c[k],tone=heightColor(kind,height,code);
  const dx=(q[i<w-1?k+1:k]-q[i?k-1:k])/step;
  const dz=(q[j<h-1?k+w:k]-q[j?k-w:k])/step;
  const slope=Math.sqrt(1+(dx*dx+dz*dz)*1.12);
  const interval=step<16?20:240;
  const stripe=(height%interval)<Math.min(.25*interval,(Math.abs(dx)+Math.abs(dz))*step*.20);
  const gain=kind===80?1:clamp((1.02+dx*.44+dz*.31)/slope*.74+.27-(stripe&&step>16?.08:0),.66,1.16);
  for(let n=0;n<3;n++)out.data[k*4+n]=tone[n]*gain+((n-1)*18)*(1-gain);
  out.data[k*4+3]=255;
 }
 ctx.putImageData(out,0,0);
 return sheet;
}
function paths(region){
 const buffers=Array.from({length:7},()=>new Path2D());
 for(const {kind,xy} of region.roads){
  const p=buffers[kind];
  p.moveTo(xy[0],xy[1]);
  for(let i=2;i<xy.length;i+=2)p.lineTo(xy[i],xy[i+1]);
  if(!kind)p.closePath();
 }
 return buffers;
}
export class Relief {
 constructor(r){
  this.r=r;this.layout=paths(r);this.tiles=new Map();
  this.image=shaded(r.base,128,r.meta.code);
  [this.x0,this.z0,this.x1,this.z1]=r.rings.reduce(([a,b,c,d],g)=>[Math.min(a,g.west),Math.min(b,g.north),Math.max(c,g.east),Math.max(d,g.south)],[1e9,1e9,-1e9,-1e9]);
  this.midX=(this.x0+this.x1)*.5;this.midZ=(this.z0+this.z1)*.5;
 }
 paint(ctx,w,h,cx,cz,scale,paintTiles){
  const r=this.r,layout=this.layout;
  const left=cx-w*.5/scale,top=cz-h*.5/scale;
  ctx.save();
  ctx.fillStyle='#efe4c9';ctx.fillRect(0,0,w,h);
  ctx.scale(scale,scale);ctx.translate(-left,-top);
  const base=()=>ctx.drawImage(this.image,r.x0-64,r.z0-64,this.image.width*128,this.image.height*128);
  ctx.globalAlpha=.32;base();ctx.globalAlpha=1;
  ctx.save();ctx.clip(layout[0],'evenodd');base();
  const major=scale>.038;
  if(major&&Math.ceil(w/(scale*2048)+1)*Math.ceil(h/(scale*2048)+1)<=20){
   const tiles=[];
   const first=Math.floor((left-r.x0)/2048),last=Math.floor((left+w/scale-r.x0)/2048);
   const lower=Math.floor((top-r.z0)/2048),upper=Math.floor((top+h/scale-r.z0)/2048);
   for(let j=lower;j<=upper;j++)for(let i=first;i<=last;i++){
    if(i<0||j<0||i>=r.width||j>=r.height)continue;
    const key=i+j*r.width,px=r.x0+i*2048,pz=r.z0+j*2048;
    if(!r.meta.cells[key])continue;
    const tile=this.tiles.get(key);
    if(!tile)tiles.push([key,Math.hypot(cx-px-1024,cz-pz-1024)]);
    else {
     ctx.drawImage(tile.image,.5,.5,256,256,px,pz,2048,2048);
     if(scale>.13)contours(ctx,tile.q,px,pz,left,top,w,h,scale);
    }
   }
   if(tiles.length)paintTiles(tiles.sort((a,b)=>a[1]-b[1]).map(t=>t[0]));
  }
  ctx.restore();
  const stroke=(path,color,thickness,dash=[])=>{
   ctx.beginPath();ctx.lineWidth=thickness/scale;ctx.lineJoin='round';ctx.lineCap='round';ctx.strokeStyle=color;
   ctx.setLineDash(dash.map(a=>a/scale));ctx.stroke(path);
  };
  stroke(layout[0],'#18483f',1.6);
  stroke(layout[0],'#fff3d8',.65,[2,5]);
  ctx.save();ctx.clip(layout[0],'evenodd');
  if(scale>.012){
   if(scale>.12)stroke(layout[1],'#fff8dfbd',scale>.74?5:3.7);
   stroke(layout[1],'#814627',major?clamp(scale*3+1.65,2,3.5):1,scale>.65?[7,6]:[4,4]);
  }
  for(const kind of [4,5,6]){
   const width=clamp(scale*7+(major?3.6:0),kind>4?2.8:1.6,17);
   if(kind===4&&scale<.008)continue;
   stroke(layout[kind],kind===4?'#8c7656':'#796548',width);
   stroke(layout[kind],'#fff8db',Math.max(.6,width-1.6));
  }
  if(r.formation?.ready&&major){
   const {loop,approach,spurs,walk,camp}=r.formation.course;
   const draw=(list,tone,width)=>{
    const p=new Path2D();
    for(const line of list)for(let i=0;i<line.length;i++){
     const [x,z]=line[i];p[i?'lineTo':'moveTo'](OX+x,OZ+z);
    }
    stroke(p,tone,width);
   };
   draw([...spurs,walk,...camp],'#7c6c53',2.4);
   draw([loop,approach],'#fff9da',5);
   draw([loop,approach],'#be492c',3.25);
  }
  ctx.restore();ctx.restore();
 }
 async detail(k){
  const page=await this.r.page(k);
  if(!page)return;
  const grid=unpack(page,257);
  this.tiles.set(k,{image:shaded(grid,8,this.r.meta.code),q:grid.q});
  while(this.tiles.size>24)this.tiles.delete(this.tiles.keys().next().value);
 }
}

// Linear contours through the same USGS elevation pages as Explore. The
// map is drawn in park metres. Neighbor tiles share the last row of posts.
function contours(ctx,q,x,z,left,top,w,h,scale){
 const i0=clamp(Math.floor((left-x)/8),0,255),i1=clamp(Math.ceil((left+w/scale-x)/8),0,256);
 const j0=clamp(Math.floor((top-z)/8),0,255),j1=clamp(Math.ceil((top+h/scale-z)/8),0,256);
 const step=scale>1.28?5:scale>.45?10:20;
 const major=new Path2D(),minor=new Path2D();
 for(let j=j0;j<j1;j++)for(let i=i0,k=j*257+i;i<i1;i++,k++){
  const a=q[k],b=q[k+1],c=q[k+258],d=q[k+257];
  const lo=Math.min(a,b,c,d),hi=Math.max(a,b,c,d);
  const u=x+8*i,v=z+8*j;
  for(let y=(Math.floor(lo/step)+1)*step;y<=hi;y+=step){
   const path=y%(step*5)?minor:major;
   // Pair crossings around the lower corners of a saddle. Averaging the
   // four heights chooses which two edges meet in the ambiguous cell.
   const ab=(a<y)!==(b<y),bc=(b<y)!==(c<y),cd=(c<y)!==(d<y),da=(d<y)!==(a<y);
   const e=ab?u+(y-a)*8/(b-a):0,f=bc?v+(y-b)*8/(c-b):0;
   const g=cd?u+(y-d)*8/(c-d):0,m=da?v+(y-a)*8/(d-a):0;
   if(ab&&bc&&cd&&da){
    const low=(a<y)===((a+b+c+d)*.25<y);
    path.moveTo(e,v);path.lineTo(low?u+8:u,low?f:m);
    path.moveTo(g,v+8);path.lineTo(low?u:u+8,low?m:f);
   }else if(ab){
    path.moveTo(e,v);
    if(bc)path.lineTo(u+8,f);
    else if(cd)path.lineTo(g,v+8);
    else path.lineTo(u,m);
   }else if(bc){
    path.moveTo(u+8,f);
    if(cd)path.lineTo(g,v+8);else path.lineTo(u,m);
   }else if(cd&&da){
    path.moveTo(g,v+8);path.lineTo(u,m);
   }
  }
 }
 ctx.save();ctx.lineCap='round';
 ctx.strokeStyle='#6140264f';ctx.lineWidth=.87/scale;ctx.stroke(minor);
 ctx.strokeStyle='#553b2665';ctx.lineWidth=1.28/scale;ctx.stroke(major);
 ctx.restore();
}
