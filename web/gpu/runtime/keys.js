// Keys View. Survey coordinates are in park metres. The points below are
// hand traces on the half-metre USGS orthophoto with its NW corner at
// (574843,3754541) in NAD83 / UTM 11N. Retain both original NPS feature names.
import {bilinear,clamp,smooth} from './land.js';
const easting=u=>u*.5-1657,northing=v=>v*.5+9559;
function trace(a){
 const xy=Float64Array.from(a,(v,i)=>i%2?northing(v):easting(v));
 const xx=xy.filter((v,i)=>!(i%2)),zz=xy.filter((v,i)=>i%2);
 return {xy,west:Math.min(...xx),east:Math.max(...xx),north:Math.min(...zz),south:Math.max(...zz)};
}
export const ridgePath=[527,366,526,379,527,396,524,405,517,413,509,417,496,425,491,430,488,438,
 488,446,490,453,494,461,501,472,505,481,507,490,510,493,515,494,534,495,
 543,497,550,497,566,493,575,493,586,496,598,499,607,500,616,498,622,495,
 628,489,631,481,630,473,625,463,617,454,607,446,596,439,577,429,554,411,
 540,404,533,402,526,400];
export function realign(meta,list){
 const main=meta.names.indexOf('Keys View'),trail=meta.names.indexOf('Keys View Loop Nature');
 for(const line of list){
  if(!line.kind||line.east< -1450||line.west> -1210||line.north>9885||line.south<9692)continue;
  if(line.name===trail&&line.west> -1460&&line.east< -1240){
   Object.assign(line,trace(ridgePath));
  }else if(line.name===main&&line.west< -1380&&line.east< -1240){
   Object.assign(line,trace([767.4,359,742,356,717,356,693,358,653,363,615,367,
    584,370,560,373,548,373,537,370,528,364,523,357,520,350,520,337,524,326,
    529,321,537,317,546,315,568,313,588,312,608,309,636,307,647,307,657,309,
    680,317,704,328,726,339,748,348,767.4,359]),{kind:5});
  }
 }
}
// Extended apron of the parking area. One compact footprint for all four
// systems: asphalt, tire response, suppression of scrub, and the ground grade.
const apron=[
 [506,326,514,312,526,302,539,298,555,297,569,307,578,312,547,321,539,324,
  533,334,533,349,537,357,548,366,564,367,588,357,611,354,626,354,642,359,
  662,359,662,379,548,391,534,389,518,380,506,362,503,343],
 [659,365,678,356,701,351,708,347,706,333,729,341,739,338,743,324,777,330,
  771,362,740,356,716,355,682,360,662,366]
];
export function arrival(x,z,map){
 const minX=x-256,minZ=z-256;
 if(x< -1690||x> -1016||z<9420||z>10020)return;
 // Scan conversion uses centres exactly half a metre apart on a fixed grid.
 for(const a of apron){
  for(let v=297;v<=391;v++){
   const j=(northing(v)-minZ)*2;if(j<0||j>=1024)continue;
   const cuts=[];
   for(let l=0,k=a.length-2;l<a.length;k=l,l+=2){
    const v0=a[k+1],v1=a[l+1];
    if((v1>v)!==(v0>v))cuts.push(a[k]+(a[l]-a[k])*((v-v0)/(v1-v0)));
   }
   cuts.sort((m,n)=>m-n);
   for(let b=0;b<cuts.length;b+=2){
    for(let u=Math.ceil(cuts[b]);u<cuts[b+1];u++){
     const i=(easting(u)-minX)*2;
     if(i<0||i>=1024)continue;
     const k=(j*1024+i)*4;
     map[k]=128;map[k+1]=3;
    }
   }
  }
 }
}
export function heights(descriptor,bytes){
 const {width,height,precision}=descriptor;
 const raw=new Int16Array(bytes.buffer,bytes.byteOffset,width*height);
 const q=new Float32Array(width*height);
 for(let i=0,value=0;i<raw.length;i++){
  const u=raw[i]&65535;
  value=(i%width?value:0)+(descriptor.zigzag?((u>>>1)^-(u&1)):raw[i]);
  q[i]=value/precision;
 }
 const land=descriptor.valley?bytes.subarray(width*height*2):null;
 if(land&&land.length!==524288)throw Error('Incomplete valley cover');
 return {...descriptor,q,land};
}
export function read(a,x,z){
 return bilinear(a.q,a.width,clamp((x-a.x)/a.step,0,a.width-1.0001),clamp((z-a.z)/a.step,0,a.height-1.0001));
}
export function lookout(a,x,z,old){
 const d=Math.min(x-a.x,z-a.z,a.x+a.width-x,a.z+a.height-z);
 if(d<=4)return old;
 return old+(read(a,x,z)-old)*smooth(4,76,d);
}

// The overlook is a small curved terrace on the crest. Height is taken
// from the flat cluster of 1 m samples at the western end of the loop.
const centerX=-1398.8,centerZ=9801.05,radius=6.16;
const floor=1581.48-1270;
export function upper(x,z){
 return Math.max(Math.hypot(x-centerX,z-centerZ)-radius,9799.1-z,x+1395.28);
}
export function finish(h,x,z){
 return h+(floor-h)*(1-smooth(-.19,1.12,upper(x,z)));
}
export function atView(x,z){return x> -1410&&x< -1392&&z>9794&&z<9811}
export function furniture(cx,cz,put,colliders,shadow){
 if(Math.abs(cx-centerX)>398||Math.abs(cz-centerZ)>398)return;
 const u=t=>centerX-radius*Math.cos(t),v=t=>centerZ+radius*Math.sin(t);
 const turn=Math.PI*.5-.086;
 const pieces=10;
 for(let i=0;i<pieces;i++){
  const p=.086+turn*i/pieces,q=.086+turn*(i+1)/pieces;
  const x=(u(p)+u(q))*.5,z=(v(p)+v(q))*.5;
  put('lookoutRim'+i%3,x,floor,z,Math.hypot(u(p)-u(q),v(p)-v(q))+.014,1,1,Math.PI*.5-(p+q)*.5,1);
  shadow(x,z,1.42,.62,0);shadow(x+.42,z-.08,1.2,.48,1);
 }
 for(let j=0;j<=40;j++){
  const t=.086+turn*j/40;
  colliders.push(u(t),v(t),.21,floor+.648,0);
 }
 for(let i=0;i<3;i++){
  const x=centerX+.47+.94*i,z=centerZ+radius;
  put('lookoutRim'+i,x,floor,z,.948,1,1,0,1);
  colliders.push(x-.23,z,.313,floor+.648,0,x+.23,z,.313,floor+.648,0);
  shadow(x,z,1.35,.61,0);
 }
 // On the southwest-facing brick course, stand the low orientation panel.
 const t=1.275;
 put('lookoutPlate',u(t),floor,v(t),1,1,1,Math.PI*.5-t,1);
 for(let i=-3;i<=3;i++){
  const a=t+i*.039;
  colliders.push(u(a),v(a),.263,floor+1.03,0);
 }
}
// Head west on Keys View Road, continue along the outside of the turning
// loop, then join the walking path in Explore. Unscripted steering remains
// available throughout. This last connection is for the miniature kart.
export function keysTour(park,stop){
 const road=park.roads.find(a=>a.kind===6&&park.meta.names[a.name]==='Keys View'&&
  a.west< -1270&&a.south>9700);
 const out=[];
 for(let i=0;i<road.xy.length;i+=2){
  const x=road.xy[i],z=road.xy[i+1];out.unshift({x,z});
  if(Math.abs(x-stop.x)+Math.abs(z-stop.z)<.3)break;
 }
 if(Math.hypot(out[0].x-stop.x,out[0].z-stop.z)>.4)throw Error('Keys View Road changed');
 const lot=[748,348,726,339,704,328,680,317,657,309,647,307,636,307,608,309,588,312,
  568,313,546,315,537,317,529,321,524,326,520,337,520,350,522,356,527,366,527,379];
 const walking=lot.concat([527,392]);
 for(let i=ridgePath.length-2;i>=34;i-=2)walking.push(ridgePath[i],ridgePath[i+1]);
 walking.push(526,493,520,492,516.5,491.1);
 for(let i=0;i<walking.length;i+=2)out.push({x:easting(walking[i]),z:northing(walking[i+1])});
 return out;
}
