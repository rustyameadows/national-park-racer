// Each landing uses its own north-up square. Keep the game's trip map
// for travel, then show local distance bars on the aerial and relief views.
import assert from 'node:assert/strict';
import {route} from './game.mjs';
import {num,esc} from './blocks.mjs';
import {pinList,tripSheets} from './atlas.mjs';
import {terrain} from './route-maps.mjs';
import {locationFor} from './locations.mjs';
import {file,seriesIntro,surveyTabs} from './field.mjs';

const raceDistance=({course})=>course.miles+' mi'+(course.stage?'':' × 3');
export const regionalIntro=t=>seriesIntro(t,Object.fromEntries(t.stops.map(s=>
  [s.explore,raceDistance(s)+' · '+s.course.trail]
)));

export function localSheets(t,native,{root,prefix,origin,reliefFor,credit,registration=root+'maps/layers.json'}){
  const draw=mode=>{
    if(mode==='game')return native;
    const relief=mode==='relief';
    const tiles=t.stops.map((s,i)=>{
      const {race}=s;
      const [e,n]=origin(s);
      const {samples}=route(race);
      const m=terrain(race,{itinerary:true});
      const x=samples.map(s=>s.x),z=samples.map(s=>s.z);
      const l=Math.min(...x),r=Math.max(...x),a=Math.min(...z),b=Math.max(...z);
      const {src,bounds:[W,S,E,N]}=reliefFor(s);
      // Crop once, from the intersection, so swapping layers never moves
      // a marker, even where an older elevation survey ends at the ridge.
      const west=Math.max(m.left,W-e),east=Math.min(m.left+m.width*m.step,E-e);
      const north=Math.max(m.top,n-N),south=Math.min(m.top+m.height*m.step,n-S);
      const w=Math.min(east-west,south-north,Math.max(r-l,b-a)*1.20),h=w;
      assert(w>r-l&&h>b-a,s.race+' itinerary crop');
      const left=Math.min(east-w,Math.max(west,(l+r-w)/2));
      const top=Math.min(south-h,Math.max(north,(a+b-h)/2));
      const px=520/Math.max(w,h);
      // Check the final crop after clamping to the edge of the photograph.
      assert(Math.min(l-left,left+w-r,a-top,top+h-b)*px>=12,race+' itinerary marker clipped');
      const at=(u,v)=>[(260+(u-left-w*.5)*px).toFixed(2),(260+(v-top-h*.5)*px).toFixed(2)];
      const corner=relief?at(W-e,n-N):at(m.left,m.top);
      const [dw,dh]=relief?[E-W,N-S]:[m.width*m.step,m.height*m.step];
      const first=at(x[0],z[0]),last=at(x.at(-1),z.at(-1));
      const step=Math.max(1,Math.floor(samples.length/480));
      const ink=samples.filter((_,i)=>i%step===0||i===samples.length-1).map(p=>at(p.x,p.z)).join(' ');
      const bar=[2000,1000,500,200,100,50].find(v=>v*px<=150);
      // Check the complete line, including the two larger end markers.
      // The bar and its caption need about 45 units above the baseline.
      const right=497-Math.ceil(Math.max(74,bar*px));
      const cornerForBar=[[23,490],[right,490],[23,65],[right,65]].find(([u,v])=>
        samples.every(({x,z})=>{
          const a=(x-left)*px-u,b=(z-top)*px-v;
          return a< -19||a>Math.max(74,bar*px)+19||b< -61||b>19;
        }));
      assert(cornerForBar,race+' ruler obscures course');
      const label=s.location+' · '+s.course.trail;
      return `<a class="coast-window" href="/${s.key}/" data-pin="${i}" aria-label="Open ${esc(label)}">
        <svg viewBox="0 0 520 520" role="img" aria-label="${esc(label)} · north up">
          <image href="${relief?src:'/'+m.folder+'/'+m.file}" x="${corner[0]}" y="${corner[1]}" width="${dw*px}" height="${dh*px}" preserveAspectRatio="none"/>
          <polyline points="${ink}" fill="none" stroke="#181818" stroke-width="10" stroke-linejoin="round"/>
          <polyline points="${ink}" fill="none" stroke="white" stroke-width="5" stroke-linejoin="round"/>
          <circle cx="${first[0]}" cy="${first[1]}" r="9" fill="white" stroke="#111" stroke-width="4"/>
          ${s.course.stage?`<rect x="${last[0]-9}" y="${last[1]-9}" width="18" height="18" stroke="#111" stroke-width="4" fill="white"/>`:''}
          <g transform="translate(${cornerForBar.join(' ')})" fill="white" stroke="#171717" paint-order="stroke">
            <path d="M0 -7V0H${bar*px}V-7" fill="none" stroke="#171717" stroke-width="7"/>
            <path d="M0 -7V0H${bar*px}V-7" fill="none" stroke="white" stroke-width="4"/>
            <text x="0" y="-15" stroke-width="5" font-size="25">${bar>=1000?bar/1000+' km':bar+' m'}</text>
          </g>
        </svg>
        <small>${num(s.n)} &nbsp; ${esc(s.compact)}</small><strong>${esc(s.course.trail)}</strong>
      </a>`;
    }).join('');
    return `<div class="map-pair local-map park-stops"><div class="coast-windows">${tiles}</div>
      ${pinList(t,undefined,s=>' · '+raceDistance(s))}</div>
      <p class="survey-credits">Each park has its own scale. North is up. Circles mark the start, squares the finish of each stage. ${credit(relief)}. ${file(registration,'Map registration')}</p>`;
  };
  return tripSheets(t,prefix,[['game','Game map'],['satellite','Aerial'],['relief','Elevation']],draw);
}

export function localSurvey(code,race,{root,studies,lines,measured,image,reliefFor}){
  assert.equal(studies[code].length,lines[code].length);
  return surveyTabs(lines[code].map(({title,profile,start,length,ring},rank)=>{
    const [direction,sheet,summary,labels]=studies[code][rank];
    const key=code.toLowerCase()+'-'+(rank+1);
    const points=profile.map(([s,e,n,h],i)=>[s,e,n,h,rank?null:measured.courses[race].heights_m[i],s,title]);
    const moments=labels.map(([at,title,note])=>{
      const i=points.reduce((j,p,k)=>Math.abs(p[0]-at)<Math.abs(points[j][0]-at)?k:j,0);
      const here=points[i][0];
      assert(Math.abs(at-here)<=10.1,key+' '+title);
      return {i,title,note,source:`profiles/options.json ${code} · ${here} m`};
    });
    const map=image(sheet),relief=reliefFor(code,rank);
    for(const {bounds:[w,s,e,n]} of [map,relief])
      assert(points.every(([,x,y])=>x>w&&x<e&&y>s&&y<n),key+' outside imagery');
    assert.equal(points.at(-1)[0],length);
    return {key,root,grid:0,surface:rank?null:'Track',label:rank?'Alternate study':'Playable race',
      spec:{name:title,structures:[],start,direction,end:!ring},points,listing:{summary},moments,map,relief,
      distance:length,count:points.length,measurements:root+'profiles/options.json'};
  }),locationFor(code));
}
