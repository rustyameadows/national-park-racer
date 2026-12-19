// The shuttle road, its turn through the arrival plaza, then the north
// branch of the Big Trees Loop. The service road through the grove is
// a different line. Follow the footpath via the Bachelor and Three Graces.
import {follow} from './waypoints.js';
export function redwoodRoute(park,{mode,x,z},profile=false){
 const p=[{x,z}];
 const path=(x,z)=>follow(park,p,1,x,z);
 if(mode==='grove'){
  follow(park,p,5,-2573.1,27016.2);
  if(!profile){
   for(const [x,z]of [[-2550.3,27016.6],[-2529.4,27015.4],[-2518.1,27013.2],
    [-2505.8,27013],[-2496,27010.3],[-2488,27006.8],[-2482.9,27000.6]])p.push({x,z});
  }
 }else if(mode==='giant'){
  for(const [u,v]of [[-2376.8,26903.1],[-2322.1,26870],[-2302.2,26878.3],[-2289.8,26898.1],
   [-2205.6,26836.9],[-1907.8,26763.7],[-1780.2,26735],[-1770.6,26740],[-1737.2,26763.3],
   [-1726.2,26774.2],[-1724,26778],[-1638.9,26869],[-1584.2,26802.3]])path(u,v);
 }else{
  path(-1582.3,26791);
  path(-1530.1,26736.2);
  path(-1522.2,26695.6);
 }
 return p;
}
const groveLevels=[
 1595.94,1596.97,1598.02,1599.2,1600.49,1601.64,1603.1,1604.17,1605.06,1606.03,1606.77,1607.62,
 1608.46,1609.27,1610.05,1610.92,1612.52,1613.62,1614.44,1615.16,1616.08,1617.97,1619.54,1620.12,
 1620.87,1622.03,1623.82,1624.95,1625.76,1626.38,1627.16,1628.4,1629.47,1630.41,1631.53,1632.64,
 1633.69,1634.87,1636.32,1637.69,1638.85,1639.7,1640.38,1641.28,1642.12,1642.9,1644.02,1646.5,
 1647.45,1648.28,1649.36,1650.35,1651.56,1652.6,1653.4,1654.11,1654.89,1655.93,1656.9,1657.73,
 1658.56,1659.49,1660.2,1660.84,1661.47,1663.03,1665.21,1667.21,1668.45,1669.41,1670.3,1671.33,
 1672.6,1673.77,1674.6,1675.59,1676.7,1677.71,1678.79,1681.89,1688.57,1692.74,1693.72,1694.43,
 1695.14,1695.81,1696.32,1696.63,1696.85,1698.45,1699.87,1700.19,1700.54,1700.89,1701.21,1701.54,
 1701.84,1702.06,1702.21,1702.37,1702.42,1702.52,1702.81,1703.01,1703.11,1703.21,1703.34,1703.46,
 1703.7,1704.21,1704.48,1704.67,1704.92,1705.32,1705.72,1706.07,1706.46,1707.37,1707.85,1708.35,
 1708.99,1709.34,1709.31,1709.17,1708.98,1708.71,1708.15,1707.42,1706.71,1706.15,1703.98,1703.73,
 1703.68,1703.67,1703.67,1703.72,1703.82,1704.96,1705.76,1706.86
];
const giantLevels=[
 1713.63,1713.64,1713.82,1714.86,1715.51,1715.79,1716.22,1716.56,1716.73,1717.62,1717.64,1717.22,
 1716.87,1716.73,1716.72,1717.2,1717.16,1717.03,1717.52,1717.79,1717.86,1717.83,1717.84,1718.33,
 1718.6,1718.91,1719.48,1719.97,1720.84,1721.61,1722.69,1723.48,1723.79,1726.35,1727.49,1727.63,
 1727.94,1728.26,1730.05,1732.42,1734.06,1736.32,1736.84,1737.26,1738.12,1738.61,1739.1,1739.47,
 1739.95,1741.02,1741.75,1742.32,1742.97,1744.41,1746.58,1750.37,1755.94,1757.29,1757.77,1758.2,
 1759.68,1760.25,1760.71,1762.41,1763.0,1764.14,1764.48,1766.94,1767.98,1769.57,1770.55,1770.65,
 1771.11,1771.33,1771.55,1772.07,1772.54,1772.99,1773.57,1774.22,1774.71,1775.62,1775.89,1776.44,
 1777.24,1777.86,1779.84,1780.46,1781.01,1782.29,1783.62,1784.52,1785.58,1787.3,1787.92,1788.43,
 1788.69,1789.27,1794.02,1794.58,1795.34,1795.76,1796.81,1798.61,1798.8,1799.06,1799.16
];
const tunnelTreeLevels=[
 1799.16,1799.13,1799.14,1799.17,1798.78,1798.6,1798.53,1798.63,1798.77,1799.35,1799.39,1799.38,
 1799.32,1799.32,1799.94,1800.37,1800.87,1802.3
];

// Longitudinal samples in metres follow the road surface, with a much
// shorter smoothing window on the footpath. Keep the original plan of
// the NPS lines for collision and the in-game guide.
export function groveGrades(park){
 park.ridgeCuts=[];
 // The preceding, unprofiled bend must meet the first measured sample
 // exactly, even if only the parent terrain tile has arrived.
 for(const e of park.nearby(-3751.2,26360.4,2)){
  if(e.kind===5&&Math.hypot(e.x+e.dx+3751.2,e.z+e.dz-26360.4)<.12)e.joinAltitude=groveLevels[0];
 }
 const at=(p,x,z)=>Math.hypot(p.x-x,p.z-z)<.16;
 for(const [mode,x,z,samples]of [['grove',-3751.2,26360.4,groveLevels],
  ['giant',-2482.9,27000.6,giantLevels],['tunnelTree',-1584.2,26802.3,tunnelTreeLevels]]){
  const line=redwoodRoute(park,{mode,x,z},true);
  if(line.length!==samples.length)throw Error('Mariposa Grove profile length changed');
  for(let i=1;i<line.length;i++){
   const a=line[i-1],b=line[i];
   let match=false;
   for(const e of park.nearby(a.x,a.z,2)){
    if(e.kind!==(mode==='grove'?5:1))continue;
    const back=at(b,e.x,e.z);
    if(!at(back?b:a,e.x,e.z)||!at(back?a:b,e.x+e.dx,e.z+e.dz))continue;
    e.deck=back?[samples[i],samples[i-1]]:[samples[i-1],samples[i]];
    if(e.kind===1)e.forest=true;
    if(a.x> -2790)park.ridgeCuts.push(e);
    match=true;break;
   }
   if(!match)throw Error('Missing grove profile control at '+a.x+', '+a.z);
  }
 }
}
// The federal road and trail layers both include the same shuttle road.
// Keep one painted line and the continuation to the arrival platform.
export function arrivals(meta,roads){
 const name=meta.names.indexOf('Mariposa Grove Road');
 // Through the arch the trail center and the west side of the
 // mapped line differ by just over a metre. The lower trunk is centred
 // at -1528.90,26720.10 in the 2019 laser survey. Align the tread with
 // the carriage passage while retaining both end junctions.
 for(const e of roads){
  if(e.kind!==1||e.west> -1528||e.east< -1528||e.north>26719||e.south<26721)continue;
  for(let j=2;j<e.xy.length-2;j+=2){
   if(Math.hypot(e.xy[j]+1526.7,e.xy[j+1]-26722.7)<.16)e.xy[j]=-1528.94;
   else if(Math.hypot(e.xy[j]+1527.7,e.xy[j+1]-26716.3)<.16)e.xy[j]=-1527.66;
  }
 }
 const i=roads.findIndex(e=>e.name===name&&e.kind===1&&e.west< -4080);
 if(i>=0)roads.splice(i,1);
 const lane=roads.find(e=>e.name===name&&e.kind===1&&e.west< -2571&&e.west> -2573&&e.east> -2506);
 if(lane){
  lane.xy[0]=-2573.1;lane.xy[1]=27016.2;lane.west=-2573.1;lane.kind=5;
 }
 roads.push({name,kind:1,west:-2505.8,east:-2482.9,north:27000.6,south:27013,
  xy:new Float64Array([-2505.8,27013,-2496,27010.3,-2488,27006.8,-2482.9,27000.6])});
}

// Trunk centres read in cross-section above the understory. A few
// flares have been pulled in to clear a kart on the two tightest bends.
const oldGrowth=[
 [-2449.59,26934.94,1.03],[-2409.1,26926.9,.98],[-2423.1,26980.6,.72],
 [-2406.7,26977.4,.74],[-2365.1,26984.4,.68],[-2348.2,26991.3,.72],
 [-2315.2,26862.6,.88],[-2295.2,26880.7,.734],[-2274.1,26838.1,.79],
 [-2226.2,26835.3,.75],[-2188.1,26804.9,.72],[-2178.7,26756,1.01],
 [-2160,26742,1.12],[-2150.3,26754.9,1.11],[-2132.7,26821,.861],
 [-2119.4,26739.7,.86],[-2084.3,26739.5,.82],[-2054.2,26749.4,.81],
 [-1973.7,26747.5,.86],[-1932.81,26759.37,.78],[-1928.43,26727.17,.89],
 [-1914.55,26739.17,.94],[-1909.16,26731.42,.91],[-1907.56,26739.76,.83],
 [-1909.37,26752,.91],[-1624.9,26748.5,.87]
];
// Mature sugar pine, ponderosa and fir around both landmark trees.
// The outlines of the tallest western crowns overlap the viewing rail.
const understory=[
 [-1589.5,26805.8,2.26,5],[-1594.42,26790.7,1.57,2],[-1589.1,26781.3,1.48,4],
 [-1573.7,26787.1,1.81,2],[-1555.5,26794.6,1.42,0],[-1545,26778,1.92,1],
 [-1582.9,26833.1,1.96,0],[-1574.4,26834.9,1.77,5],[-1565,26828.5,1.63,1],
 [-1552.5,26820.2,2.19,2],[-1557.1,26811.5,1.54,1],[-1545.7,26826.1,1.68,2],
 [-1613.8,26788.1,2.35,2],[-1633,26805.6,2.18,5],[-1644.6,26799.8,2.61,1],
 [-1635.6,26753.1,2.18,5],[-1646.4,26788.2,2.05,2],[-1668.5,26853.4,2.28,2],
 [-1676.1,26763.1,1.96,0],[-1594.1,26724,1.83,2],[-1553.9,26758.4,1.43,5],
 [-1519.9,26755.7,2.23,2],[-1515.3,26762.9,2.17,0],[-1520.3,26770.5,2.1,5],
 [-1545.36,26718.25,1.64,2],[-1541.12,26710.3,1.82,0],[-1533.3,26705,.87,3],
 [-1540.5,26729.7,1.74,2],[-1543.38,26733.14,1.67,4],[-1535.3,26738.5,1.33,5],
 [-1519.9,26727.8,1.31,2],[-1515.1,26712.1,2.22,0],[-1510.4,26720.6,1.48,3],
 [-1531.7,26693.23,1.89,2],[-1539.2,26690.43,.97,5],[-1523,26666.9,2.17,2],
 [-2513,26964.2,1.83,2],[-2490.11,26960.3,1.52,1],[-2478.1,26950.57,1.91,2],
 [-2480.1,26972.2,1.79,0],[-2469.2,26976.3,1.684,2],[-2461.73,26972.89,1.23,5],
 [-2453.13,26978.77,2.04,2],[-2450.2,26992.5,1.52,0],[-2440.1,26998.4,1.91,1],
 [-2455.73,26939.7,1.27,1],[-2466.21,26954.7,1.78,5],[-2426,26936.1,1.52,2],
 [-2412.24,26937.2,1.38,2],[-2397,26918.2,1.46,1],[-2383.3,26937.8,1.68,0]
];
const grizzly=[-1568,26804.5],california=[-1528.9,26720.1];
// Keep the known openings and the path beneath them free of scatter.
// The low bushes behind the footrails are still allowed in the vista.
export function sequoiaClear(x,z,r){
 if(x< -2615||x> -1490||z<26660||z>27060)return false;
 const a=Math.hypot(x-grizzly[0],z-grizzly[1]);
 if(r>.74){
  for(const q of oldGrowth)if((x-q[0])**2+(z-q[1])**2<(2.97*q[2]+r)**2)return true;
  for(const q of understory)if((x-q[0])**2+(z-q[1])**2<(q[2]+r)**2)return true;
 }
 if(a<5.61+r||r>.46&&a<12.1&&x< -1567)return true;
 if(Math.hypot(x-california[0],z-california[1])<4.33+r)return true;
 if(x> -1540&&x< -1519&&z>26703&&z<26737&&r>.32){
  if(Math.abs(x+1528.44+(z-26720.1)*.202)<3.76+r)return true;
 }
 if(x> -1589&&x< -1565&&z>26789&&z<26819&&r>.27)return true;
 if(x> -2529&&x< -2467&&z>26996&&z<27021)return true;
 return false;
}
export function atGrove(cx,cz,put,colliders,stain,base,clear){
 if(cx< -3250||cx> -852||cz<25920||cz>27810)return;
 function shade(x,z,r){
  stain(x,z,r*1.19,.841,0);
  stain(x,z,r*1.85,.649,2);
  stain(x+r*1.97,z-r*1.07,r*2.07,.691,1);
 }
 function stem(key,x,z,angle,s,hue,radius){
  if(Math.max(Math.abs(cx-x),Math.abs(cz-z))>716)return;
  const h=base(x,z)-.09;
  put('sequoia'+key,x,h,z,s,s,s,angle,hue);
  if(key!=='Tunnel'){
   colliders.push(x,z,radius,h+s*5.71,0);
   shade(x,z,radius);
   return;
  }
  // Independent columns along each cheek, closer at mid-height. The
  // same gap exists in both the streamed mesh and the small silhouette.
  const c=Math.cos(angle),a=Math.sin(angle);
  function wall(t,u,r){
   colliders.push(x+u*c-t*a,z+t*c+u*a,r,h+3.63,0);
   stain(x+u*c-t*a,z+t*c+u*a,r+.41,.731,0);
  }
  for(let j=-5;j<=5;j++){
   const t=j*.589,rr=Math.sqrt(3.61*3.61-t*t);
   for(const side of [-1,1]){
    const inner=.46+side*1.251;
    const width=rr-side*inner;
    if(width>.27)wall(t,inner+side*width*.5,width*.5);
   }
  }
  stain(x,z,4.71,.833,2);
  stain(x,z,2.5,.781,0);
 }
 stem('Giant',...grizzly,0,1,1,4.38);
 stem('Tunnel',...california,.198,1,1,3.57);
 let j=0;
 for(const [x,z,s]of oldGrowth){
  const theta=(++j)*2.399;
  stem('Grace',x,z,theta,s,.88+.093*Math.cos(theta),2.96*s);
 }
 for(const [x,z,s,k]of understory){
  if(Math.hypot(x-cx,z-cz)>657)continue;
  const theta=(++j)*2.397;
  put('pine'+k,x,base(x,z)-.144*s,z,s,s*1.07,s,theta,.85+.084*Math.sin(theta),.467*s,19*s,.84);
  shade(x,z,2.18*s);
 }
 // Railings are cut to the grade of each pair of posts. Keep the rail
 // and the collision centre on their actual inclined spans.
 function rail(points){
  if(Math.max(Math.abs(cx-points[0][0]),Math.abs(cz-points[0][1]))>212)return;
  let prev=null;
  function post(x,z){
   const y=base(x,z);
   put('grovePost',x,y,z,1,1,1,0,.89+Math.cos(x*.317)*.088);
   stain(x,z,.42,.71,0);
   if(prev){
    const [u,v,h]=prev;
    const d=Math.hypot(x-u,z-v);
    const angle=Math.atan2(z-v,x-u),slope=Math.atan2(y-h,d);
    put('groveRail',.5*(x+u),.5*(h+y),.5*(v+z),Math.hypot(y-h,d),1,1,angle,1,0,0,slope);
    for(let n=0;n<8;n++){
     const q=n/8,a=x+(u-x)*q,b=z+(v-z)*q;
     colliders.push(a,b,.144,y+(h-y)*q+.91,0);
     if(n%2===0)stain(a,b,.42,.22,0);
    }
   }
   prev=[x,z,y];
  }
  post(...points[0]);
  for(let i=1;i<points.length;i++){
   const [u,v]=points[i-1],[x,z]=points[i];
   const n=Math.max(1,Math.round(Math.hypot(x-u,z-v)/2.54));
   for(let k=1;k<=n;k++)post(u+(x-u)*k/n,v+(z-v)*k/n);
  }
 }
 rail([[-1582.47,26819.39],[-1583.52,26810.4],[-1582.2,26802.3],[-1582,26794.4],[-1580.85,26792.69],[-1570.8,26790.06]]);
 rail([[-1530.76,26715.26],[-1530.3,26712.5],[-1529.69,26709.45],[-1529.03,26706.83]]);
 rail([[-2477.39,26999.02],[-2474.52,26997.31],[-2462.7,26991.51],[-2450.85,26974.95]]);
 rail([[-2477.7,26990.5],[-2466.36,26987.17],[-2461.22,26979.9]]);
 rail([[-1935.01,26765.75],[-1921.81,26764.7],[-1909.78,26761.88],[-1896.4,26754.84]]);
 for(const [key,x,z,angle]of [
  ['groveBoard',-2477.45,26999.96,-2.556],['grovePlaque',-1582.19,26806.4,-1.566],
  ['grovePlaque',-1581.03,26804.7,-1.294],['grovePlaque',-1915.1,26760.9,-3.05]
 ]){
  if(Math.hypot(x-cx,z-cz)>185)continue;
  const y=base(x,z);
  put(key,x,y,z,1,1,1,angle,1);
  const r=key==='groveBoard'?5:2;
  for(let n=-r;n<=r;n++){
   colliders.push(x+.319*n*Math.cos(angle),z+.319*n*Math.sin(angle),.19,y+1.3,0);
  }
  stain(x,z,r*.42,.584,0);
 }
}

// In the shared trail junction, proximity to the actual landmark is a
// better label than either the nearest segment or the first map entry.
export function groveName(x,z){
 if(Math.hypot(x+1528.9,z-26720.1)<25)return 'California Tunnel Tree';
 if(Math.hypot(x+1568,z-26804.5)<32)return 'Grizzly Giant';
 if(Math.hypot(x+2482.9,z-27000.6)<48)return 'Mariposa Grove';
 return '';
}
