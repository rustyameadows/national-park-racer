// The road layer already supplies the entry and exit ramps. Add
// just the paved footprint beyond each centreline, leaving the islands
// and the approaches to the trails clear. A vertex is a 0.5 m NAIP pixel
// relative to the indicated west, north corner in the local park grid.
const outlines=[
 // Twin Tanks. Two unpaved noses interrupt the long central row.
 [13725,2590,[
   21,134,18,145,19,155,24,166,35,171,46,171,52,168,32,163,
   28,157,29,150,36,143,43,144,50,150,51,157,46,164,40,165,
   52,168,58,161,102,46,110,39,124,36,139,39,147,51,162,10,149,18,120,17,
   80,14,68,20,63,28,76,31,86,28,93,35,91,41,85,47,77,46,
   70,41,76,31,63,28,59,40
 ]],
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
export function sweep([x,z,p]){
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
let zones,trailhead,woods;
export function solParking(cx,cz,map,roads){
 if(cx<7056||cx>7700||cz< -10424||cz> -9824)return;
 woods??=[[7330,-10175,[
  1,10,45,39,65,49,109,59,145,71,170,88,195,110,198,121,191,131,179,129,
  170,121,141,103,94,86,66,84,46,70,8,44,0,31
 ]]].map(sweep);
 paint(woods,cx,cz,map,true);
 // The mouth of the forest path overlaps the extra parking width.
 // Union the paved surfaces *after* grading the narrow trail, so the
 // half-metre distance remains continuous across the access lane.
 const x0=Math.max(0,(7350-cx)*2+512),x1=Math.min(1022,(7436-cx)*2+512);
 const z0=Math.max(0,(-10157-cz)*2+512),z1=Math.min(1022,(-10082-cz)*2+512);
 for(let j=z0;j<=z1;j++)for(let i=x0;i<=x1;i++){
  const k=4*(j*1024+i),idx=(j&~1)*1024+2*(i&~1);
  const dx=(i&1)*4,dz=(j&1)*2048;
  const t=.25*(roads[idx]+roads[idx+dx]+roads[idx+dz]+roads[idx+dz+dx]);
  if(t<101)continue;
  const lane=Math.max(0,Math.round((255-t)*12-(3.64-2.35)*384));
  if((map[k+1]&7)===3&&32*(map[k]-128)+(map[k+1]>>3)<lane)continue;
  map[k]=128+(lane>>5);map[k+1]=3+((lane&31)<<3);
 }
}
export function pullouts(cx,cz,map){
 if((cx<400||cx>3620||cz<970||cz>3160)&&(cx<13416||cx>14164||cz<2290||cz>2985))return;
 zones??=outlines.map(sweep);
 paint(zones,cx,cz,map);
}
export function pointParking(cx,cz,map){
 if(cx<1000||cx>1792||cz<1664||cz>2432)return;
 // Western turnaround, paved lanes and drop-off. Relative to 1330,1842.5
 // in the park grid, on the half-metre Glacier Point orthophoto.
 trailhead??=[[1330,1842.5,[
  0,376,30,391,57,394,100,384,177,339,211,318,239,326,267,351,250,368,
  220,354,196,356,161,371,109,406,78,420,52,424,14,415,0,405
 ]],[1330,1842.5,[
  270,353,276,374,250,406,225,420,208,442,170,433,145,440,173,412,
  191,407,216,413,233,406,251,389
 ]]].map(sweep);
 paint(trailhead,cx,cz,map);
}
// Preserve the single-lane approach beside the forest island, and the
// pedestrian start of the summit path. The west trailhead and the longer
// parking arc on the ridge follow separate half-metre aerials.
let alpine;
export function ridgeParking(cx,cz,map){
 if(cx<30720||cx>33280||cz< -12672||cz> -11136)return;
 alpine??=[
  [32406,-11643,[
   36,245,58,233,107,252,149,264,194,272,228,275,261,271,
   300,260,344,237,377,212,426,177,469,153,535,126,600,111,
   642,108,681,110,740,121,794,142,850,172,914,209,898,249,
   815,207,777,175,731,160,676,149,644,146,636,156,602,158,
   553,164,511,178,462,204,408,241,362,274,320,299,289,311,
   246,320,192,317,145,312,123,307,89,299,43,273
  ]],
  [31055,-12337,[
   125,187,105,157,100,124,91,101,99,90,114,82,119,63,
   137,35,157,26,178,19,178,38,156,50,149,77,129,89,
   126,110,124,144,120,161,130,177
  ]],
  [31055,-12337,[136,158,141,133,144,119,157,91,163,62,174,79,170,103,166,130,149,147]]
 ].map(sweep);
 paint(alpine,cx,cz,map);
}
export function paint(sites,cx,cz,map,blendLane=false,gravel=null){
 const material=gravel?4:3;
 for(const site of sites){
  if(cx+256<site.x||cz+256<site.z||cx>site.x+498||cz>site.z+520)continue;
  for(const [v,left,row] of site.rows){
   const j=v-2*cz+512;
   if(j<0||j>=1024)continue;
   const first=left-2*cx+512,end=Math.min(1024,first+row.length);
   for(let i=Math.max(0,first);i<end;i++){
    let gap=row[i-first]-1;
    if(gap<0)continue;
    const k=4*(j*1024+i),kind=map[k+1]&7;
    const old=Math.abs((map[k]-128)*32+(map[k+1]>>3));
    if(kind===6){
     if(blendLane==='shoulder'&&old<1024)continue;
     if(blendLane)gap=Math.min(gap,Math.max(0,old-495));
     else if(old<1520)continue;
    }
    // A parking edge may overlap the beginning of a narrower paved path.
    // Skip the feather here so it cannot erase the walk's contact strip.
    if(kind===2&&old<477)continue;
    // Union with the access lane at the mouth of each turnout.
    if(kind===material&&blendLane===true)gap=Math.min(gap,old);
    // The approaches at Belle and White Tank are paved. Keep the actual centreline distance and
    // its grade intact beneath the gravel turnouts on the shoulders.
    if(kind===5&&gravel?.verge&&old<1102)continue;
    if(kind===5)gap=Math.min(gap,Math.max(0,old-192));
    // A dirt turnout can reach well beyond the graded lane. The grade
    // buffer outside that lane has no sample. Carry the local survey
    // across the apron, leaving the actual lane height unchanged.
    if(gravel&&(kind!==4||old>384*4)){
     gravel.fall[k/4]=gravel.field.y(cx+(i-512)*.5,cz+(j-512)*.5);
    }
    map[k]=128+(gap>>5);map[k+1]=material+((gap&31)<<3);
   }
  }
 }
}
