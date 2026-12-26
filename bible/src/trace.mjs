import {read} from './game.mjs';
import assert from 'node:assert/strict';

// A plan view of the source points in the same UTM 11N frame as line.csv.
// This local illustration uses the GRS80 ellipsoid and a null datum shift.
function project([lon,lat]){
  const rad = Math.PI/180, phi=lat*rad, lambda=(lon+117)*rad;
  const a=6378137, f=1/298.257222101, e=f*(2-f), ep=e/(1-e);
  const u=Math.sin(phi), v=Math.cos(phi), t=Math.tan(phi);
  const N=a/Math.sqrt(1-e*u*u), T=t*t, C=ep*v*v, A=lambda*v;
  const M=a*((1-e/4-3*e**2/64-5*e**3/256)*phi-
    (3*e/8+3*e**2/32+45*e**3/1024)*Math.sin(2*phi)+
    (15*e**2/256+45*e**3/1024)*Math.sin(4*phi)-35*e**3/3072*Math.sin(6*phi));
  return [500000+.9996*N*(A+(1-T+C)*A**3/6+(5-18*T+T*T+72*C-58*ep)*A**5/120),
    .9996*(M+N*t*(A*A/2+(5-T+9*C+4*C*C)*A**4/24+(61-58*T+T*T+600*C-330*ep)*A**6/720))];
}
const orig=JSON.parse(read('geography/hidden-valley.geojson')).features[0].geometry.coordinates.map(project);
const adjusted=read('geography/line.csv').trim().split(/\r?\n/).slice(1).map(row=>row.split(',').slice(1,4).map(Number));
function distance(rows) {
  return rows.reduce((a,pt,i)=>a+Math.hypot(...pt.map((p,j)=>p-rows[(i+1)%rows.length][j])),0);
}
export const rawDistance=distance(orig),raceDistance=distance(adjusted);
assert(Math.abs(rawDistance-1366.84)<1 && Math.abs(raceDistance-1315.54)<1);
const all=orig.concat(adjusted);
const x0=Math.min(...all.map(p=>p[0])),y0=Math.min(...all.map(p=>p[1]));
const w=Math.max(...all.map(p=>p[0]))-x0,h=Math.max(...all.map(p=>p[1]))-y0;
const path=points=>'M'+points.map(([x,y])=>(x-x0).toFixed(1)+','+(y0+h-y).toFixed(1)).join(' ')+'Z';
export function trace(){
  return `<figure class="trace" data-line="both">
    <svg role="img" aria-label="Hidden Valley trail and its smoother racing line at the same scale" viewBox="-10 -10 ${w+20} ${h+20}" fill="none" stroke-linejoin="round">
      <path class="survey" stroke="#888" stroke-dasharray="4 3" stroke-width="2" d="${path(orig)}"/>
      <path class="course" stroke="currentColor" stroke-width="2" d="${path(adjusted.filter((_,i)=>i%4===0))}"/>
    </svg>
    <figcaption>Hidden Valley · North up
    <div class="switch" role="group" aria-label="Route comparison">
      <button data-trace="survey" aria-pressed="false">Trail</button>
      <button data-trace="both" aria-pressed="true">Both</button>
      <button data-trace="course" aria-pressed="false">Race</button>
    </div></figcaption>
  </figure>`;
}
