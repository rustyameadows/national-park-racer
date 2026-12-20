// Joshua Tree. All coordinates in local park metres. Right is the
// arriving visitor's right. Forward is uphill, towards the interior.
import {westPlaza,northStation,westRest,wayside} from './forecourt.js';
import {flourish} from './april.js';
import {geology,guideApron} from './queen.js';
import {centerLevel,parking} from './black-rock.js';
import {tankAprons,belleAprons,ryanAprons} from './camp-bays.js';
import {blackBays} from './black-bays.js';
import {horseSand} from './black-yard.js';
import {paint,sweep} from './pullouts.js';
import {pavedLoops} from './cottonwood.js';
let loopLots;

function site(x,z,bearing,level,rise){
 const yaw=bearing*Math.PI/180,c=Math.cos(yaw),s=Math.sin(yaw);
 return {x,z,yaw,c,s,level,rise,at:(u,v)=>[x+u*c+v*s,z+u*s-v*c]};
}
export const west=site(-8751,-8692.3,100.5,1069.57,.05);
export const rest=site(-8688.78,-8647.02,115,1073.47,.058);
export const north=site(12390.8,-7155.6,180,862.37,.057);
export const south=site(34589.1,37269.5,8.3,549.98,.043);
export const plaza=site(-8132.9,-8261.4,160.3,1111.13,.041);
export const booth=site(12391.49,-7024.88,178.3,869.17,.053);
export const contactMine=site(12741.7,-6489.5,214.7,892.48,0);
export const bajada=site(34579,36630,90,581.71,0);
// Two surveyed centres per sign. The west ones predate the new fee plaza.
const monuments=[
 [west,-8753.36,-8682.91,-8749.93,-8700.78],
 [north,12381.86,-7155.49,12400.64,-7155.69],
 [south,34599.47,37271.11,34580.74,37268.31]
];

// The public road lines are clipped at the unit boundary. A little more
// of each approach from the aerial keeps the asphalt in the rear view.
// No change to park containment, travel limits or protected inholdings.
export function alignment(coords){
 const xy=Float64Array.from(coords);
 const x=xy.filter((_,i)=>!(i%2)),z=xy.filter((_,i)=>i%2);
 return {xy,west:Math.min(...x),east:Math.max(...x),north:Math.min(...z),south:Math.max(...z)};
}
export function approaches(meta,roads){
 for(const road of roads){
  const name=meta.names[road.name];
  if(name==='Sheep Pass Group Campground'){
   if(road.west>=4708)road.kind=4;
   else if(road.west>4330&&road.west<4345){
    // Centre the approach between the measured open gate leaves.
    Object.assign(road,alignment([4345.8,1369.1,4344.55,1377.2,4343.16,1385.33,
     4341.53,1393.41,4340.45,1400.89,4340.6,1407.5,4341.91,1415.04,...road.xy.slice(10)]));
   }
  }
  if(name==='Utah Trl'&&road.south> -7200)road.kind=6;
  if(name==='Quail Springs Rd'&&road.east< -8770){
   Object.assign(road,{kind:6},alignment([-8772.7,-8695.5,-8774.85,-8695.63,-8786,-8695.68,
    -8797,-8695.12,-8810,-8693.86,-8823,-8691.82,-8836,-8688.94,-8850,-8684.98,
    -8870,-8678.66,-8889,-8672.94,-8903,-8669.33,-8919,-8665.98,-8933,-8663.41,
    -8949,-8661.1,-8964,-8659.42,-8982,-8657.86,-9004,-8656.71,-9033,-8655.81,
    -9051,-8655.26,-9063,-8654.59,-9074,-8653.76,-9085,-8652.32]));
  }
  if(name==='Rainbow Ridge Rd'&&road.south> -8700){
   Object.assign(road,{kind:4},alignment([-8772.7,-8695.5,-8773.8,-8707,-8774.38,-8720.75,
    -8775.1,-8730.1,-8775.8,-8740.9,-8775.88,-8765]));
  }
 }
 if(!roads.some(r=>meta.names[r.name]==='Geology Tour Road')){
  let label=meta.names.indexOf('Geology Tour Road');
  if(label<0)label=meta.names.push('Geology Tour Road')-1;
  roads.push({kind:4,name:label,...alignment(geology)});
 }
 // The worn spur to the adobe is visible on the 2022 ortho, branching
 // from the Ryan Ranch route through the rocks and up the sandy draw.
 roads.push({kind:1,name:meta.names.indexOf('Ryan Ranch'),...alignment([
  2055.76,3443.04,2062.5,3442.5,2069.5,3438.44,2071.8,3434.47,2073.12,3429.82,
  2072.48,3423.66,2071.39,3416.68,2070.23,3408.21,2069.11,3398.23,2068.97,3388.37,
  2069.56,3381.31,2072.48,3376.63,2074.29,3371.08,2075.66,3364.93,2076.42,3359.97,
  2078.57,3354.44,2081.93,3352.56])});
 roads.push({kind:4,name:0,...alignment([-8779.1,-8695.55,-8779.65,-8688.3,-8782.5,-8679.9,
   -8786.35,-8670.3,-8791.5,-8659.4,-8799.2,-8650.4,-8806.4,-8641])});
 roads.push({kind:6,name:meta.names.indexOf('Cottonwood Springs'),...alignment([
  34587.7,37279.4,34586.25,37289.6,34584.69,37300,34583.07,37310.8,34581.81,37321.6,
  34580.65,37333.2,34579.51,37347.1,34578.55,37365.8,34577.91,37385.9,
  34577.06,37420,34576.03,37461.7,34574.88,37500,34573.76,37540,34572.47,37585])});
}

// A short landing under the masonry, blended into the actual crossfall.
// The main highway retains the original centreline.
function ease(t){return t<=0?0:t>=1?1:t*t*(3-2*t)}
function bed(q,u,v){
 const d=Math.abs(u),f=ease((d-3.2)/4.31);
 if(q===north){
  const desert=ease((d-10)/8)*ease((v+17)/7);
  const rise=u<0?.282-.053*v:.261-.041*v;
  return 862.37+.057*v+f*((.265-.013*v)*(1-desert)+rise*desert);
 }
 if(q===south){
  const side=u<0?.085:.178;
  return 549.98+.043*v-f*(side+(u<0?.006:0)*-v)+
   (u>0?.169*ease((u-14)/5)*ease((v+12)/6):0);
 }
 // At West, the long wall descends alongside the gravel shoulder.
 const cross=u<0?.348*ease((d-10)/4.2):0;
 return 1069.57+.05*v-cross+f*(u<0?.048:.005)+
  (u<0?.0165:.019)*v*ease((d-9)/10);
}
export function landingY(x,z,h){
 if(x> -20302&&x< -20216&&z> -6373&&z< -6336)return centerLevel(x,z,h);
 // Ryan Ranch lies on an east-rising pad. Keep its open doorways, walls
 // and visible foundation at the same level on either side of the sill.
 if(x>2064&&x<2100&&z>3331&&z<3359){
  const dx=x-2082,dz=z-3345;
  const u=dx*.98163-dz*.19081,w=dx*.19081+dz*.98163;
  const r=Math.hypot(Math.max(0,Math.abs(u-.5)-7.96),Math.max(0,Math.abs(w-.4)-3.34));
  return h+(1332.487+.012*u-.018*w-h)*ease((7.53-r)/7);
 }
 // At the trailheads the concrete slab is level. Grade the sidewalk and
 // the parking row independently, keeping the through road on its DEM.
 if(x>12732&&x<12752&&z> -6500&&z< -6479){
  const blend=ease((8.6-Math.hypot(x-contactMine.x,z-contactMine.z))/5.31);
  return h+(contactMine.level-h)*blend;
 }
 if(x>34550&&x<34600&&z>36583&&z<36676){
  const d=z-bajada.z,u=x-bajada.x-.035*d;
  const level=bajada.level-.05*d*(u> -4.55?ease((Math.abs(d)-1.8)/3.8):1);
  const blend=ease((u+25.6)/7)*ease((12-u)/7)*ease((42-Math.abs(d))/10);
  return h+(level-h)*blend;
 }
 if(!((x< -8000&&x> -8850&&z< -8110&&z> -8750)||(x>12330&&x<12444&&z< -6930&&z> -7220)||(z>37200&&z<37321&&x>34540&&x<34638)))return h;
 if(x> -8720&&x< -8650&&z> -8671&&z< -8610){
  const q=rest,dx=x-q.x,dz=z-q.z;
  const u=dx*q.c+dz*q.s,v=dx*q.s-dz*q.c;
  const blend=ease((13-Math.abs(u+1.63))/6)*ease((19-Math.abs(v+1))/8);
  return h+(q.level+q.rise*v-h)*blend;
 }
 if(x>12330&&z< -6940&&z> -7101&&x<12442){
  const q=booth,dx=x-q.x,dz=z-q.z;
  const u=dx*q.c+dz*q.s,v=dx*q.s-dz*q.c;
  const blend=ease((23-Math.abs(u-2.5))/9)*ease((54-Math.abs(v-3))/22);
  return h+(q.level+q.rise*v-h)*blend;
 }
 if(x> -8270&&x< -8000){
  const q=plaza,dx=x-q.x,dz=z-q.z;
  const u=dx*q.c+dz*q.s,v=dx*q.s-dz*q.c;
  const strip=ease((36-Math.abs(u-2))/15)*ease((106-Math.abs(v+11))/32);
  const lot=ease((25-Math.abs(u+21))/9)*ease((43-Math.abs(v+12))/11);
  return h+(q.level+q.rise*v-h)*Math.max(strip,lot);
 }
 const q=x<0?west:z>0?south:north;
 const dx=x-q.x,dz=z-q.z;
 const u=dx*q.c+dz*q.s,v=dx*q.s-dz*q.c;
 const blend=ease((32-Math.abs(u))/10)*ease((31-Math.abs(v+8))/12);
 if(blend)h+=(bed(q,u,v)-h)*blend;
 return h;
}

function shape(q,points){
 const coords=[];
 for(let i=0;i<points.length;i+=2)coords.push(...q.at(points[i],points[i+1]));
 return apron(coords);
}
function apron(xy){
 const x=Math.floor(Math.min(...xy.filter((_,i)=>!(i%2))))-4,z=Math.floor(Math.min(...xy.filter((_,i)=>i%2)))-4;
 return sweep([x,z,xy.map((v,i)=>Math.round((v-(i%2?z:x))*2))]);
}
// Keep wheel, hull and road contacts in the same survey frame. Each
// island is a capsule. Round off just the last 15 cm at the tire.
function curb(u,v,x,r,lo,hi){
 return .139*ease((r+.15-Math.hypot(u-x,Math.max(0,lo+r-v,v-hi+r)))/.309);
}
export function entryLift(x,z){
 if(Math.abs(x-contactMine.x)<3&&Math.abs(z-contactMine.z)<3){
  const q=contactMine,dx=x-q.x,dz=z-q.z;
  return .08*ease((1.97-Math.abs(dx*q.c+dz*q.s))/.24)*ease((1.85-Math.abs(dx*q.s-dz*q.c))/.24);
 }
 if(x>34552&&x<34584&&z>36596&&z<36664){
  const d=z-bajada.z;
  const sidewalk=.093*ease((1.01-Math.abs(x-34573.33-.035*d))/.26)*ease((29.74-Math.abs(d))/.25);
  const slab=.08*ease((1.97-Math.abs(d))/.24)*ease((3.425-Math.abs(x-34577.426))/.24);
  const curb=.11*ease((.198-Math.abs(x-34557.35-.043*d))/.176)*ease((22.72-Math.abs(d))/.3);
  return Math.max(sidewalk,slab,curb);
 }
 if(Math.abs(x-booth.x)<4&&Math.abs(z-booth.z)<16){
  const dx=x-booth.x,dz=z-booth.z;
  return curb(dx*booth.c+dz*booth.s,dx*booth.s-dz*booth.c,0,1.825,-13.44,14.67);
 }
 if(Math.abs(x-plaza.x)>39||Math.abs(z-plaza.z)>56)return 0;
 const dx=x-plaza.x,dz=z-plaza.z;
 const u=dx*plaza.c+dz*plaza.s,v=dx*plaza.s-dz*plaza.c;
 return curb(u,v,-1,1.72,-46.62,25.73)+curb(u,v,6.51,1.72,-46.62,22.45)+
  curb(u,v,12.854,.562,-26.67,16.438);
}
let serviceSpurs,picnicSpur,horseApron,backIns;
let tankLots,belleLots,ryanLots,centerLots,dumpLane,deskLane,forkLane,finLots;
let bays,forecourt,station,mineApron,bajadaApron,valleyApron,climbingLot,guideLot,cottonLot,coveLot;
export function arrivals(cx,cz,map,field,fall){
 if(Math.abs(cx-1570)<415&&Math.abs(cz-3491)<476){
  ryanLots??=ryanAprons.map(apron);
  paint(ryanLots,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx-14041)<464&&Math.abs(cz-1315)<366){
  belleLots??=belleAprons.map(apron);
  paint(belleLots,cx,cz,map,true,{field,fall,verge:true});
 }
 if(Math.abs(cx-14338)<339&&Math.abs(cz-3160)<392){
  tankLots??=tankAprons.map(apron);
  paint(tankLots,cx,cz,map,true,{field,fall,verge:true});
 }
 if(Math.abs(cx+20236)<333&&Math.abs(cz+6602)<336){
  horseApron??=[apron(horseSand.flat())];
  paint(horseApron,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx+20257)<342&&Math.abs(cz+6361)<320){
  centerLots??=parking.map(apron);
  paint(centerLots,cx,cz,map,true);
 }
 if(Math.abs(cx+20262)<359&&Math.abs(cz+6443)<351){
  serviceSpurs??=[
   // Dump station and the accessible spur at site 61.
   apron([-20344.4,-6509.26,-20331.5,-6515.86,-20327.09,-6518.1,-20311.8,-6518.17,-20304.24,-6517.87,-20298.63,-6515.88,-20293.67,-6509.71,-20287.4,-6503.84,-20307.97,-6504.93,-20335.72,-6504.58,-20345.42,-6505.17]),
   apron([-20216.1,-6360.4,-20211.86,-6358.16,-20200.61,-6358.32,-20197.29,-6357.98,
    -20197.16,-6353.44,-20212.31,-6353.16,-20215.62,-6350.61])
  ];
  paint(serviceSpurs,cx,cz,map,true);
  picnicSpur??=[apron([-20175.2,-6478.4,-20178.1,-6481.22,-20185.82,-6486.2,-20194.49,-6499.27,
   -20200.84,-6499.42,-20202.3,-6489.34,-20210.26,-6483.02,-20210.14,-6478.16,-20200.1,-6472.06,
   -20190.46,-6474.3,-20182.32,-6475.4,-20176.1,-6475.3])];
  paint(picnicSpur,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx+20205)<459&&Math.abs(cz+6325)<477){
  backIns??=blackBays.map(apron);
  paint(backIns,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx-33042)<285&&Math.abs(cz-29591)<285){
  dumpLane??=[apron([33030.9,29573.52,33034.62,29576.9,33038.66,29580.02,33050.48,29594.92,33052.45,29598.51,
   33053.56,29601.51,33049.34,29605.19,33045.14,29602.21,33042.91,29600.18,33032.3,29586.88,33029.89,29582.34,33026.86,29577.03])];
  paint(dumpLane,cx,cz,map,true);
 }
 if(Math.abs(cx-33352)<285&&Math.abs(cz-29658)<285){
  deskLane??=[apron([33344.1,29672.6,33349.1,29666.2,33352.5,29662,33355,29656.6,33355.25,29653.7,33353.7,29648.4,
   33352.8,29642.3,33352.5,29637.6,33349,29635,33346,29629,33344,29641,33346,29655,33338,29666])];
  paint(deskLane,cx,cz,map,true);
 }
 if(Math.abs(cx-1384)<285&&Math.abs(cz+8702)<285){
  finLots??=[
   apron([1357.11,-8703.28,1358.42,-8709.03,1360.15,-8709.92,1365.65,-8709.48,1365.68,-8703.13,1364.28,-8700.29]),
   apron([1373,-8697.52,1374.75,-8703.86,1376.44,-8707.97,1376.87,-8711.56,1379.7,-8711.76,1382.3,-8711.38,1382.74,-8705.55,1381.38,-8699.51,1385.31,-8692.8]),
   apron([1390.23,-8690.1,1393.86,-8695.83,1396.54,-8698.92,1399.37,-8699.07,1401.55,-8697.47,1406.29,-8694.33,1404.88,-8688.96,1401.69,-8685.36])
  ];
  paint(finLots,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx-1314)<285&&Math.abs(cz+8747)<285){
  forkLane??=[apron([1303,-8750.82,1315.7,-8753.3,1319.9,-8753.5,1323.86,-8751.6,1329.6,-8748.4,
   1332.1,-8738,1327.2,-8741.8,1320.5,-8744.4,1314,-8745.2,1306.8,-8744.7])];
  paint(forkLane,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx-1206)<273&&Math.abs(cz+8880)<285){
  coveLot??=[apron([1201.8,-8882.4,1203.7,-8888.5,1206.8,-8887.1,1211.5,-8885.6,
   1211.1,-8881.5,1211.1,-8878.7,1208.3,-8870.4,1204.3,-8869.9,1203.6,-8877.5])];
  paint(coveLot,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx-33497)<383&&Math.abs(cz-29550)<382){
  loopLots??=pavedLoops.map(apron);
  paint(loopLots,cx,cz,map,true);
 }
 if(Math.abs(cx-33314)<303&&Math.abs(cz-29760)<334){
  // The long nose-in row on the *west* of the group road. Only
  // extend the surface beyond the through lane, keeping its camber.
  cottonLot??=[apron([33331,29702,33338,29703,33331,29736,33319,29775,33308,29806,
   33301,29818,33295.4,29815.6,33300,29803,33305.1,29789.9,33310.2,29772.9,
   33316,29753.5,33321.7,29734.2,33326.8,29718.6])];
  paint(cottonLot,cx,cz,map,true);
 }
 if(Math.abs(cx-7968)<300&&Math.abs(cz-960)<300){
  guideLot??=[apron(guideApron)];
  paint(guideLot,cx,cz,map,true,{field,fall});
 }
 if(Math.abs(cx-785)<305&&Math.abs(cz+108)<294){
  // Hidden Valley. Two sand islands divide the loop, with the
  // diagonal row between them. Trace the pavement, not the yellow
  // survey line, so visitors can park beyond the nominal lane.
  climbingLot??=[apron([739,-111,747,-114,753,-122,758,-130,765,-136,773,-139,
   782,-138.5,796,-135,810,-130,823,-123,830,-116,834,-108,835.5,-97,
   834,-89,829,-82,823,-78,816,-76.6,806,-77.5,790,-84,777,-90,753,-96,
   746,-101,738,-102.5,739,-111,
   762,-111,766,-108,774,-108,785,-111.5,790,-115,789,-119.5,
   783,-124,772,-126,767,-125,763,-121,761,-115,762,-111,
   739,-111,800,-99,802,-94.5,812,-90.5,818,-91.5,823,-95,824,-100,822,-105,
   817,-108,809,-108,805,-106,800,-99])];
  paint(climbingLot,cx,cz,map,true);
  return;
 }
 if(Math.abs(cx-1348)<975&&Math.abs(cz-2331)<486){
  valleyApron??=[
   apron([737.2,2191,736,2195,731.5,2223.5,728.1,2227.8,727.4,2233,724.8,2233,
    723.5,2225.1,719.04,2222.64,724.61,2192.15,730.65,2190,732.63,2187,736.45,2188]),
   apron([1963.6,2500.1,1968,2500.09,1973.43,2496.13,1977.8,2487.03,1996.21,2460.19,
    2008.64,2447.14,2015.57,2444.76,2015.49,2450.65,1991.66,2484.65,1973.32,2498.5,1969,2502])
  ];
  paint(valleyApron,cx,cz,map);
 }
 if(Math.abs(bajada.x-cx)<338&&Math.abs(bajada.z-cz)<338){
  bajadaApron??=[apron([34551.7,36674,34558.2,36672,34563.1,36669.5,34568.1,36665,34573.6,36661,
   34573.37,36642.7,34570.55,36638.7,34569.5,36634,34569.6,36628,34572.45,36621.4,
   34571.57,36602,34568.44,36598,34562.5,36593,34548.5,36589,
   34549,36601,34554.8,36603,34556.08,36607.5,34558.3,36657,34551.5,36664])];
  paint(bajadaApron,cx,cz,map,'shoulder');
 }
 if(Math.abs(contactMine.x-cx)<312&&Math.abs(contactMine.z-cz)<312){
  mineApron??=[apron([12749,-6516,12743.1,-6506.8,12739,-6494,12742.7,-6490.2,
    12748,-6487,12758,-6486,12766,-6494,12770.7,-6503,12772,-6506])];
  paint(mineApron,cx,cz,map,'shoulder');
 }
 if(Math.abs(plaza.x-cx)<392&&Math.abs(plaza.z-cz)<392){
  forecourt??=[
   shape(plaza,[-2,-94,-3,-80,-6.5,-63,-9.75,-47,-11.6,-31,-11.6,23,-10.91,32,
     -9.5,41,-6,55,-3.4,72,-2,86,3.74,86,5.16,72,7.85,60,14.67,40,16.79,31,
     17.52,22,17.52,-22,17.04,-36,15.71,-45,12.12,-56,6.41,-74,4.31,-85,3.93,-94]),
   shape(plaza,[-8,-39,-11.3,-31.46,-18.1,-28.2,-21.67,-24.4,-21.67,6.11,-18.5,9.8,-12,13.2,-8,19])
  ];
  paint(forecourt,cx,cz,map,true);
 }
 if(Math.abs(booth.x-cx)<323&&Math.abs(booth.z-cz)<323){
  station??=[
   shape(booth,[-2.5,-40,-4.66,-30.31,-5.83,-19.1,-5.94,-6.2,-6.07,14.13,
   -5.73,21.7,-5.2,28.1,-3.837,36,-2.4,43,2.4,43,4.6,34,6.24,30.77,
   10.38,20.16,12.11,13.9,13.19,5.97,13.04,4.419,9.88,1.06,8.12,-1.2,
   6.91,-4.78,5.54,-13.02,5.11,-20.68,4.33,-28.17,2.5,-40])
  ];
  paint(station,cx,cz,map,true);
 }
 if(!monuments.some(([q])=>Math.abs(q.x-cx)<315&&Math.abs(q.z-cz)<315))return;
 bays??=[
  // Short approach to the original West comfort station and its ramp.
  apron([-8728,-8680,-8713,-8670,-8709,-8659,-8705,-8656,-8695,-8652,-8686,-8654,
   -8673,-8645,-8654,-8638,-8636,-8637,-8628,-8641,-8666,-8653,-8700,-8669]),
  // Utah Trail west shoulder and the unstriped pair of aprons at Cottonwood.
  shape(north,[1.9,-43,9.1,-30,14.1,-22,15.4,-17,15.4,-13,14.2,-12,3.4,-12,1.9,-8]),
  shape(south,[2.4,-36,5.69,-30,9.37,-21.98,13.47,-17.54,15.32,-12.22,14.06,-4.92,12.35,-.46,10.1,-.41,4.28,.42,2.4,.7]),
  shape(south,[-2.4,-25.5,-10.59,-14.68,-17.83,-9.37,-18.14,-6.59,-13.95,-2.04,-8.62,-.68,-6.18,-.6,-3.92,1.25,-2.4,1.6])
 ];
 paint(bays,cx,cz,map,'shoulder');
}

export function arrivalClear(x,z,r){
 if(x>34554&&x<34583+r&&Math.abs(z-bajada.z)<33+r)return true;
 if(Math.abs(x-12754)<18+r&&Math.abs(z+6498)<14+r)return true;
 if(x< -8840||x>34672)return false;
 if(Math.abs(rest.x-x)<21&&Math.abs(rest.z-z)<21){
  const dx=x-rest.x,dz=z-rest.z;
  const u=dx*rest.c+dz*rest.s,v=dx*rest.s-dz*rest.c;
  return u> -8.61-r&&u<5.33+r&&v> -10.11-r&&v<6.17+r;
 }
 if(Math.abs(booth.x-x)<49&&Math.abs(booth.z-z)<45){
  const dx=x-booth.x,dz=z-booth.z;
  const u=dx*booth.c+dz*booth.s,v=dx*booth.s-dz*booth.c;
  return (Math.abs(u)<6.74+r&&Math.abs(v)<18.42+r)||(u>31&&u<45&&v> -11&&v< -6);
 }
 if(Math.abs(plaza.x-x)<79&&Math.abs(plaza.z-z)<107){
  const dx=x-plaza.x,dz=z-plaza.z;
  const u=dx*plaza.c+dz*plaza.s,v=dx*plaza.s-dz*plaza.c;
  return (u> -13.2-r&&u<18.6+r&&v> -50-r&&v<31+r)||
   (u> -35-r&&u<0&&v> -32-r&&v<12+r);
 }
 const q=x<0?west:x>30000?south:north;
 if(Math.abs(q.x-x)>31||Math.abs(q.z-z)>35)return false;
 const dx=x-q.x,dz=z-q.z;
 const u=dx*q.c+dz*q.s,v=dx*q.s-dz*q.c;
 return Math.abs(u)<20.9+r&&v> -17-r&&v<3.7+r;
}
export function welcome(cx,cz,put,colliders,stain,base,arms){
 for(const q of [contactMine,bajada]){
  if(Math.abs(q.x-cx)<445&&Math.abs(q.z-cz)<445)
   wayside(q,cx,cz,put,colliders,stain,base,q===bajada);
 }
 if(Math.abs(rest.x-cx)<455&&Math.abs(rest.z-cz)<455)westRest(rest,cx,cz,put,colliders,stain,base);
 if(Math.abs(booth.x-cx)<455&&Math.abs(booth.z-cz)<455)northStation(booth,cx,cz,put,colliders,stain,base);
 if(Math.abs(plaza.x-cx)<455&&Math.abs(plaza.z-cz)<455)westPlaza(plaza,cx,cz,put,colliders,stain,base);
 for(const [q,x1,z1,x2,z2] of monuments){
  if(Math.abs(cx-q.x)>412||Math.abs(cz-q.z)>412)continue;
  for(const entry of [true,false]){
   const x=entry?x1:x2,z=entry?z1:z2;
   const dir=entry?1:-1,phi=q.yaw+(entry?0:Math.PI);
   const half=entry?2.3875:1.829;
   const y=base(x,z)-.012;
   put(entry?'gateEntry':'gateExit',x,y,z,1,1,1,phi,1);
   const wall='gate'+(q===west?'West':q===north?'North':'South')+(entry?'In':'Out');
   put(wall,x,y,z,1,1,1,phi,1);
   function block(a,b,r,t){
    const px=x+a*dir*q.c-b*q.s,pz=z+a*dir*q.s+b*q.c;
    if(Math.abs(cx-px)<140&&Math.abs(cz-pz)<140)colliders.push(px,pz,r,y+t,0);
    stain(px,pz,Math.max(.79,r*2.43),.68,0);
   }
   for(let j=-5;j<=5;j++){
    const a=(half-.43)*j/5;
    block(a,0,.565,(entry?2.23:1.36)+(a>half-1.47?(entry?.31:.164):0));
   }
   // Arc contacts have their own height, so tires can clear the low arm.
   for(const [a,b,r,t] of arms[wall])block(a,b*dir,r,t);
   if(Math.abs(cx-x)<202&&Math.abs(cz-z)<202)flourish(put,stain,base,q,x,z,entry);
  }
 }
}
