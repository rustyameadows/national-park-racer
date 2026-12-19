// Surveyed horizontal lines stay fixed. Model the finished road and trail
// grades separately. At this ridge the public elevation surface interpolates
// across the switchbacks. Sampling that slope directly gives a corrugated
// running surface and even reverses the climb on the narrow summit neck.
//
// Chainage in metres. Heights use the same vertical datum as the survey.
// The first 823 m of the path climb about 3 m net. The upper trail has
// extended 15–20% pitches, with space to slow before each reversal.
const road=[
 [0,1596.9],[86,1595.5],[170,1594.6],[242,1595],[341,1600.9],
 [439,1602.34],[515,1602.6],[612,1601.2],[708,1598.3],
 [870,1576.2],[969,1561.2],[1069,1549.45],[1171,1547.33],
 [1330,1544.98],[1415,1542.2],[1496,1531.1],[1583,1524.79],
 [1647,1525.2],[1741,1536.42],[1790,1536.34],[1876,1526.03],
 [1920,1525.37],[2035,1532.4],[2126,1530.58],[2216,1530.73],
 [2312,1532.18],[2410,1540.58],[2499,1545.12],[2598,1546.44],
 [2661,1548.68],[2706,1549.17],[2776,1551.31],[2801,1551.43]
];
const path=[
 [0,1551.43],[84,1552.51],[159,1555.46],[221,1556.08],[281,1557.02],
 [348,1557.17],[415,1556.13],[467,1557.64],[512,1557.68],[565,1556.25],
 [621,1556.94],[713,1556.96],[785,1553.98],[823,1554.47],
 [877,1562.5],[971,1580.5],[1076,1600.34],[1142,1612.46],
 [1202,1615.84],[1289,1618.64],[1392,1634.34],[1450,1634.75],
 [1506,1633.76],[1592,1635.23],[1650,1636.73],[1740,1652.61],
 [1797,1661.18],[1856,1666.17],[1931,1679.87],[2000,1693.43],[2013,1694.92],
 [2052,1702.41],[2113,1708.22],[2185,1711.81],[2269,1716.35],
 [2348,1728.92],[2428,1742.53],[2490,1743.94],[2536,1743.25],
 [2590,1746.39],[2640,1748.07]
];
const key=(x,z)=>Math.round(z*10)*1048576+Math.round(x*10);
function curve(points,s){
 if(s<=points[0][0])return points[0][1];
 for(let i=1;i<points.length;i++)if(s<=points[i][0]){
  const a=points[i-1],b=points[i];
  return a[1]+(b[1]-a[1])*(s-a[0])/(b[0]-a[0]);
 }
 return points.at(-1)[1];
}
function profile(points,s){
 return .375*curve(points,s)+.25*(curve(points,s-4)+curve(points,s+4))+
  .0625*(curve(points,s-8)+curve(points,s+8));
}
export function profileRidge(park){
 // Run once when the worker unpacks the map. Associate a grade with
 // individual edges so it cannot affect a crossing or parallel trail.
 const indexed=new Map();
 park.ridgeCuts=[];
 for(const row of park.bins.values())for(const e of row){
  if(e.x<29900||e.x>33110||e.z< -13860||e.z> -11466)continue;
  indexed.set(key(e.x,e.z)+' '+key(e.x+e.dx,e.z+e.dz),e);
 }
 function annotate(start,points,table){
  let station=0;
  for(const [endX,endZ,kind,reverse] of points){
   const from=key(...start),to=key(endX,endZ);
   const line=park.roads.find(l=>{
    if(!l.kind||kind&&l.kind!==kind)return false;
    const first=key(l.xy[0],l.xy[1]),last=key(l.xy.at(-2),l.xy.at(-1));
    return reverse?first===to&&last===from:first===from&&last===to;
   });
   if(!line)throw Error('Missing ridge alignment near '+start.join(', '));
   const a=line.xy,back=key(a[0],a[1])!==from;
   for(let j=2;j<a.length;j+=2){
    const i=back?a.length-j:j;
    const e=indexed.get(key(a[i-2],a[i-1])+' '+key(a[i],a[i+1]));
    if(!e)throw Error('Missing ridge alignment edge');
    const n=Math.hypot(e.dx,e.dz);
    e.deck=[profile(table,station),profile(table,station+n)];
    if(back)e.deck.reverse();
    park.ridgeCuts.push(e);
    station+=n;
   }
   start=[endX,endZ];
  }
  return station;
 }
 const entry=park.roads.find(line=>line.kind===6&&Math.abs(line.xy.at(-2)-32855.4)<.05);
 let chain=0;
 for(let i=entry.xy.length-12;i<entry.xy.length-2;i+=2){
  const e=indexed.get(key(entry.xy[i],entry.xy[i+1])+' '+key(entry.xy[i+2],entry.xy[i+3]));
  const n=Math.hypot(e.dx,e.dz);
  e.deck=[profile(road,chain),profile(road,chain+n)];
  park.ridgeCuts.push(e);
  chain+=n;
 }
 annotate([32855.4,-11526.5],[
  [32425.5,-11520.2],[31484.5,-11835.7],[31401.1,-11805.5],
  [31307.9,-11844.4],[31292.4,-11883.4,6,true],[31114.5,-12242.4]
 ],road.map(([s,h])=>[s-248.8,h]));
 // Match the returns of the two short loops to the common approaches.
 annotate([31307.9,-11844.4],[[31292.4,-11883.4]],[[0,1530.767],[35,1530.75],[80,1531.06]]);
 annotate([31401.1,-11805.5],[[31484.5,-11835.7]],[[0,1531.18],[42,1530.92],[93,1531.68]]);
 annotate([31114.5,-12242.4],[[31114.5,-12242.4]],[
  [0,1548.65],[47,1550.14],[86,1551.46],[128,1551.45],[147,1550.67],[188,1548.65]
 ]);
 annotate([31115.7,-12303.3],[
  [30755.2,-12826.7],[30164.9,-13744.7],[30354.5,-13783.4],
  [30373,-13800.9],[30287.7,-13839.4]
 ],path);
}

// Feather a cut or embankment into the adjacent surveyed shoulder. Use
// local differences, leaving the underlying relief in the rock and meadow.
// Runs once per resident survey, outside the per-frame draw loop.
export function slopeApron(park,grid){
 if(grid.finished)return;
 const {x,z,width:w,height:h,q}=grid;
 const a=Math.ceil(w/3)+1,b=Math.ceil(h/3)+1,n=a*b;
 const shift=new Float32Array(n),weights=new Float32Array(n);
 for(const e of park.ridgeCuts){
  const steps=Math.ceil(Math.hypot(e.dx,e.dz)/3.5);
  const dist=Math.hypot(e.dx,e.dz)/steps;
  for(let j=0;j<steps;j++){
   const t=(j+.5)/steps,px=e.x-x+t*e.dx,pz=e.z-z+t*e.dz;
   if(px<0||pz<0||px>=w-1||pz>=h-1)continue;
   const i=Math.floor(pz)*w+Math.floor(px),gx=px%1,gz=pz%1;
   const old=(1-gz)*(q[i]*(1-gx)+q[i+1]*gx)+gz*(q[i+w]*(1-gx)+q[i+w+1]*gx);
   const offset=e.deck[0]*(1-t)+e.deck[1]*t-old;
   const u=px/3,v=pz/3,reach=18;
   for(let iy=Math.max(0,Math.floor(v)-reach);iy<=Math.min(b-1,Math.ceil(v)+reach);iy++){
    const d=(iy-v)**2;
    for(let ix=Math.max(0,Math.floor(u)-reach);ix<=Math.min(a-1,Math.ceil(u)+reach);ix++){
     const dsq=(ix-u)**2+d;
     if(dsq>=reach*reach)continue;
     const weight=dist*(1-dsq/(reach*reach))**3/(.756+dsq)**1.63;
     const k=iy*a+ix;
     weights[k]+=weight;shift[k]+=weight*offset;
    }
   }
  }
 }
 for(let i=0;i<n;i++)shift[i]/=weights[i]+.003;
 for(let j=0;j<h;j++)for(let i=0;i<w;i++){
  const idx=(j/3|0)*a+(i/3|0),u=(i%3)/3,v=(j%3)/3;
  q[j*w+i]+=(1-v)*(shift[idx]*(1-u)+shift[idx+1]*u)+v*(shift[idx+a]*(1-u)+shift[idx+a+1]*u);
 }
 grid.finished=true;
}
