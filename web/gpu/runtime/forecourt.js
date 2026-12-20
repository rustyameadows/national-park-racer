// The fee plaza is farther into the park than the photo stop. Locations
// are relative to Park Boulevard so the medians share the road's pitch.
export function tools(q,cx,cz,put,colliders,stain,base){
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

// North retains its one short building and narrow turnouts. The approach
// and departure planting are deliberately more open than at the monuments.
export function northStation(q,cx,cz,put,colliders,stain,base){
 const {place,peg,limit,island,stone,plant}=tools(q,cx,cz,put,colliders,stain,base);
 const y=place('northBooth',0,0,.132);
 limit(0,0,2.456,7.929,y+2.945);
 place('northIsland',0,0);
 island(0,-13.44,14.67,1.825);
 for(const s of [-1,1])for(const k of [-1,1])peg(1.116*s,4.612*k,.23,y+1.068+.24*k);
 const top=place('stationFlag',.021,8.433,.117,.655);
 peg(.021,8.433,.133,top+9.);
 const panel=place('northPanels',38.364,-8.246,.012,-3.082);
 limit(38.364,-8.246,8.07,1.05,panel+2.13,-3.082);
 if(Math.max(Math.abs(q.x-cx),Math.abs(q.z-cz))>206)return;
 for(const patch of [
  ['ocotillo0',-.312,5.937,.867,.415,.112],['straw',.862,5.756,.647,.711,.114],
  ['sage',-.479,12.451,1.264,.672,.115],['broom',.438,12.726,.733,1.73,.12],
  ['straw',1.036,11.29,.813,2.11,.119],['straw',-.613,10.417,.507,.615,.121],
  ['cholla4',-1.043,-5.574,1.149,2.44,.123],['cholla3',-.763,-6.289,.587,-.29,.123],['sage',1.104,-7.802,.887,.554,.123],
  ['lupine',-.641,-6.81,.883,.758,.123],['lupine',-.923,-6.419,.74,1.46,.123],
  ['broom',.54,-11.746,.86,-.243,.123],['straw',-.83,-11.972,.877,-.214,.123],
  ['lupine',.774,-11.016,.79,-1.472,.123],['poppy',.291,-11.692,.632,.448,.122],
  ['ocotillo1',7.736,-14.137,1.012,-.384],['claw',7.191,-15.06,1.013,2.45],
  ['broom',6.834,-14.776,.876,1.059],['sage',8.943,-14.397,.931,.62],
  ['sage',-8.114,-5.697,1.634,2.413],['whip',-8.363,-4.608,1.039,1.24],
  ['cholla',-9.57,-8.203,1.316,.892],['claw',-7.412,-7.017,.962,-.733]
 ])plant(...patch);
 for(const block of [
  [-.643,-9.63,.344,.243,.376,.78,3],[.983,-10.244,.451,.304,.53,.268,6],
  [-1.08,6.768,.433,.14,.398,-.642,4],[.369,12.339,.378,.235,.423,.082,7],
  [7.163,-13.63,.793,.526,.68,.45,0,0],[-8.037,-7.716,.913,.734,.832,-.72,4,0]
 ])stone(...block);
}

export function westRest(q,cx,cz,put,colliders,stain,base){
 const {place,limit,stone,plant}=tools(q,cx,cz,put,colliders,stain,base);
 const y=place('westRest',0,0,.211);
 limit(0,0,7.017,9.674,y+3.56);
 limit(-5.091,-1.11,3.171,12.34,y+1.067);
 limit(3.87,0,.291,9.706,y+.686);
 for(const s of [-1,1])limit(1.285*s,-6.832,.287,4.66,y+.299);
 limit(0,-9.008,3.861,.34,y-.03);
 for(const args of [['claw',-.076,-6.217,1.11,1.43],['straw',-.283,-7.91,.821,-2.14],
  ['sage',5.336,-4.873,1.342,.53],['cholla5',5.079,-3.195,.817,-.424],
  ['broom',4.83,-5.728,.93,1.83],['claw',4.836,-7.617,1.023,.971],
  ['ocotillo1',3.713,-8.213,.893,.142],['lupine',3.11,-8.971,.784,.61],
  ['straw',2.047,-9.733,.692,-1.19],['sage',-4.782,6.276,1.397,2.94],
  ['broom',-5.477,6.643,.964,.591]])plant(...args);
 stone(2.77,-8.4,.801,.721,.756,.628,6,.017);
 stone(3.88,-9.214,.612,.459,.725,2.176,7,.023);
}

export function wayside(q,cx,cz,put,colliders,stain,base,south){
 const {place,limit,stone,plant,peg}=tools(q,cx,cz,put,colliders,stain,base);
 const y=place(south?'stationBajada':'northKiosk',0,0);
 // The kart can roll onto the pad for a look at the boards. The rear
 // of the frame is solid. The trail starts around the end of the pad.
 const span=south?1.12:1.26;
 for(const side of [-1,1])limit(side*span,0,.247,south?.834:.298,y+2.5);
 limit(0,0,span*2,.191,y+2.152);
 stain(...q.at(.65,0),2.91,.69,0);
 if(south){
  for(let j=-5;j<5;j++){
   const u=5.92*(j+.5);
   place('stationWalk',u,-5.67+.035*u,0,-.03499);
  }
  for(let j=-10;j<=10;j++)place('stationCurb',2.15*j,-21.65+.043*(2.15*j),0,-.04297);
  // Two short timber runs beside the foot of the wash. The crossing
  // between the panels follows the first bends of Bajada Nature Trail.
  for(const [u,v,a] of [[1.282,7.07,-.086],[3.418,7.25,-.086],[5.506,7.667,-.321],
    [6.197,11.224,-.331],[4.17,10.552,-.304],[2.132,9.932,-.29]]){
   const h=place('stationFence',u,v,0,a);
   limit(u,v,2.208,.193,h+1.108,a);
  }
  for(const [u,v,w,h,d,key] of [[-3.81,1.28,.78,.49,.56,9],[-3.05,1.66,.54,.41,.5,2],
   [-2.617,1.86,.309,.24,.28,7],[3.93,4.18,.63,.38,.53,4],[7.19,4.458,.64,.47,.38,6]]){
    stone(u,v,w,h,d,.56*u,key,.033);
    if(w>.51)peg(u,v,w*.329,base(...q.at(u,v))+h*.574);
  }
  for(const [name,u,v,k] of [['whip',-4.72,-.718,.862],['sage',-4.24,-1.95,.95],
   ['poppy',-3.48,-1.19,.85],['straw',-3.653,-.878,1.17],['lupine',-3.414,-1.345,.68],
   ['smoke',-6.152,1.89,.777],['claw',-4.329,2.45,.84],['lupine',-5.451,-2.3,1.11],
   ['straw',3.259,.547,.628],['broom',3.56,1.77,.942],['claw',5.421,3.54,.894],
   ['poppy',4.51,2.277,.63],['poppy',4.213,2.086,.84],['sage',8.72,1.267,1.215],
   ['verde',9.95,-1.741,.889],['ocotillo1',12.06,-1.73,.956],
   ['straw',-12.341,-23.07,.741],['claw',-11.781,-23.394,.683],['broom',-8.124,-22.585,.478],
   ['broom',3.772,-22.49,.645],['poppy',3.13,-22.465,.714],['straw',12.543,-22.106,.61],
   ['lupine',12.126,-22.08,.538],['broom',16.24,-22.343,.695],['sage',21.37,-21.644,.63]])
    plant(name,u,v,k,u*1.667+v*.543);
 }else{
  for(const [j,u,v,k] of [[2,2.56,.7,.91],[5,3.75,.52,.62],[3,4.46,.81,.37],
   [9,5.45,.33,.76],[8,6.72,.636,.59],[1,-9.32,-2.68,.84],[10,-10.543,-2.877,.56]]){
   stone(u,v,k,.74*k,.944*k,j*2.51,j,.021);
   peg(u,v,k*.284,base(...q.at(u,v))+.435*k);
  }
  for(const [name,u,v,k] of [['broom',-3.25,.757,1.146],['cholla1',-4.591,.379,.77],
   ['phacelia',-3.94,-.123,1.21],['bloom',-4.27,-.363,.91],['broom',-4.673,1.83,.912],
   ['sage',-6.645,.432,.75],['yucca',-7.51,-.787,.65],['claw',2.79,1.96,.667],
   ['straw',3.218,.989,.68],['bloom',3.02,.74,.91],['phacelia',3.44,.426,.871],
   ['yucca',4.753,1.75,.857],['broom',4.537,1.2,1.034],['cholla3',6.24,1.83,.93]])
    plant(name,u,v,k,v*3.861);
 }
}
