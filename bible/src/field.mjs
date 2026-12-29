import assert from 'node:assert/strict';
import {read,regions} from './game.mjs';
import {section as h,esc,icon,num,viewLink,gallery,parkLine} from './blocks.mjs';
import {stopLocation,locationFor} from './locations.mjs';
import {parkPair} from './park-view.mjs';
import {related} from './atlas.mjs';

const root='geography/fieldwork/blue-ridge/';
const get=name=>JSON.parse(read(root+name));
const {stops,lines,visits:labels}=get('fieldbook.json');
const options=get('options.json');
const images=get('data/photos.json').photos;
const {aerial}=get('data/rasters.json');
const {grids}=get('terrain/grids.json');
const path=key=>'/field/plates/'+key+'.webp';
const miles=m=>(m/1609.344).toFixed(2);
const format=v=>Math.round(v).toLocaleString('en-US');
const round=v=>Math.round(v*100)/100;
const draw=points=>'M'+points.map(v=>v.join(',')).join(' ');
export const file=(src,name)=>`<a href="https://github.com/rustyameadows/national-park-racer/blob/main/${src}" target="_blank" rel="noreferrer">${esc(name)} ${icon('out')}</a>`;
export const studyFor=id=>stops[id];
const alternatives={
  'skyline-drive':'The race climbs through Marys Rock. In Explore, High crest reaches the Thorofare overlooks, with a longer descent toward Skyland.',
  'peaks-of-otter':'The game widens the lakeside trail to fit the field and keeps both crossings. Try the longer Fallingwater descent from the Parkway in Explore.',
  'linn-cove-viaduct':'The race runs south across the long viaduct. The Pilot Ridge guide starts farther north and crosses a series of shorter spans.',
  'great-smoky-mountains':'Fighting Creek keeps the three-lap finish. Roaring Fork is an untimed drive over eight crossings. The full Cades Cove loop has a separate start.'
};
export const researchRefs=id=>['docs/road-trips/research/'+(id??'trip/blue-ridge-run')+'/brief.md',root+'README.md',root+'METHOD.md',root+'data/photos.json',root+'data/rasters.json',
  ...(id?[root+stops[id].study,root+'maps/'+id+'.geojson',root+'maps/explore.geojson',...(id==='great-smoky-mountains'?[root+'cove/README.md',root+'cove/skyline.csv']:[]),...stops[id].pair.map(k=>root+'profiles/'+k+'.csv')]:[])];

const caption={
  buck:'Buck Hollow at dawn · NPS / Neal Lewis',
  tunnel:'Marys Rock Tunnel · NPS / Katy Cain',
  peaks:'Abbott Lake from Sharp Top · Gary Johnson / FHWA · National Archives 7717423',
  linn:'Linn Cove Viaduct · National Park Service, October 2024',
  ownby:'John Ownby Cabin · NPS / Andrea Walton, January 2018',
  bridge:'Fighting Creek Nature Trail bridge · NPS / Andrea Walton, January 2018'
};
const credit=keys=>`<div class="survey-credits">Photograph${keys.length>1?'s':''} · ${keys.map(k=>`<a href="${esc(images[k].page)}" target="_blank" rel="noreferrer">${esc(images[k].title)} ${icon('out')}</a>`).join(' · ')}</div>`;
const mojaveCards={
  JOTR:['courses/jotr-0','Joshua trees at the entrance to Hidden Valley'],
  AMBO:['field/ambo','The two pale patches inside Amboy Crater'],
  KELS:['field/kels','The high ridge above Kelso Dunes'],
  ARTD:['field/artd','Bands of green and violet at Artists Palette']
};
export function seriesIntro(t,cards={},arrivals={}){
  return `<nav class="field-itinerary" aria-label="Four races and Explore areas">${t.stops.map(s=>{
      const p=stops[s.id],area=regions[s.explore];
      const [still,alt]=mojaveCards[s.race]??[area?'parks/'+s.explore:'flight/'+s.explore.toLowerCase()+'-air',s.course.trail];
      return `<a href="/${s.key}/"><div><img src="/images/${still}.webp" width="3840" height="2160" loading="lazy" alt="${esc(alt)}"></div>
        ${parkLine(s.location,s.name)}<small>${num(s.n)} &nbsp; ${s.course.stage?'Stage':'Circuit'} · ${arrivals[s.explore]?arrivals[s.explore].length+' starts':area?area.atlas.stops.length+' starts':'Walking loop'}</small>
        <strong>${esc(s.id==='skyline-drive'?'Skyline Drive':s.name)}&nbsp;${icon('next')}</strong>
        <span>${esc(cards[s.explore]??p.card)}</span></a>`;
    }).join('')}</nav>`;
}
export function tripStudy(){
  return h('Between races',
    'Choose Next after a finish to keep the same drivers and rules. The next stop appears while the game loads. Each race starts a fresh clock. The trip time adds the finishes for each seat and leaves out travel.',
    gallery([
      ['menus/shen-record','Skyline Drive · Choose the next race or stay to explore.'],
      ['menus/abbt-arrival','Stop 2 · Abbott Lake, Virginia.'],
      ['menus/linn-arrival','Stop 3 · Linn Cove, North Carolina.'],
      ['menus/grsm-split-record','Fighting Creek · Four race times added separately for each driver.']
    ]),
    'Trying a race again replaces that result. Start halfway through the itinerary and only the races you finish count. Going back to the desk ends the run.',
    'In solo play, choose Explore here to stay at a stop. On the trip map, rotate the terrain or follow the elevation profile to see where the road leaves the ground.',
    `<div class="world-links">${related('world/field-guide','How we research a place')}${file(researchRefs()[0],'Route decisions')}</div>`,
    `<div class="survey-credits">All four views come from the game. Open a course for the original photographs, measured profiles and other routes.</div>`);
}

function data(key){
  const spec=options[key], listing=lines[key], map=aerial[listing.aerial], relief=grids[listing.terrain];
  const points=read(root+'profiles/'+key+'.csv').trim().split('\n').slice(1).map(line=>{
    const a=line.split(',');
    assert.equal(a.length,16);
    // Local distance, E, N, ground, separate chart or chord, axis, inspection label.
    return [+a[0],+a[2],+a[3],+a[4],a[15]?+a[15]:null,+a[1],a[14]];
  });
  const count=points.length,distance=points.at(-1)[0];
  const moments=listing.moments.map(m=>{
    const i=points.findIndex(p=>p[5]===m.at);
    assert(i>=0,key+' · '+m.title);
    return {...m,i};
  });
  return {key,spec,listing,map,relief,points,count,distance,moments};
}

function numeric(file){
  return read(root+file).trim().split('\n').slice(1).map(row=>row.split(',').map(Number));
}
const decks=numeric('deck/sections.csv');
function elevation(s){
  const {key,points,distance}=s;
  const separate=key==='viaduct'?decks.map(([at,,,,height])=>[at-s.spec.start,height]):
    points.filter(p=>p[4]!==null).map(p=>[p[0],p[4]]);
  const ground=points.map(p=>[p[0],p[3]]);
  const heights=ground.concat(separate).map(r=>r[1]);
  const lo=Math.floor(Math.min(...heights)),hi=Math.ceil(Math.max(...heights));
  const graph=rows=>draw(rows.map(([at,h])=>[round(800*at/distance),round(121-110*(h-lo)/(hi-lo))]));
  const profile=graph(ground);
  const span=separate.length;
  const label=s.surface??{fighting:'Game chart',tunnel:'Portal estimate',viaduct:'Laser fit'}[key];
  const bands=s.spec.structures.map(([a,b])=>{
    const x=v=>round(800*((v-s.spec.start+distance)%distance)/distance);
    return `<rect x="${x(a)}" width="${x(b)-x(a)}" y="0" height="130" fill="#ddd" opacity=".55"/>`;
  }).join('');
  return `<div class="survey-profile">
    <div class="survey-key"><span>Ground</span>${span?`<span class="ink-key">${label}</span>`:''}${bands?'<span class="zone-key">Study area</span>':''}</div>
    <div class="survey-graph"><small>${format(hi)} m</small><small>${format(lo)} m</small>
      <div class="elevation"><svg role="img" aria-label="Ground ranges from ${lo} to ${hi} metres" viewBox="0 0 800 130" preserveAspectRatio="none">
        <path d="${profile}V130H0Z" fill="#ededeb"/>${bands}
        <path d="${profile}" stroke="${span?'#888':'#171717'}" stroke-width="1.6" fill="none" vector-effect="non-scaling-stroke"/>
        ${span?`<path d="${graph(separate)}" stroke="#111" stroke-width="2.3" fill="none" vector-effect="non-scaling-stroke" ${key==='tunnel'?'stroke-dasharray="5 3"':''}/>`:''}
        <path data-axis d="M0 0V130" fill="none" stroke="#111" stroke-width="1.6" vector-effect="non-scaling-stroke"/>
      </svg><input type="range" min="0" max="${s.count-1}" value="0" aria-label="Follow ${esc(s.spec.name)}"></div>
    </div>
    <div class="route-ends"><span>Start</span><span>${miles(distance)} mi · ${format(distance)} m</span></div>
  </div>`;
}
function background(src,bounds,box,name,visible=false){
  const [x,y,X,Y]=bounds;
  return `<image data-back="${name}" href="${src.startsWith('/')?src:'/field/'+src}" x="${x-box[0]}" y="${box[3]-Y}" width="${X-x}" height="${Y-y}" preserveAspectRatio="none"${visible?'':' display="none"'}/>`;
}
function mapView(s){
  const {points,key,map,relief,moments,listing}=s;
  const [west,south,east,north]=map.bounds;
  const xy=(e,n)=>[round(e-west),round(north-n)];
  const route=points.map(p=>xy(p[1],p[2]));
  const xx=route.map(p=>p[0]), yy=route.map(p=>p[1]);
  const dw=Math.max(...xx)-Math.min(...xx),dh=Math.max(...yy)-Math.min(...yy);
  const width=Math.min(east-west,Math.max(dw*1.31,dh*1.24));
  const height=Math.min(north-south,Math.max(dh*1.25,width*.66));
  const left=Math.max(0,Math.min(east-west-width,(Math.min(...xx)+Math.max(...xx)-width)/2));
  const top=Math.max(0,Math.min(north-south-height,(Math.min(...yy)+Math.max(...yy)-height)/2));
  const rect=[left,top,width,height].map(round);
  const unit=Math.max(width,height)/700;
  const path=draw(route);
  const checkpoint=(c,i)=>`<g transform="translate(${c.join(' ')})" data-mark="${i}">
    <path data-leader stroke="#111" stroke-width="3" vector-effect="non-scaling-stroke"/><path data-leader stroke="#fff" stroke-width="1.2" vector-effect="non-scaling-stroke"/>
    <g class="map-stamp" transform="scale(${unit})"><circle r="12" fill="#fff" stroke="#111" stroke-width="2"/>
    <text text-anchor="middle" y="5" font-size="15" font-weight="650">${i+1}</text></g></g>`;
  const detail=[...new Set(moments.map(m=>m.detail).filter(Boolean))];
  const trace=s.original?draw(s.original.map(p=>xy(...p))):key==='fighting'?draw(numeric('maps/fighting-trail.csv').map(p=>xy(...p))):'';
  const finish=route.at(-1);
  const grid=route[s.grid??0];
  const scale=[25,50,100,200,250,500,1000].filter(n=>n<=width*.24).at(-1);
  return `<div class="survey-figure">
    <div class="survey-toolbar"><div role="group" class="survey-views" aria-label="Map background">
      <button type="button" data-layer="photo" aria-pressed="true">${esc(map.label??'Aerial')}</button>
      <button type="button" data-layer="land" aria-pressed="false">Relief</button>
    </div>
    <button type="button" data-zoom aria-pressed="false">${icon('zoom')}<span>Closer</span></button></div>
    <div class="survey-window">
    <svg class="survey-map" role="img" aria-label="${esc(s.spec.name)} · white line from the round grid marker, north up" viewBox="${rect.join(' ')}" data-unit="${unit}" data-scale="${scale}" width="${rect[2]}" height="${rect[3]}">
      ${background(map.src??'orthos/'+listing.aerial+'.jpg',map.bounds,map.bounds,'photo',true)}
      ${(map.tiles??[]).map(t=>background(t.src,t.bounds,map.bounds,'tile',true)).join('')}
      ${(map.details??[]).map(t=>background(t.src,t.bounds,map.bounds,'inset')).join('')}
      ${background(relief.src??'terrain/'+listing.terrain+'.webp',relief.bounds,map.bounds,'land')}
      ${detail.map(k=>background('orthos/'+k+'.jpg',aerial[k].bounds,map.bounds,k)).join('')}
      <g fill="none" stroke-linecap="round" stroke-linejoin="round">
        <path d="${path}" stroke="#111" stroke-width="5" vector-effect="non-scaling-stroke"/>
        <path d="${path}" stroke="#fff" stroke-width="2.6" vector-effect="non-scaling-stroke"/>
        ${trace?`<path data-trail d="${trace}" stroke="#ffd04a" stroke-width="2" stroke-dasharray="3 5" vector-effect="non-scaling-stroke"/>`:''}
      </g>
      <g transform="translate(${grid.join(' ')})"><g class="map-stamp" transform="scale(${unit})"><circle r="9" fill="#141414" stroke="#fff" stroke-width="3"/></g></g>
      ${s.spec.end?`<g transform="translate(${finish.join(' ')})"><g class="map-stamp" transform="scale(${unit})"><rect x="-9" y="-9" width="18" height="18" fill="#fff" stroke="#111" stroke-width="3"/></g></g>`:''}
      <circle data-runner cx="${grid[0]}" cy="${grid[1]}" r="${unit*16}" fill="#ffce32" stroke="#111" stroke-width="2" vector-effect="non-scaling-stroke"/>
      ${moments.map((m,i)=>checkpoint(route[m.i],i)).join('')}
    </svg>
    <span class="survey-north">↑ N</span><span class="survey-ruler">${scale} m</span>
    </div>
    <div class="map-note"><span data-map-credit data-ground-credit="${esc(relief.credit??'USGS 3DEP · Shaded bare earth')}">${esc(map.credit??('USDA NAIP via USGS · '+map.date_candidates.join(' / ')))}</span>${trace?` · <button type="button" data-original data-label="${s.original?'source line':'original trail'}" aria-pressed="true">Hide ${s.original?'source line':'original trail'}</button>`:''}</div>
    </div>`;
}

export function surveyPanel(s,rank){
  const {key,spec,map,moments,points,listing,distance}=s;
  const live=key==='fighting';
  const at=i=>`<button type="button" data-at="${i}" aria-pressed="false">`;
  const details=moments.map((m,i)=>`${at(m.i)}<span>${i+1}</span>${esc(m.title)}</button>`).join('');
  const encoded=points.map(p=>[p[0],round(p[1]-map.bounds[0]),round(map.bounds[3]-p[2]),p[3],p[4],p[5],p[6]]);
  const deck=key==='viaduct'?decks.map(r=>[r[0],r[4],r[5],r[16]]):[];
  return `<div class="survey-option" id="option-${key}" data-search="${esc(spec.name)}" data-option="${key}"${rank?' hidden':''}
    data-surface="${esc(s.surface??'')}" data-series="${esc(JSON.stringify(encoded))}" data-moments="${esc(JSON.stringify(moments))}" data-sections="${JSON.stringify(deck)}">
    <div class="map-note survey-summary"><span>${s.label??(live?'Race trace':rank?'Alternate study':'Original survey')} · ${spec.end?'Stage':live?'One lap':'Circuit'} · ${spec.direction}</span><strong>${miles(distance)} mi</strong></div>
    <div class="survey-grid">${mapView(s)}
      <div class="profile">
        <div class="profile-top"><strong class="station" data-focus>${esc(moments[0].title)}</strong>${viewLink('this survey position')}</div>
        <div class="survey-readout" data-readout></div>
        <p class="survey-note" data-observation aria-live="polite">${esc(moments[0].note)}</p>
        <div class="survey-evidence">${moments.map(m=>{const [src,...id]=m.source.split(' ');return `<span hidden data-evidence="${m.i}">${file((s.root??root)+src,'Source'+(id.length?' · '+id.join(' '):''))}</span>`;}).join('')}</div>
        ${elevation(s)}
        <div class="survey-places" role="group" aria-label="Look along ${esc(spec.name)}">${details}</div>
      </div>
    </div>
    <div class="survey-help"><span>Select a point on the map or drag along the profile.${s.original?' Yellow dashes show the source line.':live?' The yellow dashes trace the park trail.':''}</span> ${file(s.measurements??root+'profiles/'+key+'.csv','Open measurements')}</div>
    <p class="survey-story">${esc(listing.summary)}</p>
    </div>`;
}

function comparison(id){
  return surveyTabs(stops[id].pair.map(data),stopLocation(id));
}
export function surveyTabs(lines,location){
  const tabs=lines.map(({key,spec},i)=>`<button data-choice="${key}" type="button" aria-controls="option-${key}" aria-pressed="${!i}">${esc(spec.name)}</button>`).join('');
  return `<figure class="survey" id="route-study">${parkLine(location)}<div role="group" class="survey-tabs" aria-label="Compare local routes">${tabs}</div>${lines.map(surveyPanel).join('')}</figure>`;
}

export function bridgeStudy(){
  const k=decks.findIndex(row=>row[0]===12325);
  const lo=Math.min(...decks.map(r=>r[15]))-2,hi=Math.max(...decks.map(r=>r[4]))+2;
  const x=i=>round(i/(decks.length-1)*800),y=z=>round(166-158*(z-lo)/(hi-lo));
  const series=j=>draw(decks.map((r,i)=>[x(i),y(r[j])]));
  const deck=series(4),ground=series(15);
  const elevation=`<div class="deck-grades">
    <div class="survey-key"><span>Ground</span><span class="ink-key">Pavement</span></div>
    <div class="elevation">
    <svg viewBox="0 0 800 180" preserveAspectRatio="none" role="img" aria-label="Two separate heights across the Linn Cove approach and deck">
      <path d="${ground} V180H0Z" fill="#e4e4e1"/>
      <path d="${ground}" fill="none" stroke="#777" stroke-width="1.5" vector-effect="non-scaling-stroke"/>
      <path d="${deck}" fill="none" stroke="#111" stroke-width="2.6" vector-effect="non-scaling-stroke"/>
      <path data-vertical d="M${x(k)} 0V180" stroke="#111" stroke-dasharray="4 3" vector-effect="non-scaling-stroke"/>
      <path data-gauge stroke="#111" stroke-width="3" vector-effect="non-scaling-stroke"/>
    </svg>
    <input type="range" min="0" max="${decks.length-1}" value="${k}" aria-label="Inspect the viaduct from the first to the last measured section">
    </div><div class="route-ends"><span>Approach</span><span>395 m study window</span></div></div>`;
  const measurements=decks.map((r,i)=>[r[0],r[5],r[16],x(i),y(r[4]),y(r[15])]);
  const section=`<div class="deck-cut">
    <div class="profile-top"><strong data-location>Across the road</strong>${viewLink('this deck section')}</div>
    <svg viewBox="0 0 340 87" role="img" aria-label="Side-to-side tilt, looking southbound">
      <path d="M30 50H310" stroke="#999" stroke-width="1" stroke-dasharray="4 3"/>
      <g data-tilt stroke="#111" fill="none"><path d="M35 50H305" stroke-width="4"/>
      <path d="M35 50V28M305 50V28" stroke-width="3"/><path d="M99 50V55L118 66H222L241 55V50" fill="#eee" stroke-width="1"/></g>
    </svg>
    <div class="deck-numbers"><span><strong data-bank></strong>Cross slope</span><span><strong data-gap></strong>Above ground</span></div>
  </div>`;
  return h('Where the road leaves the ground',
    'At Linn Cove the ground drops away beneath the bend. Move along the profile to see how the pavement tilts across the road as the kart travels south.',
    `<figure class="deck-study" id="deck-study" data-deck="${JSON.stringify(measurements)}">
      ${parkLine(locationFor('LINN'))}
      <div class="deck-grid">${elevation}${section}</div>
      <div class="deck-shortcuts">${[12190,12270,12325,12425,12510].map((t,i)=>`<button type="button" data-deck-point="${t}">${['First bank','Highest above ground','Opposite bank','Level again','Last bend'][i]}</button>`).join('')}</div>
      <figcaption><span>2017 laser survey · 80 sections, including both approaches. The cross section illustrates the measured tilt. Rail and box shapes are schematic.</span>${file(root+'deck/README.md','Laser study')}</figcaption>
    </figure>`);
}
const comparisons={
  'skyline-drive':['SHEN','Marys Rock Tunnel','arrivals/SHEN-0','The stone portal from Skyline Drive',
    'The portal cuts into the hillside just above the road. In the game the paved shoulders narrow at the stone arch, and the line of lights leads the field through the mountain.'],
  'peaks-of-otter':['ABBT','Abbott Lake from Sharp Top','arrivals/ABBT-7','The lake and lodge from the summit',
    'Look down from Sharp Top to see the shape of the lake. The lodge sits on the right shore from here. The race passes the buildings before it turns out onto the dam.'],
  'linn-cove-viaduct':['LINN','The bend over the forest','parks/LINN','The deck above the autumn canopy',
    'From above, you can follow the road as it bends out from the mountainside. The columns disappear into the trees. From the deck the rail gives the clearest view of the curve.'],
  'great-smoky-mountains':['GRSM','John Ownby Cabin','arrivals/SMKY-2','John Ownby Cabin beside Fighting Creek',
    'The winter photograph shows the log walls and stone chimney through bare branches. The autumn view in Explore opens onto the cabin from the trail.']
};
function ridgePair(id){
  const [code,title,frame,description,note]=comparisons[id];
  const key=stops[id].plates[0],p=images[key];
  return parkPair(code,title,note,{...p,src:path(key),size:[p.width,p.height],alt:p.title+'.',rights:null},frame,description);
}
function secondReference(id){
  const keys=stops[id].plates.slice(1);
  if(!keys.length)return '';
  return `<div class="field-photo">${gallery(keys.map(key=>[path(key),caption[key]]),'survey-photos',stopLocation(id)).replace(/<img src="\/field\/plates\/(\w+)\.webp"/g,(tag,key)=>tag+` width="${images[key].width}" height="${images[key].height}"`)}${credit(keys)}</div>`;
};
// These are discrete observations. Do not interpolate a road between them.
const visits=new Map(get('maps/explore.geojson').features.map(f=>[f.id,f.properties]));
const trial=(name,title,photo,width,note)=>{
  const {E_m,N_m,role,source,grid_bearing_trial_deg:angle}=visits.get(name);
  const img=aerial[photo];
  const [x,y,X,Y]=img.bounds;
  const height=width*.68;
  assert(x<E_m&&E_m<X&&y<N_m&&N_m<Y);
  assert(width<=X-x&&height<=Y-y);
  const a=E_m-x,b=Y-N_m;
  const left=Math.max(0,Math.min(X-x-width,a-width*.5));
  const top=Math.max(0,Math.min(Y-y-height,b-height*.5));
  const unit=width/640;
  const [path,...id]=source.split(' ');
  return {name,title,photo,width,height,x:a,y:b,role,angle,source,id:id.join(' '),path,note,unit,
    bounds:[left,top,width,height],img};
};
function viewpoints(place){
  const controls=labels[place].map(v=>trial(...v));
  const buttons=controls.map(({name,title},i)=>`<button type="button" aria-pressed="${!i}" data-visit="${esc(name)}">${esc(title)}</button>`).join('');
  const scenes=controls.map(({name,title,photo,width,height,x,y,role,angle,note,img,bounds,unit,path,id},i)=>{
    const line=angle==null?'':`<g transform="rotate(${angle})"><path d="M0 -67V-12 M-10 -52L0 -67 10 -52" stroke="#111" stroke-width="8"/><path d="M0 -67V-12 M-10 -52L0 -67 10 -52" stroke="#fff" stroke-width="4"/></g>`;
    return `<div class="visit-scene" data-scene="${esc(name)}"${i?' hidden':''}>
      <div class="survey-window"><svg class="visit-image" role="img" aria-label="${esc(title)} · north up" width="${width}" height="${height}" viewBox="${bounds.join(' ')}">
        ${background('orthos/'+photo+'.jpg',img.bounds,img.bounds,'photo',true)}
        <g transform="translate(${x} ${y}) scale(${unit})" fill="none" stroke-linecap="round" stroke-linejoin="round">${line}
          <circle r="11" stroke="#111" stroke-width="3" fill="#ffce32"/><circle r="3" fill="#111"/></g>
      </svg><span class="survey-north">↑ N</span></div>
      <div class="map-note">USDA NAIP via USGS · ${img.date_candidates.join(' / ')} · ${format(width)} m across</div>
      <h3>${esc(title)}</h3><p>${esc(note)}</p>
      <div class="map-note">${esc(role[0].toUpperCase()+role.slice(1))}${angle==null?'':' · Trial bearing '+angle+'°'} · ${file(root+path,'Source '+id)}</div>
    </div>`;
  }).join('');
  return `<figure class="visits" id="explore-views">${parkLine(stopLocation(place))}<div class="visit-layout">
      <div class="visit-points"><div class="profile-top"><strong>Local references</strong>${viewLink('this Explore reference')}</div>
      <select aria-label="Choose a local observation">${controls.map(({name,title})=>`<option value="${esc(name)}">${esc(title)}</option>`).join('')}</select>
      <div role="group" aria-label="Choose a local observation">${buttons}</div></div>
      <div class="visit-stack" aria-live="polite">${scenes}</div></div>
    <figcaption>Each point is a separate observation for Explore. An arrow shows a camera direction to try. ${file(root+'maps/explore.geojson','All observations')}</figcaption></figure>`;
}

function valley(){
  const ground=read(root+'cove/ground.csv').trim().split('\n').slice(1).map(r=>r.split(','));
  const rays=numeric('cove/skyline.csv');
  const {bounds:box}=aerial.cove;
  const [x,y,X,Y]=box;
  const xy=r=>[round(r[1]-x),round(Y-r[2])];
  const path=draw(ground.filter(r=>+r[15]===0).map(xy));
  const entrance=draw(ground.slice(ground.findIndex(r=>+r[15]) - 1).map(xy));
  const stations=ground.filter(r=>r.at(-1)).map(r=>{
    const s=+r[0], [a,b]=xy(r);
    const scans=[1.2,3.5].map(eye=>{
      const seq=rays.filter(v=>v[0]===s&&v[1]===eye);
      assert(seq.length===360&&seq.every((row,i)=>row[2]===i));
      return seq.map(v=>[Math.max(v[4],v[6]),v[8],v[7]]);
    });
    return {s,x:a,y:b,heading:Math.round(+r[3])%360,scans};
  });
  const options=ground.filter(r=>r.at(-1)).map(r=>`<option value="${+r[0]}"${+r[0]===1000?' selected':''}>${esc(r.at(-1))}</option>`).join('');
  return h('Cades Cove from the road',
    'Cades Cove has a 10.41 mi untimed loop in Explore. At the east meadow, compare looking straight ahead with turning left toward the south. The low camera nearly grazes a rise when it faces along the road.',
    `<figure class="valley-study" id="valley" data-valley="${esc(JSON.stringify(stations))}">
      ${parkLine(locationFor('SMKY'))}
      <div class="profile-top"><label for="stand">Viewpoint</label>${viewLink('this valley view')}</div>
      <select id="stand" aria-label="Cades Cove viewpoint">${options}</select>
      <div class="valley-grid"><div>
        <div class="survey-window"><svg class="visit-image" width="${X-x}" height="${Y-y}" viewBox="0 0 ${X-x} ${Y-y}" role="img" aria-label="Cades Cove road with a directional arrow">
          ${background('orthos/cove.jpg',box,box,'photo',true)}
          ${background('terrain/cove.webp',box,box,'land')}
          <g fill="none" vector-effect="non-scaling-stroke">
            <path d="${path}" stroke="#111" stroke-width="4" vector-effect="non-scaling-stroke"/>
            <path d="${path}" stroke="#fff" stroke-width="2" vector-effect="non-scaling-stroke"/>
            <path d="${entrance}" stroke="#ffd04a" stroke-width="2.6" stroke-dasharray="3 3" vector-effect="non-scaling-stroke"/>
          </g>
          <g data-camera stroke="#111" stroke-width="24" stroke-linejoin="round" fill="#ffce32">
            <path d="M0 0 L-180 -685 L0 -990 L180 -685Z" fill-opacity=".87"/>
            <circle r="122"/><circle r="36" fill="#111"/>
          </g></svg><span class="survey-north">↑ N</span></div>
          <div class="map-note">White · named road. Yellow dashes · entrance links.</div>
          <div class="survey-toolbar"><div class="survey-views" role="group" aria-label="Cades Cove map">
            <button type="button" data-base="photo">Aerial</button><button type="button" data-base="land">Relief</button>
          </div><button type="button" data-aim="heading">Face along road</button></div>
        </div>
        <div class="valley-horizon">
          <div class="survey-views" role="group" aria-label="Eye height"><button type="button" data-eye="0">Low · 1.2 m</button><button type="button" data-eye="1">Chase · 3.5 m</button></div>
          <div class="survey-key"><span>Foreground</span><span class="ink-key">Distant ridge</span></div>
          <svg viewBox="0 0 600 185" preserveAspectRatio="none" role="img" aria-label="View over a 90 degree arc">
            <path data-far fill="none" stroke="#111" stroke-width="2" vector-effect="non-scaling-stroke"/>
            <path data-near fill="#e3e3e3" stroke="#777" stroke-width="1.6" vector-effect="non-scaling-stroke"/>
            <path d="M300 0V185" stroke="#191919" stroke-dasharray="4 3" vector-effect="non-scaling-stroke"/>
          </svg>
          <div class="bearing"><span>Turn the camera</span><strong data-angle></strong></div>
          <input type="range" min="0" max="359" value="180" aria-label="View direction from grid north">
          <div class="route-ends"><span>North</span><span>East</span><span>South</span><span>West</span><span>North</span></div>
          <p data-margin></p>
        </div>
      </div>
      <figcaption><span>90° field of view. Terrain only, before trees and buildings. The line at centre follows the arrow. USDA NAIP and USGS 3DEP.</span>${file(root+'cove/README.md','Valley study')}</figcaption>
    </figure>`);
}

export function localStudy(id){
  const item=stops[id];
  return [
    ridgePair(id),
    h('Local race options',alternatives[id],comparison(id),'These profiles keep the original survey distances. The course map above follows the fitted road in the game.'),
    id==='linn-cove-viaduct'?bridgeStudy():'',
    h('Explore study',
      'The points below show the field references for the scenery. The arrival gallery above shows the in-game starts.',
      viewpoints(id),
      secondReference(id)),
    id==='great-smoky-mountains'?valley():'',
    `<div class="world-links field-links">${file(researchRefs(id)[0],'Route decisions')}${file(root+item.study,'Read the local study')}${file(root+'maps/'+id+'.geojson','Open both lines on GitHub')}${related('world/field-guide','Researching a place')}</div>`
  ].join('\n');
}
