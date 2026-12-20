// Read the public road and the fork from both sides. The two dark
// hitching rails are on the gravel shoulder. All three gate leaves
// stand open. No additional stalls or parking at the bicycle clearing.
const fittings=[
 ['ContactGuide',1663.46,3614.03,62,1.08,1.07,.203],
 ['DogsPost',1667.31,3616.82,62,1.42,.14,.085],
 ['RanchGuide',1678.57,3612.68,58,2.16,.93,.087],
 ['EastPost',1658.18,3415.14,73,1.92,.14,.084],
 ['Rail',1516.18,3471.8,-50.66,.96,2.6,.056,1,1.027,1],
 ['Rail',1518.45,3469.04,-50.66,.9,2.6,.056,1,.959,1],
 ['RanchGate',1542.35,3467.45,-29.9,.93,5.42,.089],
 ['RanchGate',1535.61,3536.81,-23,1.07,5.3,.089,.978,1.075,1],
 ['RanchGate',1536.15,3530.18,1,1.07,6.25,.089,1.152,1.075,1],
 ['Rack',1521.17,3481.8,-7.55,.82,2.8,.126],
 ['Twin',1614.13,3640.27,65,1.02,4.57,.086],
 ['Twin',1616.43,3639.2,65,1.02,4.57,.086]
];
// Four other slab returns. They have no reliably identified numbers.
// Keep the lane around the bicycle stand and its single ring open.
export const spares=[
 [1516.85,3496.61,.9,1315.29],[1508.56,3502.42,-32.8,1315.1],
 [1528.07,3484.98,52.5,1315.26],[1509.72,3524.21,-15.5,1315.04]
];
export function ryanClear(reserve){
 for(const [,x,z,,,span] of fittings)reserve(x,z,span*.5+.781);
 for(const [x,z] of spares)reserve(x,z,3.42);
 reserve(1518.5,3476.5,1.94);
 reserve(1521.58,3478.72,3.42);
 reserve(1525.73,3487.61,1.857);
 reserve(1524.14,3491.52,3.47);
 reserve(1544.42,3466.81,3.54);
 reserve(1534.84,3483.81,4.42);
}
export function ryanPads(grade){
 for(const [x,z,,y] of spares)grade(x,z,1.98,y);
 grade(1527.01,3495.83,3.31,1315.5);
 grade(1521.17,3481.8,1.73,1315.1);
}
export function ryan({near,base,put,peg,table,stain}){
 for(const [x,z,t] of spares)if(near(x,z,364))table(x,z,t);
 for(const [name,x,z,deg,h,span,r,w=1,lift=1,d=1] of fittings){
  if(!near(x,z,316))continue;
  const t=deg*Math.PI/180,y=base(x,z);
  const c=Math.cos(t),s=Math.sin(t);
  put('pitch'+name,x,y,z,w,lift,d,t,1);
  // The first tyre should stop on the bar. A tap jump clears the
  // low stand. A charged jump can clear the higher forecourt rails.
  const count=Math.ceil(span/(r+.193));
  for(let i=0;i<=count;i++){
   const u=(i/count-.5)*span;
   peg(x+c*u,z+s*u,r,y+h,false);
  }
  for(const v of [-span*.5,span*.5])stain(x+c*v,z+s*v,.64,.688,0);
  if(name==='Rack'){
   for(const u of [-span*.5,span*.5])for(const v of [-.329,.329]){
    peg(x+c*u-s*v,z+s*u+c*v,.081,y+.384,false);
   }
  }
 }
}
