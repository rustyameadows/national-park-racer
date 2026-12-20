// Survey locations in the same projected metres as the signed pitches.
// X runs along the long edge, positive Z toward the front of the model.
import {ryanClear,ryanPads,ryan} from './ryan.js';
import {scrubClear,scrub} from './camp-wash.js';
import {yardClear,yardGrade,yard} from './black-yard.js';
import {loopClear,loopGrade,loop} from './black-loop.js';
import {arrivalClear,arrival} from './black-approach.js';
import {centerClear,center} from './black-rock.js';
import {deskClear,deskPads,desks} from './desks.js';
import {audience,housePads,programs} from './programs.js';
const rad=Math.PI/180;
// Cottonwood P6–15. Each open frame sits on its own pad. Ground contacts,
// intentional seats and the headroom test all share these dimensions.
const canopies=[
 [33266.9,29792.9,23,9.5,7.7], [33265.9,29767.8,54], [33289.7,29769.2,30],
 [33270.3,29745.7,18], [33282.4,29718.4,53], [33300.5,29714.3,23,13,7.7],
 [33297.2,29695.1,31], [33278.3,29689.9,-71], [33311.7,29680.7,32], [33286.1,29664,37]
].map(([x,z,angle,w=7.6,d=5.9])=>{
 const theta=angle*rad,c=Math.cos(theta),s=Math.sin(theta);
 return {x,z,w,d,angle,theta,c,s};
});

// Driver approaches from the Cottonwood group parking apron. Enter the
// aisle between picnic tables, giving the comfort station room to breathe.
// These guide brush clearing and the faint sand wear, never steer a kart.
const walks={
 G1:[[33313.6,29737.6],[33305.6,29740.7],[33292,29744.2],[33283.1,29751.8],[33270.54,29764.6],[33265.9,29767.8]],
 G2:[[33321,29722.3],[33307.6,29722.56],[33299,29722.8],[33291.2,29720],[33288.1,29714.2],[33282.4,29718.4]],
 G3:[[33323.7,29705.17],[33308,29700.8],[33299.4,29699.8],[33294.8,29699.33],[33297.2,29695.1]]
};
// The three distinct spurs at the foot of the fins. The line through
// the timber posts at site 1 is centred in the clear gap. Recessed
// tables 2 and 3 sit behind boulders at the edge of each pull-in.
const ryanWalk={
 1:[[1576.39,3394.43],[1584.66,3392.13],[1591.26,3393.84]],
 2:[[1575.69,3410.26],[1579.87,3412.14]],
 3:[[1575.6,3423.94],[1586.67,3426.59],[1592.82,3432.55],[1597.92,3438.33],[1603.21,3439.07]],
 4:[[1576.34,3431.56],[1582.01,3431.45]],
 5:[[1559.08,3484.42],[1565.61,3489.41]],
 6:[[1556.19,3500.24],[1560.49,3506.18],[1563.48,3511.8]],
 7:[[1556.05,3513.71],[1561.06,3515.21]],
 8:[[1554.61,3530.36],[1558.19,3532.55]],
 9:[[1569.97,3563.47],[1575.76,3565.94]],
 10:[[1576.34,3585.24],[1583.11,3586.74],[1586.15,3581.43]],
 11:[[1594.6,3622.08]],
 15:[[1654.32,3594.76],[1649.06,3602.39]],
 16:[[1651.34,3581.73],[1644.28,3581.77]],
 17:[[1663.73,3566.19],[1668.72,3566.01]],
 18:[[1647.94,3571.63],[1643.15,3571.48]],
 19:[[1659.18,3546.68],[1659.98,3541.52]],
 20:[[1654.81,3534.53],[1660.18,3535.64]],
 21:[[1638.22,3540.47],[1634.48,3544.63]],
 22:[[1636.15,3532.81],[1628.41,3529.56],[1623.14,3530.36]],
 24:[[1634.81,3497.89],[1628.77,3501.31],[1622.67,3508.34]],
 26:[[1637.06,3447.65],[1626.49,3446.24],[1619.07,3448.56]],
 27:[[1636.32,3428.97],[1633.48,3433.06]],
 28:[[1638.49,3409.31],[1634.39,3412.55],[1630.59,3411.51]],
 29:[[1634.66,3396.83],[1629.67,3399.03]],
 30:[[1620.84,3379.87],[1618.01,3384.42]],
 31:[[1598.41,3371.84],[1600.53,3379.53]]
};
const belleWalk={
 1:[[13905.43,1270.27],[13901.47,1268.46]],
 2:[[13926.06,1305.17],[13922.09,1303.36],[13918.98,1302.01]],
 3:[[13938.34,1315.48],[13943.53,1312.72],[13944.87,1307.1]],
 4:[[13924.88,1320.35],[13916.22,1318.16],[13908.21,1317.53]],
 5:[[13950.22,1354.63],[13957.2,1355.43]],
 6:[[13983.55,1376.49],[13989.42,1373.48]],
 7:[[14008.18,1371.91],[14013.07,1369.48]],
 8:[[14024.22,1373.32]],9:[[14032.94,1372],[14035.62,1369.04]],
 11:[[14198.02,1291.22],[14189.29,1296.48]],
 12:[[14198.26,1273.56]],13:[[14187.41,1256.68]],
 15:[[14139.68,1264.26],[14144.01,1268.27],[14146.61,1272.44]],
 16:[[14128.09,1292.04]],17:[[14151.11,1309.45],[14154.47,1308.37]],
 18:[[14180.6,1313.95]]
};
const tankWalk={
 1:[[14312.36,3256.48],[14313.07,3250.51],[14310.97,3248.86],[14307.82,3248.81]],
 2:[[14326.36,3256.35],[14323.58,3253.74]],
 3:[[14380.41,3260.02],[14388.27,3264.85]],
 4:[[14388.83,3242.15],[14392.26,3237.35],[14400.76,3233.78],[14405.29,3231.15],
    [14411.88,3228.76],[14415.83,3227.86]],
 5:[[14383.11,3243.48],[14384.13,3237.45]],
 9:[[14336.79,3144.22],[14340.11,3141.12]],
 10:[[14310.73,3158.51],[14311.61,3164.16],[14308.53,3165]],
 14:[[14296.06,3088.45],[14299.98,3091.82],[14303.92,3092.26]],
 15:[[14306.58,3052.98],[14311.67,3051.55]]
};
const coveWalk={
 1:[[1362.11,-8704.98],[1362.75,-8710.07],[1362.36,-8715.31]],
 2:[[1379.7,-8703.03],[1377.68,-8711.17],[1375.92,-8712.14],[1375.89,-8713.64],[1377.88,-8717.05]],
 3:[[1400.24,-8691.29],[1399.49,-8696],[1400.45,-8699.14],[1403.34,-8703.51]]
};
export function approach(camp,row){
 const [id,x,z,,a,b]=row;
 if(camp==='ryan'&&ryanWalk[id])return [[a,b],...ryanWalk[id],[x,z]];
 if(camp==='ryan'&&id==='32')return [[a,b],[1525.41,3481.49],[1525.87,3485.85],[1524.66,3490.19],[1525.63,3493.47],[x,z]];
 if(camp==='belle'&&belleWalk[id])return [[a,b],...belleWalk[id],[x,z]];
 if(camp==='white'&&tankWalk[id])return [[a,b],...tankWalk[id],[x,z]];
 if(camp==='black'&&id==='75')return [[a,b],[-20163.62,-6375.91],[-20167.95,-6376.15],[x,z]];
 if(camp==='black'&&id==='76')return [[a,b],[-20157.43,-6352.19],[-20159.28,-6349.82],[-20166.34,-6349.45],[x,z]];
 if(camp==='black'&&id==='92')return [[a,b],[-20081.43,-6441.65],[-20084.13,-6439.1],[x,z]];
 if(camp==='indian'&&coveWalk[id])return [[a,b],...coveWalk[id],[x,z]];
 return camp==='cotton'&&walks[id]?[[a,b],...walks[id]]:[[a,b],[x,z]];
}

export function sunshade(x,z,pad=0){
 if(x<33254||x>33323||z<29653||z>29804)return;
 for(const q of canopies){
  const u=x-q.x,v=z-q.z;
  if(Math.abs(u*q.c+v*q.s)<=q.w*.5+pad&&Math.abs(v*q.c-u*q.s)<=q.d*.5+pad)return q;
 }
}

// Porch faces deliberately follow access points. Positions are discrete
// roof returns, not regular intervals along each campground lane. Jumbo
// Rocks and Sheep Pass have their own authored vaults and approach kits.
export const shelters={
 hidden:[[926,-162.9,167],[770.5,-236.2,-99],[757.9,-299.9,-91],[922,-490.8,84],
  [1050.5,-399.9,72],[1043.1,-240.9,112]],
 belle:[[13974.5,1393.3,-158],[14213,1260.5,53]],
 ryan:[[1644.4,3376.6,70],[1572.7,3454.5,110],[1671.1,3590.4,90]],
 white:[[14324,3283.8,180],[14340.7,3281.4,-91]],
 indian:[
  [614.4,-9081.8,175,2],[776.4,-9095.7,183,2],[882.7,-9117.1,160,2],
  [1066.3,-9155,177,2],[1249.5,-9149.8,214,2],[513.1,-9140.3,10],[510.3,-9094.6,-123],
  [216.3,-8848,78],[454.3,-8845.5,40],[623.6,-8766.5,-57],[686.5,-8699.5,140],
  [861.7,-8712.2,-56],[946,-8802.5,-9],[1037,-8860.5,174],[1128.2,-8888.1,108],
  [1127.5,-8632.1,143],[1271.7,-8589.3,5],[1349.3,-8686.3,-99],[1452.6,-8658,121],[1596.8,-8596.7,-148]
 ],
 cotton:[[33485.2,29596.9,117,3],[33522,29500.4,-66,3,1.128],[33297.4,29752.5,-161,3]]
};
// Meeting tables at Indian Cove group camps. Leave the worn strip from
// each post to the main table open. Numbers identify the site, not the seats.
export const groupTables=[
 [1285.67,-9131.68,13],[1279.86,-9131.83,23],
 [1217.04,-9161.83,24],[1221.34,-9160.66,36],
 [1114.26,-9157.62,-29],[1118.64,-9157.99,-40],[1111.47,-9159.39,-48],
 [1044.88,-9147.37,9],[1048.74,-9147.8,8],
 [943.93,-9141.44,-4],[936.93,-9140.21,-14],
 [868.24,-9114.67,-17],[872.13,-9116.21,-16],
 [784.63,-9100.56,-22],[788.29,-9102.17,-29],
 [751.48,-9092.56,22],[755.31,-9092.26,13],
 [645.45,-9078.71,-19],[649.48,-9079.83,-21],
 [596.35,-9072.65,9],[600.19,-9072.28,4],
 [530.73,-9075.04,-16],[534.23,-9076.22,-25],
 [494.73,-9117.53,-47],[495.74,-9110.17,-63],
 [504.81,-9131.45,-24],[512.88,-9129.57,27]
];
const huts=Object.values(shelters).flat();
const aprons=[0,3.46,4.23,6.88];

export function clearings(reserve){
 scrubClear(reserve);
 deskClear(reserve);
 ryanClear(reserve);
 centerClear(reserve);
 arrivalClear(reserve);
 loopClear(reserve);
 yardClear(reserve);
 reserve(14138.73,1261.63,3.02);
 reserve(14141.42,1265.33,2.87);
 reserve(14182.51,1316.13,3.74);
 reserve(1305.02,-8777.5,5.37);
 reserve(1298.11,-8777,3.16);
 reserve(1363,-8715,5.97);
 reserve(1357.2,-8723,2.18);
 reserve(1379.49,-8704.4,5.78);
 reserve(1398.42,-8691.3,6.86);
 audience(reserve);
 for(const [x,z] of groupTables)reserve(x,z,2.49);
 for(const [x,z,,kind=1] of huts)reserve(x,z,aprons[kind]+.245);
 for(const {x,z,w,d} of canopies)reserve(x,z,Math.hypot(w,d)*.5+.176);
}
export function foundations(grade){
 grade(14149,1273.26,5.14,1173.72);
 deskPads(grade);
 ryanPads(grade);
 loopGrade(grade);
 yardGrade(grade);
 housePads(grade);
 for(const [x,z,,kind=1] of huts)grade(x,z,aprons[kind]);
 for(const {x,z,w,d} of canopies)grade(x,z,Math.hypot(w-1,d-.6)*.5+.44);
}

export function fixtures(kit){
 const {near,base,put,peg,stain,table}=kit;
 scrub(kit);
 desks(kit);
 ryan(kit);
 center(kit);
 arrival(kit);
 loop(kit);
 yard(kit);
 programs(kit);
 for(const [x,z,yaw] of groupTables)if(near(x,z,364))table(x,z,yaw);
 // Solid walls, a jumpable roof, and an entrance recess. Do not let
 // camera and wheel contacts include the broad eaves or the paved apron.
 for(const [x,z,angle,kind=1,scale=1] of huts){
  if(!near(x,z,382))continue;
  const yaw=angle*rad,c=Math.cos(yaw),s=Math.sin(yaw),y=base(x,z);
  const [key,w,d,shift,roof]=kind===3?['pitchCotton',5.65,8.21,0,3.53]:
   kind===2?['pitchDouble',5.42,3.73,0,2.93]:['pitchVault',2.97,4.77,-.02,2.93];
  put(key,x,y,z,1,1,scale,yaw,1);
  if(near(x,z,162)){
   const r=.553;
   const across=Math.ceil((w-2*r)/.848),along=Math.ceil((d*scale-2*r)/.848);
   for(let i=0;i<=across;i++)for(let j=0;j<=along;j++){
    const u=(i/across-.5)*(w-2*r),v=(j/along-.5)*(d*scale-2*r)+shift;
    peg(x+u*c-v*s,z+u*s+v*c,r,y+roof-(kind===3?.207*Math.abs(u):.24*Math.abs(v)));
   }
  }
  stain(x,z,Math.max(w,d)*.838,.8,0);
  for(const u of [-1,1])for(const v of [-1,1]){
   const a=u*(w*.49),b=v*d*.475;
   stain(x+c*a-s*b,z+s*a+c*b,1.54,.486,0);
  }
 }
 for(const {x,z,w,d,angle,theta,c,s} of canopies){
  if(!near(x,z,373))continue;
  const y=base(x,z);
  const span=w*.5-.798,side=d*.5-.671;
  const stations=w>10?[-span,0,span]:[-span,span];
  const model=w>10?'pitchLong':w>8?'pitchWide':'pitchShade';
  put(model,x,y,z,1,1,1,theta,1);
  for(const a of stations)for(const b of [-side,side]){
   const u=x+a*c-b*s,v=z+a*s+b*c;
   peg(u,v,.082,y+2.21,false);
   stain(u,v,.94,.656,0);
  }
  for(const a of w>10?[-3.85,-.135,3.57]:[-span*.63,span*.63]){
   table(x+a*c,z+a*s,angle+90,y+.048);
  }
  stain(x,z,w*.542,.37,0);
 }
}
