import {read,route,islands,texas,canyonRaces,californiaRaces,staircaseRaces,sierra,passage,mesa} from './game.mjs';
import {raceViews} from './race-views.mjs';
import {terrain} from './route-maps.mjs';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {esc,num,viewLink,gallery,parkLine} from './blocks.mjs';
import {locationFor} from './locations.mjs';
import assert from 'node:assert/strict';

const measurements=(area,id)=>JSON.parse(read('game-guide/measurements/'+area+'-'+id+'.json'));
const plans={...measurements('course','plans'),...measurements('island','plans'),...measurements('bend','plans'),...measurements('canyon','plans'),...measurements('california','plans'),...measurements('staircase','plans'),...measurements('sierra','plans'),...measurements('passage','plans'),...measurements('mesa','plans')};
const views={...measurements('course','frames').views,...measurements('island','frames').views,...measurements('bend','frames').views,...measurements('canyon','frames').views,...measurements('california','frames').views,...measurements('staircase','frames').views,...measurements('sierra','frames').views,...measurements('passage','frames').views,...measurements('mesa','frames').views};
const round=v=>+v.toFixed(2);
const line=rows=>'M'+rows.map(r=>r.join(',')).join(' ');
const miles=m=>(m/1609.344).toFixed(2);
const feet=m=>Math.round(m/.3048);

// These are gallery positions on the live lap, independent of the start of
// the walking trail. Stages already carry named, timed sections.
const lapViews={
  JOTR:[[4,'Boulder field'],[7,'Granite divide'],[13,'Valley return']],
  OLYM:[[5,'Short rise'],[9,'Hanging moss'],[15,'Firs']],
  YOSE:[[3,'Meadow edge'],[5,'Cliffs'],[13,'Grass straight']],
  BRCA:[[5,'First pines'],[9,'Lower woods'],[13,'Rock fins']],
  ROMO:[[1,'Lakeside left'],[7,'The bank'],[13,'Far shore']],
  WHSA:[[2,'First crest'],[5,'Dune ridge'],[13,'The basin']],
  GRSM:[[4,'Sunlit bend'],[9,'The return'],[13,'Outer rail']],
  YELL:[[3,'Hillside'],[7,'Upper basin'],[14,'Dragon’s Mouth']],
  ACAD:[[1,'Ocean ledge'],[4,'Headland'],[11,'Coastal bend']],
  REDW:[[3,'Grove'],[9,'Top of the rise'],[15,'Last turn']],
  MORA:[[1,'Meadow'],[5,'Mountain view'],[11,'Hairpin']],
  LAVO:[[2,'Lakeshore'],[6,'Reflection Lake'],[13,'Wetland']],
  SUCR:[[5,'Lava fields'],[7,'Descent'],[15,'Crater']],
  ABBT:[[3,'Lodge'],[7,'Lakeside'],[15,'Boardwalk']],
  AKAK:[[5,'Forest'],[9,'Falls'],[13,'Plank crossing']],
  HILO:[[3,'Seawall'],[7,'Inland turn'],[15,'Wooden booth']],
  MEND:[[5,'Cove'],[9,'Village'],[15,'Pacific turn']],
  EBEY:[[3,'Upper turn'],[7,'Ebey’s Landing'],[15,'Farmhouse']]
};

export function plateFolder(code){
  return sierra[code]||code==='YOSE'?'sierra':passage[code]||code==='OLYM'?'passage':mesa[code]?'mesa':staircaseRaces[code]?'staircase':californiaRaces[code]?'california':canyonRaces[code]?'canyon':texas[code]?'texas':islands[code]?'island':'courses';
}

export function routeView(c){
  const {samples,stage,metres,length,scale}=route(c.code);
  const t=terrain(c.code);
  const group=plateFolder(c.code);
  const x=samples.map(s=>s.x),z=samples.map(s=>s.z),y=samples.map(s=>s.y);
  const [x0,x1,z0,z1,y0,y1]=[Math.min(...x),Math.max(...x),Math.min(...z),Math.max(...z),Math.min(...y),Math.max(...y)];
  const high=y.indexOf(y1),low=y.indexOf(y0);
  const plan=plans[c.code];
  assert(plan&&views[c.code],c.code+' needs measured views and an overhead map');
  // The game view and survey must cover the same rectangle. Preserve
  // the original framing when a short aerial already limits the crop.
  const size=Math.max(x1-x0,(z1-z0)*1.28)*1.22;
  let w=Math.min(size,t.width*t.step),h=Math.min(size/1.28,t.height*t.step);
  const crop=()=>[Math.min(Math.max((x0+x1-w)/2,t.left),t.left+t.width*t.step-w),
    Math.min(Math.max((z0+z1-h)/2,t.top),t.top+t.height*t.step-h)];
  let [left,top]=crop();
  if(plan){
    const dw=plan.width,dh=dw*9/16;
    // Leave room for rounding the camera centre in the capture log.
    const fit=Math.min(1,(dw-2*Math.abs(left+w/2-plan.x))/w,(dh-2*Math.abs(top+h/2-plan.z))/h);
    if(fit<1){
      // A long east–west race can fill a 16:9 capture. If a uniform
      // crop would lose the endpoints, trim just the excess on each
      // axis. The map still uses one pixel scale for both directions.
      const scale=fit-.001;
      const spanX=Math.max(left+w/2-x0,x1-left-w/2)*2;
      const spanZ=Math.max(top+h/2-z0,z1-top-h/2)*2;
      const sx=spanX<w*scale?scale:Math.min(1,(dw-2*Math.abs(left+w/2-plan.x))/w-.001);
      const sz=spanZ<h*scale?scale:Math.min(1,(dh-2*Math.abs(top+h/2-plan.z))/h-.001);
      left+=w*(1-sx)/2;top+=h*(1-sz)/2;
      w*=sx;h*=sz;
    }
  }
  // Mark the exact extrema, start, finish and the first timed sample of
  // each sector even when subsampling a straight for the screen.
  const indices=stage?stage.sectors.map(v=>samples.findIndex(s=>s.station>=v)):[];
  // In a stage the HUD reports remaining survey metres. In a circuit
  // the Watch log counts down the whole 3D race in metres. Its last
  // photograph is on lap three. Use the midpoint of the logged metre,
  // then select the closest point on the exact trace used for this run.
  const tour=views[c.code];
  const shots=[];
  if(tour){
    const trace=readFileSync(new URL('../.work/routes/'+c.code+'.dat',import.meta.url));
    assert.equal(createHash('sha256').update(trace).digest('hex'),tour.trace,'Reshoot '+c.code);
    for(const [id,remaining] of tour.frames){
      const key=stage?'metres':'station';
      const at=stage?metres-remaining-.5:(id.endsWith('-Line')?1:3)*length-(remaining+.5)*scale;
      let i=samples.findIndex(s=>s[key]>=at);
      assert(i>0&&i<samples.length,c.code+' race position '+id);
      if(at-samples[i-1][key]<samples[i][key]-at)i--;
      assert(!shots.length||i>shots.at(-1).i,id+' out of order');
      shots.push({id,i});
    }
  }
  const selected=new Set([0,samples.length-1,high,low,...indices,...shots.map(s=>s.i)]);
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
  if(tour)assert.equal(shots.length,raceViews[c.code].length,c.code+' photo descriptions');
  const frames=shots.map(({i,id},j)=>{
    const title=stage?stage.titles[indices.findLastIndex(j=>j<=i)]:c.trail;
    const dist=miles(samples[i].metres)+' mi';
    return [group+'/stages-'+id.toLowerCase(),'Race view · '+dist,title+' · '+dist+' · '+raceViews[c.code][j]];
  });
  const stations=shots.map(s=>order.indexOf(s.i));
  const camera=frames.length?`<div data-stations="${JSON.stringify(stations)}">${gallery(frames,'race-scenes')}</div>`:'';
  // Stack all the readings in one grid cell to reserve exactly the space
  // required by the longest one, even when the reader changes text size.
  const readings=frames.length?'<p class="race-reading">'+raceViews[c.code].map((s,i)=>
    '<span'+(i?' aria-hidden="true"':'')+'>'+esc(s)+'</span>').join('')+'</p>':'';
  const at=rows[0],last=rows.at(-1);
  const path=line(rows.map(r=>r.slice(0,2))),profile=line(rows.map(r=>r.slice(2,4)));
  const marks=indices.map(i=>order.indexOf(i));
  const names=stage?.titles??[];
  let game='',layers='';
  const credit=esc(t.credit??(t.aerial?'USDA NAIP aerial via USGS The National Map':'Shaded relief from game terrain'));
  if(plan){
    // Project the very same game coordinates as the timing samples. The
    // orthographic capture looks north-up and is wider than the map window.
    const dw=plan.width,dh=dw*9/16,x=plan.x-dw/2,z=plan.z-dh/2;
    assert(x<=left&&z<=top&&x+dw>=left+w&&z+dh>=top+h,'Cropped overhead for '+c.code);
    game=`<image data-overhead="" href="/images/${group}/${c.code.toLowerCase()}-plan.webp" x="${round((x-left)*px)}" y="${round((z-top)*px)}" width="${round(dw*px)}" height="${round(dh*px)}" preserveAspectRatio="none"/>`;
    layers=`<div class="switch" role="group" aria-label="Race map layer">
      <button type="button" data-course-layer="game" aria-pressed="true">Game</button>
      <button type="button" data-course-layer="satellite" aria-pressed="false">${group==='island'?'Satellite':t.aerial?'Aerial':'Elevation'}</button>
    </div>`;
  }
  const map=`<svg class="course-plan" role="img" aria-label="${esc(c.trail)} · ${c.stage?'Starting grid to finish':'One lap from the starting line'}" viewBox="0 0 ${width} ${height}" width="${width}" height="${height}">
    <image href="/${t.folder??'references'}/${t.file}" x="${round((t.left-left)*px)}" y="${round((t.top-top)*px)}" width="${round(t.width*t.step*px)}" height="${round(t.height*t.step*px)}" preserveAspectRatio="none"/>
    ${game}
    <g fill="none" stroke-linecap="round" stroke-linejoin="round">
      <path d="${path}" stroke="#191816" stroke-width="10"/><path d="${path}" stroke="#fff" stroke-width="5"/>
    </g>
    <circle cx="${at[0]}" cy="${at[1]}" r="10.5" fill="#191816" stroke="#fff" stroke-width="4"/>
    ${stage?`<rect x="${last[0]-10}" y="${last[1]-10}" width="20" height="20" fill="#fff" stroke="#111" stroke-width="4"/>`:''}
    <circle class="runner" cx="${at[0]}" cy="${at[1]}" r="13" stroke="#111" stroke-width="4" fill="#ffcf38"/>
  </svg>`;
  const choices=stage?names.map((name,i)=>[marks[i],num(i+1)+' '+name]):[[0,'Start'],...lapViews[c.code].map(([i,label])=>[stations[i],label])];
  if(!stage){
    for(const [i,label] of [[low,'Low point'],[high,'High point']]){
      const at=order.indexOf(i);
      if(at>0&&at<rows.length-1&&!choices.some(([index])=>index===at))choices.push([at,label]);
    }
    choices.sort((a,b)=>a[0]-b[0]);
  }
  choices.push([rows.length-1,stage?'Finish':'End of lap']);
  return `<figure class="route-study" id="profile"${camera?' data-tour=""':''} data-samples="${JSON.stringify(rows)}" data-sectors="${esc(JSON.stringify(marks.map((index,i)=>[index,names[i]])))}">
    ${parkLine(locationFor(c.code)+' · '+(c.stage?c.name:c.trail))}
    <div class="route-chart">
      <div>${map}<div class="map-note course-note">${layers}
        ${plan?'<span data-game-note>In-game overhead · North up</span>':''}
        <span data-map-note${plan?' hidden':''}>${credit.replace(/\.$/,'')} · North up</span></div></div>
      <div class="profile">
        <div class="map-note profile-top"><span>${stage?'Stage':'Lap'}<span class="profile-word"> distance</span> · ${c.miles} mi</span> ${viewLink('this position')}</div>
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
        ${camera?'<div class="camera-wrap">'+camera+'</div>'+readings:`<p>Drag across the elevation profile to follow the route. The highest point is ${feet(y1-y0).toLocaleString('en-US')} ft above the lowest.</p>`}
        <div class="sector-links" role="group" aria-label="Move along the route">${choices.map(([index,label])=>`<button type="button" data-sample="${index}">${esc(label)}</button>`).join('')}</div>
      </div>
    </div>
    ${camera?`<figcaption>Drag along the elevation profile or select a bend on the map to see the nearest race view. Use the arrows to move between captures. The route spans ${feet(y1-y0).toLocaleString('en-US')} ft of elevation.</figcaption>`:''}
  </figure>`;
}
