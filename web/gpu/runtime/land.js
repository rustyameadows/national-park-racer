// Coordinates throughout the map are metres east and south of the trail datum.
// Only the last step into a GPU vertex multiplies by the game's display scale.
import {fallsDeck,fallsSpan,overFalls,solApproach} from './solduc.js';
import {mora,onBridge,spanHeight} from './mora.js';
import {arrivals} from './mariposa.js';
import {tioga} from './pass.js';
import {boards} from './garden.js';
import {campRoads} from './camp-roads.js';
import {approaches,alignment} from './arrivals.js';
import {realign} from './keys.js';
import {strand} from './headlands.js';
export const clamp=(a,b,c)=>Math.max(b,Math.min(c,a));
const bin=(x,z)=>4096*Math.floor(z/256)+Math.floor(x/256);
export const smooth=(a,b,x)=>{x=clamp((x-a)/(b-a),0,1);return x*x*(3-2*x)};
export function unpack(bytes,width){
 const stride=width===257&&bytes.length===257*257*4?4:3;
 const n=bytes.length/stride,q=new Float32Array(n),c=new Uint8Array(n),cover=stride===4?new Uint8Array(n):null;
 for(let k=0,v=0;k<n;k++){
  const t=stride*k,d=bytes[t]+bytes[t+1]*256;v=(k%width?v+d:d)&65535;
  q[k]=v/12-128;c[k]=bytes[t+2];if(cover)cover[k]=bytes[t+3];
 }
 return {q,c,width,cover};
}
export function bilinear(a,width,u,v){
 const ix=Math.floor(u),iz=Math.floor(v),k=iz*width+ix;
 u-=ix;v-=iz;
 return (a[k]*(1-u)+a[k+1]*u)*(1-v)+(a[k+width]*(1-u)+a[k+width+1]*u)*v;
}
export function lines(input){
 const a=new Int32Array(input.buffer,input.byteOffset,input.byteLength/4);
 const all=[];
 for(let i=0;i<a.length;){
  const kind=a[i],n=a[i+1],name=a[i+2];i+=4;
  const xy=new Float64Array(n*2);
  let x=0,z=0,west=Infinity,north=Infinity,east=-Infinity,south=-Infinity;
  for(let j=0;j<n;j++){
   x+=a[i++];z+=a[i++];xy[j*2]=x*.1;xy[j*2+1]=z*.1;
   west=Math.min(west,xy[j*2]);east=Math.max(east,xy[j*2]);
   north=Math.min(north,xy[j*2+1]);south=Math.max(south,xy[j*2+1]);
  }
  all.push({kind,name,xy,west,north,east,south});
 }
 return all;
}
export class District {
 constructor(meta,vertical,paths,profile=null){
  this.meta=meta;this.width=meta.bounds[2]/meta.tile;this.height=meta.bounds[3]/meta.tile;
  this.base=unpack(vertical,meta.bounds[2]/meta.coarse+1);
  this.x0=meta.bounds[0];this.z0=meta.bounds[1];
  this.roads=lines(paths);
  if(meta.code==='JOTR'){realign(meta,this.roads);approaches(meta,this.roads);campRoads(meta,this.roads,alignment)}
  if(meta.code==='YOSE'){tioga(meta,this.roads);arrivals(meta,this.roads)}
  if(meta.code==='OLYM'){mora(meta,this.roads);solApproach(this.roads)}
  this.rings=this.roads.filter(s=>!s.kind);
  this.bins=new Map();this.rows=new Map();
  const heights=profile&&new Float32Array(profile.buffer,profile.byteOffset,profile.byteLength/4);
  let station=0;
  for(const line of this.roads){
   const {xy,kind}=line;
   const stage=!!(meta.stage&&kind&&meta.names[line.name].startsWith('Stage '));
   if(heights&&kind){
    line.grade=heights.subarray(station,station+xy.length/2);
    station+=xy.length/2;
   }
   const widths=meta.flares?.[meta.names[line.name]];
   if(widths?.length){
    line.widen=new Float32Array(xy.length/2);
    for(let i=1;i<widths.length;i++){
     const [start,a]=widths[i-1],[end,b]=widths[i];
     for(let j=start;j<=end;j++)line.widen[j]=a+(b-a)*(j-start)/Math.max(1,end-start);
    }
   }
   for(let j=2;j<xy.length;j+=2){
    const x=xy[j-2],z=xy[j-1],dx=xy[j]-x,dz=xy[j+1]-z;
    const lowX=Math.floor(Math.min(x,x+dx)/256),lowZ=Math.floor(Math.min(z,z+dz)/256);
    const highX=Math.floor(Math.max(x,x+dx)/256),highZ=Math.floor(Math.max(z,z+dz)/256);
    const edge={x,z,dx,dz,inv:1/(dx*dx+dz*dz),kind,name:line.name,stage};
    if(line.widen)edge.widen=[line.widen[j/2-1],line.widen[j/2]];
    if(line.grade)edge.deck=[line.grade[j/2-1],line.grade[j/2]];
    for(let v=lowZ;v<=highZ;v++){
     if(kind===0){
      if(!this.rows.has(v))this.rows.set(v,[]);
      this.rows.get(v).push(edge);
     }
     for(let u=lowX;u<=highX;u++){
      const i=v*4096+u;
      if(!this.bins.has(i))this.bins.set(i,[]);
      this.bins.get(i).push(edge);
     }
    }
   }
  }
  if(heights&&station!==heights.length)throw Error('Road elevations do not match the centreline.');
 }
 baseY(x,z){
  const {width,q}=this.base;
  return bilinear(q,width,clamp((x-this.x0)/128,0,width-1.00001),clamp((z-this.z0)/128,0,q.length/width-1.00001));
 }
 cell(x,z){
  const u=Math.floor((x-this.x0)/2048),v=Math.floor((z-this.z0)/2048);
  return u<0||u>=this.width||v<0||v>=this.height?-1:v*this.width+u;
 }
 inside(x,z){
  let odd=false;
  const row=this.rows.get(Math.floor(z/256));
  if(!row)return false;
  for(const a of row){
   if((a.z>z)!==(a.z+a.dz>z)&&x<a.x+a.dx*(z-a.z)/a.dz)odd=!odd;
  }
  return odd;
 }
 // Signed eastward distance to the local swell line. Only used for
 // beach materials and dressing. Tires still follow the exact shoreline.
 pacific(z){
  const s=this.meta.pacific;
  if(!s)return -1e6;
  const a=clamp((z-this.z0)/32,0,s.length-1.0001),i=Math.floor(a);
  return strand(z,s[i]+(s[i+1]-s[i])*(a-i));
 }
 nearby(x,z,radius){
  const found=new Set();
  for(let v=Math.floor((z-radius)/256);v<=Math.floor((z+radius)/256);v++)
   for(let u=Math.floor((x-radius)/256);u<=Math.floor((x+radius)/256);u++){
    const list=this.bins.get(v*4096+u);if(list)for(const edge of list)found.add(edge);
   }
  return found;
 }
 nearest(x,z,range=16,type=1){
  let best=range*range,hit=null;
  for(const a of this.nearby(x,z,range)){
   if(type===0?a.kind!==0:a.kind<type)continue;
   const t=clamp(((x-a.x)*a.dx+(z-a.z)*a.dz)*a.inv,0,1);
   const px=a.x+a.dx*t,pz=a.z+a.dz*t;
   const d=(px-x)**2+(pz-z)**2;
   if(d<best){hit={x:px,z:pz,distance:Math.sqrt(d),way:a};best=d}
  }
  return hit;
 }
 // Exact even-odd containment, including the disconnected coast and inholdings.
 gap(x,z,r=28){
  const d=this.nearest(x,z,r,0)?.distance??r;
  return this.inside(x,z)?d:-d;
 }
}
export const radius=128, W=2*radius+1, span=512, maskSide=1024, tile=32;
function deckAt(spans,x,z){
 for(const [px,pz,ax,az,top,fall,camber,half,skew,width]of spans){
  const u=(x-px)*ax+(z-pz)*az,v=(z-pz)*ax-(x-px)*az;
  if(Math.abs(u-skew*v)<half+.19&&Math.abs(v)<width+.125)return top+fall*u+camber*v;
 }
}
export function contact(patch,x,z){
 if(patch.spans){
  const deck=deckAt(patch.spans,x,z);
  if(deck!==undefined)return deck;
 }
 if(patch.falls&&fallsSpan(x,z))return fallsDeck(patch.falls);
 if(patch.bridge&&onBridge(x,z))return spanHeight(x,z,patch.bridge);
 const u=clamp(x-patch.x+radius,0,2*radius-.0001),v=clamp(z-patch.z+radius,0,2*radius-.0001);
 const a=patch.alt,i=Math.floor(u),j=Math.floor(v),k=i+j*W,s=u-i,t=v-j;
 const floor=s+t<=1?a[k]*(1-s-t)+a[k+1]*s+a[k+W]*t:
        a[k+W+1]*(s+t-1)+a[k+W]*(1-s)+a[k+1]*(1-t);
 return patch.garden?Math.max(floor,boards(x,z)):floor;
}
export function roadType(kind){return kind===6||kind===5||kind===3||kind===2?5:kind===4?6:kind===1?1:0}
export function maskIndex(patch,x,z){
 const ix=Math.round((x-patch.x)*2)+maskSide/2,iz=Math.round((z-patch.z)*2)+maskSide/2;
 if(ix<0||ix>=maskSide||iz<0||iz>=maskSide)return -1;
 return (ix+iz*maskSide)*4;
}
export function surface(patch,x,z,margin=0){
 const k=maskIndex(patch,x,z),a=patch.mask;
 if(k<0)return 0;
 if(patch.falls){
  if(fallsSpan(x,z))return 2;
  if(overFalls(x,z))return 4;
 }
 if(patch.garden&&boards(x,z,true)>-1e3)return 2;
 if(patch.bridge&&onBridge(x,z))return 5;
 if(patch.spans&&deckAt(patch.spans,x,z)!==undefined)return 5;
 if(patch.courts&&a[k+3]>=247&&a[k+3]<=249){
  const zone=a[k+3];
  return zone===249?5:zone===248?6:0;
 }
 const kind=a[k+1]&7;
 if(kind&&Math.abs(32*(a[k]-128)+(a[k+1]>>3))/384<roadWidth(kind)+(patch.flares?a[k+2]/24:0)+.14*margin)return patch.grove&&kind===2?1:roadType(kind);
 if(a[k+3]<8+margin)return 1;
 return !patch.flares&&a[k+2]>75?4:0;
}
export function roadWidth(kind){return kind===6?3.64:kind===5?2.85:kind===2?1.2192:2.35}
