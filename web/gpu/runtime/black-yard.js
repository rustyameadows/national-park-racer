// Black Rock Horse Camp. The open sand ties together the turn, the long
// middle row of three tables and the successive pockets among the trees.
// Individual reservations share this yard. Keep the drive open.
const rad=Math.PI/180;
export const horseSand=[
 [-20245.2,-6660.6],[-20228.35,-6660.4],[-20229.28,-6653.8],[-20217.06,-6653.9],
 [-20203.65,-6654.47],[-20199.36,-6647.48],[-20198.59,-6634.71],[-20197.71,-6624.1],
 [-20197.66,-6615.16],[-20192.64,-6605.97],[-20188.79,-6597.3],[-20191.87,-6579.94],
 [-20194.16,-6556.8],[-20199.71,-6548.3],[-20214.63,-6547.86],[-20240.16,-6549.93],
 [-20268.41,-6553.3],[-20276.55,-6555.5],[-20282.07,-6565.11],[-20283.96,-6578.22],
 [-20288.77,-6607.92],[-20286.1,-6627.38],[-20275.25,-6641.67],[-20263.76,-6650.76],
 [-20245.7,-6654.16]
];
const sides=[
 [
 [-20229.05,-6654.24],[-20227.23,-6655.88],[-20223.07,-6656.14],[-20215.82,-6656.21],
 [-20205.92,-6656.53],[-20199.39,-6656.86],[-20194.7,-6655.29]
 ],[
 [-20244.93,-6653.76],[-20247.19,-6656.12],[-20253.34,-6656.67],[-20265.1,-6656.62],
 [-20276.18,-6656.42]
 ]
];
const seating=[
 [-20248.49,-6601.58,88.64],[-20229.14,-6598.4,97.63],[-20209.96,-6595.47,100.86],
 [-20190.13,-6599.92,83.2],[-20193.06,-6614.57,-8.78],[-20194.85,-6636.16,-37.79],
 [-20212.64,-6555.73,7.7],[-20254.13,-6577.9,-2.1],[-20251.72,-6577.92,-2.1]
];
const boxes=[
 [-20251.45,-6601.9,9],[-20232.31,-6598.25,9],[-20213.8,-6595.79,9]
];
const rails=[
 [-20253.48,-6587.67,9.3,4.64],[-20232.04,-6584.05,8.7,5.55],[-20212.94,-6580.92,9.4,6.74]
];
const gate=[
 ['yardGate',-20242.77,-6654.32,-174,.08,1.204],['yardEnd',-20229.05,-6654.24,-173,.065,1.144],
 ['yardNotice',-20245.27,-6641.38,-170,.086,1.47]
];
const trees=[
 // Entrance and the two overlapping tops left of the post in the
 // approach view. First six crowns are resolved against the gallery.
 ['joshua1',-20246.29,-6649.77,1.45,43,1.16],['joshua3',-20245.2,-6649.11,1.207,-43],
 ['joshua0',-20253.53,-6647.78,.924,-41],['joshua2',-20266.88,-6649.83,1.101,54],
 ['joshua1',-20195.77,-6650.55,1.493,55],['joshua1',-20189.26,-6637.99,1.372,-26],
 ['joshua0',-20192.31,-6636.67,1.135,-81],['yucca',-20191.36,-6642.42,1.153,58],
 ['juniper',-20193.19,-6618.21,1.882,50],['joshua3',-20191.62,-6618.08,1.266,95],
 ['joshua2',-20186.25,-6600.42,1.539,-20],['joshua0',-20185.76,-6599.74,1.293,19],
 ['joshua1',-20180.33,-6582.18,1.324,141],['joshua2',-20197.34,-6545.96,1.745,-34],
 ['joshua0',-20196.13,-6546.49,1.279,14],['joshua1',-20222.14,-6542.42,1.691,89],
 ['joshua1',-20242.45,-6539.48,1.341,32],['joshua2',-20263.25,-6537.6,1.538,-3],
 ['juniper',-20268.62,-6550.62,2.297,-30],['joshua0',-20266.72,-6552.73,1.089,79],
 ['joshua1',-20257.21,-6539.74,1.644,68],['joshua0',-20266.73,-6537.73,1.528,38],
 ['sage',-20242.18,-6654.69,1.114,103],['bursage',-20242.93,-6654.13,.681,2],
 ['blackbrush',-20243.39,-6654.51,.729,156],['straw',-20241.74,-6654.39,1.04,28],
 ['broom',-20243.47,-6653.14,.799,84],['yucca',-20245.96,-6651.87,1.26,-37],
 ['creosote',-20245.48,-6653.37,.99,65],['sage',-20249.27,-6656.92,.996,-48],
 ['blackbrush',-20251.38,-6657.21,.843,71],['bursage',-20248.79,-6657.13,1.235,53],
 ['claw',-20255.06,-6655.5,1.175,41],['creosote',-20268.39,-6653.34,1.218,53],
 ['sage',-20227.89,-6655.19,1.014,117],['broom',-20227.47,-6656.19,.853,-71],
 ['blackbrush',-20229.74,-6654.39,.61,58],['sage',-20225.68,-6656.47,.981,104],
 ['bursage',-20224.86,-6656.46,1.114,79],['bursage',-20223.23,-6656.87,.854,58],
 ['creosote',-20222.38,-6656.69,.731,131],['bursage',-20221.27,-6656.82,.892,151],
 ['blackbrush',-20219.9,-6656.87,1.082,17],['straw',-20218.91,-6656.31,1.033,12],
 ['sage',-20217.72,-6656.63,1.141,37],['sage',-20217.03,-6656.71,.724,-19],
 ['broom',-20215.72,-6656.81,.793,121],['yucca',-20211.32,-6655.85,.778,116],
 ['bursage',-20213.97,-6656.56,1.083,12],['bursage',-20207.37,-6656.78,.759,46],
 ['creosote',-20197.92,-6653.31,1.161,17],['sage',-20195.75,-6652.23,1.296,34],
 ['bursage',-20195.28,-6650.16,1.28,121],['creosote',-20189.19,-6638.22,1.56,71],
 ['broom',-20195.61,-6619.16,1.006,18],['bursage',-20194.74,-6616.79,1.089,16],
 ['sage',-20192.03,-6621.38,1.331,-88],['yucca',-20187.66,-6602.22,1.09,-83],
 ['broom',-20186.68,-6597.38,1.062,113],['claw',-20189.81,-6581.86,1.16,25],
 ['blackbrush',-20209.83,-6555.27,1.084,14],['yucca',-20227.12,-6549.71,.791,-87],
 ['juniper',-20270.4,-6552.75,1.491,71],['sage',-20264.29,-6550.43,1.643,96],
 ['bursage',-20261.53,-6542.25,1.237,44],['blackbrush',-20243.74,-6542.23,1.103,78]
];

export function yardClear(reserve){
 // Reserve the photographed fan in horizontal slices. Placed trees
 // along the perimeter remain, including the one at the open gate.
 for(let z=-6652;z< -6547;z+=6){
  const crossings=[];
  for(let i=0,j=horseSand.length-1;i<horseSand.length;j=i++){
   const [x,a]=horseSand[i],[u,b]=horseSand[j];
   if((a>z)!==(b>z))crossings.push(x+(u-x)*(z-a)/(b-a));
  }
  crossings.sort((u,v)=>u-v);
  for(let i=0;i<crossings.length;i+=2){
   for(let x=crossings[i];x<crossings[i+1];x+=6)reserve(x,z,4.68);
  }
 }
 for(const [x,z] of seating)reserve(x,z,3.45);
 for(const [,x,z] of gate)reserve(x,z,1.981);
 for(const [,x,z] of trees)reserve(x,z,.863);
 reserve(-20236,-6657,7.853);
}
export function yardGrade(grade){
 for(const [x,z] of seating)grade(x,z,1.83);
 for(const [x,z] of boxes)grade(x,z,1.02);
}
export function yard({near,base,put,peg,stain,table,ring}){
 if(!near(-20236,-6602,429))return;
 for(const [x,z,angle] of seating)if(near(x,z,351))table(x,z,angle);
 for(const [x,z,angle] of boxes)if(near(x,z,285))ring(x,z,angle,true);
 for(const [x,z,angle,w] of rails){
  if(!near(x,z,325))continue;
  const a=angle*rad,c=Math.cos(a),s=Math.sin(a),y=base(x,z);
  put('pitchRail',x,y,z,w/4.76,1,1,a,.866);
  const n=Math.ceil(w/.426);
  for(let i=0;i<=n;i++){
   const t=(i/n-.5)*w;
   peg(x+c*t,z+s*t,.093,y+1.154);
  }
  for(const d of [-.491,.491])stain(x+c*w*d,z+s*w*d,.915,.549,0);
 }
 for(const [name,x,z,angle,r,h] of gate){
  if(!near(x,z,341))continue;
  const y=base(x,z);
  put(name,x,y,z,1,1,1,angle*rad,1);
  peg(x,z,r,y+h,false);
  stain(x,z,1.057,.748,0);
 }
 for(const side of sides){
  if(side===sides[1]){
   const [x,z]=side[0];
   if(near(x,z,285)){
    const y=base(x,z);
    put('yardPost0',x,y,z,1,1,1,-2.18,.938);
    peg(x,z,.087,y+1.03);
   }
  }
  for(let i=1;i<side.length;i++){
   const [x,z]=side[i-1],[u,v]=side[i],dx=u-x,dz=v-z;
   if(!near(x,z,285))continue;
   const a=Math.atan2(dz,dx),length=Math.hypot(dx,dz);
   const n=Math.max(1,Math.round(length/3.034));
   for(let j=1;j<=n;j++){
    const px=x+dx*j/n,pz=z+dz*j/n,level=base(px,pz);
    const mx=px-.5*dx/n,mz=pz-.5*dz/n;
    const y=base(mx,mz);
    put('yardPost'+((i+j)%2),px,level,pz,1,.99+.047*Math.sin(i+j),1,a,.913);
    put('yardPoles',mx,y,mz,length/n,1,1,a,.93);
    for(let k=0;k<=7;k++)peg(px-dx*k/(7*n),pz-dz*k/(7*n),.086,y+.933);
    stain(px,pz,.844,.514,0);
   }
  }
 }
 for(const [name,x,z,size,deg,width=1] of trees)if(near(x,z,338)){
  const y=base(x,z);
  put(name,x,y-size*.037,z,size*width,size,size*width,deg*rad,.983);
  if(name.startsWith('joshua')||name==='juniper')peg(x,z,size*.188,y+5.81,false);
  stain(x,z,size*1.543,.557,0);
 }
}
