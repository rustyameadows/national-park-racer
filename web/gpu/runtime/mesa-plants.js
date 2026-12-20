// Valley of the Gods · juniper on the rim, saltbush and broken talus below.
// Work in the same ground coordinate system as the road and tyre model.
// Bins contain aerial canopy *candidates*. They don't identify a species.
import {clamp,smooth,roadWidth,maskIndex,contact} from './land.js';

const key=(i,j)=>i+8192*j;
export function indexCrowns(bytes){
 if(!bytes)return null;
 const points=new Int16Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/2),bins=new Map();
 for(let i=0;i<points.length;i+=4){
  const id=key(Math.floor(points[i]/256),Math.floor(points[i+1]/256));
  if(!bins.has(id))bins.set(id,[]);
  bins.get(id).push(i);
 }
 return {points,bins};
}
function random(i,j,s){
 let n=Math.imul(i^s,0x51daa123)+Math.imul(j,0x9489a71d);
 n=Math.imul(n^(n>>>16),0x21f0aaad);
 n=Math.imul(n^(n>>>15),0x735a2d97);
 return ((n^(n>>>15))>>>0)*2.3283064365386963e-10;
}
const sq=x=>x*x;
const spin=Math.PI*2;
export function canyonPlants(field,patch){
 const {x:cx,z:cz,mask}=patch,{ids,crowns,lite,clasts}=field.kit;
 const actors=[],colliders=[],shadows=new Uint8Array(512*512*4);
 const extent=lite?.768:1;
 const altitude=field.surface.slice(1,3).map(g=>({alt:g.support||g.height,x:0,z:0,step:g.step}));
 function ground(x,z){
  const dx=x-cx,dz=z-cz,d=Math.max(Math.abs(dx),Math.abs(dz));
  if(d<127.99)return contact(patch,x,z);
  const g=d<511.98?altitude[0]:altitude[1];
  return contact(g,dx/g.step,dz/g.step);
 }
 const panels=(field.kit.fixtures||[]).filter(([,x,z])=>sq(x-cx)+sq(z-cz)<sq(428));
 // The bare shelves at Muley Point step down towards the river.
 // The last turnout and the exposed sandstone beyond it remain open.
 const point=(x,z)=>sq((x+4698)/68)+sq((z-4788)/64)<1||
   sq((x+4653)/38)+sq((z-4715)/64)<1;
 function gap(x,z){
  if(point(x,z))return -5;
  for(const sign of panels)if(sq(x-sign[1])+sq(z-sign[2])<sq(2.29))return -5;
  const k=maskIndex(patch,x,z);
  // Outer view may still see the road where it crosses the next turn.
  if(k<0){
   const hit=field.nearest(x,z,14,4);
   return hit?hit.distance-roadWidth(hit.way.kind)-1.11:75;
  }
  const kind=mask[k+1]&7;
  return kind?Math.abs((mask[k]-128)*32+(mask[k+1]>>3))/384-roadWidth(kind)-mask[k+2]/24:75;
 }
 function habitat(x,z){
  const u=(x-field.x0)*.125,v=(z-field.z0)*.125;
  const i=Math.floor(u/256),j=Math.floor(v/256);
  const grid=field.pages.get(i+j*field.width);
  if(!grid?.cover)return 3;
  return grid.cover[Math.round(u-i*256)+Math.round(v-j*256)*257];
 }
 function hollow(x,z){
  // Dry runnels collect the greenest bunches. Leave dark open expanses
  // where the stony pavement runs between the wind-sheltered shoulders.
  const u=.683*Math.sin(.091*x+.143*z)+.461*Math.sin(.32*x-.161*z);
  const v=Math.sin(.656*z+.222*x+u)+.429*Math.sin(1.24*x-.743*z);
  return smooth(-.89,1.14,u+.619*v);
 }
 function flank(x,y,z){
  return Math.abs(ground(x+1.7,z)-y)+Math.abs(ground(x,z-1.7)-y);
 }
 function contactShade(x,z,r,depth,k){
  const u=x-cx+256,v=z-cz+256;
  if(u<-r||v<-r||u>511+r||v>511+r)return;
  const x0=Math.max(0,Math.ceil(u-r)),x1=Math.min(511,Math.floor(u+r));
  const z0=Math.max(0,Math.ceil(v-r)),z1=Math.min(511,Math.floor(v+r));
  const radius=1/(r*r);
  for(let j=z0;j<=z1;j++)for(let i=x0;i<=x1;i++){
   const t=(sq(u-i)+sq(v-j))*radius;if(t>=1)continue;
   const index=4*(i+512*j)+k;
   shadows[index]=Math.min(255,shadows[index]+depth*255*sq(1-t));
  }
 }
 function place(name,x,y,z,w,h,d,theta,tint=1){
  actors.push(ids.get(name),x,y,z,w,h,d,theta,tint,1);
 }
 function tree(x,y,z,r,a,b,c){
  const w=r*(.913+.241*b),h=r*(.849+.311*c);
  place('cedar'+(3*a|0),x,y-.06*r,z,w,h,r,b*spin,.797+.354*c);
  contactShade(x,z,.78+1.29*w,.72,0);
  contactShade(x-h,z-.84*h,1.79*w,.683,1);
  contactShade(x,z,2.87*w,.26,2);
  if(sq(x-cx)+sq(z-cz)<151*151&&r>.53)colliders.push(x,z,.184*r,y+2.2*h,0);
 }
 function scrub(x,y,z,w,t,a,b,c){
  const h=w*(.68+.392*c);
  place('scrub'+t,x,y-.024*w,z,w,h,w*(.842+.29*a),b*spin,.78+.344*a);
  contactShade(x,z,.58+.69*w,.483,0);
  contactShade(x-h*.43,z-h*.35,.53+.58*w,.394,1);
 }
 function rock(x,y,z,w,h,d,a,b,c){
  place('ledge'+(8*c|0),x,y-h*.182,z,w,h,d,a,.845+.313*b);
  const r=Math.sqrt(w*d)*.44;
  if(r>.44&&h>.393&&sq(x-cx)+sq(z-cz)<132*132)colliders.push(x,z,.416*Math.min(w,d),y+h*.794,1);
  contactShade(x,z,.57+r*1.54,.81,0);
  contactShade(x-h*.61,z-h*.501,.539+r*1.17,.726,1);
  if(w>1.5)contactShade(x,z,r*2.8,.38,2);
 }
 // Local sampling is stable across tile edges and turns. Never reseed
 // from the camera position, frame number, cache state or draw quality.
 function band(radius,spacing,s,callback){
  const r=radius*extent+47;
  const ix=Math.floor((cx-r)/spacing),iz=Math.floor((cz-r)/spacing);
  const endX=Math.ceil((cx+r)/spacing),endZ=Math.ceil((cz+r)/spacing);
  for(let j=iz;j<endZ;j++)for(let i=ix;i<endX;i++){
   const x=(i+.03+.94*random(i,j,s))*spacing;
   const z=(j+.03+.94*random(j,i,s+1))*spacing;
   const ds=sq(x-cx)+sq(z-cz);
   if(ds>r*r)continue;
   const code=habitat(x,z);
   callback(x,z,(code&15)/15,(code>>4)/15,random(i,j,s+2),random(j,i,s+3),random(i,j,s+4),random(j,i,s+5),ds);
  }
 }
 for(const [name,x,z,angle,posts,cap,radius] of panels){
  const y=ground(x,z);
  place(name,x,y,z,1,1,1,angle);
  for(const post of posts){
   const tx=x+Math.cos(angle)*post,tz=z+Math.sin(angle)*post;
   colliders.push(tx,tz,radius,y+cap,1);
   contactShade(tx,tz,.76,.68,0);
  }
  contactShade(x-cap*.83,z-cap*.643,1.75,.38,1);
 }
 // The stable cut faces are tessellated independently. Anchor their
 // larger fragments to the visible triangles, not a coarser rolling grid.
 if(clasts){
  const r=506*extent+45;
  for(let i=0;i<clasts.length;i+=10){
   const x=clasts[i]/50,z=clasts[i+2]/50;
   const ds=sq(x-cx)+sq(z-cz);
   if(ds>r*r)continue;
   const y=clasts[i+1]/50,w=clasts[i+3]*.01;
   const kind=clasts[i+8],theta=clasts[i+6]/80;
   if(kind>=8){
    if(ds>sq(239*extent+45))continue;
    const a=clasts[i+7]/128;
    scrub(x,y,z,w,kind-8,.83*a,theta/spin,a-.48);
   }else{
    const h=clasts[i+4]*.01,d=clasts[i+5]*.01;
    const f=clasts[i+9],tint=clasts[i+7]/128;
    place('ledge'+kind,x,y-.192*h,z,w,h,d,theta,tint);
    const radius=.411*Math.min(w,d);
    if(!f&&ds<sq(139)&&h>.41&&radius>.23)colliders.push(x,z,radius,y+.738*h,1);
    contactShade(x,z,.51+w*.65,.71,0);
    contactShade(x-.5*h,z-.42*h,.54+.58*w,.537,1);
   }
  }
 }
 if(sq(cx+4698)+sq(cz-4784)<sq(400)){
  for(const [x,z,w,seed] of [
   [-4714,4784,.96,2],[-4708,4787,.41,0],[-4709,4809,.56,1],
   [-4685,4779,.79,0],[-4682,4791,.47,1],[-4688,4763,.62,2],
   [-4675,4763,.48,2],[-4721,4816,.68,2],[-4727,4790,.8,0],
   [-4683,4742,.57,0],[-4666,4736,.61,2],[-4710,4757,.64,1],
   [-4748,4785,.79,0],[-4708,4743,.63,2],[-4747,4806,.55,2]
  ])tree(x,ground(x,z),z,w,(seed+.5)/3,.17+.337*seed,.56);
  for(const [x,z,w,seed] of [
   [-4691,4787,.81,1],[-4699.5,4790,.86,0],[-4700.9,4791,1.47,1],
   [-4704,4787,1.16,2],[-4684,4778,2.01,1],[-4684,4789,1.31,2],
   [-4694,4801,1.21,0],[-4698,4804,1.76,0],[-4702,4799,1.24,3],
   [-4713,4812,2.61,2],[-4690,4761,1.2,0]
  ])rock(x,ground(x,z),z,w,.33*w,.75*w,-.74+.105*seed,.832,.14*seed);
 }
 if(crowns){
  const {points:q,bins}=crowns;
  const r=516*extent+47;
  for(let j=Math.floor((cz-r)/128);j<=(cz+r)/128;j++)for(let i=Math.floor((cx-r)/128);i<=(cx+r)/128;i++){
   const rows=bins.get(key(i,j));if(!rows)continue;
   for(const k of rows){
    const x=q[k]*.5,z=q[k+1]*.5,quality=q[k+2]/30,crown=q[k+3]/220;
    const d=sq(x-cx)+sq(z-cz);
    if(d>r*r)continue;
    const y=ground(x,z),above=smooth(251,427,y);
    const a=random(q[k],q[k+1],17),b=random(q[k],q[k+1],16),c=random(q[k],q[k+1],15);
    if(flank(x,y,z)>2.44)continue;
    if(quality>1.55&&crown>.48&&above>.11&&c<above+.12){
     const w=.38+.57*crown+.117*quality+.32*(a-.51);
     if(gap(x,z)>.42+1.01*w)tree(x,y,z,w,a,b,c);
    }else if(d<sq(239*extent+47)){
     const w=.46+.543*crown+.077*quality+.296*b;
     if(gap(x,z)>.23+.554*w)scrub(x,y,z,w,crown<.18?0:crown<.51?1:2,a,b,c);
    }
   }
  }
 }
 // Silhouettes of the wind-pruned crowns reset the scale above the drop.
 band(518,9.7,311,(x,z,cover,stone,a,b,c,e)=>{
  const y=ground(x,z);
  if(y<255||e>(.056+.785*cover)*(1.-stone)*smooth(251,422,y))return;
  const s=.43+.743*b+.29*cover;
  if(gap(x,z)>.63+s&&flank(x,y,z)<1.89)tree(x,y,z,s,a,b,c);
 });
 // Red sandstone shoulders. Thick ledges break along a common strike,
 // shedding small fragments and the occasional much larger fallen plate.
 band(505,11.53,1031,(x,z,cover,stone,a,b,c,e,d)=>{
  if(e>.008+.287*stone*stone||gap(x,z)<6.2)return;
  const w=(.91+3.71*b*b)*(.833+.397*stone),y=ground(x,z);
  if(flank(x,y,z)>1.52)return;
  const h=w*(.23+.34*a);
  const angle=.089+.266*(c-.5)+(a>.76?1.641:0.);
  rock(x,y,z,w,h,w*(.52+.427*c),angle,b,c);
  if(d>sq(211*extent+47))return;
  const n=1+(a*5|0);
  for(let f=0;f<n;f++){
   const s=random(Math.floor(x),Math.floor(z),f+51),t=random(Math.floor(z),Math.floor(x),f+66);
   const tx=x+w*(s-.5)*2.4,tz=z+w*(t-.5)*2.52;
   const width=w*(.112+.331*t);
   if(gap(tx,tz)>.441+width*.726)rock(tx,ground(tx,tz),tz,width,width*(.31+.305*s),width*.717,angle+.762*(t-.5),s,t);
  }
 });
 band(223,3.62,47,(x,z,cover,stone,a,b,c,e)=>{
  const chance=(.203+1.094*cover-.253*stone)*(.221+1.617*hollow(x,z));
  if(e>chance)return;
  const w=(.485+1.036*a)*(.727+.835*cover);
  if(gap(x,z)<.27+w*.56)return;
  const y=ground(x,z);
  if(flank(x,y,z)>2.15)return;
  scrub(x,y,z,w,b>.74?1:b>.58?3:b>.15?0:2,a,b,c);
  if(c>.73&&w>.65){
   const u=x+1.63*(a-.54),v=z+1.97*(b-.5);
   if(gap(u,v)>.87)scrub(u,ground(u,v),v,w*.611,b>.69?1:3,a,a,b);
  }
 });
 // The close ground is a mix of open patches and very tight clumps.
 band(130,2.863,91,(x,z,cover,stone,a,b,c,e)=>{
  const edge=gap(x,z);
  if(edge<.341)return;
  if(e<.059+.375*stone){
   const w=.159+.982*a*a;
   if(edge>.29+w*.59)rock(x,ground(x,z),z,w,w*(.261+.368*b),w*(.491+.447*c),spin*b,b,c);
  }else if(e<(.091+.21*cover+.137*stone)*(.58+.83*hollow(x,z))){
   const w=.416+.744*b;
   if(edge>.41+w*.51){
    place(a>.337?'yucca':'pear',x,ground(x,z),z,w,w,w,c*spin,.831+.216*b);
    contactShade(x,z,.62+.533*w,.48,0);
   }
  }
 });
 band(73,1.36,157,(x,z,cover,stone,a,b,c,e)=>{
  if(e>(.145+.816*cover)*(.23+1.49*hollow(x,z)))return;
  const edge=gap(x,z);if(edge<.083&&!point(x,z)||stone>.82||point(x,z)&&e>.084)return;
  const w=.337+.62*b+.21*cover;
  const y=ground(x,z);
  if(flank(x,y,z)>1.93)return;
  place('rice'+(3*a|0),x,y,z,w,w*(.723+.373*c),w,a*spin,.827+.306*c);
  if(c>.783&&edge>.79){
   const u=x-.351+a*.792,v=z-.772*b;
   place('rice'+(3*b|0),u,ground(u,v),v,w*.868,w*.649,w*.889,b*spin,.954);
  }
  contactShade(x,z,.46+.39*w,.363,0);
  if(c<.123){
   const tx=x+b*.562,tz=z-a*.47;
   if(gap(tx,tz)>.26)place('bloom',tx,ground(tx,tz),tz,w,w,w,b*spin,.886+.287*a);
  }
 });
 band(51,.97,701,(x,z,cover,stone,a,b,c,e)=>{
  const edge=gap(x,z);
  if(e>.142+.209*stone+.4*(Math.abs(edge)<.86)||edge<-.673&&e>.043)return;
  const w=(edge<-.138?.44:1)*(.449+1.17*b);
  place('shingle'+(a*4|0),x,ground(x,z),z,w,w,w,c*spin,.769+.358*a);
 });
 return {actors:new Float32Array(actors),colliders:new Float32Array(colliders),
  shadows,blockers:new Float32Array(0),horizon:new Uint32Array(0)};
}

