import {read} from './game.mjs';
import {viewLink,parkLine} from './blocks.mjs';
import {locationFor} from './locations.mjs';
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

// The local NAIP export is a 640 × 480 m window at 40 cm per pixel.
// No independent fits. A metre in every line maps to the same metre on
// the photograph. Even the zooms change only the viewBox of this one map.
const branches=['sand','jump'].map(key=>read('geography/'+key+'.csv').trim().split(/\r?\n/).slice(1)
  .map(row=>row.split(',').slice(1,3).map(Number)));
const position=([x,y])=>[x-576225,3764340-y];
const path=(points,closed=false)=>{
  const coords=points.map(position);
  assert(coords.every(([x,y])=>x>0&&x<640&&y>0&&y<480));
  return 'M'+coords.map(([x,y])=>x.toFixed(2)+','+y.toFixed(2)).join(' ')+(closed?'Z':'');
};
const focus=[
  ['Whole loop','0 0 640 480','The start is at the southeast corner. The circuit runs counterclockwise around the rock formations.'],
  ['Sand lane','111 57 192 144','The sand lane branches off the north side of the loop and rejoins it after 152 metres of trail progress.'],
  ['Wind jump','40 212 192 144','The wind lane cuts inside the western bend. The jump spans trail stations 926 to 969 metres.']
];
const [x,y]=position(adjusted[0]);
export function trace(){
  return `<figure class="trace" id="hidden-valley" data-search="Hidden Valley aerial" data-line="both">
    ${parkLine(locationFor('JOTR'))}
    <div class="trace-controls"><div class="switch" role="group" aria-label="Visible lines">
      ${[['none','Photo'],['survey','Trail'],['course','Race'],['both','Both']].map(([key,label])=>`<button type="button" data-trace="${key}" aria-pressed="${key==='both'}">${label}</button>`).join('')}
    </div><span class="aerial-title"><span class="map-note">Hidden Valley · North up</span>${viewLink('this aerial view')}</span></div>
    <div class="trace-frame">
      <svg class="ground" role="img" aria-label="Hidden Valley from the air with the original trail, racing line and two alternate lanes" viewBox="0 0 640 480" fill="none" stroke-linejoin="round">
        <image href="/references/valley.jpg" width="640" height="480"/>
        <defs>
          <path id="race-route" d="${path(adjusted.filter((_,i)=>i%3===0),true)}"/>
          <path id="nps-route" d="${path(orig,true)}"/>
          <path id="lanes" d="${branches.map(p=>path(p)).join(' ')}"/>
        </defs>
        <g class="course">
          <use href="#race-route" stroke="#241d10" stroke-width="6.5"/>
          <use href="#race-route" stroke="#ffce45" stroke-width="4.5"/>
          <use href="#lanes" stroke="#151515" stroke-width="5.4"/>
          <use href="#lanes" stroke="#79e7fa" stroke-width="3.3"/>
          <circle cx="${x}" cy="${y}" r="6" fill="#151515" stroke="#fff" stroke-width="2"/>
        </g>
        <g class="survey" stroke-dasharray="5 4">
          <use href="#nps-route" stroke="#151515" stroke-width="3.4"/>
          <use href="#nps-route" stroke="#fff" stroke-width="2.1"/>
        </g>
      </svg><div class="scale-mark"><span>100 m</span></div>
    </div>
    <div class="overlay-key"><span class="survey">Park Service trail</span><span class="course">Race line</span><span class="course lane">Alternate lanes</span></div>
    <div class="switch trace-focus" role="group" aria-label="View a section of the loop">${focus.map(([label,box,detail],i)=>`<button type="button" data-view="${box}" data-caption="${detail}" aria-pressed="${!i}">${label}</button>`).join('')}</div>
    <figcaption aria-live="polite">${focus[0][2]}</figcaption>
  </figure>`;
}
