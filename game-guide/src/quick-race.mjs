import {read,route} from './game.mjs';
import {parkPair,photos} from './park-view.mjs';
import {soloFilm} from './course-film.mjs';
import {section as h,icon,esc,parkLine} from './blocks.mjs';
import {terrain} from './route-maps.mjs';
import {raceViews} from './race-views.mjs';
import {locationFor} from './locations.mjs';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';

const frames=JSON.parse(read('game-guide/measurements/course-frames.json')).views;
const fits=JSON.parse(read('game-guide/measurements/park-trails.json'));
const hash=data=>createHash('sha256').update(data).digest('hex');
const labels={
  ROMO:{
    card:13,
    view:[2,'At the water’s edge','The trees meet the water on the far shore. In the race, the open strip of lake on the left gives you a clear view of the karts coming out of the bend.'],
    poster:'02-entry',clips:['Into the lakeside bend','Under the firs'],
    title:'Around Bear Lake',
    study:'Three trail segments form the ring around Bear Lake. The paved approach ends outside the lap. Follow the counterclockwise line with the water on the left, especially where the shore disappears behind the trees.',
    detail:'The opening left rounds off the corner at the water’s edge. The next pickup row falls right at the turn.',
    race:'Start in the back row to see how the pack fits through the first left. The posts on the bank stay visible when snow washes out the far shore.'
  },
  WHSA:{
    card:5,
    view:[12,'The blue trail marker','The park uses a blue marker with a club symbol for Dune Life. Look to the right of the kart. The same mark sits high enough to read before you can see the road beyond the crest.'],
    poster:'01-entry',clips:['First pickup row','Over the dunes'],
    title:'Where the trail closes',
    study:'The mapped path closes its loop before the walk back to the parking area. The race leaves out those last 182 metres. Its posts follow one survey of the dunes, which shift with the wind.',
    detail:'The route makes a tight right at a crest. Look at the short space between the two lines as the kart turns over the top.',
    race:'Choose Gypsum drift for a run with less contrast. The dark posts and blue club markers show where the road drops over the next crest.'
  },
  YELL:{
    card:0,
    view:[14,'Dragon’s Mouth Spring','The opening in the rock sits straight ahead on the descent. The road turns right just short of it. Use the timber rail on the inside to judge the turn when steam covers the opening.'],
    poster:'04-middle',clips:['Past the pools','The turn at the cave'],
    title:'The outer boardwalk',
    study:'The Mud Volcano lap joins the upper circuit to the northern walk past Dragon’s Mouth Spring. The inner crossover and the short walks to viewpoints stay off the racing line. Two trail ends less than a metre apart meet on the loop.',
    detail:'The largest change comes at the tight turn near the spring. The kart road rounds the tip of the bend before the final straight.',
    race:'Try the turn below the spring in Steam. Follow the rail into the right turn and look past the plume for the flags over the last pickups.'
  },
  ACAD:{
    card:1,
    view:[3,'The edge of Great Head','The photograph looks back toward Sand Beach. The race camera faces out over the headland. Both views open up between the pines, with the water well below the trail.'],
    poster:'01-middle',clips:['Above the Atlantic','Back inland through the flags'],
    title:'The long way around Great Head',
    study:'The race follows the long outer walk around the headland. Four unnamed segments in the federal trail map join at the junctions described by the park. The steps from the beach, the parking spur and the shorter inland connection sit outside the lap.',
    detail:'The race smooths the change of direction just beyond the exposed ledge. From the kart, the next bend comes into view as the road drops away.',
    race:'Set a Time Trial in fair weather, then try Sea fog. Watch where the horizon disappears on the exposed ledge and use the outside lamps to judge the turn.'
  },
  MORA:{
    card:6,
    view:[5,'Across the Nisqually valley','The photograph follows the glacier down the valley. The Watch camera pulls farther back, keeping the road and the karts in the bottom of the frame as the summit comes into view.'],
    poster:'03-middle',clips:['The meadow start','Mount Rainier comes into view'],
    title:'The turn below the vista',
    study:'Three connected trail segments make the Nisqually Vista loop. The shared approach from the parking area stays out of the race. The sharpest change comes after the open view of Mount Rainier, where the path doubles back across the slope.',
    detail:'The race turns across the inside of the hairpin. The short stretch of trail beyond the new apex is easy to miss at the scale of the full loop.',
    race:'Choose Watch for the wide shot of Rainier on lap one. On the next lap the chase camera stays with the kart, so you can see how quickly the rail arrives after the viewpoint.'
  },
  LAVO:{
    card:3,
    view:[6,'Reflection Lake from the shore','The park photograph looks across the ice toward Lassen Peak and Chaos Crags. The race follows the open water. A gap in the trees on the far bank lets you see where the shoreline bends.'],
    poster:'04-entry',clips:['Along Reflection Lake','The curve beside the water'],
    title:'Two walks, one lap',
    study:'The lap follows the outside edges of the Reflection Lake and Lily Pond walks. A mapped 12-metre link joins them. The shared interior path and the spur to the trailhead drop out, leaving a single clockwise loop.',
    detail:'At the change from open shore to forest the two lines separate. The race widens the turn to bring the kart into the shade in one sweep.',
    race:'Try Lake mist on the first lap. Follow the rail along the shore, then pick up the lamps under the canopy as the track leaves the lake.'
  }
};

const photograph=(code,i)=>'courses/stages-'+frames[code].frames[i][0].toLowerCase();
export const raceCard=code=>photograph(code,labels[code].card);
export const raceFilm=c=>soloFilm(c,labels[c.code]);

export function parkComparison(c){
  const [index,title,observation]=labels[c.code].view;
  return parkPair(c.code,title,observation,photos[c.code],photograph(c.code,index),raceViews[c.code][index]);
}

export function trailStudy(c){
  const {code}=c,fit=fits[code],item=labels[code],t=terrain(code);
  const {samples}=route(code),focus=samples[fit.focus];
  const raw='geography/tour/routes/'+code;
  const study=JSON.parse(read(raw+'.json'));
  assert.equal(hash(read(raw+'.geojson')),fit.source,code+' trail');
  assert.equal(hash(readFileSync(new URL('../.work/routes/'+code+'.dat',import.meta.url))),fit.trace,code+' lap');
  const xs=samples.map(s=>s.x),zs=samples.map(s=>s.z);
  const extent=k=>Math.max(...k)-Math.min(...k);
  const centre=k=>(Math.max(...k)+Math.min(...k))/2;
  const span=Math.max(extent(xs),extent(zs))*1.20;
  const side=Math.max(66,fit.maxBack*7);
  const dx=(fit.mark[0]+focus.x)/2,dz=(fit.mark[1]+focus.z)/2;
  const ink=p=>'M'+p.map(([x,z])=>x.toFixed(2)+' '+z.toFixed(2)).join(' ');
  const original=ink(fit.trail);
  const line=ink(samples.filter((s,i)=>!(i%4)||i===samples.length-1).map(s=>[s.x,s.z]));
  const shown=(cx,cz,w)=>[cx-w/2,cz-w/2,w,w].map(x=>+x.toFixed(2)).join(' ');
  const layer=(x,z,w,close)=>{
    const r=w/480;
    const length=close?10:w>700?100:50;
    const label=close?'Detail at '+Math.round(focus.metres)+' metres':'Complete lap';
    const view=shown(x,z,w);
    const frame=!close?`<rect x="${dx-side/2}" y="${dz-side/2}" width="${side}" height="${side}" stroke-width="${5*r}" stroke="#111"/><rect x="${dx-side/2}" y="${dz-side/2}" width="${side}" height="${side}" stroke-width="${2.6*r}" stroke="white"/>`:'';
    return `<div><svg class="trail-map" role="img" aria-label="${esc(label+' · '+c.trail)}" viewBox="${view}">
       <image href="/${t.folder??'references'}/${t.file}" x="${t.left}" y="${t.top}" width="${t.width*t.step}" height="${t.height*t.step}" preserveAspectRatio="none"/>
       <g stroke-linejoin="round" stroke-linecap="round" fill="none">
         <path d="${line}" stroke="#191816" stroke-width="${r*8}"/><path d="${line}" stroke="#fff" stroke-width="${r*4}"/>
         <path d="${original}" stroke="#191816" stroke-width="${r*6}" stroke-dasharray="${r*7} ${r*9}"/>
         <path d="${original}" stroke="#ffcf38" stroke-width="${r*3.5}" stroke-dasharray="${r*7} ${r*9}"/>
         ${frame}
       </g>
       <g transform="translate(${x-w*.45},${z+w*.44})"><path d="M0 0H${length}" stroke="#171717" stroke-width="${r*6}"/><path d="M0 0H${length}" stroke="white" stroke-width="${r*3}"/>
       <text y="${-9*r}" fill="white" stroke="#1b1b1b" stroke-width="${3*r}" paint-order="stroke" font-size="${r*17}">${length} m</text></g>
     </svg><span>${close?`<a href="?metres=${focus.metres.toFixed(2)}#profile">See this turn · ${(focus.metres/1609.344).toFixed(2)} mi ${icon('next')}</a>`:'Full lap · North up'}</span></div>`;
  };
  const legend=`<div class="lap-legend"><span>Race</span><span>Park trail</span></div>`;
  const fig=`<figure class="lap-fit" id="trail-detail" data-search="Trail and race">${parkLine(locationFor(code))}${legend}
    <div class="lap-pair">${layer(centre(xs),centre(zs),span,false)}${layer(dx,dz,side,true)}</div>
    <figcaption>${esc(item.detail)} At the widest gap the mapped trail is ${Math.round(fit.maxBack/.3048)} ft from the racing line.</figcaption>
    <p class="survey-credits">USDA NAIP aerial imagery via USGS · <a href="${esc(study.url)}">National Park Service trail guide</a></p></figure>`;
  return h(item.title,item.study,fig);
}
export const trial=(code)=>labels[code].race;
export const trailRefs=code=>['geography/tour/README.md','geography/tour/routes/'+code+'.json','geography/tour/routes/'+code+'.geojson','geography/tour/fit.py','game-guide/measurements/park-trails.json','game-guide/measurements/course-photos.json','game-guide/measurements/course-films.json','game-guide/tools/CourseAtlas.swift'];
