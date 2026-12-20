// Black Rock Campground visitor services. Coordinates are centred on
// the measured roof ridges. Angles follow the elevation with the doors.
import {blackGardenClear,blackGarden} from './black-garden.js';
const rad=Math.PI/180;
const rooms=[
 // number, x, z, azimuth, length, depth, slab, peak
 [11,-20287.96,-6422.04,11.95,13,9.56,1225.46,1229.30],
 [13,-20354.75,-6216.5,-159.21,9.21,9.52,1239.51,1243.56],
 [14,-20148.48,-6313.41,7.33,13.04,9.55,1224.68,1228.41],
 [15,-20089.85,-6466.69,98.35,12.37,9.56,1215.87,1219.91]
];
const dayTables=[
 [-20195.16,-6502.86,-18.97],[-20188.28,-6509.79,4.3],[-20184.04,-6505.37,82.7]
];
const equipment=[
 ['Picnic',-20182.79,-6471.83,-133,.066,1.462],
 ['Bins',-20215.16,-6503.91,-4.4,.811,1.31],
 ['BlueTop',-20198.41,-6360.51,13,.077,1.028],
 ['BlueTop',-20208.83,-6374.87,8,.077,1.028],
 ['Spout',-20196.53,-6358.91,13,.161,.984],
 ['Bins',-20076.11,-6475.14,-84,.928,1.31],
 ['Bins',-20151.12,-6460.89,-71,.828,1.31],
 ['Spout',-20158.91,-6348.99,-24,.161,.984]
];
const islands=[
 [-20319.59,-6514.41,12.64,.175],[-20309.98,-6514.51,3.39,.19]
];
const hose=[
 ['Blue',-20323.54,-6514.4,.209,2.18],['Cabinet',-20318.13,-6514.44,.487,1.09],
 ['Red',-20310.59,-6514.55,.246,2.28]
];
const planters=[
 // The two big trunks grow against F11 at the roadside.
 ['joshua1',-20292.14,-6417.53,1.223,29],
 ['joshua1',-20286.3,-6415.54,1.18,-53,.914],
 ['joshua0',-20286.99,-6415.49,1.28,77,.941],['joshua2',-20299.18,-6409,1.513,134],
 ['joshua2',-20294.1,-6435.41,1.26,77],['joshua3',-20290.42,-6402.82,1.514,84],
 ['joshua4',-20289.5,-6429.76,.884,92],
 ['bursage',-20290.17,-6416.95,.969,27],['blackbrush',-20284.77,-6414.48,.711,87],
 ['bursage',-20285.97,-6413.64,.819,37],['yucca',-20298.27,-6410.54,1.07,123],
 ['claw',-20286.73,-6417.13,.612,32],['blackbrush',-20294.57,-6409.44,1.193,76],
 ['sage',-20291.67,-6407.88,1.37,94],['broom',-20294.11,-6411.13,1.234,131],
 ['bursage',-20295.17,-6415.63,.978,113],['sage',-20296.53,-6420.41,1.246,99],
 // Back of the upper court and the service end of the eastern block.
 ['juniper',-20367.16,-6225.2,1.946,53],['joshua2',-20367.17,-6213.51,1.173,79],
 ['juniper',-20339.77,-6219.41,1.641,-57],['joshua4',-20339.54,-6207.7,1.018,45],
 ['bursage',-20360.9,-6221.03,1.082,87],['straw',-20361.9,-6221.13,.919,33],
 ['yucca',-20365.84,-6214.61,.942,51],['creosote',-20361.39,-6212.44,1.112,19],
 ['joshua0',-20162.69,-6326.19,1.063,133],['joshua3',-20154.9,-6320.9,.979,113],
 ['joshua2',-20159.96,-6299.69,1.097,31],['juniper',-20132.16,-6304.25,1.207,63],
 ['yucca',-20156.37,-6320.04,.921,77],['sage',-20154.07,-6321.51,.872,57],
 ['bursage',-20144.23,-6321.18,.97,29],['blackbrush',-20149.38,-6320.89,1.111,39],
 ['joshua4',-20081.78,-6457.23,.978,165],['joshua0',-20098.62,-6484,1.148,-58],
 ['joshua1',-20094.29,-6453.24,1.132,156],['joshua2',-20099.05,-6454.13,1.171,87],
 ['claw',-20081.88,-6456.29,.889,12],['bursage',-20098.11,-6454.22,1.174,32],
 // P7–18. Six crowns form a frame around the two little picnic plaques.
 ['joshua1',-20198,-6455.19,1.12,-85],['joshua1',-20208.89,-6460.51,1.417,-2,1.112],
 ['joshua0',-20209.41,-6461.14,1.292,80],['joshua2',-20208.56,-6489.49,1.623,2],
 ['joshua1',-20216.36,-6486.85,1.185,-12],['joshua0',-20215.02,-6486.35,1.295,76],
 ['joshua1',-20226.77,-6480.47,1.241,-16],['joshua1',-20227.77,-6473.88,1.198,27],
 ['joshua1',-20211.75,-6505.87,1.118,-46],['joshua3',-20213.39,-6506,1.285,51],
 ['joshua0',-20183.91,-6488.38,1.048,-87],
 ['joshua1',-20189.83,-6503.77,1.263,40,1.103],['joshua0',-20190.29,-6504.67,1.224,117],
 ['joshua1',-20184.36,-6498.41,1.376,46,1.164],['joshua0',-20185.12,-6497.61,1.361,-43],
 ['joshua2',-20195.45,-6507.18,1.159,164],['joshua2',-20184.58,-6513.4,1.084,12],
 ['bursage',-20182.76,-6470.94,.91,91],['sage',-20183.42,-6472.23,.875,121],
 ['blackbrush',-20184.43,-6471.42,1.023,92],['broom',-20183.17,-6472.71,.912,-34],
 ['straw',-20183.63,-6471.89,.843,2],['bursage',-20186.88,-6470.98,1.174,47],
 ['sage',-20183.44,-6468.09,1.148,91],['bursage',-20193.36,-6461.02,.967,132],
 ['creosote',-20202.71,-6463.21,1.428,138],['juniper',-20211.42,-6477.45,1.461,73],
 ['creosote',-20214.52,-6507.27,1.382,-39],['yucca',-20207.67,-6489.03,.974,21],
 ['claw',-20198.35,-6500.04,.756,54],['bursage',-20185.18,-6500.21,1.187,77],
 ['broom',-20192.55,-6508.39,1.219,35],['sage',-20182.45,-6502.84,1.379,83],
 ['straw',-20195.95,-6506.32,1.034,51],['bursage',-20184.55,-6495.77,.966,15],
 // Drive-through. Keep the oncoming side of the island open.
 ['joshua2',-20344.9,-6519.1,1.416,97],['joshua1',-20338.3,-6518.2,1.233,-17],
 ['joshua0',-20331.12,-6526.58,1.134,74],['joshua1',-20297.4,-6519.9,1.085,28],
 ['joshua3',-20296.3,-6518.74,1.14,-119],['creosote',-20312.29,-6522.41,1.061,88],
 ['yucca',-20308.34,-6519.97,1.064,81],['blackbrush',-20303.43,-6520.07,.811,12],
 ['bursage',-20326.57,-6519.99,1.173,66],['sage',-20309.68,-6519.09,1.08,-66],
 // 61–63. The sightline from the table to the flagpole passes through
 // the gap between these two rows, as in the campground gallery.
 ['joshua0',-20210.01,-6402.61,1.702,53],['joshua3',-20175.2,-6403.3,1.052,-63],
 ['joshua2',-20189.24,-6397.5,1.566,133],['joshua0',-20178.6,-6397.6,1.141,19],
 ['juniper',-20197.6,-6392.5,1.61,74],['joshua1',-20209.63,-6390.56,1.043,62],
 ['joshua1',-20182.1,-6385.11,1.311,41],['joshua2',-20206.17,-6381.43,1.123,44],
 ['joshua0',-20184.57,-6372.37,1.139,-41],['yucca',-20191.47,-6376.88,1.386,44],
 ['joshua1',-20196.32,-6364.16,1.236,111],['joshua0',-20195.18,-6364.41,1.197,13],
 ['joshua0',-20187.6,-6362.04,1.173,77],['joshua1',-20207.99,-6367.23,1.094,34],
 ['joshua0',-20209.63,-6359.6,1.147,46],['joshua2',-20181.7,-6354.5,.849,112],
 ['joshua2',-20202.6,-6349.6,1.172,161],['joshua2',-20192.4,-6347.6,1.121,47],
 ['juniper',-20192.31,-6343.58,1.438,71],['creosote',-20192.13,-6363.16,1.014,37]
];

const blocks=[
 [8,-20291.55,-6409.33,.89,.677,.957,64],[2,-20286.63,-6409.04,1.014,.846,.68,-44],
 [8,-20284.36,-6409.06,.818,.711,.949,132],[9,-20281.17,-6409.78,.951,.782,.738,53],
 [10,-20294.47,-6410.38,.878,.84,.662,53],[4,-20289.34,-6410.19,.699,.587,.952,4],
 [8,-20211.36,-6481.23,.962,.611,.633,32],[4,-20210.43,-6482.4,.688,.57,.757,11],
 [7,-20211.89,-6480.17,1.017,.694,.804,72],[8,-20211.47,-6483.47,.767,.559,.986,73]
];

export function loopClear(reserve){
 blackGardenClear(reserve);
 for(const [,x,z,,,d] of rooms)reserve(x,z,d*.868);
 for(const [x,z] of dayTables)reserve(x,z,3.6);
 for(const [,x,z] of equipment)reserve(x,z,1.46);
 for(const [,x,z] of planters)reserve(x,z,.814);
 for(let i=0;i<10;i++)reserve(-20339+i*4.7,-6511.3,6.49);
 reserve(-20196,-6482,13.72);
 reserve(-20196,-6493,7.63);
}
export function loopGrade(grade){
 for(const [,x,z,,w,d,h] of rooms)grade(x,z,Math.hypot(w,d)*.5+.063,h);
 for(const [x,z] of dayTables)grade(x,z,1.813);
 // A shallow continuous fall towards the drain.
 for(let i=0;i<6;i++)grade(-20326.12+3.32*i,-6514.38-.022*i,1.64,1220.951-.062*i);
}
export function loop({near,base,datum,put,peg,stain,table}){
 blackGarden({near,base,put,peg,stain});
 for(const [id,x,z,angle,w,d,h,ridge] of rooms){
  if(!near(x,z,443))continue;
  const yaw=rad*angle,c=Math.cos(yaw),s=Math.sin(yaw);
  put('stationRoom'+id,x,h-datum,z,1,1,1,yaw,1);
  for(const a of [-1,0,1]){
   stain(x+a*c*w*.323,z+a*s*w*.323,d*.587,.796,0);
   stain(x+a*c*w*.354-s*3.41,z+a*s*w*.354+c*3.41,2.447,.662,0);
  }
  if(!near(x,z,169))continue;
  const steps=Math.ceil((w-2.29)/.947);
  for(let i=0;i<=steps;i++)for(let j=-3;j<=3;j++){
   const u=(i/steps-.5)*(w-2.23),v=.906*j;
   peg(x+c*u-s*v,z+s*u+c*v,.607,ridge-datum-.333*Math.abs(v));
  }
 }
 for(const [x,z,deg] of dayTables)if(near(x,z,346))table(x,z,deg);
 for(const [name,x,z,a,r,top] of equipment){
  if(!near(x,z,309))continue;
  const y=base(x,z);
  put('pitch'+name,x,y,z,1,1,1,a*rad,1);
  peg(x,z,r,y+top,name==='Bins');
  stain(x,z,r+1.04,.731,0);
 }
 if(near(-20317,-6515,310)){
  for(const [x,z,w,h] of islands){
   const n=Math.ceil(w/1.184);
   for(let i=0;i<n;i++){
    const u=((i+.5)/n-.5)*w,px=x+u,pz=z-u*.0073;
    const top=base(px,pz)+h;
    put('pitchCement',px,top,pz,w/n+.009,1,1,-.42*rad,1);
    stain(px,pz,1.276,.742,0);
    for(const v of [-.36,.36])peg(px,pz+v,.459,top);
   }
  }
  const dx=-20312.42,dz=-6514.46,dy=base(dx,dz);
  put('pitchSump',dx,dy,dz,1.78,1,1.78,-.42*rad,1);
  stain(dx,dz,.761,.944,0);
  for(const [name,x,z,r,h] of hose){
   const y=base(x,z);
   put('pitch'+name,x,y+(name==='Red'?.19:.175),z,1,1,1,-.42*rad,1);
   peg(x,z,r,y+h,name==='Cabinet');
   if(name==='Red')peg(x+.619,z,.239,y+1.1,false);
   stain(x,z,.741,.646,0);
  }
 }
 for(const [name,x,z,size,angle,width=1] of planters)if(near(x,z,338)){
  const y=base(x,z);
  put(name,x,y-size*.049,z,size*width,size,size*width,angle*rad,.987);
  if(name.startsWith('joshua')||name==='juniper')peg(x,z,size*.19,y+6,false);
  stain(x,z,size*1.641,.57,0);
 }
 for(const [k,x,z,w,h,d,angle] of blocks)if(near(x,z,248)){
  const y=base(x,z);
  put('rock'+k,x,y-.109,z,w,h,d,angle*rad,1.052);
  peg(x,z,.384*w,y+h*.676);
  stain(x,z,1.211*w,.517,0);
 }
}
