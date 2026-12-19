// Sol Duc Hot Springs Road and the trail to the first view over the river.
// At the fork past the resort we stay on the park road past the campground.
import {follow} from './waypoints.js';
// The public alignment has one GPS fix on the north bank slightly
// outside the two bridge bearings. Ease the turn before the abutment.
export function solApproach(roads){
 for(const e of roads){
  if(e.kind!==1||e.east<8545||e.west>8549)continue;
  for(let i=0;i<e.xy.length;i+=2){
   if(Math.abs(e.xy[i]-8549)<.07&&Math.abs(e.xy[i+1]+9763.6)<.07){
    e.xy[i]=8545.6;e.xy[i+1]=-9766.4;
   }
  }
 }
}
export function solRoute(park,stop,grade=false){
 const p=[{x:stop.x,z:stop.z}];
 if(stop.mode==='sol'){
  for(const [x,z] of [[4618.12,-12217.24],[5401.79,-11838.23],[5514.95,-11677.92],
      [5586.43,-11586.34],[5658.93,-11518.1],[5791.38,-11456.91],[6104.56,-11308.37],
      [7354.14,-10145.61],[7419.38,-10117.73]])follow(park,p,6,x,z);
 }else{
  if(!grade)p.push({x:7427.17,z:-10110.12}); // ten metres across the turnout
  for(const [x,z] of [[7558.71,-9955.69],[8464.48,-9786.38],[8549.91,-9743.66],
     [8599.8,-9732.6]])follow(park,p,1,x,z);
  if(!grade){
   // Cross from the shelter, turn east and stop looking into the gorge.
   p.splice(-4);
   p.splice(-6,3,{x:8539.8,z:-9768.1},{x:8543.4,z:-9766.9},{x:8545.3,z:-9764.2},
    {x:8545.6,z:-9762.7},{x:8545.6,z:-9745.7},{x:8545.91,z:-9743.34});
   p.push({x:8562.12,z:-9740.86},{x:8564.56,z:-9741.83},
    {x:8565.29,z:-9743.83},{x:8564.57,z:-9747.95});
  }
 }
 return p;
}
// Heights in metres at the consecutive NPS vertices.
const solLevels=[
 367.43,367.37,367.4,367.58,369.25,369.58,369.7,369.66,369.4,368.78,368.63,368.47,
 368.37,368.39,369.18,369.87,370.13,370.49,371.23,371.38,371.67,372.1,372.9,373.15,
 373.44,374.9,377.92,378.32,379.47,380.04,385.21,386.1,386.39,387.17,387.41,387.73,
 388.04,388.2,388.21,388.07,387.95,388.02,388.15,388.17,387.96,386.73,385.76,384.89,
 383.9,383.57,383.66,387.4,391.51,394.6,394.99,395.28,396.39,398.32,402.82,404.74,
 404.47,403.77,402.7,402.22,402.55,402.82,403.38,404.63,406.18,407.94,408.46,409.94,
 417.31,423.98,423.43,422.54,422.46,422.55,422.76,424.22,425.14,427.26,431.06,434.28,
 439.79,439.22,436.54,436.67,437.0,437.4,437.79,438.32,451.06,454.81,464.89,471.23,
 473.67,477.31,478.76,479.44,479.98,480.79,482.03,482.7,483.24,483.83,486.08,488.42,
 493.37,501.19,502.0,501.08,500.92,500.85,502.12,502.33,502.54,502.6,505.55,509.26,
 510.34,512.62,513.64,513.9,514.09,512.66,512.54,512.9,517.17,520.89,521.89,521.96,
 521.28,520.98,519.53,518.56,518.03,517.74,516.99,511.73,504.72,499.64,493.19,481.37,
 478.65,477.8,476.83,474.79,473.38,472.92,472.65,473.07,473.72,474.58,477.49,481.0,
 482.43,482.3,481.12,480.14,477.38,476.72,477.12,485.44,489.49,491.92,493.67,493.0,
 493.25,493.45,493.03,490.6,487.77,485.72,484.13,483.88,485.97,485.53,485.31,483.76,
 484.74,485.54,488.52,490.94,493.55,496.75,499.32,499.55,499.62,499.38,498.67,498.47,
 499.06,500.83,503.49,506.47,508.09,509.16,509.85,509.55,506.68,501.22,499.97,500.06,
 500.14,500.14,499.91,499.83,499.76,499.69,499.82,500.05,501.11,501.62,502.15,503.34,
 504.44,505.51,506.98,509.51,511.72,514.12,515.5,517.89,519.13,520.15,521.8,522.04,
 522.16,522.18,522.18,522.34,522.99,523.62,526.28,530.44,531.2,532.95,534.13,535.04,
 536.14,536.48,537.5,539.14,540.18,540.98,541.79,542.76,543.02,543.08,542.96,542.47,
 540.98,540.8,540.81,542.15,544.66,549.81,566.28,571.83,574.62,581.36,588.96,597.8,
 600.35,605.84,605.84,605.84,605.84,605.84
];
// Heights in metres at the consecutive NPS vertices.
const fallsLevels=[
 605.53,603.18,601.72,598.65,597.62,597.14,597.66,597.29,595.99,585.44,584.07,582.98,
 583.24,584.6,588.38,590.27,595.08,598.8,604.08,609.1,612.22,614.21,616.73,618.27,
 620.93,622.78,623.04,623.2,624.05,620.27,619.34,620.4,619.38,618.65,617.6,615.71,
 613.64,613.58,614.12,615.98,616.91,616.53,616.59,616.63,612.26,605.19,604.86,602.67,
 602.43,602.43,602.35,602.15,602.07,599.59,599.05,598.61,596.12
];

// Smooth the longitudinal road grade across data gaps over river bends.
// Keep every original point in plan. The forest trail has its own narrower
// shoulders from the first trail sign, where the paved loop ends.
export function solGrades(f){
 const almost=(x,y)=>Math.abs(x-y)<.11;
 for(const [mode,x,z,samples]of [['sol',-242,-19183.7,solLevels],['falls',7427.17,-10110.12,fallsLevels]]){
  const q=solRoute(f,{mode,x,z},true);
  if(q.length!==(samples.length))throw Error('Update Sol Duc profile after changing road data');
  for(let i=1;i<samples.length;i++){
   const a=q[i-1],b=q[i];
   let found=false;
   for(const e of f.nearby(a.x,a.z,3)){
    if(e.kind!==(mode==='falls'?1:6))continue;
    const back=almost(e.x,b.x)&&almost(e.z,b.z);
    const u=back?b:a,v=back?a:b;
    if(!almost(e.x,u.x)||!almost(e.z,u.z)||!almost(e.x+e.dx,v.x)||!almost(e.z+e.dz,v.z))continue;
    e.deck=back?[samples[i],samples[i-1]]:[samples[i-1],samples[i]];
    if(mode==='falls')e.forest=true;
    if(u.x>7275)f.ridgeCuts.push(e);
    found=true;break;
   }
   if(!found)throw Error('Missing Sol Duc control at '+a.x+', '+a.z);
  }
 }
 // Both arms of the parking loop sit on the same terrace.
 for(const e of f.nearby(7411,-10109,129)){
  if(e.kind===6&&e.x>=7354&&e.x<7430&&e.z> -10148&&e.z< -10084){
   e.deck=[605.84,605.84];
   if(!f.ridgeCuts.includes(e))f.ridgeCuts.push(e);
  }
 }
}

// The bridge follows the two north-south fixes on the nature trail. Local
// x points north and z east. The slot under the span is too narrow for
// the regional elevation data, so cut a separate floor beneath the deck.
const ox=8545.6,oz=-9754.24,deck=602.43;
const ease=(a,b,t)=>{let s=Math.max(0,Math.min(1,(t-a)/(b-a)));return s*s*(3-2*s)};
export const fallsSpan=(x,z)=>Math.abs(z-oz)<8.61&&Math.abs(x-ox)<1.415;
export const fallsDeck=datum=>deck-datum;
const channel=[[-28,-68,5.82],[-13,-58,5.7],[-3,-46,5.8],[1,-34,5.42],
 [2,-24,4.59],[1,-17,4.15],[-1,-12.94,3.93],[-1.6,-8.57,3.17],[-1,-5.82,2.63],
 [-.35,-2,2.43],[.14,1.71,2.51],[1.47,6.5,2.57],[2.05,11.8,2.74],
 [2.48,16.5,2.92],[3.67,21,2.9],[5.26,24.4,1.52]];
function margin(x,z){
 let d=1e3;
 for(let j=1;j<channel.length;j++){
  const a=channel[j-1],b=channel[j];
  if(x<Math.min(a[0],b[0])-13||x>Math.max(a[0],b[0])+13||z<Math.min(a[1],b[1])-13||z>Math.max(a[1],b[1])+13)continue;
  const s=x-a[0],t=z-a[1],u=b[0]-a[0],v=b[1]-a[1];
  const k=Math.max(0,Math.min(1,(s*u+t*v)/(u*u+v*v)));
  d=Math.min(d,Math.hypot(s-k*u,t-k*v)-a[2]-k*(b[2]-a[2]));
 }
 return d;
}
const top=[ [6.05,18.83,6.04],[11.61,19.78,6.02],[15.2,23.41,5.66],
 [16.9,30.8,5.57],[13.3,40.1,6.91],[12.17,51.8,6.42],[8.71,63.7,5.79],[7.29,76.1,5.52] ];
function upper(x,z){
 let d=99;
 for(let i=1;i<top.length;i++){
  const a=top[i-1],b=top[i],u=b[0]-a[0],v=b[1]-a[1],px=x-a[0],pz=z-a[1];
  const t=Math.max(0,Math.min(1,(px*u+pz*v)/(u*u+v*v)));
  d=Math.min(d,Math.hypot(px-t*u,pz-t*v)-a[2]-(b[2]-a[2])*t);
 }
 return d;
}
export function overFalls(u,v){
 const x=oz-v,z=u-ox;
 return (x> -24&&x<10&&z> -59&&z<28&&margin(x,z)<-.37)||
  (x>6.86&&x<25&&z>10&&z<63&&upper(x,z)<-.7);
}
export function fallsCut(u,v,h){
 const x=oz-v,z=u-ox,ab=Math.abs(x);
 const feather=(1-ease(30,48,ab))*(1-ease(49,74,Math.abs(z)));
 if(!feather)return h;
 const cut=margin(x,z),rough=.27*Math.sin(1.42*z+.31*x)+.17*Math.sin(2.2*x-.41*z);
 let face=h;
 // The stepped viewing rim stays just below the bridge.
 if(x> -27&&z> -12&&z<40){
  const lip=deck-.248+.163*Math.sin(z*.38+x*.23);
  const blend=ease(-27,-13,x)*(1-ease(16,26,x))*ease(-12,-3,z)*(1-ease(23,40,z));
  face+=blend*(lip-face);
 }
 if(x>3&&z>7){
  const d=upper(x,z);
  const y=deck-2.09+Math.max(0,z-20)*.057;
  const rise=ease(-1.54,1.96,d+rough);
  face+=(y-1.75+4.48*rise-face)*(1-ease(3,9,d))*ease(5,7.6,x);
 }
 if(x< -3.34&&x> -18&&z>2&&z<30){
  const r=Math.abs(x+8.79);
  face+=(deck-.39-face)*(1-ease(5.49,8.13,r))*ease(2,8,z)*(1-ease(22,29,z));
 }
 if(ab<16.7&&Math.abs(z)<4.6)face+=(deck-face)*(1-ease(2.3,4.6,Math.abs(z)))*(1-ease(9.6,16.7,ab));
 if(x<2.77&&z>6&&z<27){
  const brink=ease(-4.3,-1.32,x-.32*rough)*(1.-ease(.94,2.77,x));
  face-=brink*ease(6,12,z)*(1.-ease(22,27,z))*(11.73-rough*1.64);
 }
 if(x>3&&x<11&&z>12&&z<26){
  const bed=ease(12,14,z)*(1-ease(23.5,26,z))*ease(3,5.1,x)*(1-ease(9.3,11,x));
  face+=(deck-3.04-face)*bed;
 }
 if(cut<4.4){
  const bottom=deck-15.12-3.46*ease(0,-12,z)-.04*Math.max(0,-z-12);
  const shape=ease(-1.08,1.22+ease(-10,-28,z),cut+rough);
  face=bottom+(face-bottom)*shape;
 }
 return h+(face-h)*feather;
}
export function fallsClear(u,v,r){
 const x=oz-v,z=u-ox;
 if(u>hutX-17-r&&u<hutX+4+r&&Math.abs(v-hutZ)<5.5+r)return true;
 if(Math.abs(u-7426)<12+r&&Math.abs(v+10112)<10+r)return true;
 if(x< -39-r||x>33+r||z< -73-r||z>71+r)return false;
 if(x> -17-r&&x<21+r&&z> -8-r&&z<29+r)return true;
 return margin(x,z)<1.08+r||x>7&&z>5&&upper(x,z)<.72+r;
}
export function fallScene(cx,cz,put,bodies,stain,base,datum,clear){
 solStops(cx,cz,put,bodies,stain,base,datum,clear);
 if(Math.abs(cx-ox)>370||Math.abs(cz-oz)>370)return;
 for(const tag of ['Deck','Basalt','Moss','Run','Curtain','Fallen','Spray'])put('sol'+tag,ox,deck-datum,oz,1,1,1,-Math.PI/2,1);
 if(Math.abs(cx-ox)>181||Math.abs(cz-oz)>181)return;
 function rail(x0,z0,x1,z1){
  const n=Math.ceil(Math.hypot(x1-x0,z1-z0)*3.8);
  for(let k=0;k<=n;k++){
   const x=ox+z0+(z1-z0)*k/n,z=oz-x0-(x1-x0)*k/n;
   bodies.push(x,z,.123,deck+1.12-datum,0);
   if(k%4===0)stain(x,z,.53,.3,0);
  }
 }
 for(const dir of [-1,1])rail(-9.38,dir*1.298,9.74,dir*1.298);
 rail(-9.38,1.298,-5.61,7.8);
 rail(-5.61,7.8,-3.88,17.5);
 rail(-3.88,17.5,-4.31,23.06);
 rail(-4.31,23.06,-7.69,25.8);
}

// Trees framing the turn onto the footbridge, the shaded bank and the
// opening where the water goes over the lip. Keep both paths passable.
export function gorgeForest(cx,cz,base,put,stain){
 if(Math.abs(cx-ox)>220||Math.abs(cz-oz)>220)return;
 const openings=[
  [4,11.9,4.89,1.83],[2,19.37,-4.42,1.69],[1,23.75,-8.79,.97],
  [0,20.66,3.79,1.46],[5,21.84,10.46,1.81],[2,26,15.26,1.9],
  [1,27.7,12,.93],[4,27.23,25,1.79],[0,24,33,1.33],
  [5,26.8,39.7,1.57],[2,24.77,46.8,2.11],[0,21.58,53.19,1.4],
  [1,21.91,60.34,1.82],[3,17.49,5.93,.7],[1,10.91,7.74,.83],
  [5,-13.76,-5.9,1.74],[2,-17.96,2.54,2.1],[3,-17.53,8.79,.84],
  [2,-18.62,13.63,1.69],[1,-18.1,20.48,1.01],[0,-19.1,28.61,1.46],
  [4,-18.54,36.11,1.73],[3,-23,19,.73],[0,-22,27.84,1.22],
  [2,-2.62,29.4,1.83],[1,1.1,34.5,.93],[4,1.8,39.1,1.6],
  [0,-4.6,40.16,1.28],[5,-.2,45.76,1.5],[2,-6.8,47.5,1.44],
  [1,-.78,53.37,1.07],[0,-8.1,55.85,1.61],[4,-1.28,60.2,1.1],
  [3,-5.7,-6.57,.57],[2,-8.97,-11.73,1.17],[4,8.37,-11.8,1.53]];
 let i=0;
 for(const [tree,x,z,s]of openings){
  const u=ox+z,v=oz-x;
  const h=base(u,v),t=2.398*(i++);
  put('pine'+tree,u,h-.26*s,v,1.14*s,1.19*s,1.14*s,t,.811+.086*Math.cos(t),s*.62,s*22,.81);
  stain(u,v,6.22*s,.66,2);stain(u,v,3.96*s,.71,0);
  stain(u+9.5*s,v-2.14*s,8.54*s,.61,1);
  stain(u+16*s,v-4.1*s,7.12*s,.55,1);
 }
 for(const [x,z,w,d] of [[5.1,1.4,2,8],[7.9,6.6,4,5],[8.3,10.14,4.73,1.65],
      [2.9,28.6,2.56,2.59],[2.52,33.4,3.64,4.91],[-1.75,31.61,3.25,4.31],
      [-7.24,28.04,1.15,4],[-3.,9.83,1.09,5],[-2.8,17.45,.74,5.21],
      [-9.6,-3.81,2,2.1],[15.,4.31,5,1.41],[-17.88,4.14,2.04,4.79],
      [11.2,-7.38,1.95,3],[24.56,20.9,2.83,8.13]]){
  for(let j=0;j<14;j++){
   const t=2.398*(i++),r=Math.sqrt((j+.5)/14);
   const u=ox+z+d*Math.sin(t)*r,v=oz-x-w*Math.cos(t)*r,h=base(u,v);
   if(h<405||overFalls(u,v)||fallsSpan(u,v)||Math.abs(u-ox)<1.92&&Math.abs(v-oz)<11.8)continue;
   const size=.66+.46*Math.cos(1.237*t);
   put((j%4?'sword':'salal')+j%2,u,h-.075,v,size,size*.92,size,t,.77+.147*Math.sin(t));
   stain(u,v,1.44*size,.424,0);
  }
 }
}

// The small terrace lies just inside the Y between the falls trail
// and the upper valley trail. Keep the open middle of the porch clear.
const hutX=8489.84,hutZ=-9787.39,hutBase=609.52;
const signs=[['solMap',7430.31,-10112.88,-.868],['solPointer',7425.34,-10107.17,-.601]];
export function solPad(x,z,h){
 if(x<7438&&x>7329&&z> -10168&&z< -10078){
  // In deep shade the aerial shows stalls on the westbound side of
  // the long centre island. Retain the island and the southern curb.
  const d=Math.abs((z+10130)-(x-7390)*.53);
  const pad=(1.-ease(7.74,15.39,d))*ease(7329,7352,x)*(1.-ease(7417,7425,x));
  const bend=1.-ease(8.94,15.41,Math.hypot(x-7423.48,z+10115.01));
  const fall=Math.max(0,.31+(.627*(x-7427.17)+.779*(z+10110.12))*.1634);
  h+=(605.84-fall-h)*Math.max(pad,bend);
 }
 if(Math.abs(x-hutX)<18&&Math.abs(z-hutZ)<13){
  const u=x-hutX,v=z-hutZ;
  const side=Math.abs(v);
  const room=(1.-ease(3.95,6.98,side))*(1.-ease(2.13,5.74,Math.abs(u)));
  const path=(1.-ease(1.89,4.27,side))*ease(-16.57,-6.11,u)*(1.-ease(0,4,u));
  h+=(hutBase-h)*Math.max(room,path);
 }
 return h;
}
function solStops(cx,cz,put,bodies,stain,base,datum,clear){
 function nurse(dots){
  let j=0;
  for(const [x,z,scale,kind=0]of dots){
   const t=(j++)*2.41,h=base(x,z);
   put('pine'+kind,x,h-.24*scale,z,scale,scale,scale,t,.82+.04*Math.sin(t),scale*.45,scale*20,.83);
   stain(x,z,scale*5.87,.618,2);stain(x,z,scale*3.49,.76,0);
   stain(x+6.7*scale,z-3.2*scale,scale*6.13,.63,1);
   for(let k=1;k<=15;k++){
    const a=k*2.397+t,d=.56+2.83*(k/15)**.68;
    const u=x+d*Math.sin(a),v=z+d*Math.cos(a);
    if(!clear(u,v,.49,1.36))continue;
    const size=.57+.52*(.5+.5*Math.sin(33*d+.295*t));
    put((k%4?'sword':'salal')+(j+k)%2,u,base(u,v)-.094,v,size,size*.84,size,a,.75+.126*Math.sin(a));
    stain(u,v,1.1*size,.414,0);
   }
  }
 }
 if(Math.abs(cx-7425)<196&&Math.abs(cz+10112)<196){
  nurse([[7424.89,-10124.73,1.61,2],[7431,-10119.86,1.79,5],[7436,-10114,1.33,3],
   [7436.73,-10106.57,1.42],[7427.4,-10101.21,1.56,4],[7432,-10095,1.07,5],
   [7444.54,-10104.72,1.79,5],[7442.3,-10098.98,1.13,4],[7436.23,-10088.4,1.49],
   [7447.6,-10091.11,1.58,2],[7450.93,-10095.69,1.91,4],[7454,-10086.87,1.31,1]]);
  for(const [name,x,z,angle]of signs){
   const y=base(x,z);
   put(name,x,y,z,1,1,1,angle,1);
   for(const k of (name==='solMap'?[-.88,.88]:[0])){
    const u=x+k*Math.cos(angle),v=z+k*Math.sin(angle);
    bodies.push(u,v,.155,y+1.53,0);
    stain(u,v,1.14,.6,0);
   }
   stain(x+1.38,z-.66,1.75,.54,1);
  }
 }
 if(Math.abs(cx-hutX)>230||Math.abs(cz-hutZ)>230)return;
 if(Math.abs(cx-hutX)<186&&Math.abs(cz-hutZ)<186)nurse([
  [8475.2,-9789.31,1.64,4],[8481.64,-9791.01,1.88,5],[8487.12,-9793.46,1.33,1],
  [8493.71,-9794.83,1.76],[8498.35,-9791.07,1.98,2],[8496.7,-9785.8,1.19,5],
  [8495.02,-9789.43,1.36,3],[8501.52,-9786.54,1.06],[8505.7,-9789.34,1.71,2],
  [8462.88,-9791.41,1.88,5],[8474.25,-9776.33,1.78,4],[8482.26,-9774.18,1.16,2],
  [8492.55,-9767.36,1.87,1],[8505.41,-9768.17,1.81,2]]);
 const h=hutBase-datum;
 put('solShelter',hutX,h,hutZ,1,1,1,0,1);
 for(const dz of [-1,1]){
  bodies.push(hutX-4.724,hutZ+1.524*dz,.22,h+2.33,0);
  stain(hutX-4.724,hutZ+1.524*dz,1.23,.57,0);
  for(let i=0;i<=10;i++){
   bodies.push(hutX-1.645+i*.33,hutZ+3.721*dz,.179,h+2.32,0);
   bodies.push(hutX-1.53+i*.306,hutZ+2.457*dz,.127,h+1.47,0);
   bodies.push(hutX+1.67,hutZ+i*.371*dz,.21,h+2.21,0);
   bodies.push(hutX-1.67,hutZ+(1.45+.23*i)*dz,.21,h+2.21,0);
  }
 }
 for(let i=0;i<=11;i++)bodies.push(hutX-5.81-.344*i,hutZ-2.17-.046*i,.209,h+.32,0);
 for(let i=-2;i<3;i++){
  stain(hutX,hutZ+1.53*i,3.47,.831,0);
  stain(hutX+1.66,hutZ+1.53*i-.6,3.41,.74,1);
 }
 stain(hutX-3.47,hutZ,2.4,.632,0);
}

// Worn ground around the trail board, shelter opening and river overlook.
// Use the same distance field the tyres and forest shader read.
export function woodsPaths(cx,cz,mask){
 if(cx<7094||cx>8843||cz< -10400||cz> -9440)return;
 function tread(x,z,u,v,r){
  const dx=u-x,dz=v-z,inv=1/(dx*dx+dz*dz);
  const n=2*(r+1.4);
  const x0=Math.max(0,Math.floor(2*(Math.min(x,u)-cx)+512-n));
  const x1=Math.min(1023,Math.ceil(2*(Math.max(x,u)-cx)+512+n));
  const z0=Math.max(0,Math.floor(2*(Math.min(z,v)-cz)+512-n));
  const z1=Math.min(1023,Math.ceil(2*(Math.max(z,v)-cz)+512+n));
  for(let j=z0;j<=z1;j++)for(let i=x0;i<=x1;i++){
   const a=cx+i*.5-256-x,b=cz+j*.5-256-z;
   const t=Math.max(0,Math.min(1,inv*(dx*a+dz*b)));
   const d=Math.hypot(a-dx*t,b-dz*t);
   const k=4*(1024*j+i)+3;
   mask[k]=Math.min(mask[k],Math.max(0,Math.round((d-r+.83)*8)));
  }
 }
 tread(7421,-10116,7427.2,-10110.1,2.32);
 tread(7425.1,-10106.7,7429.8,-10113.,1.19);
 tread(8465,-9786.3,8471,-9785.36,1.01);
 tread(8471,-9785.36,8479.9,-9787.38,1.04);
 tread(8479.7,-9787.38,8490.2,-9787.42,1.52);
 tread(8490.5,-9789.77,8490.5,-9785.04,1.59);
 tread(8545.42,-9744.87,8546.7,-9743.19,2.02);
 tread(8546.7,-9743.19,8559.2,-9741.08,2.09);
 tread(8559.2,-9741.08,8564.08,-9742.02,2.27);
 tread(8564.08,-9742.02,8565.05,-9747.98,2.05);
 tread(8555.3,-9747.2,8568.41,-9748.55,1.28);
}
