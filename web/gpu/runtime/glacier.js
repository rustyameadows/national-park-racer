// Glacier Point. East and south offsets from 271680 E, 4180720 N (zone 11).
// Topography includes parapets and steps at the edge of the overlook.
// Grade the narrow walk, retaining the change in elevation behind it.
import {follow,runningGrade} from './waypoints.js';
import {smooth} from './land.js';

const edge=[
 [1497.83,1676.17],[1497.19,1670.55],[1497.51,1667.45],[1504.38,1666.41],
 [1508.33,1666.78],[1510.22,1668.27],[1515.31,1668.35],[1518.67,1670.08],
 [1519.12,1672.27],[1518.33,1674.86]
];
export function apron(x,z){
 return x>1497.24&&x<1518.88&&z>1666.8&&z<1672.85||
  x>1497.19&&x<1509&&z>1672&&z<1676.82;
}
const footway=runningGrade([
 [1555.3,1875,2195.93],[1562,1865,2197.016],[1567.1,1854,2198.3],[1572.7,1843.2,2199.63],
 [1577.47,1836.1,2199.53],[1577.6,1832.1,2199.6],[1575.4,1828.6,2200.07],[1572.48,1825.67,2200.578],
 [1569.21,1824.67,2201.084],[1564.3,1824.22,2201.832],[1561.1,1820.17,2202.61],
 [1557.6,1817.09,2203.24],[1554.2,1817.23,2203.06],[1548.1,1818.77,2202.53],[1542,1819.37,2202.42]
],1.44,3.584);
const apronGrade=runningGrade([
 [1433.15,2077.41,2203.701],[1433.25,2064.22,2202.28],[1434.1,2051.83,2201.454],[1436.6,2042.44,2200.022],
 [1442.37,2030.14,2198.31],[1444.83,2019.81,2196.801],[1445.34,2010,2196.06],[1445.5,2005.1,2195.85]
],2.45,5.15);
const hairpin=runningGrade([
 [1173.62,2731.94,2312.89],[1165.03,2721.5,2312.55],[1160.21,2714.86,2311.89],
 [1159.12,2707.18,2311.14],[1161.85,2700.04,2310.26],[1167.61,2695.16,2309.22],
 [1175.97,2692.96,2308.38],[1182.31,2694.4,2307.59],[1194.49,2700.23,2306.567]
],3.611,7.15);
export function pointGrade(x,z,h){
 if(x>1151&&x<1203&&z>2685&&z<2740)return hairpin(x,z,h);
 if(x>1427&&x<1452&&z>1999&&z<2084)return apronGrade(x,z,h);
 if(x>1538&&x<1582&&z>1813&&z<1879)h=footway(x,z,h);
 if(x>1486&&x<1527&&z>1660&&z<1688){
  const reach=Math.max(1497-x,x-1518.99,1666.46-z,z-(1675.3-.5*smooth(1505,1517,x)));
  const level=2201.756;
  return h+(level-h)*(1-smooth(.11,3.74,reach));
 }
 if(x>1556&&x<1578&&z>1818&&z<1844){
  const hut=Math.max(1562.26-x,x-1568.14,1828.89-z,z-1835.1);
  return h+(2203.492-h)*(1-smooth(0,3.48,hut));
 }
 return h;
}
export function pointClear(x,z,r){
 if(x<1460||z<1643||x>1610||z>2056)return false;
 if(Math.abs(x-1510)<22+r&&Math.abs(z-1672)<14+r)return true;
 if(Math.abs(x-1565)<10+r&&Math.abs(z-1832)<8+r)return true;
 return false;
}
export function atPoint(cx,cz,put,colliders,stain,base,datum){
 if(Math.abs(cx-1531)>472||Math.abs(cz-1763)>511)return;
 function guard(x,z,r,y){
  if(Math.abs(x-cx)<154&&Math.abs(z-cz)<154)colliders.push(x,z,r,y,0);
 }
 if(Math.hypot(cx-1510,cz-1671)<420){
  for(let i=1;i<edge.length;i++){
   const [a,b]=edge[i-1],[c,d]=edge[i];
   const angle=Math.atan2(d-b,c-a),span=Math.hypot(c-a,d-b),n=Math.ceil(span/2.24);
   for(let j=0;j<n;j++){
    const t=(j+.5)/n,x=a+(c-a)*t,z=b+(d-b)*t,y=2201.756-datum;
    put('pointRail'+((i*2+j)%3),x,y,z,span/(n*2),1,1,angle,1);
    for(let k=-1;k<2;k++){
     const sx=x+k*(c-a)/(3*n),sz=z+k*(d-b)/(3*n);
     guard(sx,sz,.412,y+1.195);
     stain(sx,sz,.766,.529,0);
    }
   }
  }
  const x=1506.83,z=1667.92;
  put('pointPlaque',x,base(x,z),z,1,1,1,1.102,1);
  guard(x,z,.58,base(x,z)+1.21);
  stain(x,z,.81,.42,0);
 }
 if(Math.hypot(cx-1565,cz-1833)>448)return;
 const level=2203.54-datum;
 put('pointHut',1565.25,level,1833,1,1,1,0,1);
 for(let i=-1;i<2;i++)for(let j=-1;j<2;j++)guard(1565.73+1.198*i,1833+j*1.18,.821,level+3.39);
 for(let j=-1;j<2;j++)guard(1565.73+1.097*j,1830.38,1.193-.289*Math.abs(j),level+.879);
 stain(1565.67,1832.81,4.7,.825,0);
 stain(1568.23,1832.34,4.3,.721,1);
 for(const [n,x,z,w,h,d,angle,y] of [
  [1,1557.42,1830.64,4.57,4.631,5.13,.76,2203.536],
  [7,1558.72,1833.96,2.71,3.63,2.48,-.51,2203.42],
  [2,1558.03,1826.2,3.62,3.21,4.8,.36,2203.495],
  [6,1559.265,1828.29,1.931,1.853,1.954,.89,2203.212],
  [4,1561.4,1836.59,2.317,2.13,1.806,.26,2202.93],
  [3,1567.93,1836.675,2.051,2.331,1.61,1.12,2201.57],
  [8,1568.277,1829.42,2.711,2.94,1.79,.331,2202.421],
  [0,1570.41,1832.7,3.711,3.62,4.74,.794,2201.115],
  [10,1571.69,1834.275,3.482,2.96,2.94,-.06,2200.286],
  [8,1570.35,1828.497,2.433,1.977,2.7,.774,2201.506],
  [6,1564.18,1836.599,2.92,2.559,1.99,.581,2201.542],
  [3,1569.43,1836.397,2.266,3.488,2.26,.389,2200.82]
 ]){
  put('rock'+n,x,y-datum,z,w,h,d,angle,.958,w*.357,h*.63);
  stain(x,z,w,.546,0);
 }
}

// The final few hundred metres of this virtual visit use the pedestrian
// paths. The only open connection is across the actual drop-off apron.
export function pointLine(park,stop){
 const line=[{x:stop.x,z:stop.z}];
 for(const [x,z] of [[1512.6,2852.5],[1431.6,2327.4],[1433.9,2053.5]])follow(park,line,5,x,z);
 for(const [x,z] of [[1433.8,2048.1],[1436.3,2042.8],[1440.6,2036.3],[1444.9,2021.2],[1445.5,2005.1]])line.push({x,z});
 for(const [x,z] of [[1498.9,1971.9],[1525.7,1969.4],[1545.2,1966],[1544.1,1928.1],
  [1547.1,1891.6],[1534.7,1818.3],[1514.5,1718.5],[1512.3,1670.4]])follow(park,line,1,x,z);
 // Bypass the short out-and-back viewing spur directly at the hut.
 const spur=line.findIndex(p=>Math.hypot(p.x-1561.4,p.z-1830.5)<.15);
 if(spur>0)line.splice(spur,1,{x:1562.05,z:1824.03});
 line.push({x:1513.48,z:1670.14});
 return line;
}
