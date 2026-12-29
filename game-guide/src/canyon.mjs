import {tripFilm} from './course-film.mjs';
// The race and Explore agree everywhere except Sunset Crater. Race on the
// original Lava Flow lap, walk the flow in the Bonito road district.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {read,trips,canyon,route} from './game.mjs';
import {section as h,esc,gallery,link,media,parkLine} from './blocks.mjs';
import {pinList,related,tripSheets} from './atlas.mjs';
import {locationFor} from './locations.mjs';
import {pairs} from './comparisons.mjs';
import {guideLink} from './guide-maps.mjs';
import {canyonLayers,canyonWindows,canyonCredit} from './route-maps.mjs';
import {file,seriesIntro,surveyTabs} from './field.mjs';

const root='geography/fieldwork/grand-canyon-country/';
const get=key=>JSON.parse(read(root+key));
const stops=trips.find(t=>t.id==='grand-canyon-country').stops;
const lines=get('profiles/options.json');
const measured=JSON.parse(read('game-guide/measurements/canyon-lines.json'));
const sha=data=>createHash('sha256').update(data).digest('hex');
assert.equal(sha(read(root+'profiles/options.json')),measured.options_sha256);
assert.deepEqual(Object.keys(measured.courses),stops.map(s=>s.race));
for(const {race,explore} of stops){
  const s=measured.courses[race],first=lines[explore][0];
  assert.equal(s.trace_sha256,sha(readFileSync(new URL('../.work/routes/'+race+'.dat',import.meta.url))),race+' centreline');
  assert.equal(s.heights_m.length,first.profile.length);
  assert(Math.abs(s.fitted_m-first.length)<.1);
}
export const canyonRefs=id=>[
  'docs/road-trips/research/'+(id??'trip/grand-canyon-country')+'/brief.md',
  root+'README.md',root+'data/photos.json',root+'imagery/register.json',root+'layers.py',
  root+'terrain/grids.json',root+'maps/layers.json',root+'profiles/options.json',
  'web/gpu/parks/grand_canyon/README.md','web/gpu/parks/grand_canyon/journeys.py','game-guide/tools/guide_maps.py',
  ...(id?[root+'maps/'+id+'.geojson',root+'data/laser.json',root+'profiles/sightlines.json',
    'web/gpu/parks/grand_canyon/cameras.json',
    'game-guide/measurements/canyon-lines.json','game-guide/measurements/canyon-plans.json','game-guide/measurements/canyon-frames.json',
    'apple/Parkbound/RaceVerification.swift']: [root+'imagery/orbit.json',root+'trip_map.py',root+'maps/trip.json','game-guide/tools/RidgeFilm.swift','apple/Platform/GrandviewMusic.swift']),
  ...(id==='grand-canyon-south-rim'?[root+'profiles/reveal.json',root+'data/outcrop.json',root+'profiles/duck.json','web/gpu/parks/grand_canyon/limestone.py','apple/Platform/GrandviewMusic.swift']:[])];

export const canyonLead={
  WACA:'Start north of the canyon. The first mile dips into a hollow in the ponderosas. Carry speed out of it, then follow the double yellow line to the turn above the visitor loop.',
  SUCR:'Three short laps through the Bonito Lava Flow. The lamps trace the downhill turns. The last tight right brings the crater back into view above the start line.',
  WUPA:'Pass the visitor turn, drop into the low ground and climb toward Doney. The open grass makes the slope hard to read until the banks close in on both sides.',
  GRCA:'Follow Desert View Drive east through the pines. Brake for the sharp left at the Grandview sign. The spur climbs, then drops toward two chequered posts on the rim.'
};
export const canyonVisits={
  WACA:'The road loops past the visitor center. Leave the kart and follow the upper path to the patio or the second overlook. Look across the canyon for the pale limestone ledges below the trees.',
  BONI:'Park at the Lava Flow turn and take the path out to the broken rock. Back on Loop Road, drive east to Cinder Hills to see the red crest of Sunset Crater.',
  WUPA:'From the visitor entrance the road climbs through grass and scattered junipers to Doney. Take the long guide in reverse to watch the black ground and ponderosas return at Sunset Crater.',
  GRCA:'Start by Duck on a Rock or drive east along the rim. Step out at Grandview, Moran and Lipan, then walk up to the Watchtower at Desert View. Look for a bend of the Colorado below Lipan.'
};
const raceDistance=({course})=>course.miles+' mi'+(course.stage?'':' × 3');
export const canyonIntro=t=>seriesIntro(t,Object.fromEntries(t.stops.map(s=>
  [s.explore,raceDistance(s)+' · '+s.course.trail]
)));
// All locations are in UTM zone 12. The regional study uses NAD83. The
// inherited SUCR origin uses WGS84 (below one 30 m pixel at this scale).
export function canyonMap(t,native){
  const layers=get('maps/trip.json');
  const {bounds:[west,south,east,north],shape:[height,width]}=layers.satellite;
  assert.deepEqual(layers.relief.bounds,layers.satellite.bounds);
  const unit=(east-west)/1200;
  const place=(e,n)=>{
    assert(e>=west&&e<=east&&n>=south&&n<=north,'Outside northern Arizona sheet');
    return [+((e-west)/unit).toFixed(2),+((north-n)/unit).toFixed(2)];
  };
  const through=(code,title)=>{
    const {utm:[e,n],atlas}=canyon[code];
    const path=JSON.parse(read('game-guide/.work/paths/'+code+'.json'));
    assert.equal(path.digest,atlas.sha256);
    const i=atlas.guides.findIndex(g=>g.title===title);
    assert(i>=0,title);
    const points=path.paths[i].map(([x,z])=>place(e+x,n-z)).join(' ');
    return `<polyline class="route-halo" points="${points}"/><polyline class="approach" points="${points}"/>`;
  };
  // The two directions on Loop Road lie on the same survey. Draw once.
  const drives=through('BONI','Volcano to grassland')+through('GRCA','Across the South Rim');
  const keys={WACA:[650,1100,-1],SUCR:[706,780,-1],WUPA:[816,560,-1],GRCA:[558,292,1]};
  const legs=t.stops.map((s,i)=>{
    const [e,n]=s.race==='SUCR'?JSON.parse(read('atlas/SUCR/profile.dat')).origin:canyon[s.explore].utm;
    const rows=route(s.race).samples;
    const stride=s.race==='SUCR'?3:12;
    const p=rows.filter((_,j)=>j%stride===0||j===rows.length-1).map(({x,z})=>place(e+x,n-z));
    const [x,y]=p[s.race==='GRCA'?p.length-1:0],[a,b,side]=keys[s.race];
    const desc=esc(s.location+' · '+s.mapName),points=p.join(' ');
    return `<a href="/${s.key}/" data-pin="${i}" aria-label="Open ${desc}">
      <title>${desc}</title>
      <polyline class="route-halo" points="${points}"/><polyline class="route-ink" points="${points}"/>
      <polyline class="route-target" points="${points}"/>
      <path class="leader" d="M${x} ${y} L${a} ${b}"/>
      <g transform="translate(${a} ${b})"><circle r="20"/><text class="number" y="8">${s.n}</text>
        <g text-anchor="${side===1?'start':'end'}">
          <text class="label island-location" x="${side*30}" y="-6">${esc(s.location)}</text>
          <text class="label bend-place" x="${side*30}" y="-7">${esc(s.compact)}</text>
          <text class="label" x="${side*30}" y="23">${esc(s.mapName)}</text>
        </g>
      </g></a>`;
  }).join('');
  const landmarks=Object.entries(layers.relief.landmarks).map(([name,utm])=>{
    const mountain=name==='San Francisco Mountain';
    return `<g transform="translate(${place(...utm)})">
      ${mountain?'<path class="crest" d="M-10 7 L0 -10 10 7Z"/>':'<circle r="5" fill="white" stroke="#111" stroke-width="3"/>'}
      <text class="label" text-anchor="${mountain?'end':'start'}" x="${mountain?-18:18}" y="${mountain?7:-12}">${esc(name)}</text></g>`;
  }).join('');
  const draw=(k,title)=>{
    if(k==='game')return native;
    const source=k==='satellite'?
      'Landsat 9 · June 27, 2025. Imagery courtesy of the U.S. Geological Survey. Gray shows relief in the few masked pixels.':
      'USGS 3DEP · Shaded relief at 30 m with light from the northwest.';
    const ruler=20000/unit;
    return `<div class="map-pair local-map park-stops">
      <div class="plate island-sheet bend-sheet canyon-sheet">
        <img src="/canyon/maps/${layers[k].file}" width="${width}" height="${height}" loading="lazy" decoding="async" alt="${title} · Northern Arizona, north up">
        <svg viewBox="0 0 1200 ${(north-south)/unit}" role="group" aria-label="Northern Arizona · Open a course">
          ${drives}${landmarks}${legs}
          <g transform="translate(56 974)"><path class="ruler" d="M0 -9 V0 H${ruler} V-9"/>
            <text class="label" x="${ruler/2}" y="-18" text-anchor="middle">20 km</text></g>
        </svg>
      </div>
      ${pinList(t,undefined,s=>' · '+raceDistance(s))}</div>
      <p class="survey-credits">Solid lines mark the four races. Dashes follow Loop Road and Desert View Drive in Explore. North is up. ${source}
        ${file(root+'maps/trip.json','Map registration')}</p>`;
  };
  return tripSheets(t,'canyon',[['game','Game map'],['satellite','Satellite'],['relief','Elevation']],draw);
}

export function canyonTrip(t){
  return h('Four races in motion',
    tripFilm(t,'canyon/stages-waca-01-middle-hud',t.name+' · 12 seconds at 4K60'),
    `The Watch camera follows Maple through four separate races. The last six seconds stay on the South Rim through the finish. The film runs at 60 frames a second. Watch ${link('sound/music#grandview-in-motion','the last 713 m with the score')} in one take. Compare `+
    `${link('graphics/quality#canyon-live','live frame rates')} and ${link('graphics/quality#grand-canyon-country-at-4k','GPU times')} for the races and guided drives at 4K.`)+
    h('Between races',
      'Choose Next after a finish to keep the field and rules. The trip counts three stages and all three laps at Sunset Crater. In split screen each driver has a separate total. In solo play, choose Explore to stay at the park.',
      gallery([
        ['menus/waca-record','Walnut Canyon · The first result'],
        ['menus/sucr-arrival','Sunset Crater Volcano · Arrival at the circuit'],
        ['menus/wupa-explore','Wupatki · Choosing a start'],
        ['menus/grca-split-record','Grand Canyon · Trip totals for both drivers']
      ]))+
    h('Loop Road in both directions',
      `The two middle parks share one continuous road. Start ${guideLink('BONI','Volcano to grassland')} at Sunset Crater Volcano and follow Loop Road to Wupatki. The park map gives the distance and time for each drive. Allow about 77 minutes for the full 34.5 miles. In the book, choose <em>Same spot in reverse</em> on the guide map to see that point on ${guideLink('WUPA','Grassland to volcano')}. Both drives are untimed.`,
      gallery([
        ['arrivals/BONI-4','Sunset Crater Volcano · The path beside the lava flow'],
        ['arrivals/BONI-7','Cinder Hills · Red cinders above the flow'],
        ['arrivals/WUPA-2','Wupatki · The Painted Desert horizon'],
        ['arrivals/WUPA-7','The high return · Looking back toward the peaks']
      ]),
      `For shorter drives at the other two stops, try ${guideLink('WACA','Lower bends')} above Walnut Canyon and ${guideLink('GRCA','To Grandview')} on the South Rim.`,
      `<div class="world-links">${related('world/field-guide','How we research a place')}${file(canyonRefs()[0],'Route decisions')}${file(root+'README.md','Northern Arizona sources')}</div>`);
}

// The notes refer to distances along each study in driving order, including
// the reversed entrance at Walnut Canyon. Distances are in plan, in metres.
const studies={
  WACA:[
    ['South to the visitor loop','pine','The first dip leaves room to pass. The steeper climb comes just after the lowest point.',[
      [416,'Opening bend','The road changes direction by only 13° here. Most of the field can stay abreast.'],
      [1460,'Pine hollow','This is the lowest part of the approach, about 27 m below the start.'],
      [3544,'Last rise','The road climbs again before it swings southwest toward the canyon.']]],
    ['North to the forest','pine','A reverse study from the visitor end. The long approach becomes a climb out of the hollow near the end.',[
      [0,'High start','The road starts just short of the visitor loop.'],
      [2980,'Low point','The hollow comes more than halfway through this direction.'],
      [4032,'Last bend','The bend near the southbound grid is now the last turn before the finish.']]],
    ['South from the clearing','pine','This short option isolates the bends nearest the rim. The visitor circulation stays beyond the finish.',[
      [380,'Small dip','The first groove in the profile is shallow compared with Pine hollow.'],
      [544,'Climb','The grade picks up just past the dip.'],
      [1142,'Shoulder','The centreline sweeps round the wooded bank.']]]
  ],
  BONI:[
    ['One lap through the flow','bonito','The timed lap rounds off the tight walking turns. The lumpy ground beneath it is easiest to see on the last rise.',[
      [0,'Grid','The last and first samples meet here. Follow the black line for the road height in the race.'],
      [480,'High ground','The loop crosses a ridge in the broken lava.'],
      [700,'Hollow','The lap drops about 18 m from the high ground into this hollow.'],
      [1028,'Return','A tight turn points the kart back toward the grid.']]],
    ['East toward Cinder Hills','lava','A road stage study past the Bonito flow. Its ups and downs stay in Explore as a guided drive.',[
      [1120,'First dip','The road bottoms out before passing the paths near the flow.'],
      [3440,'High shoulder','This crest stands above the last stretch to the overlook.'],
      [4596,'Cinder bend','The broad turn opens up the slope above the road.']]],
    ['East beyond the overlook','cinders','A downhill study on Loop Road. It loses almost 200 m in just over three miles.',[
      [404,'Early turn','The sharpest turn comes before the descent gathers speed.'],
      [1462,'Long descent','The grade here falls about eight metres per hundred.'],
      [5100,'Lower ground','The road keeps descending toward the open desert beyond this study.']]]
  ],
  WUPA:[
    ['Northwest toward Doney','doney-drive','The first third trends downhill. The final climb gains about 182 m from the low ground to the crest.',[
      [1666,'Visitor turn','Stay on Loop Road as it bends past the visitor area.'],
      [2900,'Low ground','The long climb starts here, well after the opening bend.'],
      [6906,'Steep cut','A short pitch in the climb rises about 12 m per hundred.'],
      [8580,'Doney crest','The timing line sits just beyond the crest.']]],
    ['North into the basin','painted-drive','The same road seen earlier in the journey. The line loses about 165 m on its way into the grassland.',[
      [0,'Saddle','The route starts near the top of the descent.'],
      [7178,'Late bend','A shallow bend changes the view across the lower plain.'],
      [7780,'Bottom','The road rises a few metres just before the end.']]],
    ['North through the grassland','grass-drive','A gentler section on the far side of Doney. The full line stays within an eleven-metre band of elevation.',[
      [300,'Open crest','The highest ground comes early.'],
      [2146,'Broad turn','The road curves across the nearly level plateau.'],
      [2948,'Shallow dip','The steepest drop here is less than three metres per hundred.']]]
  ],
  GRCA:[
    ['East to Grandview Point','grapevine','The spur carries the timing line past the last trees. The camera lifts after the race to show the ground beyond it.',[
      [0,'Forest grid','The first part of the course runs east on Desert View Drive.'],
      [4342,'Long rise','The road gains height in short steps as it follows the forested rim.'],
      [6798,'Grandview turn','A left of about 108° puts the kart on the spur. There is just over a kilometre left.'],
      [7100,'High point','The spur crests, then falls about 21 m toward the line.']]],
    ['East on Desert View Drive','moran-drive','A through route that stays on the main road. The long descent replaces the left turn to Grandview.',[
      [500,'Early crest','The first rise is the high point of the study.'],
      [4838,'Steep section','The road drops by more than seven metres per hundred.'],
      [6680,'Low point','The line climbs toward the next rim turn.']]],
    ['Northeast to Lipan','lipan-drive','A later turn off Desert View Drive. This spur finishes on a climb with the Colorado below the point.',[
      [2760,'Dip','The early rolling section reaches its lowest ground.'],
      [5938,'Lipan turn','The left turn leads onto a much shorter spur than Grandview.'],
      [6380,'Final climb','The road climbs steeply in the last two hundred metres.']]],
    ['Northeast to Moran','moran-drive','The road runs downhill toward Moran. This approach gives the driver only a short stretch on the spur itself.',[
      [3028,'Descent','The road tips into the long drop.'],
      [4860,'Low point','A gentle rise starts here and continues toward the overlook.'],
      [6600,'Moran turn','The near right angle leaves about 115 m between the turn and the end.']]]
  ]
};

const image=name=>{
  const sheet=canyonLayers[name]??canyonWindows[name];
  assert(sheet?.file.endsWith('.webp'),name);
  return {bounds:sheet.bounds,src:'/canyon/'+(canyonLayers[name]?'maps':'imagery')+'/'+sheet.file,
    credit:name.endsWith('-relief')?'USGS 3DEP · 16 m shaded relief':
      canyonCredit+' · '+sheet.pitch+' m grid'+(name.endsWith('-drive')?' · 8 m photograph at the edges':'')};
};
const region={WACA:'flagstaff',BONI:'north',WUPA:'north',GRCA:'south'};

function survey(code,race){
  assert.equal(studies[code].length,lines[code].length);
  return surveyTabs(lines[code].map(({title,profile,start,length,ring},rank)=>{
    const [direction,sheet,summary,labels]=studies[code][rank];
    const key=code.toLowerCase()+'-'+(rank+1);
    const points=profile.map(([s,e,n,h],i)=>[s,e,n,h,rank===0?measured.courses[race].heights_m[i]:null,s,title]);
    const moments=labels.map(([at,title,note])=>{
      const i=points.reduce((j,p,k)=>Math.abs(p[0]-at)<Math.abs(points[j][0]-at)?k:j,0);
      const here=points[i][0];
      assert(Math.abs(at-here)<=10.1,key+' '+title);
      return {i,title,note,source:`profiles/options.json ${code} · ${here} m`};
    });
    const map=image(sheet),relief=image(region[code]+'-relief');
    for(const {bounds:[w,s,e,n]} of [map,relief])
      assert(points.every(([,x,y])=>x>w&&x<e&&y>s&&y<n),key+' outside imagery');
    assert.equal(points.at(-1)[0],length);
    return {key,root,grid:0,surface:rank===0?'Track':null,
      label:rank?'Alternate study':'Playable race',spec:{name:title,structures:[],start,direction,end:!ring},
      points,listing:{summary},moments,map,relief,distance:length,count:points.length,measurements:root+'profiles/options.json'};
  }),locationFor(code));
}
const comparisons={
  WACA:[
    ['wacavc1','Patio view',8,'From above the visitor center, follow the wooded channel into the distance. The game camera sits above and just beyond the patio.'],
    ['waca0','Limestone shelves',9,'The second overlook looks down at the steps in the opposite wall. The photograph includes a longer view north to the peaks.'],
    ['wacavc0','Visitor center',7,'The photograph shows the low entrance canopy at eye level. From the turn in the game you can see the roof, the length of the building and the drop behind it.']
  ],
  BONI:[
    ['np6','Cinder Hills',7,'The red crown rises above a thinner band of pines. The park photograph includes the direction sign. The game view looks across the turn.'],
    ['sucr1','Bonito Lava Flow',5,'Look at the broken edges where dark lava blocks meet the smoother slope of cinders. In Explore, walk to the end of the path for this view.'],
    ['np3','Flow beside the road',4,'The game puts the rail on the path beside the flow. The photograph looks past a fence and sign into the lava.'],
    ['sucr2','Lenox and the peaks',9,'The game looks along Loop Road toward the cones. The photograph shows the distant peaks in snow.']
  ],
  WUPA:[
    ['np27','Grass and juniper',7,'Look across the open ground toward the San Francisco Peaks. The photograph shows snow on the summits. The game view is farther along the paved road.'],
    ['wupavc1','Eastern horizon',2,'Low vegetation leaves a wide strip of sky above the Painted Desert. The park photograph is from the visitor area. The game view is from the approach.'],
    ['wupavc0','Visitor entrance',4,'Compare the long, low roof and the opening below it. The road in front of the visitor center is a free start away from the racing line.']
  ],
  GRCA:[
    ['np42','Grandview Point',6,'From the point, follow the sunlit spines into the shadow of the inner canyon. The high camera over Horseshoe Mesa looks farther down than the park photograph.'],
    ['np45','Duck on a Rock',1,'Laser returns give the approximate height of the cap above the shelf. Follow the projecting lip on the right and the juniper leaning in from the left. The outline between those points comes from this photograph.'],
    ['np44','Moran Point',7,'Use the light rock at the near edge to line up the far rim. The game looks farther east along the cliff.'],
    ['np43','Lipan Point',9,'The river catches the light between the ridges in the game. From the park camera, rain almost hides the water.'],
    ['grca4','Desert View',10,'The round tower stands above the bend of the Colorado. The game camera is on the plaza side of the tower.']
  ]
};
const {photos,policy}=get('data/photos.json');
const plates=Object.fromEntries(Object.entries(photos).map(([k,p])=>[k,{
  ...p,stop:stops.find(s=>s.explore===p.code).id,date:p.cameraDate,license:policy,rights:'NPS image policy'
}]));
const photoStudy={
  comparisons,stops,root,plates,folder:'canyon',zone:12,
  cards:JSON.parse(read('web/gpu/parks/grand_canyon/cameras.json')),
  widthMetres:{WACA:760,BONI:1350,WUPA:1700,GRCA:1220},
  backdrop(code,camera,start){
    const options=Object.entries({...canyonWindows,...canyonLayers})
      .filter(([id])=>!id.endsWith('-relief')).sort(([,a],[,b])=>a.pitch-b.pitch);
    const found=options.find(([, {bounds:[w,s,e,n]}])=>[camera,start].every(([x,y])=>x>w+100&&x<e-100&&y>s+100&&y<n-100));
    return image(found?.[0]??region[code]);
  }
};

// This older NAIP window includes the cone, the main road and the whole
// circuit. Project both coordinate systems onto it in metres.
function bonito(){
  const code='BONI',area=canyon[code];
  const {rgb:{xmin,ymax,resolution,width,height}}=JSON.parse(read('geography/tour/terrain/SUCR/info.json'));
  assert(width===1360&&height===1360&&resolution===2);
  const project=([e,n])=>[(e-xmin)/resolution,(ymax-n)/resolution].map(x=>+x.toFixed(2));
  const chart=JSON.parse(read('game-guide/.work/paths/BONI.json'));
  assert.equal(chart.digest,area.atlas.sha256);
  const road=i=>chart.paths[i].map(([x,z])=>project([area.utm[0]+x,area.utm[1]-z]));
  const [e,n]=JSON.parse(read('atlas/SUCR/profile.dat')).origin;
  const lap=route('SUCR').samples.map(({x,z})=>project([e+x,n-z]));
  assert(lap.every(([x,y])=>x>580&&x<800&&y>615&&y<768),'Bonito lap registration');
  const ink=(points,stroke,dash='')=>`<path d="M${points.map(x=>x.join(',')).join(' ')}" stroke="#111" stroke-width="12"/>
    <path d="M${points.map(x=>x.join(',')).join(' ')}" stroke="${stroke}" stroke-width="6" stroke-dasharray="${dash||'none'}"/>`;
  const named=(x,y,title,leader,anchor='middle')=>`<path d="${leader}" stroke="#fff" stroke-width="3"/>
      <text text-anchor="${anchor}" x="${x}" y="${y}" fill="#fff" stroke="#171717" stroke-width="9" paint-order="stroke" font-weight="700" font-size="44">${title}</text>`;
  const modes=[['both','Both'],['lap','Lap'],['drive','Drive'],['air','Aerial']];
  const draw=(k,i)=>`<div id="bonito-${k}"${i?' hidden':''}>
    <svg width="100%" viewBox="0 125 1360 900" role="img" aria-label="Lava Flow Trail and Bonito · ${modes[i][1]} · North up">
      <image href="/references/sucr.webp" width="1360" height="1360"/>
      <g fill="none" stroke-linecap="round" stroke-linejoin="round">
        ${k==='drive'||!i?ink(road(1),'white')+ink(road(0),'white')+
          named(246,460,'Loop Road','M246 481L246 595')+
          named(354,857,'Bonito path',`M455 816L${road(0).at(-1)}`):''}
        ${k==='lap'||!i?ink(lap,'#ffcc39')+
          named(970,870,'Lava Flow Trail','M820 830L747 739'):''}
        <path d="M55 944v12h250v-12" stroke="#fff" stroke-width="5"/>
        <text x="180" y="928" fill="#fff" text-anchor="middle" font-size="36" stroke="#111" stroke-width="6" paint-order="stroke">500 m</text>
      </g>
    </svg></div>`;
  return h('The lap beside Loop Road',
    `Race three laps on the yellow circuit. Look for the ${link('art/landscapes#lava-flow-trail','gate and basalt turn')}. In Explore, the white line follows Loop Road. Take ${guideLink(code,'The lava road')} to park and walk out to the flow, or stay on the road for ${guideLink(code,'Cinder Hills ascent')}.`,
    `<figure>${parkLine(locationFor(code))}<div class="atlas-tabs switch" role="group" aria-label="Show on the Bonito aerial">
    ${modes.map(([k,label],i)=>`<button type="button" data-map="${k}" aria-controls="bonito-${k}" aria-pressed="${!i}">${label}</button>`).join('')}</div>
    ${modes.map(([k],i)=>draw(k,i)).join('')}
    <figcaption>USDA NAIP via USGS The National Map · 2 m grid · North up</figcaption></figure>`);
}

function grandview(){
  return h('Across the line',
    'The pines thin out on the last descent. When the front kart crosses the line the camera continues up, leaving the road below the frame. Look across the inner canyon toward Vishnu Temple.',
    gallery([
      ['canyon/stages-grca-flag','Grandview Point · The timing posts'],
      ['canyon/stages-grca-climb','Grandview Point · Above the road'],
      ['canyon/stages-grca-rim','Grandview Point · Looking across the canyon']
    ]),
    `Watch the ${link('sound/music#grandview-in-motion','uncut approach with the score')} or compare ${link('world/trips/grand-canyon-country#four-races-in-motion','all four races')}. The ${link('graphics/quality#grandview-rise','camera check')} follows the distant wall during the climb.`);
}

export function canyonStudy(race){
  const {id,name,explore:code}=stops.find(s=>s.race===race);
  assert(canyon[code]);
  return h('Photographs and game views',pairs(code,photoStudy))+
    (race==='SUCR'?bonito():race==='GRCA'?grandview():'')+
    h('Race and alternatives',
      'The first tab follows the race. Gray shows the ground and black follows the centre of the track. The other tabs compare local routes studied for this stop.'+
        (code==='BONI'?' The race follows the original circuit through the flow. Both road studies are available as untimed drives.':''),
      survey(code,race),
      media('/canyon/maps/'+id+'.webp',name+' · Routes and camera positions'),
      `<div class="world-links">${file(canyonRefs(id)[0],'Route decisions')}${file(root+'maps/'+id+'.geojson','Map data')}${file(root+'profiles/sightlines.json','Camera measurements')}${code==='GRCA'?file(root+'profiles/duck.json','Duck on a Rock profile'):''}</div>`,
      '<div class="survey-credits">These maps describe the game. The kart roads, access and driving conditions are fictional.</div>');
}
