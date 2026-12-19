// Cholla Cactus Garden. Half-metre NAIP reference, northwest corner
// 598758 E, 3754585 N, NAD83 / UTM 11N. The loop uses the NPS centreline.
// The low boardwalk is a kart-width interpretation of the original crossing.
const x=u=>22258+u*.5,z=v=>9515+v*.5;
const polygon=[472,384,479,376,477,350,486,343,513,361,506,379,561,407,573,418,
 613,412,664,414,674,421,658,434,587,446,563,446,514,424,490,417,475,412,469,397];
const banks=[];
for(let v=343;v<=446;v++){
 const cuts=[];
 for(let i=0,j=polygon.length-2;i<polygon.length;j=i,i+=2){
  const a=polygon[i+1],b=polygon[j+1];
  if((a>v)===(b>v))continue;
  cuts.push(polygon[i]+(polygon[j]-polygon[i])*(v-a)/(b-a));
 }
 cuts.sort((a,b)=>a-b);
 for(let i=0;i<cuts.length;i+=2)banks.push([z(v),x(Math.ceil(cuts[i])),x(Math.ceil(cuts[i+1]))]);
}
export function apron(cx,cz,map){
 if(Math.abs(cx-22545)>332||Math.abs(cz-9714)>296)return;
 for(const [south,west,east] of banks){
  const j=(south-cz+256)*2;
  if(j<0||j>=1024)continue;
  const upper=Math.min(1024,(east-cx+256)*2);
  for(let i=Math.max(0,(west-cx+256)*2);i<upper;i++){
   const p=(j*1024+i)*4;
   if((map[p+1]&7)===6&&Math.abs((map[p]-128)*32+(map[p+1]>>3))<1536)continue;
   map[p]=128;map[p+1]=3;
  }
 }
}
export function gardenLine(park,stop){
 const trail=park.roads.find(a=>a.kind===1&&park.meta.names[a.name]==='Cholla Cactus Garden Nature');
 if(!trail)throw Error('Missing garden path');
 const p=[{x:stop.x,z:stop.z}];
 for(let i=trail.xy.length-2;i>=0;i-=2)p.push({x:trail.xy[i],z:trail.xy[i+1]});
 return p;
}
// At each bend the deck and the contact surface share one spine. Heights
// use the same datum as the game. The gap in the dry wash remains open.
const spine=[[487,424,668.28],[487,436,668.386],[488.3,455,668.24],
 [488.9,465,668.18],[487,475,668.10],[481.7,481.4,667.96],[477.7,488.1,667.62]];
export const spans=[];
for(let i=1;i<spine.length;i++){
 const [u,v,h]=spine[i-1],[a,b,k]=spine[i];
 const dx=.5*(a-u),dz=.5*(b-v),length=Math.hypot(dx,dz);
 spans.push({left:x(u),top:z(v),y:h-1270,dy:k-h,dx,dz,length,inv:1/(length*length)});
}
export function boards(px,pz,contactOnly=false){
 if(px<22494||px>22505||pz<9724||pz>9762)return -1e4;
 let y=-1e4;
 for(const w of spans){
  const a=px-w.left,b=pz-w.top,u=(a*w.dx+b*w.dz)*w.inv;
  const t=Math.max(0,Math.min(1,u));
  const side=Math.abs(a*w.dz-b*w.dx)/w.length;
  const tip=Math.abs(t-u)*w.length;
  if(contactOnly&&(side>1.087||tip>.17))continue;
  // Let a wheel roll across the sill from either direction. Use the
  // envelope at the mitres so neither side of a bend creates a step.
  const outer=u<0&&w===spans[0]||u>1&&w===spans[spans.length-1];
  const bevel=Math.max(0,.588*(side-.936),(outer?.197:.588)*(tip-.099));
  y=Math.max(y,w.y+w.dy*t-bevel);
 }
 return y;
}
export function boardwalk(cx,cz,put,stain){
 if(Math.abs(cx-22501)>236||Math.abs(cz-9743)>252)return;
 let id=0;
 for(const {left,top,y,dy,dx,dz,length} of spans){
  const n=Math.round(length/1.77);
  for(let i=0;i<n;i++){
   const f=(i+.5)/n,x=left+dx*f,z=top+dz*f;
   const length3=Math.hypot(length,dy);
   const lap=(i===0||i===n-1)?.162:.006;
   put('crossing'+(id++%3),x,y+dy*f,z,length3/n+lap,1,1,Math.atan2(dz,dx),1,0,0,Math.atan2(dy,length));
   stain(x,z,2.14,.8,0);
   stain(x+.6,z-.136,1.91,.34,1);
  }
 }
}
