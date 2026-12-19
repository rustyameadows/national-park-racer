import {clamp,unpack} from './land.js';
import {OX,OZ} from './formation.js';
import {prettyDistance} from './itineraries.js';
const pi=Math.PI,stone=[245,231,201],green=[189,204,165],lake=[116,182,186];
function heightColor(c,h,code){
 if(c===80)return lake;
 if(c===70)return [242,245,234];
 if(code==='JOTR')return c===10?[184,190,131]:h>1550?[226,185,134]:h>1040?[236,204,158]:h>500?[241,219,176]:stone;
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
  const gain=kind===80?1:clamp((1.03+dx*.44+dz*.36)/slope*.82+.18-(stripe?.084:0),.56,1.17);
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
    else ctx.drawImage(tile,.5,.5,256,256,px,pz,2048+1/scale,2048+1/scale);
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
  if(scale>.012)stroke(layout[1],'#80431fba',major?1.5:1,[4,3]);
  for(const kind of [4,5,6]){
   const width=clamp(scale*7,kind>4?2.8:1.6,12);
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
  this.tiles.set(k,shaded(unpack(page,257),8,this.r.meta.code));
  while(this.tiles.size>24)this.tiles.delete(this.tiles.keys().next().value);
 }
}
export function scaleBar(ctx,w,h,scale){
 const span=clamp(w*.19,45,122);
 const interval=10**Math.floor(Math.log10(span/scale));
 const units=Math.floor(span/scale/interval);
 const length=(units>=5?5:units>=2?2:1)*interval;
 const width=Math.round(length*scale),x=20,y=h-20;
 ctx.save();
 ctx.fillStyle='#0e3632';ctx.strokeStyle='#0e3632';ctx.lineWidth=2.5;
 ctx.beginPath();ctx.moveTo(x,y-5);ctx.lineTo(x,y);ctx.lineTo(x+width,y);ctx.lineTo(x+width,y-5);ctx.stroke();
 ctx.font='13px Camp, sans-serif';ctx.textAlign='left';ctx.fillText(prettyDistance(length),x,y-9);
 ctx.restore();
}
export function heading(ctx,x,z,angle,light='#fff5dc'){
 ctx.save();ctx.translate(x,z);ctx.rotate(angle);
 ctx.fillStyle='#143c35';
 ctx.beginPath();ctx.arc(0,0,12,0,pi*2);ctx.fill();
 ctx.lineWidth=2.3;ctx.strokeStyle=light;ctx.stroke();
 ctx.fillStyle='#ffbf49';ctx.beginPath();ctx.moveTo(0,-9);ctx.lineTo(6,6);ctx.lineTo(0,3);ctx.lineTo(-6,6);ctx.closePath();ctx.fill();ctx.restore();
}
