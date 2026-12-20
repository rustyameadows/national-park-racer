// Joshua Tree campground plots. All fittings share the metre grid used by
// tires and camera. No scattering, site numbering or reorientation at load.
import {plots} from './camp-map.js';
import {loopHeight} from './cottonwood.js';
import {approach,clearings,foundations,fixtures} from './camp-services.js';

const rad=Math.PI/180;
const mark=(x,z)=>Math.floor(x/16)+32768*Math.floor(z/16);
const cleared=new Map();
const groups=[];
function reserve(x,z,r){
 for(let i=Math.floor((x-r-8)/16);i<=Math.floor((x+r+8)/16);i++){
  for(let j=Math.floor((z-r-8)/16);j<=Math.floor((z+r+8)/16);j++){
   const key=i+32768*j;
   if(!cleared.has(key))cleared.set(key,[]);
   cleared.get(key).push([x,z,r]);
  }
 }
}
function path(x,z,u,v,start,end,r){
 const d=Math.hypot(u-x,v-z);
 for(let t=start;t<=end;t+=1.7/d)reserve(x+(u-x)*t,z+(v-z)*t,r);
}
clearings(reserve);
for(const [camp,rows] of Object.entries(plots)){
 const x=rows.map(p=>p[1]),z=rows.map(p=>p[2]);
 groups.push({camp,rows,lo:Math.min(...x),hi:Math.max(...x),north:Math.min(...z),south:Math.max(...z)});
 for(const row of rows){
  const [,u,v,,,,m,n,,r,s,g,h]=row;
  reserve(u,v,3.9);
  if(m!=null)reserve(m,n,1.38);
  if(r!=null)reserve(r,s,1.74);
  if(g!=null)reserve(g,h,1.26);
  const way=approach(camp,row);
  for(let i=1;i<way.length;i++)path(...way[i-1],...way[i],0,1,2.23);
 }
}
export function campClear(x,z,r){
 const map=cleared.get(mark(x,z));
 if(map)for(const [u,v,p] of map)if((x-u)**2+(z-v)**2<(r+p)**2)return true;
 return false;
}
function close(group,cx,cz,d){
 return group.lo<cx+d&&group.hi>cx-d&&group.north<cz+d&&group.south>cz-d;
}
function ease(x){
 x=x<0?0:x>1?1:x;
 return x*x*(3-2*x);
}
// Cut a shallow, mostly level rest for each table. Filter the terrain
// once in absolute coordinates. Neighbouring pages get identical samples.
function benchland(grid,cx,cz,x,z,r,y,rx=x,rz=z,drop=0,feather=4.29){
 const {height,step}=grid;
 const reach=r+feather;
 const i0=Math.max(0,Math.floor((x-cx-reach)/step)+128),i1=Math.min(256,Math.ceil((x-cx+reach)/step)+128);
 const j0=Math.max(0,Math.floor((z-cz-reach)/step)+128),j1=Math.min(256,Math.ceil((z-cz+reach)/step)+128);
 for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){
  const u=cx+(i-128)*step,v=cz+(j-128)*step;
  const sq=(u-x)**2+(v-z)**2;
  if(sq>=reach*reach)continue;
  const k=j*257+i;
  const entry=drop?ease((3.66-Math.hypot(u-rx,v-rz))*.5):0;
  const f=ease((reach-Math.sqrt(sq))/(reach-r));
  height[k]+=f*(y+drop*entry-height[k]);
 }
}
export function pitchGrades(field,cx,cz,grids){
 for(const group of groups){
  if(!close(group,cx,cz,590))continue;
  for(const [id,x,z,,a,b,,,,r,s] of group.rows){
   if(Math.max(Math.abs(x-cx),Math.abs(z-cz))>540)continue;
   if(group.camp==='indian'&&id==='1'){
    const level=field.y(1360,-8717);
    for(let i=0;i<2;i++)for(const [u,v,r] of [
     [1357.06,-8723,3.42],[1359.8,-8718.62,4.534],[1363.05,-8716.4,5.42],[1363,-8712,4.17]
    ])benchland(grids[i],cx,cz,u,v,r,level);
    continue;
   }
   if(group.camp==='cotton'&&id[0]==='G')continue;
   const ground=field.y(x,z),road=field.y(a,b);
   const span=Math.hypot(x-a,z-b);
   const walk=ease((span-14)/12);
   const reach=Math.min(.95,span*.069);
   const loop=group.camp==='cotton';
   const level=loop?loopHeight[id]-field.datum:ground+(road+Math.max(-reach,Math.min(reach,(ground-road)*.57))-ground)*(1-walk);
   const radius=loop?2.96:id[0]==='G'?6.94:group.camp==='indian'&&(id==='2'||id==='3')?5.5:3.42;
   for(let i=0;i<2;i++)benchland(grids[i],cx,cz,x,z,radius,level,a,b,road-level);
   // On Black Rock's hillside the iron firebox can sit well below its
   // table. Its ash pan rests on a second, much smaller shelf.
   if((group.camp==='black'||loop)&&r!=null&&Math.hypot(x-r,z-s)>3.91){
    const pad=loop?level+Math.max(-.169,Math.min(.169,field.y(r,s)-ground)):field.y(r,s);
    for(let i=0;i<2;i++)benchland(grids[i],cx,cz,r,s,1.112,pad,r,s,0,2.096);
   }
  }
 }
 foundations((x,z,r,level)=>{
  if(Math.max(Math.abs(x-cx),Math.abs(z-cz))>540)return;
  const y=level==null?field.y(x,z):level-field.datum;
  for(let i=0;i<2;i++)benchland(grids[i],cx,cz,x,z,r,y);
 });
}
export function pitches(cx,cz,put,colliders,stain,base,datum){
 const near=(x,z,d)=>Math.abs(x-cx)<d&&Math.abs(z-cz)<d;
 function peg(x,z,r,y,top=true){
  if(near(x,z,151))colliders.push(x,z,r,y,top?1:0);
 }
 function table(x,z,deg,support){
  const theta=deg*rad,c=Math.cos(theta),s=Math.sin(theta);
  const y=support??base(x,z);
  const sand=x< -19920&&x> -20500&&z< -5925&&z> -6700;
  const pale=x>13715&&x<14466&&z>1110&&z<3420;
  const cotton=x>33240&&x<33740&&z>29300&&z<29830;
  const planks=cotton&&x>33363;
  put(planks?'pitchComposite':cotton?'pitchCottonTable':sand?'pitchSandTable':'pitchTable',x,y,z,1,1,1,theta,sand?1.092:pale?1.162:1);
  // The top slab catches a charged jump. The bench edges sit lower.
  for(const i of [-1,0,1])for(const v of [-.575,0,.575]){
   const u=i*(planks?.645:sand||cotton?(v?.639:.701):.79);
   peg(x+c*u-s*v,z+s*u+c*v,v?.343:.423,y+(planks?(v?.414:.743):cotton?(v?.421:.75):sand?(v?.419:.76):(v?.474:.812)));
  }
  stain(x,z,2.29,.71,0);
  for(const u of [-.794,.794])for(const v of [-.732,0,.732]){
   stain(x+c*u-s*v,z+s*u+c*v,.78,.61,0);
  }
 }
 function print(x,y,z,theta,id,size=1){
  const w=(id.length>2?.774:1)*size;
  const c=Math.cos(theta),s=Math.sin(theta);
  for(let i=0;i<id.length;i++){
   const d=(i-(id.length-1)*.5)*.113*w;
   put('pitchLetter'+id[i],x+c*d,y,z+s*d,w,size,size,theta,1.06);
  }
 }
 function tableMark(x,z,angle,id){
  if(!near(x,z,96))return;
  const theta=angle*rad,c=Math.cos(theta),s=Math.sin(theta);
  const y=base(x,z)+.751;
  for(const side of [-1,1]){
   const turn=theta+(side>0?0:Math.PI);
   put('pitchPlate',x-s*.42*side,y,z+c*.42*side,1,1,1,turn,1);
   print(x-s*.43*side,y,z+c*.43*side,turn,id,.57);
  }
 }
 function tag(x,z,angle,id,kind){
  const y=base(x,z),group=id[0]==='G';
  if(kind==='pitchChalk'&&!group){
   // The small metal tags use only the number. The atlas supplies
   // the loop letter. Unconfirmed fittings stay out of the three management sites.
   const theta=angle*rad;
   put(id[0]==='A'?'pitchAmber':'pitchPale',x,y,z,1,1,1,theta,1);
   peg(x,z,.061,y+.991,false);
   stain(x,z,.543,.531,0);
   if(near(x,z,81))for(const t of [theta,theta+Math.PI]){
    print(x-Math.sin(t)*.042,y+.92,z+Math.cos(t)*.042,t,id.slice(1),.442);
   }
   return;
  }
  put(group?'stationGroup'+id.slice(1):kind,x,y,z,1,1,1,angle*rad,1);
  peg(x,z,.102,y+(group?1.24:1.081),false);
  stain(x,z,.882,.644,0);
  if(group||!near(x,z,155))return;
  for(const side of [0,Math.PI]){
   const theta=angle*rad+side;
   print(x-Math.sin(theta)*.106,y+.9,z+Math.cos(theta)*.106,theta,id);
  }
 }
 function ring(x,z,deg,low=false,rise=0,rack=false,tall=1,width=1){
  const y=base(x,z)+rise;
  put(low?'pitchFirebox':'pitchRing',x,y,z,width,tall,width,deg*rad,1);
  if(rack)put('pitchGrate',x,y,z,width,tall,width,deg*rad,1);
  peg(x,z,(low?.532:.432)*width,y+(low?.219:rack?.478:.281)*tall);
  stain(x,z,1.21,.914,0);
  stain(x,z,1.56,.77,2);
 }
 function grill(x,z,deg,large=false){
  const y=base(x,z);
  put('pitchBarbecue',x,y,z,large?1.71:1,large?.89:1,large?1.23:1,deg*rad,1);
  peg(x,z,large?.512:.372,y+(large?.838:.941));
  stain(x,z,1.054,.614,0);
 }
 fixtures({near,base,datum,put,peg,stain,table,ring,grill,tag});
 for(const group of groups){
  if(!close(group,cx,cz,448))continue;
  const camp=group.camp;
  const low=camp==='black'||camp==='cotton';
  const kind={black:'pitchIvory',cotton:'pitchChalk',hidden:'pitchSlip',white:'pitchSlip',belle:'pitchSlip'}[camp]||'pitchStake';
  for(const row of group.rows){
   const [id,x,z,turn,,,m,n,deg,r,s,g,h,face]=row;
   if(!near(x,z,364))continue;
   const bike=camp==='ryan'&&id==='32';
   if(m!=null&&(camp!=='cotton'||id[0]!=='G'))tag(m,n,deg,id,bike?'pitchIvory':kind);
   const groupSite=id[0]==='G';
   if(camp!=='cotton'||!groupSite)table(x,z,turn);
   // The last two walk-ins have separate numbered entrances, but
   // the assignment of the final two tables remains provisional.
   const plate=camp==='ryan'||camp==='indian'&&id!=='100'&&id!=='101';
   if(plate&&!groupSite&&!bike)tableMark(x,z,turn,id);
   if(camp==='cotton'&&!groupSite){
    if(r!=null){
     const y=base(r,s),theta=face*rad;
     put('pitchAsh',r,y,s,1,1,1,theta,1);
     peg(r,s,.407,y+.42);
     peg(r+Math.sin(theta)*.605,s-Math.cos(theta)*.605,.238,y+.43);
     stain(r,s,1.41,.853,0);
     stain(r,s,1.67,.53,2);
    }
   }else if(camp==='indian'&&id==='1'){
    const y=base(1360,-8717);
    put('pitchTerrace',1360,y,-8717,1,1,1,0,1);
    for(let i=0;i<4;i++){
     const u=1359.96+i*1.55,v=-8714.32+i*.13;
     put('pitchBollard',u,y+.028,v,1,1,1,5*rad,1);
     peg(u,v,.08,y+.951,false);
     stain(u,v,.655,.667,0);
    }
    put('pitchRaised',r,y+.028,s,1,1,1,0,1);
    peg(r,s,.651,y+.222);
    ring(r,s,0,false,.281);
   }else{
    let angle=turn;
    if(camp==='indian'&&(id==='2'||id==='3'))angle=id==='2'?21:-18;
    if(camp==='black')angle=({2:4,16:56,21:89,27:142,51:119,53:96,57:-16,70:157,71:29,74:41,75:139,84:83,85:32,86:13,90:99,94:24,95:59})[id]??turn;
    if(camp==='black'&&[28,29,30,31,32,33,34,48].includes(+id)){
     const az=({28:21,29:-96,30:149,31:-136,32:-84,33:-59,34:-135,48:92})[id]*rad;
     const bed=base(r,s);
     put('pitchDrum',r,bed,s,1,1,1,az,1);
     peg(r,s,.451,bed+.451);
     peg(r-Math.sin(az)*.503,s+Math.cos(az)*.503,.181,bed+.346);
     stain(r,s,1.39,.862,0);
     stain(r,s,1.71,.601,2);
    }else if(camp==='ryan'&&[5,6,7,8,9].includes(+id)){
     ring(r,s,turn,false,0,true,1.2);
    }else if(camp==='indian'&&(id==='18'||id==='96')){
     ring(r,s,id==='96'?0:-132,false,0,true,1.18);
    }else if(camp==='indian'&&id==='G13'){
     ring(r,s,15,false,0,false,.76,1.35);
    }else if(bike){
     ring(r,s,-9,false,0,false,1.27);
    }else if(camp==='white'&&(id==='8'||id==='6')){
     ring(r,s,id==='8'?18:179,false,0,id==='8',1.265);
    }else ring(r,s,angle,low&&!(camp==='black'&&(id==='61'||id==='92')));
   }
   if(!low&&g!=null)grill(g,h,face,camp==='indian'&&id==='G13');
   stain(x,z,5.43,.36,2);
   const way=approach(camp,row);
   for(let i=1;i<way.length;i++){
    const [a,b]=way[i-1],[u,v]=way[i];
    for(let d=1.4,span=Math.hypot(b-v,a-u);d<span-1;d+=1.82)
     stain(a+(u-a)*d/span,b+(v-b)*d/span,2.622,.213,2);
   }
  }
 }
}
