import {groveName} from './mariposa.js';
import {outcrop} from './boulevard.js';
import {spans} from './garden.js';
import {clamp,maskIndex} from './land.js';
import {OX,OZ} from './formation.js';
const sea=[94,175,182],rock=[222,178,127];
// Paint a small north-up piece of the same relief the wheels are on.
// The game scrolls this by a few pixels before the next repaint.
export function drawInset(region,x,z,span){
 const n=188,step=span/148,extent=step*n*.5;
 const ctx=region.inset||=new OffscreenCanvas(n,n).getContext('2d',{willReadFrequently:true});
 const patch=region.patch;
 const ground=region.paper||=new OffscreenCanvas(257,257);
 if(region.lastPaper!==patch.inset){
  ground.getContext('2d').putImageData(new ImageData(patch.inset,257,257),0,0);
  region.lastPaper=patch.inset;
 }
 const u=128.5+(x-patch.x-extent-step*.5)/4,v=128.5+(z-patch.z-extent-step*.5)/4;
 ctx.fillStyle='#eddcb1';ctx.fillRect(0,0,n,n);
 ctx.drawImage(ground,u,v,extent/2,extent/2,0,0,n,n);
 const frame=ctx.getImageData(0,0,n,n),data=frame.data;
 const h=new Float32Array(n*n);
 for(let j=0,k=0;j<n;j++)for(let i=0;i<n;i++,k++){
  const px=x+(i-94)*step,pz=z+(j-94)*step;
  if(region.onRock(px,pz)){
   const top=region.obstacle(px,pz),y=region.formation.altitude(px,pz);
   const height=Math.max(y,top);
   const tint=top>y+.34?rock:[235,202,155];
   const relief=((i&&h[k-1]?height-h[k-1]:0)+(j&&h[k-n]?height-h[k-n]:0))/step;
   h[k]=height;
   const shadow=clamp(.995+relief*.285,.51,1.28);
   for(let c=0;c<3;c++)data[k*4+c]=shadow*tint[c];
  }else if(Math.abs(px-patch.x)<127&&Math.abs(pz-patch.z)<127){
   const index=maskIndex(patch,px,pz);
   if(patch.mask[index+2]>95){
    data[k*4]=sea[0];data[k*4+1]=sea[1];data[k*4+2]=sea[2];
   }
  }
 }
 ctx.putImageData(frame,0,0);
 const a=(u)=>94+u/step;
 const paint=(color,width,dash=[])=>{ctx.strokeStyle=color;ctx.setLineDash(dash);ctx.lineWidth=width;ctx.lineJoin='round';ctx.lineCap='round';ctx.stroke()};
 const near=region.nearby(x,z,extent+2);
 for(const kind of [0,1,2]){
  ctx.beginPath();
  for(const e of near){
   if(Math.min(2,e.kind)!==kind||e.kind&&region.onRock(e.x+e.dx*.5,e.z+e.dz*.5))continue;
   ctx.moveTo(a(e.x-x),a(e.z-z));ctx.lineTo(a(e.x+e.dx-x),a(e.z+e.dz-z));
  }
  if(!kind)paint('#a13f27',2.5,[4,4]);
  else if(kind===1){paint('#917149',3);paint('#fff6d6',2)}
  else{paint('#72684f',clamp(7/step,3,9));paint('#fff6d6',clamp(4/step,1,6))}
 }
 if(patch.garden){
  ctx.beginPath();
  for(const p of spans){
   ctx.moveTo(a(p.left-x),a(p.top-z));
   ctx.lineTo(a(p.left+p.dx-x),a(p.top+p.dz-z));
  }
  paint('#694129',Math.max(2,3/step));
  paint('#f1bb6f',Math.max(1,1.8/step));
 }
 if(region.valley&&Math.abs(x-29825)<extent+30&&Math.abs(z+17597)<extent+30){
  ctx.fillStyle='#6c4a37';
  ctx.fillRect(a(29812-x),a(-17602-z),8.5/step,9.5/step);
  ctx.fillRect(a(29829-x),a(-17599-z),Math.max(1.2,2/step),5/step);
 }
 if(region.showRock){
  const lines=(paths,color,width)=>{
   ctx.beginPath();
   for(const line of paths)for(let i=0;i<line.length;i++){
    const [xx,zz]=line[i];ctx[i?'lineTo':'moveTo'](a(xx+OX-x),a(zz+OZ-z));
   }
   paint(color,width);
  };
  const m=region.formation.course;
  lines([m.road,...m.camp],'#756458',clamp(7/step,3,10));
  lines([m.road,...m.camp],'#fff4cb',clamp(3.7/step,1,7));
  lines([m.walk,...m.spurs],'#fff8da',2.4);
  lines([m.loop,m.approach],'#fff9d5',5);
  lines([m.loop,m.approach],'#c75a35',3);
  const sx=a(OX+44.6-x),sz=a(OZ-11.5-z);
  ctx.beginPath();ctx.arc(sx,sz,6,0,Math.PI*2);ctx.fillStyle='#183737';ctx.fill();paint('#fff4cb',2);
 }
 return new Uint8Array(ctx.getImageData(0,0,n,n).data.buffer);
}
// The campground and the loop are part of one streamed site. Only
// the spurs south of the trail crossing are in the campground.
export function jumboCamp(x,z){
 const u=x-OX,v=z-OZ;
 return u> -812&&u<196&&v>(u< -143?482:549)&&v<854;
}
export function place(region,x,z){
 if(region.tunnel)return 'Wawona Tunnel';
 if(region.hasRock&&x>450&&x<3480){
  const formation=outcrop(x,z);
  if(formation)return formation;
 }
 if(region.valley&&z>26500){
  const label=groveName(x,z);
  if(label)return label;
 }
 if(region.valley&&Math.hypot(x+7655,z-3077)<51)return 'Tunnel View';
 if(region.meta.code==='OLYM'&&x>7310&&x<8610&&z> -10186&&z< -9703){
  if(Math.hypot(x-8489,z+9787)<24)return 'Canyon Creek Shelter';
  if(Math.hypot(x-7421,z+10115)<58)return 'Sol Duc Trailhead';
  if(Math.hypot(x-8553,z+9753)<32)return 'Sol Duc Falls';
 }
 if(region.meta.code==='OLYM'&&x>29800&&x<33200){
  if(x<30500&&z< -13702)return 'Hurricane Hill';
  if(x<31160&&z< -12210)return 'Hurricane Hill Trail';
  if(x>32415&&z> -11660&&z< -11350)return 'Hurricane Ridge';
 }
 if(region.meta.code==='OLYM'&&x< -51050){
  if(Math.hypot(x+52641,z+7224)<249)return 'Rialto Beach';
  if(Math.hypot(x+51248,z+7342)<56)return 'Dickey River';
 }
 if(region.hasRock){
  if(Math.hypot(x+8751,z+8692.3)<126)return 'West Entrance';
  if(Math.hypot(x+8132.9,z+8261.4)<99)return 'West Entrance Station';
  if(Math.hypot(x-12391,z+7155.6)<84||Math.hypot(x-12391,z+7024.88)<93)return 'North Entrance';
  if(Math.hypot(x-34589,z-37269.5)<91)return 'South Entrance';
 }
 if(region.valley&&Math.hypot(x-1565,z-1833)<24)return 'Geology Hut';
 if(region.valley&&Math.hypot(x-1512,z-1674)<99)return 'Glacier Point';
 if(region.valley&&Math.hypot(x-29826,z+17556)<171)return 'Tioga Pass';
 if(region.onRock(x,z)){
  if(Math.hypot(x-OX-44,z-OZ+11)<82)return 'Skull Rock';
  if(jumboCamp(x,z))return 'Jumbo Rocks';
  return 'Skull Rock Trail';
 }
 const hit=region.nearest(x,z,32);
 const name=hit&&region.meta.names[hit.way.name];
 if(name==='Cholla Cactus Garden Nature')return 'Cholla Cactus Garden';
 if(name==='Keys View Loop Nature')return 'Keys View';
 if(name&&name.length<=29)return name;
 const p=region.waypoints?.find(t=>Math.hypot(t.x-x,t.z-z)<145);
 return p?.name||(hit?.way.kind===1?'Trail':hit?'Park road':'Open country');
}
