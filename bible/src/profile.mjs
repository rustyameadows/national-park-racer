import {route} from './game.mjs';
import {terrain} from './route-maps.mjs';
import {esc,num,viewLink} from './blocks.mjs';
import assert from 'node:assert/strict';

const round=v=>+v.toFixed(2);
const line=rows=>'M'+rows.map(r=>r.join(',')).join(' ');
const miles=m=>(m/1609.344).toFixed(2);
const feet=m=>Math.round(m/.3048);

export function routeView(c){
  const {samples,stage,metres}=route(c.code);
  const t=terrain(c.code);
  const x=samples.map(s=>s.x),z=samples.map(s=>s.z),y=samples.map(s=>s.y);
  const [x0,x1,z0,z1,y0,y1]=[Math.min(...x),Math.max(...x),Math.min(...z),Math.max(...z),Math.min(...y),Math.max(...y)];
  const high=y.indexOf(y1),low=y.indexOf(y0);
  const size=Math.max(x1-x0,(z1-z0)*1.28)*1.22;
  const w=Math.min(size,t.width*t.step),h=Math.min(size/1.28,t.height*t.step);
  const left=Math.min(Math.max((x0+x1-w)/2,t.left),t.left+t.width*t.step-w);
  const top=Math.min(Math.max((z0+z1-h)/2,t.top),t.top+t.height*t.step-h);
  // Mark the exact extrema, start, finish and the first timed sample of
  // each sector even when subsampling a straight for the screen.
  const indices=stage?stage.sectors.map(v=>samples.findIndex(s=>s.station>=v)):[];
  const selected=new Set([0,samples.length-1,high,low,...indices]);
  const step=Math.ceil(samples.length/740);
  for(let i=0;i<samples.length;i+=step)selected.add(i);
  const order=[...selected].sort((a,b)=>a-b);
  assert(left>=t.left&&top>=t.top&&left+w<=t.left+t.step*t.width&&top+h<=t.top+t.step*t.height,'Incomplete backdrop for '+c.code);
  const px=Math.min(800/w,625/h);
  const width=round(w*px),height=round(h*px);
  const rows=order.map(i=>{
    const s=samples[i];
    return [round((s.x-left)*px),round((s.z-top)*px),round(s.metres/metres*800),round(110-94*(s.y-y0)/(y1-y0)),round(s.metres),feet(s.y-y[0])];
  });
  assert(rows.every(([x,z,t,y,d])=>[x,z,t,y,d].every(Number.isFinite)&&x>0&&z>0&&x<width&&z<height),c.code);
  const at=rows[0],last=rows.at(-1);
  const path=line(rows.map(r=>r.slice(0,2))),profile=line(rows.map(r=>r.slice(2,4)));
  const marks=indices.map(i=>order.indexOf(i));
  const names=stage?.titles??[];
  const map=`<svg class="course-plan" role="img" aria-label="${esc(c.trail)} · ${c.stage?'Starting grid to finish':'One lap from the starting line'}" viewBox="0 0 ${width} ${height}" width="${width}" height="${height}">
    <image href="/${t.folder??'references'}/${t.file}" x="${round((t.left-left)*px)}" y="${round((t.top-top)*px)}" width="${round(t.width*t.step*px)}" height="${round(t.height*t.step*px)}" preserveAspectRatio="none"/>
    <g fill="none" stroke-linecap="round" stroke-linejoin="round">
      <path d="${path}" stroke="#191816" stroke-width="10"/><path d="${path}" stroke="#fff" stroke-width="5"/>
    </g>
    <circle cx="${at[0]}" cy="${at[1]}" r="10.5" fill="#191816" stroke="#fff" stroke-width="4"/>
    ${stage?`<rect x="${last[0]-10}" y="${last[1]-10}" width="20" height="20" fill="#fff" stroke="#111" stroke-width="4"/>`:''}
    <circle class="runner" cx="${at[0]}" cy="${at[1]}" r="13" stroke="#111" stroke-width="4" fill="#ffcf38"/>
  </svg>`;
  const choices=stage?names.map((name,i)=>[marks[i],num(i+1)+' '+name]):[[0,'Start'],[order.indexOf(low),'Low point'],[order.indexOf(high),'High point']];
  choices.push([rows.length-1,stage?'Finish':'End of lap']);
  return `<figure class="route-study" id="profile" data-samples="${JSON.stringify(rows)}" data-sectors="${esc(JSON.stringify(marks.map((index,i)=>[index,names[i]])))}">
    <div class="route-chart">
      <div>${map}<div class="map-note">${t.aerial?'USDA NAIP aerial via USGS The National Map':'Shaded relief from game terrain'} · North up</div></div>
      <div class="profile">
        <div class="map-note profile-top">${stage?'Stage':'Lap'} distance · ${c.miles} mi ${viewLink('this position')}</div>
        <strong class="station">${esc(names[0]??'Start')}</strong>
        <div class="readout"><span data-distance>0.00 mi</span> <span data-rise>Level with start</span></div>
        <div class="elevation">
          <svg viewBox="0 0 800 128" preserveAspectRatio="none" role="img" aria-label="Elevation profile · ${feet(y1-y0)} feet from lowest to highest">
            <path d="${profile}L800,127 0,127Z" fill="#ececec"/>
            <path d="${profile}" stroke="#141414" fill="none" vector-effect="non-scaling-stroke" stroke-width="1.8"/>
            <path class="needle" d="M0 0V128" stroke="#111" stroke-width="1.5" vector-effect="non-scaling-stroke"/>
          </svg>
          <input type="range" min="0" max="1000" value="0" aria-label="Distance along ${esc(c.trail)}">
        </div>
        <div class="route-ends"><span>0 mi</span><span>${miles(metres)} mi</span></div>
        <p>Drag across the elevation profile to follow the route. The highest point is ${feet(y1-y0).toLocaleString('en-US')} ft above the lowest.</p>
        <div class="sector-links" role="group" aria-label="Move along the route">${choices.map(([index,label])=>`<button type="button" data-sample="${index}">${esc(label)}</button>`).join('')}</div>
      </div>
    </div>
  </figure>`;
}
