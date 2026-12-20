// Unlike the line on the map, a tyre print in dust should weather away.
// Keep just the ground contacts. 49,152 segments at 32 bytes fit in 1.5 MiB.
// The existing small camera mask still clips and shades the visible ones.
const capacity=512,perBlock=96,stride=8;
export class Impressions {
 constructor(){
  this.blocks=[];this.active=[null,null];this.clock=0;this.frame=0;
 }
 tick(time,wet,serial,canDrive){
  const dt=time-this.before;
  if(this.leg!==serial||!(dt>=0&&dt<.5)||!canDrive)this.active.fill(null);
  this.usable=canDrive&&this.leg===serial&&dt>0&&dt<.5;
  // Time comes from the game. Opening the map stops it. Rain actually
  // erodes old marks, so clearing the weather cannot bring them back.
  if(dt>0&&dt<.5)this.clock+=dt*(1/1200+wet/75);
  this.frame++;this.before=time;this.leg=serial;
 }
 add(wheel,x,z,px,pz,force,slip,width){
  const h=this.active[wheel];
  let b,k;
  // Join successive tiny contacts only where they form one nearly
  // straight section. Never fit a chord across a hop, turn or reversal.
  if(h&&h.frame+1===this.frame&&h.x===px&&h.z===pz){
   const data=h.b.data,i=h.k,dx=x-data[i+2],dz=z-data[i+3];
   const run=dx*dx+dz*dz;
   if(run<.41**2&&dx*(x-px)+dz*(z-pz)>0&&
    (dx*(z-pz)-dz*(x-px))**2<run*.025**2){
    b=h.b;k=i;
   }
  }
  if(!b){
   b=this.blocks.at(-1);
   if(!b||b.n===perBlock){
    b=this.blocks.length===capacity?this.blocks.shift():{data:new Float32Array(perBlock*stride)};
    b.n=0;b.x0=b.x1=px;b.z0=b.z1=pz;
    this.blocks.push(b);
   }
   k=b.n++*stride;
   b.data[k+2]=px;b.data[k+3]=pz;
   b.x0=Math.min(px,b.x0);b.x1=Math.max(px,b.x1);
   b.z0=Math.min(pz,b.z0);b.z1=Math.max(pz,b.z1);
  }
  const a=b.data;
  // Save six bits of circumferential phase above the fractional pressure.
  // Two staggered dies repeat per period. The mask can resolve their
  // alternating shoulders, though not the fine cuts on the tyre itself.
  const offset=(h?.phase||0)+Math.hypot(x-px,z-pz)/.282;
  const phase=offset%1;
  a[k]=x;a[k+1]=z;a[k+4]=this.clock;a[k+5]=Math.floor(phase*64)+Math.min(.9999,force);a[k+6]=slip;a[k+7]=width;
  b.x0=Math.min(x,b.x0);b.x1=Math.max(x,b.x1);
  b.z0=Math.min(z,b.z0);b.z1=Math.max(z,b.z1);
  b.last=this.clock;
  this.active[wheel]={b,k,x,z,phase,frame:this.frame};
 }
 visible(vertices,eyeX,eyeZ,sx,sz){
  const cx=eyeX+sx,cz=eyeZ+sz;
  let n=0;
  for(let j=this.blocks.length-1;j>=0;j--){
   const b=this.blocks[j],a=b.data;
   if(this.clock-b.last>1)break;
   if(b.x1<cx-34||b.x0>cx+34||b.z1<cz-34||b.z0>cz+34)continue;
   for(let i=b.n*stride-stride;i>=0;i-=stride){
    const age=this.clock-a[i+4];
    if(age>=1||Math.abs(a[i]-cx)>34||Math.abs(a[i+1]-cz)>34)continue;
    if(n+stride>vertices.length)return n;
    vertices[n++]=a[i]-sx;vertices[n++]=a[i+1]-sz;
    vertices[n++]=a[i+2]-sx;vertices[n++]=a[i+3]-sz;
    // Negative values distinguish weathered dust from the short race
    // ribbons. A zero is reserved for this frame's actual contacts.
    const fresh=this.active.some(h=>h?.frame===this.frame&&h.b===b&&h.k===i);
    vertices[n++]=fresh?0:-Math.max(.001,age);
    vertices[n++]=a[i+5];vertices[n++]=a[i+6];vertices[n++]=a[i+7];
   }
  }
  return n;
 }
}
