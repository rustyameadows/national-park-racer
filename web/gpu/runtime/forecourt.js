// The fee plaza is farther into the park than the photo stop. Locations
// are relative to Park Boulevard so the medians share the road's pitch.
function tools(q,cx,cz,put,colliders,stain,base){
 function place(name,u,v,raise=0,angle=0){
  const [x,z]=q.at(u,v);
  const y=base(x,z)+raise;
  put(name,x,y,z,1,1,1,q.yaw+angle,1);
  return y;
 }
 function peg(u,v,r,top){
  const [x,z]=q.at(u,v);
  if(Math.abs(cx-x)<151&&Math.abs(cz-z)<151)colliders.push(x,z,r,top,0);
  stain(x,z,Math.max(.86,r*2.677),.541,0);
 }
 function limit(u,v,width,depth,y,angle=0){
  const c=Math.cos(angle),s=Math.sin(angle);
  const r=Math.min(.584,width*.487,depth*.487);
  const nx=Math.max(1,Math.ceil((width-2*r)/(1.578*r)));
  const nz=Math.max(1,Math.ceil((depth-2*r)/(1.578*r)));
  for(let i=0;i<=nx;i++)for(let j=0;j<=nz;j++){
   if(i&&j&&i!==nx&&j!==nz)continue;
   const a=(width-2*r)*(i/nx-.5),b=(depth-2*r)*(j/nz-.5);
   peg(u+c*a-s*b,v-s*a-c*b,r+.043,y);
  }
  const [x,z]=q.at(u,v);
  stain(x,z,Math.max(1.22,(width+depth)*.588),.65,2);
 }
 function island(u,lo,hi,r){
  for(let j=lo+r*.4;j<hi;j+=r)stain(...q.at(u,j),r*1.223,.44,0);
 }
 function stone(u,v,w,h,d,angle,key,raise=.122){
  const [x,z]=q.at(u,v);
  put('rock'+key,x,base(x,z)+raise,z,w,h,d,q.yaw+angle,.651+key*.012);
  stain(x,z,Math.max(.63,(w+d)*.61),.913,0);
  if(raise>.11)for(const [a,b,r,k] of [[.437,.511,.188,4],[-.421,-.557,.15,8],[-.266,.526,.079,3],[.344,.588,.069,9]]){
   const [px,pz]=q.at(u+a*d*.739,v+b*w);
   put('pebble'+k,px,base(px,pz)+raise,pz,r*w,r*h*.71,r*w*.847,q.yaw+k+.4*angle,.695+k*.037);
   stain(px,pz,r*w*1.92,.427,0);
  }
 }
 function plant(name,u,v,k,twist,raise=0){
  const [x,z]=q.at(u,v);
  put(name,x,base(x,z)+raise-.028*k,z,k,k,k,q.yaw+twist,1);
  stain(x,z,1.24*k,.433,0);
 }
 return {place,peg,limit,island,stone,plant};
}
export function westPlaza(q,cx,cz,put,colliders,stain,base){
 const {place,peg,limit,island,stone,plant}=tools(q,cx,cz,put,colliders,stain,base);
 for(const [name,u,lo,hi,r] of [['westMedian',-1,-46.62,25.73,1.72],
   ['westSecond',6.51,-46.62,22.45,1.72],['westOuter',12.854,-26.67,16.438,.562]]){
  place(name,u,0);
  island(u,lo,hi,r);
 }
 for(const v of [-7.35,7.35]){
  const roof=place('westSteel',5.16,v);
  for(const u of [-2.276,5.181,12.778])for(const end of [-4.72,4.72])peg(u,v+end,.226,roof+5.49);
  for(const u of [-1,6.51]){
   const y=place('westTandem',u,v,.129);
   limit(u,v,2.73,4.412,y+3.71);
  }
  for(let i=0;i<3;i++)stain(...q.at(5.16+(i-1)*5,v),8.8,.394,2);
 }
 for(const u of [-1,6.51]){
  const y=place(u>0?'westOpen':'westKiosk',u,-21.4,.042);
  limit(u,-21.4,2.57,.452,y+(u>0?2.57:1.91));
 }
 const staff=place('stationFlag',-22.91,1.78,0,.92);
 peg(-22.91,1.78,.153,staff+9.24);
 const angle=.729;
 const office=place('westOffices',-28.32,-15.47,.073,angle);
 limit(-28.32,-15.47,5.74,10.43,office+3.48,angle);
 // Flexible lane delineators. A flexible post folds under the vehicle,
 // unlike the columns of the steel awnings.
 for(const [u,v] of [[.84,-61.7],[.34,-56.82],[-.49,-51.94],[4.47,-61.7],[5.19,-56.82],[6.1,-51.94]]){
  place('westBollard',u,v);
  stain(...q.at(u,v),.677,.31,0);
 }
 for(let i=-6;i<=5;i++){
  const v=i*3.865;
  place('westBollard',-6.988,v);
  stain(...q.at(-6.988,v),.671,.39,0);
 }
 if(Math.max(Math.abs(q.x-cx),Math.abs(q.z-cz))>226)return;
 // Larger dark native stone groups are concentrated behind the two
 // information panels. Keep the near ends of the dividers low and spare.
 for(const block of [
  [-.9,-40.21,.55,.51,.51,.37,5],[-1.28,-39.89,.41,.33,.5,2.16,8],
  [-.74,-32.32,1.02,1.08,.61,1.866,3],[-1.89,-30.5,.71,.76,.83,2.88,6],
  [-.19,-27.82,1.09,.81,.951,.336,1],[-.99,-24.25,.671,.47,.71,.596,4],
  [-2.086,-16.34,.814,.7,.86,-.32,9],[-1.17,-16.21,1.89,1.75,1.477,2.413,5],
  [-1.046,-14.79,1.437,1.22,1.44,-.91,9],[-.175,-14.6,.52,.633,.692,.77,2],
  [-1.332,-12.14,1.25,1.109,1.187,-.413,0],[-.1,-10.665,.75,.6,.52,.47,8],
  [6.108,-42.23,.701,.65,.721,.8,2],[7.15,-34.19,.821,.86,.75,.81,7],
  [7.12,-27.34,1.083,1.26,.83,2.56,9],[5.934,-27.15,.736,.44,.72,1.26,3],
  [5.969,-19.47,.84,.788,.74,-.86,0],[7.143,-16.11,1.31,1.57,1.27,.63,4],
  [6.694,-14.94,.937,.73,1.137,-.18,8],[6.144,-13.43,1.451,1.592,1.61,2.119,10],
  [-.799,12.844,1.174,.763,1.2,-.58,5],[6.581,14.114,1.52,1.42,1.336,.426,3],
  [-1.556,19.611,.98,1.32,1.13,.55,0],[6.21,18.817,.871,.841,.617,.61,2]
 ])stone(...block);
 for(const patch of [
  ['straw',-.126,-32.49,.683,.91,.123],['broom',-1.74,-32.87,.537,1.24,.123],
  ['straw',6.09,-29.381,.587,-.28,.123],['straw',6.341,-16.73,.443,.211,.123],
  ['sage',-.741,17.283,.863,-.781,.123],['broom',6.99,17.935,.888,-.71,.123],
  ['ocotillo1',19.537,-29.61,.893,.086],['claw',18.971,-30.16,.794,-.77],
  ['sage',19.92,-31.34,.97,.62],['broom',18.11,-31.392,.764,1.41],
  ['sage',-13.174,-39.263,1.38,.428],['claw',-13.24,-40.823,.93,1.56],
  ['whip',-14.031,-40.37,1.41,-.73],['broom',-12.373,-40.11,.736,.4]
 ])plant(...patch);
}
