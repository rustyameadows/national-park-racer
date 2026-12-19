// Three spans on Mora Road. USGS 47124H5306 class 17 samples transformed
// from Washington South US survey feet into the Olympic UTM frame. The
// mesh in dickey.py and this wheel contact follow the same fitted arch.
const x0=-51248.585,z0=-7341.893,yaw=.4864085;
const cos=Math.cos(yaw),sin=Math.sin(yaw),end=34.1376;
export const riverX=(t,s=0)=>x0-t*cos-s*sin;
export const riverZ=(t,s=0)=>z0-t*sin+s*cos;
export const west=(x,z)=>-(x-x0)*cos-(z-z0)*sin;
export const bank=(x,z)=>(z-z0)*cos-(x-x0)*sin;
const crown=t=>9.480596+.002062*t-.00119657*t*t;
export const onBridge=(x,z)=>Math.abs(x-x0)<34&&Math.abs(z-z0)<22&&
 Math.abs(west(x,z))<=end+.04&&Math.abs(bank(x,z))<=4.536;
export const spanHeight=(x,z,datum)=>crown(west(x,z))-datum;
const ease=x=>x>1?1:x<0?0:x*x*(3-2*x);

// Add the actual bridge chord to the park road. The source polyline
// crosses both banks in one straight segment and clips the NE rail.
export function mora(meta,roads){
 for(const road of roads){
  const a=road.xy;
  if(meta.names[road.name]!=='Mora Road'||a.length<8||Math.abs(a[0]+51148.3)>.2||Math.abs(a[1]+7304.6)>.2)continue;
  const next=[...a.slice(0,4)];
  for(const t of [-53,-end,end,63,84])next.push(riverX(t),riverZ(t));
  road.xy=new Float64Array([...next,...a.slice(6)]);
  break;
 }
}

// Keep the two banks at the measured road elevation. The river flows
// beneath a separate deck. Do not pull its water up to the guardrails.
export function abutment(x,z,h){
 const t=west(x,z),u=Math.abs(t),d=Math.abs(bank(x,z));
 if(u>82||d>10)return h;
 const into=ease((u-end+4.8)/3.51)*(1-ease((u-57)/24));
 const approach=crown(Math.sign(t)*end)-(u-end)*(.084-.000645*(u-end));
 const target=u<end?crown(t)-.018-.225*ease((end-u-.72)/2.4):approach;
 return h+(target-h)*into*(1-ease((d-4.12)/5.71));
}
export function crossing(cx,cz,put,colliders,stain,datum){
 if(Math.abs(cx-x0)>565||Math.abs(cz-z0)>565)return;
 put('dickey',x0,9.480596-datum,z0,1,1,1,yaw,1);
 if(Math.abs(cx-x0)>198||Math.abs(cz-z0)>193)return;
 for(const s of [-1,1]){
  for(let i=-83;i<=83;i++){
   const t=i*.471,d=s*(4.434+.084*Math.max(0,Math.abs(t)-end));
   const height=Math.abs(t)>end?.772:1.225;
   colliders.push(riverX(t,d),riverZ(t,d),.295,crown(t)+height-datum,0);
  }
 }
 for(let i=-end;i<=end;i+=2.8){
  stain(riverX(i),riverZ(i),6.4,.413,0);
  stain(riverX(i)+3.52,riverZ(i)-.79,7.4,.76,1);
 }
}
export function riverClear(x,z,r){
 if(Math.abs(x-x0)<63&&Math.abs(z-z0)<43&&Math.abs(west(x,z))<46+r&&Math.abs(bank(x,z))<6.5+r)return true;
 if(x< -52560&&z> -7251&&z< -7130&&x< -52614+.18*(z+7218)+r&&x> -52717)return true;
 return false;
}

// Paint the gravel parking area as one surface. Leave the narrow access
// over the log line free of striping and suppress asphalt under the arch.
const gravel=[
 [-52581,-7247],[-52613,-7216],[-52609,-7202],[-52602,-7176],[-52587,-7151],
 [-52607,-7144],[-52633,-7156],[-52641,-7187],[-52640,-7216],[-52591,-7252]
];
function lot(x,z){
 let yes=false;
 for(let j=gravel.length-1,i=0;i<gravel.length;j=i++){
  const [x1,z1]=gravel[i],[x2,z2]=gravel[j];
  if((z1>z)!==(z2>z)&&x<x1+(x2-x1)*(z-z1)/(z2-z1))yes=!yes;
 }
 return yes;
}
export function landing(cx,cz,road,field,fall){
 if(Math.abs(cx-x0)<310&&Math.abs(cz-z0)<310){
  for(let z=Math.max(cz-256,-7373);z<=-7312&&z<cz+256;z+=.5){
   for(let x=Math.max(cx-256,-51290);x<=-51207&&x<cx+256;x+=.5){
    if(Math.abs(west(x,z))>end-.42||Math.abs(bank(x,z))>10.45)continue;
    const i=4*((z-cz)*2048+(x-cx)*2+512+512*1024);
    road[i]=255;road[i+1]=0;
   }
  }
 }
 if(Math.abs(cx+52613)>335||Math.abs(cz+7190)>345)return;
 for(let z=Math.max(cz-256,-7252);z<=-7141&&z<cz+256;z+=.5){
  for(let x=Math.max(cx-256,-52645);x<=-52573&&x<cx+256;x+=.5){
   if(!lot(x,z))continue;
   const i=4*((z-cz)*2048+(x-cx)*2+512+512*1024);
   road[i]=128;road[i+1]=4;fall[i>>2]=field.y(x,z);
  }
 }
}
