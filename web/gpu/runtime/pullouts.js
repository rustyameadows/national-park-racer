// The road layer already supplies all three entry and exit ramps. Add
// just the paved footprint beyond each centreline, leaving the islands
// and the approaches to the trails clear. A vertex is a 0.5 m NAIP pixel
// relative to the indicated west, north corner in the local park grid.
const outlines=[
 [653,2783,[
  67,49,78,59,93,60,120,54,123,39,161,31,164,47,176,55,188,61,
  196,88,201,117,199,154,185,155,178,185,171,203,157,219,143,226,
  110,232,101,236,89,252,84,185,98,205,111,211,132,208,144,201,150,193,
  150,179,137,152,135,138,122,141,115,101,122,98,116,83,101,78,88,83,
  81,92,77,114]],
 [2413,1706,[
  72,233,77,217,63,196,64,177,70,165,59,155,146,50,160,56,175,49,
  195,49,216,55,230,53,258,31,205,92,204,79,200,70,193,67,181,68,
  169,85,158,104,97,171,83,176,79,186,82,198,94,203,103,202,118,193]],
 [3127,1212,[
  82,100,136,85,126,109,129,138,136,148,149,153,176,158,218,174,249,186,
  274,193,304,192,324,186,353,177,381,163,424,136,431,124,435,91,
  423,78,470,82,452,105,447,129,436,148,410,166,380,181,369,190,
  376,210,344,222,307,228,276,228,247,223,213,214,160,192,128,178,
  123,159,115,144,105,114,98,107]]
];
// Preserve the signed distance at the rim. Plain binary coverage makes
// the paving edge a flight of 50 cm steps when seen from the kart.
function sweep([x,z,p]){
 const rows=[],ys=p.filter((_,i)=>i%2),top=Math.min(...ys),end=Math.max(...ys);
 const xs=p.filter((_,i)=>!(i%2)),left=Math.min(...xs)-4,right=Math.max(...xs)+4;
 // Each segment only affects a narrow band beside its two ends.
 const distance=new Float64Array(right-left+1);
 for(let j=top-4;j<=end+4;j++){
  const cuts=[];
  distance.fill(25);
  for(let a=0,b=p.length-2;a<p.length;b=a,a+=2){
   const u=p[a+1],v=p[b+1];
   if(j<Math.min(u,v)-5||j>Math.max(u,v)+5)continue;
   const dx=p[b]-p[a],dz=v-u,length=dx*dx+dz*dz;
   const begin=Math.max(left,Math.min(p[a],p[b])-5),finish=Math.min(right,Math.max(p[a],p[b])+5);
   for(let i=begin;i<=finish;i++){
    const s=i-p[a],t=j-u;
    const r=length?Math.min(1,Math.max(0,(s*dx+t*dz)/length)):0;
    distance[i-left]=Math.min(distance[i-left],(s-dx*r)**2+(t-dz*r)**2);
   }
   if((u>j)===(v>j))continue;
   cuts.push(p[a]+(p[b]-p[a])*(j-u)/(v-u));
  }
  cuts.sort((a,b)=>a-b);
  const row=new Uint16Array(right-left+1);
  let cut=0;
  for(let i=left;i<=right;i++){
   while(cut<cuts.length&&i>=cuts[cut])cut++;
   const inside=cut%2===1;
   const d2=distance[i-left];
   if(!inside&&d2>16)continue;
   row[i-left]=Math.round(384*Math.max(0,2.35+Math.sqrt(d2)*(inside?-.5:.5)))+1;
  }
  rows.push([2*z+j,2*x+left,row]);
 }
 return {x,z,rows};
}
let zones;
export function pullouts(cx,cz,map){
 if(cx<400||cx>3620||cz<970||cz>3160)return;
 zones??=outlines.map(sweep);
 for(const site of zones){
  if(cx+256<site.x||cz+256<site.z||cx>site.x+498||cz>site.z+386)continue;
  for(const [v,left,row] of site.rows){
   const j=v-2*cz+512;
   if(j<0||j>=1024)continue;
   const first=left-2*cx+512,end=Math.min(1024,first+row.length);
   for(let i=Math.max(0,first);i<end;i++){
    let gap=row[i-first]-1;
    if(gap<0)continue;
    const k=4*(j*1024+i),kind=map[k+1]&7;
    const old=Math.abs((map[k]-128)*32+(map[k+1]>>3));
    if(kind===6&&old<1520)continue;
    // Union with the access lane at the mouth of each turnout.
    if(kind===5)gap=Math.min(gap,Math.max(0,old-192));
    map[k]=128+(gap>>5);map[k+1]=3+((gap&31)<<3);
   }
  }
 }
}
