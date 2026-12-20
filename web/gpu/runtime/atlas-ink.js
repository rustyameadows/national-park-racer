import {clamp} from './land.js';
import {gateShape,prettyDistance} from './itineraries.js';

const pi=Math.PI,turn=2*pi,ink='#153a36',ivory='#fff8df',blue='#006c89';
const circle=(ctx,x,y,r,fill,stroke,width)=>{
 ctx.beginPath();ctx.arc(x,y,r,0,turn);
 if(fill){ctx.fillStyle=fill;ctx.fill()}
 if(stroke){ctx.strokeStyle=stroke;ctx.lineWidth=width;ctx.stroke()}
};
const box=(x,y,w,h)=>[x-w*.5,y-h*.5,x+w*.5,y+h*.5];

const entrances=new Map();
export function gateway(c,p,x,y,hot){
 const d=gateShape(p);
 if(!d)return false;
 let path=entrances.get(d);
 if(!path){path=new Path2D(d);entrances.set(d,path)}
 const half=hot?15:13;
 c.save();c.translate(x,y);c.beginPath();c.roundRect(-half,-half,half*2,half*2,6);
 c.fillStyle=hot?'#b6361b':p.camp?'#aee3c2':'#f5c25d';
 c.lineJoin='round';c.lineWidth=4.5;c.strokeStyle='#fff8e3';c.stroke();
 c.lineWidth=2;c.strokeStyle=hot?'#802614':'#153a36';c.stroke();c.fill();
 c.scale(half/15,half/15);c.translate(-12,-12);
 c.fillStyle=hot?'#fffce6':'#103732';c.fill(path);c.restore();
 return true;
}
export function furniture(ctx,w,h,scale){
 // A small ink compass, true north at the top of the sheet.
 ctx.save();ctx.translate(42,53);ctx.lineJoin='round';
 if(w<490)ctx.scale(.79,.79);
 circle(ctx,0,0,27,ivory,ink,1.8);
 for(let i=0;i<16;i++){
  ctx.rotate(turn/16);
  ctx.beginPath();ctx.moveTo(0,21);ctx.lineTo(0,i%4===3?25:23);
  ctx.strokeStyle=ink;ctx.lineWidth=i%4===3?1.8:1;ctx.stroke();
 }
 for(const color of ['#bb3e20',ink]){
  ctx.beginPath();ctx.moveTo(0,-20);ctx.lineTo(7,2);ctx.lineTo(-7,2);ctx.closePath();
  ctx.fillStyle=color;ctx.fill();
  ctx.rotate(pi);
 }
 circle(ctx,0,0,3.2,ivory,ink,1.2);
 ctx.fillStyle=ink;ctx.font='bold 14px Camp,sans-serif';ctx.textAlign='center';
 ctx.lineWidth=4;ctx.strokeStyle=ivory;ctx.strokeText('N',0,-31);ctx.fillText('N',0,-31);
 ctx.restore();
 const span=clamp(w*.16,36,118);
 const interval=10**Math.floor(Math.log10(span/scale));
 const units=Math.floor(span/scale/interval);
 const length=(units>=5?5:units>=2?2:1)*interval;
 const width=Math.round(length*scale),x=18,y=h-17;
 ctx.save();ctx.strokeStyle=ink;ctx.lineWidth=1.4;
 ctx.fillStyle=ivory;ctx.fillRect(x,y-5,width,6);
 ctx.fillStyle=ink;ctx.fillRect(x,y-5,width/2,6);ctx.strokeRect(x,y-5,width,6);
 ctx.font='14px Camp,sans-serif';ctx.textAlign='left';ctx.lineJoin='round';
 ctx.lineWidth=4;ctx.strokeStyle=ivory;ctx.strokeText(prettyDistance(length),x,y-11);
 ctx.fillText(prettyDistance(length),x,y-11);ctx.restore();
}

// Screen-space collision reservations. Keep road, place and player ink
// readable without moving the actual anchors on the ground.
export class Letters{
 constructor(ctx,w,h,x,y,route){
  this.ctx=ctx;this.w=w;this.h=h;
  this.x=x;this.y=y;
  this.busy=[[0,0,79,82],[0,h-55,148,h],[w-215,h-74,w,h]];
  if(route)this.busy.push([w-226,0,w,63]);
  this.player=box(x,y+10,64,90);
  this.busy.push(this.player);
 }
 reserve(x,y,w,h){
  const a=box(x,y,w,h);
  if(a[0]<9||a[2]>this.w-9||a[1]<9||a[3]>this.h-9)return false;
  if(this.busy.some(b=>a[0]<b[2]&&a[2]>b[0]&&a[1]<b[3]&&a[3]>b[1]))return false;
  this.busy.push(a);
  return true;
 }
 pin(x,y){
  if(x<-5||x>this.w+5||y<0||y>this.h+32)return;
  this.busy.push(box(x+10,y-17,45,43));
  const c=this.ctx;
  c.save();c.translate(x,y);c.lineJoin='round';
  c.beginPath();c.moveTo(0,0);c.lineTo(0,-34);c.lineTo(25,-26);c.lineTo(0,-16);
  c.strokeStyle=ivory;c.lineWidth=6;c.stroke();
  c.fillStyle='#e05426';c.fill();c.strokeStyle='#853715';c.lineWidth=2.3;c.stroke();
  circle(c,0,0,3.6,'#b43719',ivory,1.75);
  c.restore();
 }
 relief(features,px,pz,scale,dots){
  if(!features||scale<.046)return;
  const c=this.ctx;
  c.save();c.lineJoin='round';c.textAlign='center';c.textBaseline='middle';
  for(const [name,east,south,metres] of features){
   const x=px(east),y=pz(south);
   if(!this.reserve(x,y,17,16))continue;
   c.beginPath();c.moveTo(x,y-7);c.lineTo(x+7,y+5);c.lineTo(x-7,y+5);c.closePath();
   c.strokeStyle=ivory;c.lineWidth=3.6;c.stroke();c.fillStyle='#873b20';c.fill();
   const known=dots.some(d=>d.p.name===name);
   const label=(known?'':name)+(known||scale>=.142?(known?'':'  ·  ')+metres+' m':'');
   c.font='italic 14px Camp,sans-serif';
   const width=c.measureText(label).width;
   for(const v of [y-18,y+18]){
    if(!this.reserve(x,v,width+5,17))continue;
    c.lineWidth=3.5;c.strokeText(label,x,v);c.fillText(label,x,v);break;
   }
  }
  c.restore();
 }
 mark(dots,scale){
  const c=this.ctx;
  c.save();c.lineJoin='round';c.textAlign='center';c.textBaseline='middle';
  for(const {u,v} of dots)this.busy.push(box(u,v,37,37));
  for(const {u,v,p,hot} of [...dots].reverse()){
   if(!hot&&scale<.018)continue;
   const pts=hot?17:15;
   c.font=pts+'px Camp,sans-serif';
   const text=p.name,width=c.measureText(text).width;
   const d=width*.5+25;
   const prefer=u<this.w*.64?1:-1;
   for(const [dx,dy] of [[d*prefer,0],[-d*prefer,0],[0,-35],[0,35]]){
    const x=u+dx,y=v+dy;
    if(!this.reserve(x,y,width+6,24))continue;
    c.lineWidth=5;c.strokeStyle=ivory;c.strokeText(text,x,y);
    c.fillStyle=hot?'#8d321c':ink;c.fillText(text,x,y);
    break;
   }
  }
  c.restore();
 }
 sites(rows,px,pz,scale,chosen,cursor){
  if(scale<1.06||!rows.length)return [];
  const c=this.ctx,out=[];
  c.save();c.font='bold 12px Camp,system-ui,sans-serif';
  c.textAlign='center';c.textBaseline='middle';c.lineJoin='round';
  // The same anchor is used for pointer and controller selection.
  // Never nudge a campsite number onto a neighbouring table.
  for(const site of rows){
   const u=px(site.x),v=pz(site.z);
   if(u<0||u>this.w||v<0||v>this.h)continue;
   const label=site.label||site.id;
   const w=Math.ceil(c.measureText(label).width)+9;
   if(!this.reserve(u,v,w+3,22))continue;
   const hot=site===chosen||cursor&&Math.abs(cursor[0]-u)<w/2+1&&Math.abs(cursor[1]-v)<11;
   c.beginPath();c.roundRect(u-w/2,v-8.5,w,17,4);
   c.strokeStyle=ivory;c.lineWidth=3;c.stroke();
   c.fillStyle=hot?'#c3431e':'#633c23';c.fill();
   c.fillStyle=ivory;c.fillText(label,u,v+.7);
   out.push({u,v,w,site});
  }
  c.restore();
  return out;
 }
 roads(region,cx,cz,scale){
  if(scale<.032)return;
  const {ctx:c,w,h}=this,drawn=new Set();
  const paths=[],limit=Math.max(2,Math.floor(w*h/92500));
  const x0=cx-w*.5/scale,z0=cz-h*.5/scale;
  for(const road of region.roads){
   const {kind,name,west,east,north,south,xy}=road;
   if(!kind||!name||west>x0+w/scale||east<x0||north>z0+h/scale||south<z0)continue;
   if(kind===1&&scale<.16||kind!==1&&kind<4)continue;
   let text=region.meta.names[name];
   if(kind===1&&text&&/(?: Nature|^Discovery|^Minerva Hoyt)$/.test(text))text+=' Trail';
   if(!text||text.length>47||/^Nps Road/i.test(text))continue;
   const length=Math.hypot(east-west,south-north)*scale;
   if(length<text.length*6.8)continue;
   paths.push({xy,text,kind,priority:kind*200+Math.min(800,length)});
  }
  c.save();c.lineJoin='round';c.textAlign='center';c.textBaseline='middle';
  paths.sort((a,b)=>b.priority-a.priority);
  for(const {xy,text,kind} of paths){
   if(drawn.has(text))continue;
   const trail=kind===1;
   c.font=(trail?'italic 600 12px':'600 13px')+' system-ui,sans-serif';
   const width=c.measureText(text).width;
   // Follow a readable part of the alignment. Keep casual labels clear
   // of hairpins, and never rotate the lettering upside down.
   let i0=0;
   for(let i=2;i<xy.length;i+=2){
    const u=(xy[i]-x0)*scale,v=(xy[i+1]-z0)*scale;
    let a=(xy[i0]-x0)*scale,b=(xy[i0+1]-z0)*scale;
    if(i0>i-2||u< -width||v< -width||u>w+width||v>h+width){i0=i;continue}
    const len=Math.hypot(u-a,v-b);
    if(len<width*.87)continue;
    if(len>width*2.5){a=u-(u-a)*width/len;b=v-(v-b)*width/len}
    let angle=Math.atan2(v-b,u-a);
    if(angle>pi*.5)angle-=pi;
    if(angle< -pi*.5)angle+=pi;
    i0=i;
    if(Math.abs(angle)>1.27)continue;
    const cos=Math.cos(angle),sin=Math.sin(angle);
    const x=(a+u)*.5+sin*14,z=(b+v)*.5-cos*14;
    if(!this.reserve(x,z,cos*width+21,Math.abs(sin)*width+22))continue;
    c.save();c.translate(x,z);c.rotate(angle);
    c.strokeStyle='#fff5dce8';c.lineWidth=4;c.strokeText(text,0,0);
    c.fillStyle=trail?'#633f2a':'#553f29';c.fillText(text,0,0);
    c.restore();drawn.add(text);
    break;
   }
   if(drawn.size>=limit)break;
  }
  c.restore();
 }
 driver(angle,aim){
  const {ctx:c,w,h,x,y}=this;
  const off=x<0||x>w||y<0||y>h;
  // Clamp a distant driver to the line from the centre to the vehicle.
  // The edge pointer shows where home is even on a long side trip.
  const dx=x-w*.5,dy=y-h*.5;
  const at=off?Math.min((w*.5-40)/Math.abs(dx),(h*.5-40)/Math.abs(dy)):1;
  let u=clamp(w*.5+dx*at,21,w-21),v=clamp(h*.5+dy*at,21,h-21);
  if(off){
   if(v<79&&u<94)u=Math.min(94,w/2);
   if(v<64&&u>w-212)v=77;
   if(v>h-78&&(u<140||u>w-226))v=h-87;
  }
  c.save();c.translate(u,v);c.lineJoin='round';
  if(off)c.scale(.76,.76);
  else circle(c,0,0,29,'#00769730',null,0);
  c.shadowColor='#103b3b94';c.shadowOffsetY=1.6;c.shadowBlur=4.5;
  circle(c,0,0,19.5,blue,ivory,3);
  c.shadowColor='transparent';
  c.save();c.rotate(off?Math.atan2(dx,-dy):angle);
  c.beginPath();c.moveTo(0,-13);c.lineTo(9.6,9.5);c.lineTo(0,5.3);c.lineTo(-9.6,9.5);c.closePath();
  c.fillStyle='#ffcd48';c.fill();c.strokeStyle='#fff8e9';c.lineWidth=1.8;c.stroke();
  c.restore();
  if(!aim||off||Math.hypot(dx,dy)>62){
   const pos=v>h-52?-34:34;
   c.font='15px Camp,sans-serif';c.textAlign='center';c.textBaseline='middle';
   c.lineWidth=5;c.strokeStyle=ivory;c.strokeText('You',0,pos);
   c.fillStyle='#004560';c.fillText('You',0,pos);
  }
  c.restore();
 }
}
