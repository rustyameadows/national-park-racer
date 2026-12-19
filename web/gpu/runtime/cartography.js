import {clamp,contact,maskIndex} from './land.js';
import {OX,OZ} from './formation.js';
const sea=[94,175,182],rock=[222,178,127];
const land={10:[123,174,139],20:[179,191,139],30:[192,201,145],40:[207,198,143],50:[215,199,164],60:[221,202,168],70:[236,241,230],80:sea,90:[136,187,161],95:[114,162,151],100:[180,195,159]};

// Paint a small north-up piece of the same relief the wheels are on.
// The game scrolls this by a few pixels before the next repaint.
export function drawInset(region,x,z,span){
 const n=188,step=span/148,extent=step*n*.5;
 const ctx=region.inset||=new OffscreenCanvas(n,n).getContext('2d',{willReadFrequently:true});
 const frame=ctx.createImageData(n,n);
 const h=new Float32Array(n*n),base=region.base,patch=region.patch,arid=region.meta.code==='JOTR';
 const data=frame.data;
 for(let j=0,k=0;j<n;j++)for(let i=0;i<n;i++,k++){
  const px=x+(i-94)*step,pz=z+(j-94)*step;
  const inSite=region.onRock(px,pz);
  let tint=land[60],height=0;
  if(inSite){
   const top=region.obstacle(px,pz);
   const y=region.formation.altitude(px,pz);
   height=Math.max(y,top);if(top>y+.34)tint=rock;
  }else{
   const index=maskIndex(patch,px,pz);
   height=Math.abs(patch.x-px)<128&&Math.abs(patch.z-pz)<128?contact(patch,px,pz):region.baseY(px,pz)-region.datum;
   const cell=Math.round((px-region.x0)/128)+Math.round((pz-region.z0)/128)*base.width;
   if(index>=0&&patch.mask[index+2]>95)tint=sea;
   else if(!arid)tint=land[base.c[cell]]||land[60];
  }
  h[k]=height;
  const relief=((i?height-h[k-1]:0)+(j?height-h[k-n]:0))/step;
  const shadow=clamp(.995+relief*.285,.51,1.28);
  data[k*4]=shadow*tint[0];data[k*4+1]=shadow*tint[1];data[k*4+2]=shadow*tint[2];data[k*4+3]=255;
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
export function place(region,x,z){
 if(region.onRock(x,z)){
  if(Math.hypot(x-OX-44,z-OZ+11)<82)return 'Skull Rock';
  if(x<OX-615&&z>OZ+470)return 'Jumbo Rocks';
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
