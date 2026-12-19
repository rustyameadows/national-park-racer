// Northern Rialto Beach, looking south from below Hole-in-the-Wall.
// The seamless DEM is hydro-flattened across both stacks. Restore the
// low-tide strand from the beach returns and an orthophoto at lower water.
// All offsets are in metres from the same UTM reference as headlands.py.
const contour=[
 [-234,-86],[-214,-73],[-198,-57],[-183,-42],[-166,-26],
 [-151,-14],[-137,-5],[-121,5],[-106,12],[-88,19],[-73,23],
 [-54,26],[-41,26],[-31,22],[-24,16],[-18,-2],[-9,-18],
 [0,-29],[8,-31],[18,-29],[22,-25],[27,-15],[31,17],[34,52],
 [39,59],[47,68],[58,78],[73,87],[89,96],[110,102],[124,104],
 [144,118],[158,128],[172,138],[190,141],[213,148],[246,163],[285,191]
];
// Upper beach at the bleached log line. The gravel apron projects all
// the way out to the first stack. Each side uses its own east coordinate.
const crest=[
 [-234,-15],[-174,21],[-130,37],[-84,54],[-40,66],[-15,74],[0,80],
 [22,96],[40,114],[68,134],[110,155],[160,177],[208,202],[285,237]
];
export function berm(z){
 const d=z+9430;
 let b=1;
 while(b<crest.length-1&&crest[b][0]<d)b++;
 const l=crest[b-1],r=crest[b];
 return l[1]+(r[1]-l[1])*(d-l[0])/(r[0]-l[0])-53440;
}
// Meter DEM at the southern access. Follow the continuous waterline
// across the inlet spit instead of snapping sideways into the estuary.
const spit=[-52725,-52725,-52725,-52720,-52717,-52710,-52704,-52695,-52690,-52692,
 -52693,-52688,-52684,-52676,-52674,-52672,-52670,-52670];
export function strand(z,coarse){
 if(z> -7520&&z< -6976){
  const u=(z+7520)/32,j=Math.floor(u);
  const m=spit[j]+(spit[j+1]-spit[j])*(u-j);
  return coarse+(m-coarse)*Math.min(1,u/2,(17-u)/3);
 }
 const d=z+9430;
 if(d<=-234||d>=285)return coarse;
 let a=0,b=contour.length-1;
 while(b-a>1){
  const m=(a+b)>>1;
  if(contour[m][0]<d)a=m;else b=m;
 }
 const l=contour[a],r=contour[b];
 const fine=l[1]+(r[1]-l[1])*(d-l[0])/(r[0]-l[0])-53440;
 return coarse+(fine-coarse)*Math.min(1,(d+234)/45,(285-d)/80);
}
// Rounded support samples along the actual feet. The wide side of the
// contact contour is buried in the rocks. A kart can still pass between.
const bases=[
 [[-17,-2,6.32],[-10,-6,6.97],[-3,-9,5.56],[2,-10,3.6],[-9,2,6.6],[-16,7,8.92],[-18,14,6.84],[-16,19,4.1]],
 [[10,18,9.84],[10,13,6.42],[19,17,11.06],[25,15,6.61],[26,22,7.92],[14,25,9.7],[21,28,7.54],[7,26,4.8]],
 [[-10,41,3.68],[-5,40,4.64],[2,41,4.63],[8,42,4.45],[13,41,3.02]],
 [[109,111,3.78],[113,106,3.86],[115,112,4.56],[120,110,4.28]]
];
const origins=[[-11,1],[15,20],[1,40],[114,109]];
export function tidalRocks(x,z,datum,put,colliders,shade){
 const dx=x+53440,dz=z+9430;
 if(Math.max(Math.abs(dx),Math.abs(dz))>2690)return;
 for(let i=0;i<4;i++){
  const [u,v]=origins[i];
  put('blade'+i,u-53440,-datum,v-9430,1,1,1,0,1);
  if(Math.max(Math.abs(dx-u),Math.abs(dz-v))>280)continue;
  for(const [px,pz,r]of bases[i]){
   const a=px-53440,b=pz-9430;
   if(Math.max(Math.abs(a-x),Math.abs(b-z))<157)colliders.push(a,b,r,15-datum,0);
   shade(a,b,r*1.67,.614,0);shade(a+6,b,r*2,.39,1);
  }
 }
}
