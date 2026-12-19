// A dedicated geometry worker. Terrain requests finish atomically. The thread
// never sees a GPU device, game state, keyboard or network credentials.
import {clamp,smooth,unpack,bilinear,District,radius,W,span,maskSide,tile,roadWidth} from './land.js';

export class Field extends District {
 constructor(meta,vertical,paths,rim,visit,scale){
  super(meta,vertical,paths);
  this.pages=new Map();this.rim=new Float32Array(rim.buffer);
  this.home=visit;this.scale=scale;this.datum=meta.utm[2];
 }
 // Derive both the physical grade and the painted edge from the centreline.
 // On switchbacks choose the nearest segment, never their average.
 trace(x,z){
  const a=new Uint8Array(maskSide**2*4);
  new Uint32Array(a.buffer).fill(0xff0000ff);
  const sq=new Float32Array(maskSide*maskSide).fill(1024);
  const fall=new Float32Array(maskSide*maskSide);
  const r=span*.5,w=maskSide;
  const offx=x-r,offz=z-r;
  for(const e of this.nearby(x,z,r+12)){
   if(!e.kind)continue;
   const trail=e.kind===1;
   const reach=trail?3:10;
   let ax=e.x,az=e.z,bx=ax+e.dx,bz=az+e.dz;
   if(Math.min(ax,bx)>x+r+reach||Math.max(ax,bx)<x-r-reach||Math.min(az,bz)>z+r+reach||Math.max(az,bz)<z-r-reach)continue;
   const n=Math.max(1,Math.ceil(Math.sqrt(1/e.inv)/6));
   let h0=0,h1=0;
   const bed=t=>{
    const u=ax+e.dx*t,v=az+e.dz*t;
    // Road grading follows the DEM along the centreline. A short, symmetric
    // filter keeps a taxiing kart off the slope of a road cut or ditch.
    return this.y(u,v)*.52+.12*(this.y(u+5,v)+this.y(u-5,v)+this.y(u,v-5)+this.y(u,v+5));
   };
   if(!trail)h0=bed(0);
   for(let part=0;part<n;part++){
    const t=part/n,xx=ax+t*e.dx,zz=az+t*e.dz,dx=e.dx/n,dz=e.dz/n;
    if(!trail)h1=bed((part+1)/n);
    const left=Math.max(0,Math.floor((Math.min(xx,xx+dx)-reach-offx)*2));
    const right=Math.min(w-1,Math.ceil((Math.max(xx,xx+dx)+reach-offx)*2));
    const top=Math.max(0,Math.floor((Math.min(zz,zz+dz)-reach-offz)*2));
    const bottom=Math.min(w-1,Math.ceil((Math.max(zz,zz+dz)+reach-offz)*2));
    for(let j=top;j<=bottom;j++)for(let i=left;i<=right;i++){
     const px=i*.5+offx-xx,pz=j*.5+offz-zz;
     const s=clamp((px*dx+pz*dz)*e.inv*n*n,0,1);
     const d=(px-dx*s)**2+(pz-dz*s)**2;
     if(d>reach*reach)continue;
     const k=j*w+i,l=k*4;
     const val=Math.floor(Math.sqrt(d)*8+.5);
     if(trail){a[l+3]=Math.min(val,a[l+3]);continue}
     if(d>sq[k]||d===sq[k]&&e.kind<=a[l+1])continue;
     sq[k]=d;
     // Preserve the signed distance across the centre line. A half-metre
     // texel may cover both painted stripes and a sliver of road.
     const sign=(px*dz-pz*dx)<0?-1:1;
     a[l]=128+sign*Math.min(127,Math.round(Math.sqrt(d)*12));a[l+1]=e.kind;fall[k]=h0+(h1-h0)*s;
    }
    h0=h1;
   }
  }
  this.road=a;this.bed=fall;
 }
 y(x,z){
  const ux=(x-this.x0)*.125,vz=(z-this.z0)*.125;
  const ix=Math.floor(ux/256),iz=Math.floor(vz/256);
  const page=this.pages.get(iz*this.width+ix);
  if(!page||ix<0||ix>=this.width)return this.baseY(x,z)-this.datum;
  return bilinear(page.q,257,ux-ix*256,vz-iz*256)-this.datum;
 }
 rimY(x,z,h){
  const a=this.home,dx=x-a[0],dz=z-a[1],n=a[2];
  const dist=Math.max(-dx,-dz,dx-n,dz-n);
  if(dist>55||dist< -12)return h;
  const side=dist===-dz?0:dist===dz-n?1:dist===-dx?2:3;
  const f=clamp(side<2?dx:dz,0,n-.00001),k=Math.floor(f);
  const i=side*(n+1)+k;
  const value=this.rim[i]+(this.rim[i+1]-this.rim[i])*(f-k);
  return value+(h-value)*smooth(0,55,dist);
 }
 sample(x,z,dx,dz){
  const distance=Math.max(Math.abs(dx),Math.abs(dz));
  const ux=(x-this.x0)*.125,vz=(z-this.z0)*.125;
  const ix=Math.floor(ux/256),iz=Math.floor(vz/256);
  const local=ix>=0&&ix<this.width?this.pages.get(iz*this.width+ix):null;
  const stride=this.base.width;
  const bx=clamp(ux/16,0,stride-1.00001),bz=clamp(vz/16,0,this.base.q.length/stride-1.00001);
  const distant=bilinear(this.base.q,stride,bx,bz);
  let h=distant;
  let c=this.base.c[Math.round(bz)*stride+Math.round(bx)];
  if(local&&distance<2020){
   const tx=ux-ix*256,tz=vz-iz*256;
   const close=bilinear(local.q,257,tx,tz);
   h=close+(distant-close)*smooth(1000,2020,distance);
   c=local.c[Math.round(tz)*257+Math.round(tx)];
  }
  h-=this.datum;
  if(distance<256){
   const k=(dz*2+512)*1024+dx*2+512;
   const kind=this.road[k*4+1];
   if(kind){
    const d=Math.abs(this.road[k*4]-128)/12,road=roadWidth(kind);
    const fit=(1-smooth(road-.23,road+4.7,d))*(1-smooth(188,255,distance));
    h+=(this.bed[k]-h)*fit;
    if(d<=road+.34)c=50;
   }
  }
  h=this.rimY(x,z,h);
  if(this.siteRim){
   const ex=x-9264,ez=z-1480;
   const border=Math.max(-ex,-ez,ex-1344,ez-1216);
   if(border> -12&&border<52){
    const start=border===-ez?0:border===ez-1216?1345:border===-ex?2690:3907;
    const f=start<2690?clamp(ex,0,1344):clamp(ez,0,1216);
    const y=this.siteRim[start+f];h=y+(h-y)*smooth(0,52,border);
   }
  }
  this.cover=c;
  return h;
 }
 build(x,z){
  this.trace(x,z);
  const N=radius*2;
  // Nested rings on a fixed global grid. Vertices on the outer seam are
  // interpolated onto the NEXT ring, so LOD changes have no open seams.
  const count=8*8*5-4*4;
  const vb=new Uint8Array(count*(tile+1)**2*32);
  const floats=new Float32Array(vb.buffer),snorm=new Int8Array(vb.buffer);
  const blocks=[],grids=[];
  for(const step of [1,4,16,64,256]){
   const height=new Float32Array(W*W),type=new Uint8Array(W*W);
   for(let j=0,k=0;j<W;j++)for(let i=0;i<W;i++,k++){
    const dx=(i-radius)*step,dz=(j-radius)*step;
    height[k]=this.sample(x+dx,z+dz,dx,dz);type[k]=this.cover;
   }
   grids.push({step,height,type});
  }
  const alt=grids[0].height;
  // Shore data used by the tires and the shader comes from the same cells.
  const fine=grids[0].type;
  for(let j=0;j<2*N;j++)for(let i=0;i<2*N;i++){
   const k=(Math.floor(j*.5))*W+Math.floor(i*.5);
   const f=(i&1)*.5,g=(j&1)*.5;
   const w=(fine[k]===80)*(1-f)*(1-g)+(fine[k+1]===80)*f*(1-g)+(fine[k+W]===80)*(1-f)*g+(fine[k+W+1]===80)*f*g;
   const to=((j+256)*1024+i+256)*4;
   this.road[to+2]=Math.round(w*255);
  }
  let v=0;
  for(let level=0;level<grids.length;level++){
   const {step,height,type}=grids[level];
   const wide=grids[level+1];
   if(wide)for(let j=0;j<W;j++)for(let i=0;i<W;i++){
    const d=Math.max(Math.abs(i-radius),Math.abs(j-radius));
    if(d<radius-18)continue;
    const k=j*W+i,qx=radius+(i-radius)*.25,qz=radius+(j-radius)*.25;
    height[k]+=(bilinear(wide.height,W,qx,qz)-height[k])*smooth(radius-18,radius,d);
   }
   for(let bz=0;bz<N;bz+=tile)for(let bx=0;bx<N;bx+=tile){
    if(level&&bx>=96&&bx<160&&bz>=96&&bz<160)continue;
    let lo=1e6,hi=-1e6;
    const first=v,scale=this.scale;
    for(let j=bz;j<=bz+tile;j++)for(let i=bx;i<=bx+tile;i++){
     const dx=(i-radius)*step,dz=(j-radius)*step;
     const k=j*W+i,h=height[k];
     const face=type[k];
     const nx=height[i>0?k-1:k]-height[i<N?k+1:k];
     const nz=height[j>0?k-W:k]-height[j<N?k+W:k];
     const ny=2*step,inv=127/Math.sqrt(nx*nx+ny*ny+nz*nz);
     const w=v*8,a=v*32;
     floats[w]=(x+dx)*scale;floats[w+1]=h*scale;floats[w+2]=(z+dz)*scale;
     snorm[a+12]=Math.round(nx*inv);snorm[a+13]=Math.round(ny*inv);snorm[a+14]=Math.round(nz*inv);
     vb[a+16]=face===10?255:0;vb[a+17]=face===30||face===40||face===90?255:face===20?105:0;
     vb[a+18]=face===80?255:0;vb[a+19]=face===70?255:0;
     floats[w+5]=face===60?1:0;floats[w+6]=face===20?1:0;
     vb[a+28]=33;
     lo=Math.min(lo,h);hi=Math.max(hi,h);v++;
    }
    const e=step*tile*.5;
    blocks.push([first,level,(x+(bx-radius)*step+e)*scale,(hi+lo)*.5*scale,(z+(bz-radius)*step+e)*scale,e*scale,(hi-lo)*.5*scale+.11,e*scale]);
   }
  }
  if(v*32!==vb.byteLength)throw Error('Terrain ring mismatch');
  const mask=this.road;this.road=null;this.bed=null;
  return {vb,blocks,alt,mask,x,z,type:fine};
 }
}

let field;
if(typeof self!=='undefined'&&typeof document==='undefined')self.onmessage=event=>{
 const {action,id,meta,vertical,paths,rim,visit,scale,x,z,keep,pages}=event.data;
 try{
  if(action==='art'){field.siteRim=event.data.edge;return}
  if(action==='start'){
   field=new Field(meta,vertical,paths,rim,visit,scale);
  }else{
   for(const key of field.pages.keys())if(!keep.includes(key))field.pages.delete(key);
   for(const [key,bytes] of pages)field.pages.set(key,unpack(bytes,257));
   const start=performance.now(),patch=field.build(x,z);
   self.postMessage({id,patch,ms:Math.round(performance.now()-start)},[patch.vb.buffer,patch.alt.buffer,patch.mask.buffer,patch.type.buffer]);
  }
 }catch(e){self.postMessage({id,error:e.message+' '+e.stack})}
};
