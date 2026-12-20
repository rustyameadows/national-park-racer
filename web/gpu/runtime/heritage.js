// Local coordinates on a small building, +X to driver's right, +Z back
// toward the road. Always set the base from the current streamed surface.
import {tools} from './forecourt.js';

function plot(x,z,azimuth){
 const yaw=azimuth*Math.PI/180,c=Math.cos(yaw),s=Math.sin(yaw);
 return {x,z,yaw,c,s,at:(u,v)=>[x+c*u+s*v,z+s*u-c*v]};
}
export const ranch=plot(2082,3345,-11);

export function objectsClear(x,z,r){
 if(Math.abs(x-7966)<20+r&&Math.abs(z-964)<26+r)return true;
 if(Math.abs(x-4600)<284+r&&Math.abs(z-1542)<187+r){
  for(const [,u,v] of sheep)if(Math.abs(x-u)<4+r&&Math.abs(z-v)<5+r)return true;
  for(const [a,b,,u,v] of camps)if(Math.hypot(x-u,z-v)<7.41+r||Math.hypot(x-a,z-b)<1.85+r)return true;
  if(Math.abs(x-4721)<12+r&&Math.abs(z-1632)<8+r)return true;
 }
 if(Math.abs(x-787)<15+r&&Math.abs(z+156)<19+r)return true;
 if(Math.abs(x-2082)<10+r&&Math.abs(z-3345)<6.6+r)return true;
 return false;
}

function adobe(q,{place,limit,plant,stone},stain){
 const y=place('horseRanch',0,0,-.013);
 const snag=place('horseSnag',.98,-4.51,-.055);
 limit(.98,-4.51,.27,.263,snag+2.59);
 // The short west entrance is just over a metre wide. Preserve the
 // wider east opening. There is no wall through the middle of the court.
 for(const [u0,u1,z,h=3] of [
  [-6.03,-4.91,2.49],[-3.69,-.24,2.49],[-.24,1.41,2.49,.887],[1.41,4.16,2.49],[6.88,7.55,2.49],
  [-6.24,-3.826,-1.876],[-1.687,.532,-1.876,.89],[.835,4.665,-1.876],[4.665,5.58,-1.876,.793],[5.58,7.43,-1.876]
 ]){
  limit((u0+u1)*.5,-z,u1-u0,.685,y+h);
  for(let u=u0;u<u1;u+=.83)stain(...q.at(u,-z),1.21,.621,0);
 }
 limit(-6.095,.91,.696,2.636,y+2.958);
 limit(-6.095,-.72,.696,.621,y+1.035);
 limit(-6.095,-2.324,.696,2.592,y+3.059);
 limit(7.244,-.351,.712,4.65,y+3.05);
 // A recess above the south sill. It is not full height.
 const window=q.at(.602,-2.49);
 stain(...window,.916,.354,2);
 for(const [u,v,k] of [[-6.142,-3.612,.73],[-5.612,-3.74,.51],[7.55,-3.17,.36],
   [3.98,-3.91,.67],[4.88,-3.5,.39],[-7.52,.427,.547],[.49,-4.65,.26],
   [-1.69,3.13,.32],[5.4,3.97,.53]])stone(u,v,k,k*.39,k*.64,-v,6,.01);
 for(const [name,u,v,k] of [['claw',6.69,-3.94,1.14],['sage',7.43,-4.24,.86],
  ['broom',7.82,-3.65,1.066],['straw',5.52,-3.762,.85],['broom',-7.44,-2.971,.74],
  ['sage',-8.36,-.3,.94],['claw',-7.616,3.281,.873],['bloom',-7.352,2.844,.55],
  ['straw',-.531,-4.267,.49],['straw',3.966,-3.474,.56],['sage',1.667,4.417,.663],
  ['broom',3.21,5.66,1.124],['cholla4',9.937,6.423,.76]])plant(name,u,v,k,u);
}

// Two structures north of the vault. The information panel faces
// west. The sheltered map faces back toward the campground fork.
// The solar box is the later unit, north of the building. Its
// position is constrained by a photo rather than a pavement return.
function camp(cx,cz,put,colliders,stain,base){
 for(const [name,x,z,yaw] of [['stationVault',785.76,-144.23,27.15],
    ['stationPhone',779.72,-152.1,24],['stationNotices',785.3,-157.37,95.7],
    ['stationRock',790.03,-168.37,189.6]]){
  const q=plot(x,z,yaw);
  const {place,peg,limit}=tools(q,cx,cz,put,colliders,stain,base);
  const y=place(name,0,0);
  if(name==='stationVault'){
   limit(0,.318,4.603,2.642,y+2.74);
   for(const side of [-1,1])limit(2.242*side,-1.35,.127,.737,y+2.274);
  }else if(name==='stationPhone')peg(0,0,.127,y+3.1);
  else if(name==='stationRock'){
   limit(0,-.51,1.163,.153,y+2.28);
   limit(.512,0,.153,1.163,y+2.28);
  }else limit(0,0,2.11,.177,y+2.09);
 }
 // Mature crowns at the edge of the apron and on the two islands.
 // Feet are offset from the highest return by the reach of the limb.
 for(const [k,x,z,h,turn] of [[1,714.62,-89.8,1.57,1.74],[1,769.21,-146.41,1.49,.57],
    [3,756,-161.4,1.41,-.03],[2,806.6,-100.14,1.41,.98],[0,817.45,-96.59,1.63,3.613],
    [1,840.41,-99.7,1.33,2.312],[0,690.2,-122.8,1.58,4.64],[2,722.11,-78.8,1.41,2.44],
    [3,833.07,-120.65,1.11,-1.67],[0,806.74,-145.3,1.242,-.021],[2,795.83,-158.87,.989,.55],
    [1,753.01,-157.4,.998,-.1],[0,701.75,-121.82,1.054,2.712],[3,836.65,-119.1,.888,4.17],
    [2,717.31,-83.62,1.245,-1.481],[4,693.35,-138.75,1.33,.768]]){
  const y=base(x,z);
  put('joshua'+k,x,y-.074*h,z,h,h,h,turn,1,.178*h,4.55*h);
  stain(x,z,2.34*h,.67,0);
  stain(x+2.64*h,z-.713*h,2.237*h,.262,1);
 }
 const {plant,stone}=tools(plot(0,0,0),cx,cz,put,colliders,stain,base);
 for(const [name,x,z,k] of [
  ['juniper',790.69,141.14,1.448],['sage',794.94,142.36,1.545],['claw',793.28,142.66,1.26],
  ['broom',786.81,150.39,1.17],['broom',794.28,149.76,1.148],['sage',794.45,151.02,1.4],
  ['sage',775.9,151.37,1.214],['yucca',779.83,143.66,1.27],['claw',778.21,142.21,1.13],
  ['juniper',792.31,159.27,1.08],['sage',791.27,159.82,1.11],['straw',779.62,142.22,1.14],
  ['bloom',778.61,141.03,.921],['broom',780.01,141.36,.847],['broom',772.33,139.76,.892],
  ['sage',809.55,104.83,1.34],['sage',808.03,103.2,1.12],['yucca',810.5,104.37,.914],
  ['broom',816.7,93.28,.689],['bloom',818.14,94.41,.626],['yucca',816.7,99.44,1.19],
  ['sage',820.71,97.27,1.12],['broom',822.11,100.14,1.22],['claw',812.21,101.5,1.185],
  ['broom',765.16,118.85,1.198],['sage',768.26,120.3,1.58],['bloom',764.29,118.14,.98],
  ['claw',771.32,110.66,1.53],['broom',771.96,111.25,1.37],['broom',782.08,119.38,1.38],
  ['sage',783.35,117.08,1.52],['yucca',784.08,118.46,1.21],['straw',786.19,117.73,1.28],
  ['broom',799.83,78.31,1.47],['broom',793.26,77.31,1.35],['claw',794.12,78.07,1.35],
  ['broom',798.89,77.69,1.58],['claw',797.84,76.43,1.12],['sage',780.2,82.6,1.51],
  ['yucca',780.64,83.44,1.04],['broom',767.62,85.34,1.57],['broom',766.7,85.23,1.26]
 ])plant(name,x,z,k,x*.173);
 for(const [x,z,w,k] of [[780.63,141.35,.98,2],[794.73,148.79,.717,7],[792.25,147.52,.545,4],
   [784.42,117.45,.63,9],[814.93,94.79,1.33,8],[777.14,140.45,1.15,6],[765.51,116.52,.38,11],
   [775.12,139.54,.73,3],[815.91,95.08,.68,1],[772.9,140.11,1.15,9],[770.21,140.23,.884,3]]){
  stone(x,z,w,.55*w,.764*w,x,k,.053);
 }
}

// Locations from the discrete returns and 2020 site plan. A vault's yaw
// points toward its porch (local +Z). The photo of group site 1 places the
// placard west of the display and the hipped roof on its other side.
const southFork=[
 ['PassVault',7961.92,952.5,-166],['Guide',7960.56,979.59,-145],['Box',7959.63,979.24,-145]
];
const sheep=[
 ['Swing',4337.62,1390.61,105],['Swing',4346.41,1392.49,105],
 ['PassVault',4633,1585.1,22],['PassVault',4641.67,1587.88,5],
 ['PassVault',4695.63,1645.28,-82],['PassVault',4693.75,1660.94,-88],
 ['PassVault',4856.78,1591.1,70],['PassVault',4861.8,1602.73,78],
 ['Sheep',4725.33,1636.29,161],['Planks',4722.28,1635.25,184]
];
// Picnic furnishings are movable. Use the site extents, not centimetre
// claims for the position of a table. Orient the number toward the loop.
const camps=[
 [4717.6,1632.57,151,4699.4,1697.5,-11],
 [4762.84,1651.34,204,4774.1,1671.48,26],
 [4817.1,1657.45,118,4850.13,1675.3,-38],
 [4805.2,1573.17,-12,4797.47,1563.45,52],
 [4758.73,1602.4,-19,4764.6,1592.98,17],
 [4595.56,1569.42,46,4600.37,1558.84,24]
];
const sheepTrees=[
 [1,4305,1372.86,1.728,-1.1],[3,4325.18,1383.79,1.43,1.87],[2,4321.62,1382.01,.931,2.8],
 [3,4351.54,1406.97,1.309,3.8],[0,4327.9,1343.33,1.47,1.1],
 [1,4643.43,1675.11,1.525,3.88],[3,4643.8,1593.91,1.47,.41],[0,4638.08,1586.97,1.442,1.93],
 [2,4744.26,1642.34,1.39,1.164],[1,4772.66,1646.97,1.287,3.12],[3,4763.9,1635.56,1.336,1.847],
 [0,4741.67,1645.9,1.268,2.31],[1,4705.61,1648.44,1.139,4.601],[2,4741.95,1677.48,1.265,1.73],
 [4,4780.62,1585.96,1.18,-1.63],[0,4635.15,1603.8,1.177,3.07],[3,4689.78,1617.34,1.112,.663],
 [1,4820.74,1673.55,1.154,2.19],[3,4648.98,1591.7,1.09,4.93],[2,4681.8,1613.04,1.031,1.464],
 [1,4813.04,1681.67,1.087,.18],[3,4732.25,1597.75,1.054,.85],[0,4807.21,1582.75,1.106,1.07]
];
const queenTrees=[[2,7991.45,896.1,1.29,.27],[1,8020,900.1,1.256,1.612],[3,7995,861.8,1.077,3.4],
 [0,8003.41,863.16,1.15,1.577],[2,7999,861.39,.92,4.2]];

function desertCamp(cx,cz,put,colliders,stain,base,isTour){
 const near=(x,z)=>Math.max(Math.abs(x-cx),Math.abs(z-cz))<455;
 const use=q=>tools(q,cx,cz,put,colliders,stain,base);
 for(const [name,x,z,deg] of isTour?southFork:sheep){
  if(!near(x,z))continue;
  const {place,limit,peg}=use(plot(x,z,deg));
  const h=place('station'+name,0,0);
  switch(name){
   case 'PassVault':
    limit(0,.893,2.85,2.97,h+2.53);
    limit(0,-1.944,1.739,.153,h+1.934);
    break;
   case 'Swing':limit(1.96,0,4.03,.158,h+1.06);break;
   case 'Box':peg(0,0,.165,h+1.093);break;
   case 'Sheep':peg(0,0,.697,h+2.48);break;
   case 'Guide':limit(0,0,1.073,.12,h+2.08);break;
   case 'Planks':limit(0,0,1.95,.175,h+1.866);break;
  }
 }
 for(const [id,x,z,h,turn] of isTour?queenTrees:sheepTrees){
  if(!near(x,z))continue;
  put('joshua'+id,x,base(x,z)-.074*h,z,h,h,h,turn,1,.184*h,4.15*h);
  stain(x,z,2.233*h,.59,0);
 }
 const {plant,stone}=use(plot(0,0,0));
 if(isTour){
  use(plot(7960.56,979.59,0)).place('stationGuideKerb',0,0);
  for(const [plantId,x,z,k] of [['broom',7962.1,984.45,2.338],['sage',7959.85,987.54,1.69],
   ['straw',7960.37,983.84,1.06],['claw',7961.07,988.22,1.06],['broom',7957.14,981.76,1.18],
   ['sage',7950.47,963.87,1.11],['sage',7957.62,945.75,1.485],['yucca',7956.73,946.91,.95],
   ['claw',7958.91,957.52,1.171],['sage',7952.16,962.39,1.13],['straw',7957,947.91,1.17]]){
   plant(plantId,x,-z,k,x*.349);
  }
  return;
 }
 for(let i=0;i<camps.length;i++){
  const [a,b,face,x,z,deg]=camps[i];
  if(!near(a,b))continue;
  const sign=use(plot(a,b,face));
  const h=sign.place('stationGroup'+(i+1),0,0);
  sign.peg(0,0,.081,h+1.26);
  const {place,limit,peg}=use(plot(x,z,deg));
  for(const [u,v,turn] of [[.87,.63,.18],[-3.13,1.31,-.14],[2.47,-3.64,1.23]]){
   const y=place('stationTable',u,v,0,turn);
   limit(u,v,2.31,1.44,y+.772,turn);
  }
  const g=place('stationGrill',-1.65,-2.413,0,.72);
  peg(-1.65,-2.413,.38,g+.927);
  const [du,dv]=[[.07,4.29],[4.398,.7],[.62,3.94],[4.02,2.75],[.69,3.83],[3.98,.788]][i];
  const hRing=place('pitchRing',du,dv);
  peg(du,dv,.43,hRing+.281);
  stain(...plot(x,z,deg).at(du,dv),1.42,.85,0);
 }
 for(const [x,z,w,k] of [[4715.19,1631.19,1.41,8],[4718.92,1632.41,1.18,9],
   [4713.96,1634.61,.817,4],[4727.09,1633.96,.646,1],[4727.95,1634.37,.38,11],
   [4716.84,1631.23,.57,5],[4714.22,1636.32,.493,3],[4724.99,1632.33,.438,8],
   [4728.69,1637.81,1.549,6],[4730.31,1638.54,.937,4],[4634.91,1589.3,.846,8],
   [4632.87,1589.64,.812,7],[4630.41,1588.26,.96,1],[4637.67,1589.27,.886,5],
   [4632.36,1589.5,.453,4],[4644.16,1589.81,.73,8],[4747,1606.34,.63,6],
   [4590.82,1556.86,1.26,5],[4591.74,1555.68,.57,1],[4595.86,1553.31,.941,4],
   [4597.35,1553.53,.662,9],[4601.23,1553.61,1.456,11],[4602.52,1554.1,.723,6],
   [4604.68,1556.31,1.515,4],[4603.68,1556.42,.737,7],[4607,1559.37,1.039,11],
   [4604.76,1563.33,.712,7],[4609.71,1565.13,1.269,1],[4609.27,1567.03,.782,5],
   [4616.22,1562.33,1.725,9],[4617.23,1564.16,.816,6],[4612.76,1568.39,.944,11],
   [4765.78,1584.17,1.718,9],[4766.66,1584.39,.962,6],[4769.2,1583.89,1.331,5],
   [4768.43,1584.36,.662,1],[4761.98,1583.44,1.499,5],[4761.12,1584.8,1.21,8],
   [4760.14,1584.69,.684,4],[4755.3,1583.6,1.16,1],[4773.47,1583.28,1.88,6],
   [4773.02,1584.81,1.118,9],[4775.16,1585.03,.692,2],[4773.73,1586.29,.814,6],
   [4795.46,1558.01,1.433,1],[4793.68,1559.62,1.129,4],[4793.84,1561.5,.734,5],
   [4803.57,1558.64,1.17,8],[4787.66,1574.05,.958,4],[4789.25,1572.97,.683,1],
   [4593,1567.85,.871,11],[4591.72,1566.29,.715,7],[4759.24,1600.14,.779,6]]){
  stone(x,-z,w,w*(k===9?.894:.57),w*.713,k*.43,k,.053);
 }
 for(const [name,x,z,k] of [['broom',4720.21,1636.1,1.53],['sage',4724.12,1637.65,.971],
  ['yucca',4729.63,1638.55,.832],['straw',4722.53,1634.99,.783],['claw',4723.43,1635,.891],
  ['sage',4719.92,1637.1,1.14],['straw',4717.16,1634.85,.65],['bloom',4714.6,1636.66,.83],
  ['sage',4719.91,1619.68,1.63],['broom',4721.21,1619.62,1.658],['sage',4726.35,1620.11,1.51],
  ['sage',4719.65,1618.92,1.592],['claw',4723.77,1618.33,1.114],['sage',4727.81,1620.37,1.32],
  ['broom',4636.92,1589.94,1.631],['yucca',4635.92,1589.54,1.311],['sage',4629.95,1586,1.47],
  ['straw',4634.32,1589.34,.92],['sage',4646.49,1589.41,1.42],['claw',4638.37,1585.26,.94],
  ['sage',4350.33,1392.88,1.486],['yucca',4349.81,1391.65,.836],['straw',4336.27,1394.52,.912],
  ['sage',4593.48,1554.89,1.57],['claw',4596.85,1553.79,1.23],['sage',4601.53,1554.25,1.58],
  ['juniper',4604.71,1554,1.49],['yucca',4605.44,1556.54,1.16],['straw',4606.11,1556.56,.82],
  ['sage',4608.54,1560.95,1.71],['juniper',4611.7,1566.96,1.346],['claw',4609.41,1564.86,1.3],
  ['broom',4594.76,1566.71,1.317],['yucca',4592.92,1563.81,1.07],['straw',4592.33,1563.56,.79],
  ['broom',4590.85,1558.13,1.52],['sage',4592.37,1556.54,1.114],['claw',4617.11,1564.62,.93],
  ['juniper',4755.94,1584.62,1.27],['sage',4757.47,1584.8,1.31],['sage',4761.47,1585.42,1.678],
  ['claw',4763.7,1583.92,1.12],['sage',4763.15,1584.44,1.697],['yucca',4764.52,1585.05,1.016],
  ['straw',4765.92,1585.81,.773],['broom',4768.62,1585.16,1.181],['sage',4771.56,1585,1.742],
  ['juniper',4774.55,1584.33,1.677],['sage',4774.33,1586,1.447],['claw',4773.51,1585.91,1.107],
  ['yucca',4777.29,1583.45,1.17],['broom',4779.33,1585.31,1.617],['sage',4786.35,1573.78,1.49],
  ['sage',4790.67,1571.1,1.481],['juniper',4793.06,1559.73,1.248],['yucca',4794.16,1559.81,.91],
  ['sage',4801.82,1557.67,1.41],['claw',4806.47,1558.7,1.121],['broom',4807.76,1558.41,1.481],
  ['broom',4336.18,1397.33,1.112],['straw',4346.91,1393.55,.921]]){
  plant(name,x,-z,k,x*.986);
 }
}

export function landmarks(cx,cz,put,colliders,stain,base){
 if(Math.abs(cx-4602)<713&&Math.abs(cz-1532)<630)desertCamp(cx,cz,put,colliders,stain,base,false);
 if(Math.abs(cx-7980)<459&&Math.abs(cz-936)<507)desertCamp(cx,cz,put,colliders,stain,base,true);
 if(Math.abs(cx-785)<224&&Math.abs(cz+144)<218)camp(cx,cz,put,colliders,stain,base);
 if(Math.abs(cx-ranch.x)<492&&Math.abs(cz-ranch.z)<492)
  adobe(ranch,tools(ranch,cx,cz,put,colliders,stain,base),stain);
}
