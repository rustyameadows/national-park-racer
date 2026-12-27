import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {read,islands,trips} from './game.mjs';
import {section as h,esc,viewLink,icon,gallery,link} from './blocks.mjs';
import {related} from './atlas.mjs';
import {angles} from './island-angles.mjs';
import {file,seriesIntro,surveyTabs} from './field.mjs';

const root='geography/fieldwork/island-time/';
const get=path=>JSON.parse(read(root+path));
const sheets=get('maps/sheets.json'),lines=get('profiles/options.json'),plates=get('data/photos.json').photos;
// Match every original station to its nearest point on the release
// centreline. Never reuse an overlay after the route or survey changes.
const measured=JSON.parse(read('bible/measurements/island-lines.json'));
const sha=content=>createHash('sha256').update(content).digest('hex');
assert.equal(measured.options_sha256,sha(read(root+'profiles/options.json')));
for(const [code,course] of Object.entries(measured.courses)){
  assert.equal(course.trace_sha256,sha(readFileSync(new URL('../.work/routes/'+code+'.dat',import.meta.url))),code+' race heights');
  assert.equal(course.heights_m.length,lines[code][0].profile.length);
}
const stops=trips.find(t=>t.id==='island-time').stops;
export const islandRefs=id=>[
  'docs/road-trips/research/'+(id??'trip/island-time')+'/brief.md',
  root+'README.md',root+'maps/island.json',root+'cover/flanks.json',root+'terrain/grids.json',
  root+'terrain/deposits.json',root+'canopy/rim.json',root+'data/register.json',root+'data/photos.json',root+'profiles/options.json',
  root+'profiles/sightlines.json',root+'profiles/metrics.json',root+'maps/sheets.json',
  ...(id?[root+'maps/'+id+'.geojson','web/gpu/parks/island_time/cameras.json',
    'web/gpu/parks/island_time/README.md','web/gpu/parks/island_time/voyage.py',
    'web/gpu/parks/island_time/verify.py','bible/measurements/island-lines.json','bible/measurements/island-views.json',
    'bible/measurements/island-frames.json','bible/measurements/island-plans.json','bible/tools/guide_maps.py','apple/Parkbound/RaceVerification.swift']:[])];

export const islandLead={
  AKAK:'Brake for the left at Kahūnā. Where the trees open, the waterfall stays in view through a long bend. The wooden bridge carries the field back into the shade.',
  HILO:'Turn onto Lihiwai and follow the seawall. The loop puts Hilo Bay on the left and the garden pond on the right. The last turn leads back under the banyans.',
  HAVO:'Start near Uēkahuna with the caldera off to the right. The straight past the vents gives way to tighter turns under the trees near Kīlauea Iki.',
  COCR:'The final race drops from the high shelf to the Pacific. Look down from the first long bend and you can see the road you’ll take out across the flats.'
};
export const islandVisits={
  AKAK:'Start in Honomū for the climb through the fields. The village has a short side loop off Old Māmalahoa Highway. At the park, leave the race line for the fern bridge and the view into the plunge pool. The ranger window is near the entrance.',
  HILO:'Take Garden walk to the lanterns and red bridge. Out to Mokuʻola follows a separate crossing to the island. The peninsula drive continues past the hotels and Ice Pond. The ranger window is on the garden loop.',
  HAVO:'From Uēkahuna the rim trail looks into the caldera. At Kīlauea Iki a second loop leads down to the floor of the old lava lake. Summit to sea runs all the way to the coast. The Kīlauea ranger window is on Devastation Trail.',
  COCR:'Start at Puhimau for a view into the pit. From Kealakomo you can see past the switchbacks to the shore. Back to the rim climbs the full road in reverse and reaches the same Kīlauea ranger window as the summit drive.'
};
export function islandIntro(t){
  return seriesIntro(t,{
    AKAK:'Two falls and a stream crossing under the canopy.',
    HILO:'Three laps around the garden by the bay.',
    HAVO:'Past the steam vents and into the forest.',
    COCR:'Two long turns and a run along the Pacific.'
  });
}
// Registered optical and relief readings of the same frame. The national
// map's stylized shield positions do not belong on either of these layers.
export function islandMap(trip,native){
  const survey=get('maps/island.json');
  const {width,height,bounds:[west,south,east,north]}=survey;
  assert.equal(survey.cover,get('cover/flanks.json').sha256);
  assert.equal(survey.heights,get('terrain/grids.json').island.sha256);
  const point=([e,n])=>{
    assert(e>=west&&e<=east&&n>=south&&n<=north,'Island Time region');
    return [(e-west)/100,(north-n)/100].map(x=>x.toFixed(2));
  };
  const path=points=>points.map(point).join(' ');
  assert.equal(survey.options,measured.options_sha256);
  const outline=trip.stops.map(s=>{
    const coords=survey.races[s.explore];
    const p=path(coords);
    const [x,y]=point(coords[0]);
    const side=s.explore==='COCR'?-1:1;
    const offset=s.explore==='COCR'?[-41,19]:s.explore==='HAVO'?[26,-35]:[25,-21];
    const name={AKAK:'ʻAkaka Falls',HILO:'Hilo Bay',HAVO:'Hawaiʻi Volcanoes',COCR:'Chain of Craters'}[s.explore];
    return `<a href="/${s.key}/" data-pin="${s.n-1}" aria-label="Open ${esc(s.name)}">
      <title>${esc(s.name)}</title>
      <polyline class="route-halo" points="${p}"/><polyline class="route-ink" points="${p}"/>
      <polyline class="route-target" points="${p}"/>
      <g transform="translate(${x} ${y})">
        <path d="M0 0 l${offset}" class="leader"/>
        <g transform="translate(${offset})"><circle r="20"/><text class="number" y="8">${s.n}</text>
          <text class="label" x="${side*29}" y="8" text-anchor="${side>0?'start':'end'}">${name}</text>
        </g>
      </g></a>`;
  }).join('');
  const peaks=survey.peaks.map(([name,e,n])=>`<g transform="translate(${point([e,n])})">
    <path class="crest" d="M-10 7 L0 -10 10 7Z"/><text class="label" y="7" x="18">${name}</text></g>`).join('');
  const art=(layer,description)=>`<div class="plate island-sheet">
    <img src="/island/maps/island-${layer}.webp" width="${width}" height="${height}" alt="${description}" decoding="async" loading="lazy">
    <svg viewBox="0 0 ${width*.4} ${height*.4}" role="group" aria-label="Island Time · Open a course">
      <polyline class="route-halo" points="${path(survey.untimed)}"/>
      <polyline class="approach" points="${path(survey.untimed)}"/>
      ${peaks}${outline}
      <g transform="translate(38 770)"><path class="ruler" d="M0 -8 V0 H100 V-8"/>
        <text class="label" x="50" y="-18" text-anchor="middle">10 km</text></g>
    </svg></div>`;
  const plates=[['game','Game map'],['color','Satellite'],['relief','Elevation']];
  const entries=trip.stops.map(s=>`<li><a data-pin="${s.n-1}" href="/${s.key}/">
    <span>0${s.n}</span><strong>${esc(s.name)}</strong>
    <small>${esc(s.label)} · ${islands[s.explore].atlas.stops.length} starts</small>${icon('next')}</a></li>`).join('');
  const panel=(key,label)=>key==='game'?native:`<div class="map-pair local-map">
    ${art(key,label+' · Eastern Hawaiʻi Island, north up')}
    <ol class="pin-list">${entries}</ol></div>
    <p class="survey-credits">Solid lines mark the races. The dashed line follows the upper road in Explore. North is up. ${key==='color'?
      'The mosaic combines three dates. Gray marks missing land observations. '+survey.credit:
      'Shading uses the 64 m elevation grid with light from the northwest.'}
      The coastline follows the terrain grid. ${file(root+'maps/island.json','Registration')}</p>`;
  return `<div class="island-maps">
    <div class="atlas-tabs switch" role="group" aria-label="Island Time map">
      ${plates.map(([key,label],i)=>`<button type="button" data-map="${key}" aria-controls="island-${key}" aria-pressed="${i===0}">${label}</button>`).join('')}
    </div>
    ${plates.map(([key,label],i)=>`<div class="map-panel" id="island-${key}"${i?' hidden':''}>${panel(key,label)}</div>`).join('')}
  </div>`;
}

export function islandTrip(){
  return h('Between races',
    'Choose Next to keep the drivers and rules. The clock stops between races. Each driver gets a separate total at the coast.',
    gallery([
      ['menus/akak-record','ʻAkaka Falls · Leave for Hilo or stay to explore.'],
      ['menus/hilo-arrival','Stop 2 · Hilo Bay.'],
      ['menus/havo-arrival','Stop 3 · Hawaiʻi Volcanoes.'],
      ['menus/cocr-split-record','Chain of Craters Road · Both drivers finish Island Time.']
    ]))+
    h('One road from the rim to the sea',
      'The last two stops share a landscape. In Explore, choose Summit to sea at Hawaiʻi Volcanoes or Back to the rim at Chain of Craters. Each guide follows the same 24.35 miles in a different direction. Take over anywhere to walk a trail or set up a photograph.',
      gallery([
        ['arrivals/HAVO-13','Summit to sea · The western rim.'],
        ['arrivals/COCR-1','Puhimau · On the untimed upper road.'],
        ['arrivals/COCR-5','Hōlei Pali · The lower return below the high shelf.'],
        ['arrivals/COCR-13','Back to the rim · Leaving the shore.']
      ]),
      `<a href="/world/courses/havo/?guide=13&amp;distance=0&amp;focus=guide#explore-paths">Follow Summit to sea</a> or <a href="/world/courses/cocr/?guide=13&amp;distance=0&amp;focus=guide#explore-paths">start at the coast</a>. Select <em>Same spot in reverse</em> anywhere along the road to compare the two drives.`,
      `<div class="world-links">${related('world/field-guide','How we research a place')}${file(islandRefs()[0],'Route decisions')}${file(root+'README.md','Island Time sources')}</div>`);
}

// Stations below are on the input line, in metres. The race page uses the
// actual driving distance. Keep the survey axis so every location is traceable.
const studies={
  AKAK:[
    ['Widened trail loop','The game adapts a walking loop. The first plan follows the order of the two falls, streams and lookouts within the park boundary. Near the falls, the terrain drops into the gorge. At the sharpest change the driving surface runs 43 m above the source grid on a shelf built for the game.',[
      [123,'Kahūnā','A short view through the leaves. The smaller cascade sits back from the loop.'],
      [225,'Stream crossing','The crossing stays narrow enough to see both banks from the deck.'],
      [387,'Gorge edge','At this point the ground model follows the ravine. The dark line stays on the playable shelf.'],
      [416,'ʻAkaka','The long drop is visible across the gorge. The deck and driving width are game additions.'],
      [561,'Fern bank','The crossing marks the return to the forest.']]],
    ['Inland from Honomū','The long climb is a guided drive. It puts the shops, fields and the change in forest cover before either fall.',[
      [120,'Village','The county road heads inland from Old Māmalahoa Highway.'],
      [3040,'Field bends','The short alternative starts here, above the town.'],
      [4580,'Forest edge','The tree line closes in on the approach to the park.']]],
    ['Upper approach','These bends cut out the lower road through town. The complete approach stays connected in Explore.',[
      [3040,'Upper fields','Look down the slope past the open fields.'],
      [4580,'Tree line','The canopy hides the last part of the climb.'],
      [5110,'Park entrance','The race starts on the separate loop beyond the entrance.']]]
  ],
  HILO:[
    ['Clockwise','At source station 430 the original line is low in the wet margin. The raised curve keeps the road centre at least 8.37 m from the mapped pond. Switch to relief to see the narrow strip of land.',[
      [205,'Bay opening','The coast opens on the left as the road turns north.'],
      [430,'Pond edge','The ground reading moves from 0.9 to 1.8 m as the fitted line shifts onto the raised strip.'],
      [715,'Garden return','The southern turn brings the field back to the trees.']]],
    ['Peninsula perimeter','The outer loop gives the pack more room to draft along the hotel frontage. It spends less time along the pond.',[
      [200,'West shore','The western bend is common to both circuits.'],
      [1200,'Outer road','The second half continues around the peninsula.'],
      [2030,'Southern leg','This was the proposed grid on the return.']]],
    ['East around the peninsula','This short stage studies the outer road alone. Try Peninsula drive in Explore to see the stretch beyond the garden race.',[
      [100,'Departure','Leave the garden end of the peninsula.'],
      [258,'Banyan Drive','Look past the branches toward the hotel frontage.'],
      [1720,'Return','The study ends before the road rejoins the short loop.']]]
  ],
  HAVO:[
    ['Clockwise around the rim','The race keeps the long high plateau and the change to wet forest. The lower caldera disappears behind the near rim at road height. Two trail starts in Explore give a clearer view.',[
      [240,'Uēkahuna','The opening looks along the rim. The lower vents are out of sight.'],
      [2880,'Steam Vents','Steam drifts up from the low ground beside the road.'],
      [6320,'Kīlauea Iki','The overlook is off the main line. A forest path drops to the crater floor.'],
      [8070,'Cinder forest','The last stretch leads toward the upper end of Chain of Craters Road.']]],
    ['From forest to crater floor','The walking route is a separate guide in Explore. Drive down the switchbacks, cross the broken surface of the old lake and climb back to the trees.',[
      [1135,'Crater floor','A pale trail cuts across the dark plates.'],
      [3200,'Forest return','The trail climbs away from the former lava lake.']]],
    ['Eastern section','This shorter stage keeps the forest turns and leaves out the western plateau and steam vents.',[
      [5320,'Junction','The shorter study starts beyond the open rim.'],
      [6320,'Iki turn','This is the same approach used by the full race.'],
      [9040,'South end','Both options finish before the junction.']]]
  ],
  COCR:[
    ['Toward the Pacific','The race starts 15 km down the survey. Keeping the upper road in Explore gives this stage a clear line from the last high shelf to the water.',[
      [15705,'Kealakomo','The overlook sits off the through road. The coast is visible across the lower flows.'],
      [19410,'Hōlei Pali','A long turn carries the road across the slope.'],
      [22985,'Low switchback','The second turn leads out onto the flats.'],
      [28950,'Pacific','The finish comes before the turnaround. Continue in Explore for the view back along the cliff.']]],
    ['Upper road','The first few miles trade the long descent for smaller changes in grade. The untimed guide carries on past this study to the high shelf.',[
      [175,'Summit junction','The road leaves the rim in wet forest.'],
      [5205,'Upper flows','Look for the change from trees to broad patches of exposed lava.'],
      [7280,'Upper craters','The short study ends well before the timed descent.']]],
    ['Middle descent','This version puts both big changes of direction into a shorter stage. It stops before the coast comes alongside the road.',[
      [17600,'High approach','The short version begins below Kealakomo.'],
      [19410,'First return','The grade continues through the bend.'],
      [22985,'Second return','The road lines up with the coastal plain.']]]
  ]
};

function survey(code){
  const sheet=sheets[code];
  return surveyTabs(lines[code].map(({key:axis,title,mode,grid,original,profile,survey_m},rank)=>{
    const [direction,summary,places]=studies[code][rank],start=profile[0][0];
    const points=profile.map(([s,e,n,h],i)=>[+(s-start).toFixed(2),e,n,h,rank?null:measured.courses[code].heights_m[i],s,'Source '+Math.round(s)+' m']);
    const closest=at=>{
      const i=points.reduce((best,p,j)=>Math.abs(p[5]-at)<Math.abs(points[best][5]-at)?j:best,0);
      assert(Math.abs(points[i][5]-at)<6,code+' '+title+' '+at);
      return i;
    };
    const moments=places.map(([at,title,note])=>({i:closest(at),title,note,source:`profiles/options.json ${axis} ${at} m`}));
    const key=code.toLowerCase()+'-'+(rank+1);
    const map={...sheet,src:'/island/maps/'+code+'-color.webp',label:'Satellite',
      credit:`Sentinel-2 · ${sheet.date.replace(/(....)(..)(..)/,'$1-$2-$3')} · ${sheet.credit}`};
    const relief={bounds:sheet.bounds,src:'/island/maps/'+code+'-relief.webp',credit:'USGS ground surveys · Shaded relief'};
    assert(Math.abs(points.at(-1)[0]-survey_m)<.02);
    return {key,root,grid:closest(grid),surface:rank?null:'Track',label:rank?'Alternate study':'Race study',spec:{name:title,structures:[],direction,end:mode==='stage'},
      original,points,listing:{summary},moments,map,relief,distance:points.at(-1)[0],count:points.length,measurements:root+'profiles/options.json'};
  }));
}

// A photograph can establish an edge, silhouette or material even when
// the game camera is on a different bank or belongs to a different year.
const comparisons={
  AKAK:[
    ['drop','ʻAkaka Falls','parks/AKAK','Follow the single white ribbon down the dark recess to the spray. The drop is 134.7 m in the game. The cliff and plunge pool are sculpted into the lower resolution terrain.'],
    ['framing','Upper bend','island/akak-framing','The canopy hides the base from the approach. The game opens a wider gap above the railing so the fall reads from a moving kart.'],
    ['kahuna','Kahūnā Falls',1,'A second, smaller cascade appears through a gap in the trees. Its lower steps disappear behind the near bank.'],
    ['rill','Fern stream','island/akak-stream','Rounded boulders split the current. A wooden bridge carries the race over this interpretation of the stream.'],
    ['vines','Forest edge','island/akak-forest','Large leaves and climbing plants fill the gaps between trees. In the game the paths are wider and red ginger marks the inside of the bend.']
  ],
  HILO:[
    ['shelter','Waihonu Pond','parks/HILO','The red roof, short arch and reflections break up the low bank. The crossing is on the garden path, inside the race loop.'],
    ['lawn','Garden paths','island/hilo-lawn','The open lawn allows a view from one side of the pond to the other. The game keeps tall trees in groups around that clearing.'],
    ['lantern','Stone lanterns','island/hilo-lantern','Look for the pale stone above dark rocks. The lanterns give a low camera a sense of the height of the bank.'],
    ['landing','Mokuʻola','island/hilo-landing','The palms and two shelters sit beyond a low strip of water. The longer white bridge is a fictional restored crossing for the game.'],
    ['bay','Across Hilo Bay','island/hilo-bay','Look southwest over the town to the broad summit of Mauna Loa. The game uses elevation data for the skyline. Satellite imagery guides the pattern of roofs and tree cover beyond the waterfront.']
  ],
  HAVO:[
    ['iki','Kīlauea Iki','parks/HAVO','The dark lake floor leads to the red scar on Puʻupuaʻi. Two forested walls frame the view from the overlook.'],
    ['cone','Puʻupuaʻi','island/havo-cone','The dark forest stops at the scar on the cone. At Iki and Puhimau, a metre grid records bare ground. The highest returns in the same survey guide the height of the trees.'],
    ['steam','Wahinekapu',4,'The lip of the near rim hides much of the basin. Grasses and wisps of vapour sit in front of the far wall.'],
    ['vents','Western vents','island/havo-vents','Two quiet sources on the western side of Halemaʻumaʻu. The game combines an April 2026 surface with an interpretation of the vapour in the January photograph.'],
    ['summit','Across Halemaʻumaʻu','island/havo-summit','Look for the lighter fans spreading across the dark floor. Two elevation surveys and an April 2026 thermal map guide their shape. The plumes and cloud layer are animated in the game.']
  ],
  COCR:[
    ['pit','Puhimau Crater',1,'The grassy edge falls away to a dark wall. The low wisps and the breaks in the tree line are easiest to see from the turnout.'],
    ['lookout','View to the sea','island/cocr-lookout','Follow the diagonal bands of dark lava to the coast. At Kealakomo, short windblown grass covers the older shelf. The taller forest ends uphill.'],
    ['pali','Hōlei Pali','island/cocr-pali','Look back from the plain. Patches of older green growth break up the dark bands on the escarpment. The road cuts across the foot of the slope.'],
    ['return','Looking inland','island/cocr-inland','The long straight points back toward the pali on the reverse drive. The yellow line and wide shoulder give a sense of the scale.'],
    ['flows','Lava fields','island/cocr-flows','Grass grows in the seams. Leave the pavement and the wheels climb over the raised lobes of cooled lava. The kart follows the same rock faces that you see.'],
    ['ocean','Coastal road','island/cocr-08-vista-golden','The shoulder narrows above the breakers. The game ends at a low cliff and a turnaround beyond the finish.']
  ]
};
const outside=(url,label)=>`<a href="${esc(url)}" target="_blank" rel="noreferrer">${esc(label)} ${icon('out')}</a>`;
const cards=JSON.parse(read('web/gpu/parks/island_time/cameras.json'));
// The camera station is the first pair of coordinates. The second pair
// supplies a direction, not a geographic subject or a range measurement.
function cameraMap(code,frame){
  const {atlas,utm:[east,north]}=islands[code];
  const viewpoints=cards[code];
  assert.equal(viewpoints.length,atlas.stops.length+1);
  const pose=typeof frame==='number'?viewpoints[frame]:
    frame.startsWith('parks/')?viewpoints.at(-1):
    frame==='island/cocr-08-vista-golden'?viewpoints[8]:
    angles.find(a=>a.code===code&&'island/'+a.frame===frame)?.pose;
  assert(pose&&pose.length===7,code+' '+frame);
  const [x,z,lookX,lookZ,above,pitch,lens]=pose;
  const bearing=(360+Math.atan2(lookX-x,z-lookZ)*180/Math.PI)%360;
  const facing=String(Math.round(bearing)%360).padStart(3,'0')+'°';
  const which=atlas.stops.map(s=>({...s,d:Math.hypot(s.x-x,s.z-z)})).sort((a,b)=>a.d-b.d)[0];
  const {bounds:[w,s,e,n],credit,date}=sheets[code];
  // Draw directly in local metres. The north edge of the image is z=0.
  const cx=x+east-w,cy=z+n-north,tx=which.x+east-w,ty=which.z+n-north;
  const W=e-w,H=n-s;
  assert([cx,tx].every(k=>k>=0&&k<=W)&&[cy,ty].every(k=>k>=0&&k<=H),code+' camera outside satellite crop');
  const width=Math.min(W,H*1.6,Math.max(2.35*which.d,({AKAK:600,HILO:730,HAVO:1950,COCR:3500})[code]));
  const height=width/1.6,unit=width/480;
  const left=Math.max(0,Math.min(W-width,(cx+tx-width)*.5));
  const top=Math.max(0,Math.min(H-height,(cy+ty-height)*.5));
  const segment=[1000,500,200,100,50].find(d=>d<=width*.24);
  const onTop=which.d/unit<33;
  const start=esc(which.name);
  const heading=esc('Parkbound camera facing '+facing+' from grid north near '+which.name);
  const link='#image-'+code.toLowerCase()+'-'+which.i;
  const span=which.d<1000?Math.round(which.d)+' m':(which.d/1000).toFixed(2)+' km';
  const line=onTop?'':`<path d="M${tx} ${ty} L${cx} ${cy}" stroke="#fff" stroke-dasharray="${unit*7} ${unit*5}" stroke-width="${unit*2}"/>
      <circle cx="${tx}" cy="${ty}" r="${unit*10}" stroke-width="${unit*3}" fill="#111" stroke="white"/>`;
  const scale=`<path d="M0 0v6h${segment/unit}v-6" fill="none" stroke="#fff" stroke-width="3"/>
      <text x="0" y="-7">${segment} m</text>`;
  return `<details class="game-camera" data-camera="${code}" data-heading="${bearing.toFixed(2)}">
    <summary>Game camera · ${facing} from grid north</summary>
    <div class="camera-layout">
    <svg role="img" aria-label="${heading}" viewBox="${left} ${top} ${width} ${height}">
      <image href="/island/maps/${code}-color.webp" width="${W}" height="${H}" preserveAspectRatio="none"/>
      ${line}
      <g transform="translate(${cx} ${cy}) scale(${unit}) rotate(${bearing})">
        <path d="M0-24 L14 15 0 9 -14 15Z" fill="white" stroke="#111" stroke-width="3" stroke-linejoin="round"/>
      </g>
      <g class="camera-scale" transform="translate(${left} ${top}) scale(${unit})">
        <path d="M451 46V19m-7 8 7-8 7 8" stroke="white" fill="none" stroke-width="3"/><text x="444" y="68">N</text>
        <g transform="translate(21 273)">${scale}</g>
      </g>
    </svg>
    <div><strong>Nearest Explore start</strong>
      <a href="${link}" data-arrival aria-haspopup="dialog">${start} ${icon('expand')}</a>
      <span>${span} in a straight line${onTop?'':' · marked with a dot'}</span>
      <strong>${above} m above the game surface</strong>
      <span>Pitch ${pitch}° · Vertical view ${lens}°</span>
      <span>UTM 5N · NAD83<br>${Math.round(east+x)} E · ${Math.round(north-z)} N</span>
    </div>
    </div>
    <div class="survey-credits">The arrow marks the game view. The photographer’s position can differ. ${date.slice(0,4)}-${date.slice(4,6)}-${date.slice(6)} · ${esc(credit)}</div>
  </details>`;
}

function pairs(code){
  const list=comparisons[code],stop=stops.find(s=>s.explore===code);
  const options=list.map(([k,name])=>`<option value="${k}">${esc(name)}</option>`).join('');
  const buttons=list.map(([k,name],i)=>`<button type="button" data-visit="${k}" aria-pressed="${!i}">${esc(name)}</button>`).join('');
  const views=list.map(([k,name,frame,note],i)=>{
    const p=plates[k],src=typeof frame==='number'?'arrivals/'+code+'-'+frame:frame;
    assert.equal(p.stop,stop.id);
    if(typeof frame==='number')assert(islands[code].atlas.stops[frame]);
    const picture=(url,label,alt)=>`<a href="${url}" class="frame" aria-label="Enlarge ${esc(label+' · '+name)}" data-caption="${esc(alt)}">
      <img src="${url}" alt="${esc(alt)}" loading="lazy" decoding="async"><span class="expand">${icon('expand')}</span></a>`;
    const byline=p.credit+(p.date?' · '+p.date:'');
    return `<div class="visit-scene" data-scene="${k}"${i?' hidden':''}>
      <div class="study-pair" data-gallery>
        <div><span>Photograph</span>${picture('/island/plates/'+k+'.webp','photograph',name+' · '+byline)}</div>
        <div><span>Parkbound</span>${picture('/images/'+src+'.webp','game capture',name+' · Parkbound · 3840 × 2160')}</div>
      </div>
      <h3>${esc(name)}</h3><p>${esc(note)}</p>
      ${cameraMap(code,frame)}
      <div class="survey-credits">${outside(p.page,p.title)} · ${esc(byline)} · ${outside(p.license,p.rights)} · Resized and converted to WebP.</div>
    </div>`;
  }).join('');
  return `<figure class="visits island-pairs" id="explore-views"><div class="visit-layout">
      <div class="visit-points"><div class="profile-top"><strong>Compare views</strong>${viewLink('this comparison')}</div>
      <select aria-label="Choose a comparison">${options}</select>
      <div role="group" aria-label="Choose a comparison">${buttons}</div></div>
      <div class="visit-stack" aria-live="polite">${views}</div></div>
    <figcaption>Open either image, then use the arrows to compare at full size. The cameras and dates differ. ${file(root+'data/photos.json','Photo register')}</figcaption></figure>`;
}

export function islandStudy(code){
  const id=stops.find(s=>s.explore===code).id;
  return h('Photographs and game views',pairs(code))+
    h('Race and alternatives',
      'Compare the race with two alternatives. Move along the profile to read ground level and track height at the same spot. The black line follows the game surface on the selected route. Each alternative shows ground alone. Distances here follow the original survey. The race map above starts at the grid.',
      survey(code),
      `<div class="world-links">${file(islandRefs(id)[0],'Route decisions')}${file(root+'maps/'+id+'.geojson','Map data')}${file(root+'profiles/sightlines.json','Camera measurements')}</div>`,
      `<div class="survey-credits">These are game routes. Vehicle access, road widths and crossings are fictional.</div>`);
}
