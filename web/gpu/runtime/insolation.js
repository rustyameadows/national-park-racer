// Secondary light and surface information follows the DEM as the kart
// travels. The worker writes into BA of the road atlas, conserving two
// texture slots on devices with 16 sampled textures per stage.
import {clamp,smooth,bilinear} from './land.js';
import {read} from './keys.js';
const N=512;
function terrain(f,x,z){
 const u=(x-f.x0)*.125,v=(z-f.z0)*.125;
 const i=Math.floor(u/256),j=Math.floor(v/256);
 if(i>=0&&i<f.width&&j>=0&&j<f.height){
  const a=f.pages.get(i+j*f.width);
  if(a)return bilinear(a.q,257,u-i*256,v-j*256);
  const dx=i>>2,dz=j>>2,b=f.pages.get('v'+(dx+dz*(f.width/4)));
  if(b)return bilinear(b.q,257,u*.25-dx*256,v*.25-dz*256);
 }
 if(f.mountains)return read(f.mountains,x,z);
 return f.baseY(x,z);
}
// Walk a strip of rays from the sunward margin. Reshear every row
// into the ray direction first. This keeps the distant penumbra from
// spreading over the entire ridge after hundreds of steps. All source
// heights are independent of camera tilt and chase distance.
function sweep(f,x,z,n,stride,out,base,sun){
 const sign=sun[0]>0?-1:1;
 const direction=sun[2]/Math.abs(sun[0]);
 const rise=sun[1]/Math.abs(sun[0])*stride;
 const fetch=168,margin=6;
 const w=fetch+N+margin,h=N+2*margin;
 const x0=x-(sign===1?fetch+N/2:1-fetch-N/2)*stride,z0=z-(margin+N/2)*stride;
 const samples=new Float32Array(w*h);
 const rayCount=Math.ceil(w*direction)+h+3;
 const ridge=new Float32Array(rayCount).fill(-32768);
 const profile=new Float32Array(w*h);
 for(let v=0;v<h;v++){
  for(let u=0;u<w;u++)samples[v*w+u]=terrain(f,x0+sign*u*stride,z0+v*stride);
 }
 // Skip the first and last edge of the temporary strip. A small
 // neighbourhood is also needed on both sides to classify a ravine.
 for(let u=0;u<w;u++){
  const shift=u*direction,k0=Math.floor(shift),a=shift-k0;
  for(let v=1;v<h;v++){
   const k=k0+v,p=v*w+u;
   const y=samples[p]+a*(samples[p-w]-samples[p]);
   ridge[k]=Math.max(y,ridge[k]-rise);
  }
  if(u<fetch||u>=w-margin)continue;
  for(let v=margin;v<h-margin;v++){
   const k=k0+v,p=v*w+u;
   profile[p]=Math.max(0,ridge[k]+(ridge[k+1]-ridge[k])*a-samples[p]);
  }
 }
 const q=1/stride;
 for(let v=margin;v<h-margin;v++)for(let u=fetch;u<w-margin;u++){
  const p=v*w+u,y=samples[p];
  const mid=.25*(samples[p+2]+samples[p-2]+samples[p+w*2]+samples[p-w*2]);
  const wide=.25*(samples[p+5]+samples[p-5]+samples[p+w*5]+samples[p-w*5]);
  const detail=clamp(.5+(y-mid)*q*.599+(y-wide)*q*.182,0,1);
  const shadow=1-smooth(.032,1.47,q*profile[p]);
  const k=base+4*((v-margin)*n+(sign===1?u-fetch:N-1-u+fetch));
  out[k+2]=Math.round(255*detail);
  out[k+3]=Math.round(255*shadow);
 }
}
function local(f,x,z,n,out){
 const oX=x-N,oZ=z-N;
 // 2 m land-cover samples, with a neutral border for places without
 // aerial analysis. The strongest signature carries across an overlap.
 for(let v=0;v<N;v++){
  let at=4*(v*n+N)+2;
  for(let u=0;u<N;u++,at+=4){out[at]=128;out[at+1]=128}
 }
 for(const site of f.kit?.sites||[]){
  const left=Math.round((site.x-oX)*.5)-168,top=Math.round((site.z-oZ)*.5)-168;
  if(left>=N||top>=N||left+337<=0||top+337<=0)continue;
  for(let j=Math.max(0,-top);j<Math.min(337,N-top);j++)for(let i=Math.max(0,-left);i<Math.min(337,N-left);i++){
   const p=2*(i+j*337),a=4*((top+j)*n+N+left+i);
   const t=smooth(0,23,Math.min(i,j,336-i,336-j));
   out[a+2]=Math.round(out[a+2]+(site.samples[p]-out[a+2])*t);
   out[a+3]=Math.round(out[a+3]+(site.samples[p+1]-out[a+3])*t);
  }
 }
}
export function lighting(field,x,z,n,out){
 if(n<1024)throw Error('Terrain lighting atlas is too small');
 const key=field.meta.code;
 const sun=field.meta.sun|| (key==='VOGS'?[.88,.825,.72]:key==='OLYM'?[-.834,.518,.192]:key==='YOSE'?[-.746,.643,.172]:[-.878,.43,.211]);
 sweep(field,x,z,n,8,out,0,sun);
 sweep(field,x,z,n,32,out,N*n*4,sun);
 local(field,x,z,n,out);
 const land=field.precision?.land;
 if(land)for(let j=0,p=0;j<N;j++)for(let i=0;i<N;i++){
  const k=((N+j)*n+N+i)*4;
  out[k+2]=land[p++];out[k+3]=land[p++];
 }
}
