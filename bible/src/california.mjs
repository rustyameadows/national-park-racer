// The grove circuit and Bald Hills Road are neighbouring surveys with
// distinct origins. All other California races share the Explore frame.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {read,trips,california,californiaDisplay,route} from './game.mjs';
import {section as h,esc,gallery,link,video,media,parkLine,num} from './blocks.mjs';
import {pinList,related,tripSheets} from './atlas.mjs';
import {locationFor} from './locations.mjs';
import {pairs} from './comparisons.mjs';
import {guideLink} from './guide-maps.mjs';
import {terrain,pacificLayers,pacificWindows,pacificCredit,pacificSheets} from './route-maps.mjs';
import {file,seriesIntro,surveyTabs} from './field.mjs';

const root='geography/fieldwork/california-dreamin/';
const get=key=>JSON.parse(read(root+key));
const stops=trips.find(t=>t.id==='california-dreamin').stops;
const lines=get('profiles/options.json');
const measured=JSON.parse(read('bible/measurements/california-lines.json'));
const sha=data=>createHash('sha256').update(data).digest('hex');
assert.equal(sha(read(root+'profiles/options.json')),measured.options_sha256);
assert.deepEqual(Object.keys(measured.courses),stops.map(s=>s.race));
for(const {race,explore} of stops){
  const s=measured.courses[race],first=lines[explore][0];
  assert.equal(s.trace_sha256,sha(readFileSync(new URL('../.work/routes/'+race+'.dat',import.meta.url))),race+' centreline');
  assert.equal(s.heights_m.length,first.profile.length);
  assert(Math.abs(s.fitted_m-first.length)<.11);
}
export const californiaRefs=id=>[
  'docs/road-trips/research/'+(id??'trip/california-dreamin')+'/brief.md',
  root+'README.md',root+'data/photos.json',root+'imagery/register.json',root+'imagery/orbits.json',
  root+'terrain/grids.json',root+'layers.py',root+'maps/layers.json',root+'profiles/options.json',
  'web/gpu/parks/california/README.md','web/gpu/parks/california/journeys.py','bible/tools/guide_maps.py',
  ...(id?[root+'maps/'+id+'.geojson',root+'data/laser.json',root+'profiles/sightlines.json',
    'web/gpu/parks/california/cameras.json','bible/measurements/california-lines.json',
    'bible/measurements/california-plans.json','bible/measurements/california-frames.json',
    'apple/Parkbound/RaceVerification.swift']:['bible/tools/RidgeFilm.swift','bible/tools/RaceSound.swift','bible/measurements/california-sound.json','apple/Platform/DriveAudio.swift','apple/Platform/RoadTrips.swift']),
  ...(id==='redwood'?['geography/tour/charts/REDW-line.csv','atlas/REDW/profile.dat','geography/tour/terrain/REDW/info.json']:[]),
  ...(id==='point-sur'?[root+'data/lagoon.json',root+'data/spans.json','web/gpu/parks/california/structures.py']:[]),
  ...(id==='mendocino-headlands'||id==='point-sur'?[root+'data/roofs.json','web/gpu/parks/california/settlements.py']:[]),
  ...(id==='mendocino-headlands'||id==='leo-carrillo'?['web/gpu/parks/california/windows.py']:[])];

export const californiaLead={
  REDW:'Follow the small lights between the redwoods. The first half of the lap drops through a succession of shaded bends. Look past the trunks for the climb back to the line.',
  MEND:'Heeser Drive starts west across the meadow. The Pacific stays on the right until the turn into town. Carry speed up Little Lake Street, then brake for the left at Lansing. The last downhill takes you back to the coast.',
  PSUR:'Head south on Highway 1. Cross Rocky Creek and Bixby Creek, climb above the ocean at Hurricane Point, then follow the long descent to Little Sur River. The race ends on the highway with Point Sur ahead.',
  LEOC:'Start up on Mulholland. The trees close in on the lower turns. Turn left onto Pacific Coast Highway, then left again into the park. The last approach to North Beach runs beneath the highway you just crossed.'
};
export const californiaVisits={
  BALD:'Bald Hills Road passes under a timber footbridge. Park at the grove and walk over the road to find the trail. For a change of light, follow the creek road out to the gravel bar or take the high road to Gans Prairie.',
  MEND:'Leave the kart at the bluff path and follow the coast to the sea arch. Turn back through the village to see the water towers and the houses above Main Street. The road south crosses Big River.',
  PSUR:'Stop at the turnout to see the arch below Bixby Creek Bridge. At Little Sur, look for the narrow channel behind the sand spit. Leave the highway on the station road, then go on foot to the keepers’ houses and lantern.',
  LEOC:'Stay on the inland side for the sycamores and campground. Pass under the highway to reach the beaches. The lifeguard tower marks Sequit Point. Use free camera at the waterline to look through the two openings in the rock.'
};
const raceDistance=({course})=>course.miles+' mi'+(course.stage?'':' × 3');
export const californiaIntro=t=>seriesIntro(t,Object.fromEntries(t.stops.map(s=>
  [s.explore,raceDistance(s)+' · '+s.course.trail]
)));

function image(name){
  const layer=pacificLayers[name]??pacificWindows[name];
  assert(layer?.file.endsWith('.webp'),name);
  const credit=/-(relief|circuit)$/.test(name)?'USGS 3DEP · '+layer.pitch+' m shaded relief':
    name.endsWith('-wide')?'USGS Landsat · 2024 · 30 m':pacificCredit+' · '+layer.pitch+' m grid';
  return {bounds:layer.bounds,src:'/coast/'+(pacificLayers[name]?'maps':'imagery')+'/'+layer.file,credit};
}

// A statewide line would reduce the shortest lap to a dot. Keep the game
// itinerary for travel. Compare the four local courses at individual scales.
export function californiaMap(t,native){
  const draw=mode=>{
    if(mode==='game')return native;
    const relief=mode==='relief';
    const tiles=t.stops.map((s,i)=>{
      const {race,explore}=s;
      const [e,n]=race==='REDW'?JSON.parse(read('atlas/REDW/profile.dat')).origin:california[explore].utm;
      const {samples}=route(race);
      const m=terrain(race);
      const x=samples.map(s=>s.x),z=samples.map(s=>s.z);
      const l=Math.min(...x),r=Math.max(...x),a=Math.min(...z),b=Math.max(...z);
      const w=Math.min(m.step*m.width,m.step*m.height,Math.max(r-l,b-a)*1.20),h=w;
      assert(w>r-l&&h>b-a,s.race+' itinerary crop');
      const left=Math.min(m.left+m.width*m.step-w,Math.max(m.left,(l+r-w)/2));
      const top=Math.min(m.top+m.height*m.step-h,Math.max(m.top,(a+b-h)/2));
      const px=520/Math.max(w,h);
      const at=(u,v)=>[(260+(u-left-w*.5)*px).toFixed(2),(260+(v-top-h*.5)*px).toFixed(2)];
      const key=pacificSheets[explore][0]+(s.course.stage?'-relief':'-circuit');
      const {src,bounds:[W,S,E,N]}=image(key);
      const corner=relief?at(W-e,n-N):at(m.left,m.top);
      const [dw,dh]=relief?[E-W,N-S]:[m.width*m.step,m.height*m.step];
      const first=at(x[0],z[0]),last=at(x.at(-1),z.at(-1));
      const step=Math.max(1,Math.floor(samples.length/480));
      const ink=samples.filter((_,i)=>i%step===0||i===samples.length-1).map(p=>at(p.x,p.z)).join(' ');
      const bar=[2000,1000,500,200,100,50].find(v=>v*px<=150);
      const label=s.location+' · '+s.course.trail;
      return `<a class="coast-window" href="/${s.key}/" data-pin="${i}" aria-label="Open ${esc(label)}">
        <svg viewBox="0 0 520 520" role="img" aria-label="${esc(label)} · north up">
          <image href="${relief?src:'/'+m.folder+'/'+m.file}" x="${corner[0]}" y="${corner[1]}" width="${dw*px}" height="${dh*px}" preserveAspectRatio="none"/>
          <polyline points="${ink}" fill="none" stroke="#181818" stroke-width="10" stroke-linejoin="round"/>
          <polyline points="${ink}" fill="none" stroke="white" stroke-width="5" stroke-linejoin="round"/>
          <circle cx="${first[0]}" cy="${first[1]}" r="9" fill="white" stroke="#111" stroke-width="4"/>
          ${s.course.stage?`<rect x="${last[0]-9}" y="${last[1]-9}" width="18" height="18" stroke="#111" stroke-width="4" fill="white"/>`:''}
          <g transform="translate(${race==='LEOC'?Math.round(497-bar*px):23} 490)" fill="white" stroke="#171717" paint-order="stroke">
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
      <p class="survey-credits">Each park has its own scale. North is up. Circles mark the start, squares the finish of each stage. ${relief?'USGS 3DEP · 2 m grids for the circuits, 16 m for the stages and the edge of the Mendocino survey':pacificCredit+'. The change in ocean colour off Big Sur follows the join between flights'}. ${file(root+'maps/layers.json','Map registration')}</p>`;
  };
  return tripSheets(t,'coast',[['game','Game map'],['satellite','Aerial'],['relief','Elevation']],draw);
}

export function californiaTrip(t){
  const meters=JSON.parse(read('bible/measurements/california-sound.json')).map(([m])=>Math.round(m));
  const station=`<span class="coast-station" data-film-stations="${meters.join(',')}"><b>${meters[0]}</b> m from the start</span>`;
  return h('Four races in motion',
    video('california-dreamin','california/stages-redw-01-middle-hud','California Dreamin’ · 12 seconds at 4K60','Stereo',station),
    `<div class="cue-list coast-cues">${t.stops.map((s,i)=>`<button type="button" data-cue="${i*3}"><span>0:0${i*3}</span><span class="coast-subject"><small>${esc(s.compact)}</small>${esc(s.course.trail)}</span></button>`).join('')}</div>`,
    `Follow Maple through the grove. Watch pulls back over the Mendocino bluffs and swings out over Bixby Creek. In the last shot, listen for the ${link('sound/environment#california-dreamin','change in wind and surf')} as the kart passes under Pacific Coast Highway.`)+
    h('Between races',
      'Choose Next at the finish to keep the field and rules for the next park. Travel between parks is untimed. In split screen the game keeps a separate four-race total for each driver. In solo play, choose Explore here to stay at the park.',
      gallery([
        ['menus/redw-record','Lady Bird Johnson Grove · The first result'],
        ['menus/mend-arrival','Mendocino Headlands · Village and bluff'],
        ['menus/psur-explore','Point Sur · Choosing an Explore start'],
        ['menus/leoc-split-record','Leo Carrillo · Both drivers’ trip totals']
      ]))+
    h('Off the racing line',
      `Start with ${guideLink('BALD','Creek road')} for a short trip to the water. In Mendocino, ${guideLink('MEND','Village return')} adds Main Street to the bluff loop. ${guideLink('PSUR','Coast Highway')} follows the longest stretch of Highway 1. ${guideLink('LEOC','Out to the beach')} takes both levels of the crossing at Arroyo Sequit.`,
      gallery([
        ['arrivals/BALD-7','Gravel bar on Redwood Creek'],
        ['arrivals/MEND-3','The opening below the bluff'],
        ['arrivals/PSUR-11','The lantern above the Pacific'],
        ['arrivals/LEOC-5','A campsite in the shade']
      ]),
      `<div class="world-links">${related('graphics/quality#'+(californiaDisplay?'california-live':'california-dreamin-at-4k'),'4K measurements')}${related('world/field-guide','How we research a place')}${file(californiaRefs()[0],'Route decisions')}${file(root+'README.md','California sources')}</div>`);
}

// The places below use metres from each option’s grid, including where
// the survey runs in reverse. Use a different map for the shorter lines.
const studies={
  BALD:[
    ['Into the grove','red-grove','The original race follows the grove loop. Aerial imagery shows the crown cover. The path beneath it comes from two joined trail records.',[
      [300,'Descent','Lamps along both edges pick out the turns between the trunks.'],
      [500,'Low turn','The steep descent ends in the tightest change of direction on the lap.'],
      [1160,'Upper loop','The circuit has recovered almost all of its height by the last stretch.']]],
    ['Uphill','red-hills','The climb from near Prairie Creek to the timber footbridge gains about 386 m in four kilometres.',[
      [120,'Lower road','The grid sits on the low ground beyond the creek.'],
      [3088,'Hairpin','A sharp change of direction folds the road back across the slope.'],
      [3582,'Steep approach','The grade reaches 17% over a 30 m stretch. The road passes beneath the trail just beyond the finish.']]],
    ['Down the ridge','red-hills','This line follows the high road back toward the grove. The dips alternate with short climbs before the long descent.',[
      [1040,'High point','The line rises to just over 600 m before the turn.'],
      [3476,'Steepest drop','The fastest part of the descent falls about 12% over 30 m.'],
      [6000,'Lower slope','This finish stays uphill of the timber crossing.']]]
  ],
  MEND:[
    ['West to the headlands','men-bluffs','The lap links the open headland to the village. Its lowest section sits near the Pacific and the highest just beyond Lansing Street.',[
      [300,'Meadow','The lap comes close to the bluff edge on the westbound leg.'],
      [860,'Goat Island','Look across the gap as Heeser curves south. The bluff path continues closer to the edge.'],
      [1908,'Lansing left','The turn at the end of Little Lake is almost a right angle.'],
      [2080,'Top of the climb','The lap levels off and swings back toward the coast.']]],
    ['Via Main Street','men-outer','Village return in Explore follows the longer town loop. Its additional blocks put the bay on the outside of the drive.',[
      [860,'Shared bluff','The opening section follows the race past Goat Island.'],
      [1618,'Into town','This line turns through the houses instead of continuing up Little Lake.'],
      [2580,'Rejoin','After Main Street the two loops share the climb back to the meadow.']]],
    ['Toward the bluff','men-bluffs','The shorter stage starts on the downhill side of Lansing and turns west along Ukiah Street.',[
      [208,'Lansing descent','The road loses close to three metres in thirty.'],
      [980,'Street corner','A tight change in direction breaks up the village straight.'],
      [1540,'Open meadow','The last houses give way to low grass. The footpath continues beyond the road.']]]
  ],
  PSUR:[
    ['Southbound','sur-highway','The stage follows the highway across three ravines. At each crossing the grey profile drops to the bed while the black trace stays on the bridge.',[
      [780,'Rocky Creek','The first concrete arch takes the road straight across the cut.'],
      [1830,'Bixby Creek','The bridge carries the highway across a deep ravine. Watch moves offshore to show the paired ribs below.'],
      [3640,'Hurricane Point','The strongest change of direction on the stage comes at the crest.'],
      [7160,'Little Sur River','The last broad crossing sits just above the low point of the stage. The lagoon lies to the west.'],
      [10380,'Point Sur','Finish on the highway. The station road and the hill above it belong to Explore.']]],
    ['Southbound','sur-north','A longer run to Rocky Creek gives the first two spans almost the entire stage. This study ends before Hurricane Point.',[
      [880,'Low approach','The road touches its lowest point before the climb toward Rocky Creek.'],
      [3060,'Rocky Creek','The arch sits in the second half of this shorter stage.'],
      [4100,'Bixby Creek','The second arch comes within the last kilometre.']]],
    ['Northbound','sur-highway','Run uphill from Little Sur River toward Hurricane Point. This reverses the long descent in the race.',[
      [660,'Little Sur River','The shortest line across the river opens onto the climb.'],
      [1830,'Climbing bends','The grade builds to just over seven per cent.'],
      [4192,'Crest turn','This time the high turn comes after the climb, with the finish just beyond.']]],
    ['Southbound','sur-south','This study trades the high bridges for a longer view of the station. It follows the same highway south beyond the race finish.',[
      [0,'Beyond the river','The start sits on the low road south of the Little Sur bridge.'],
      [1340,'Crest approach','The line follows the curve up onto the shelf.'],
      [2940,'Race finish','The timed game stage ends here. The study continues for a little over two kilometres.']]]
  ],
  LEOC:[
    ['Down to the water','leo-canyon','The stage descends from Mulholland, crosses Arroyo Sequit and returns to the same crossing on the beach road below.',[
      [730,'First tight bend','The road changes direction by about 127° in 46 m.'],
      [6660,'First left','Leave Mulholland for Pacific Coast Highway.'],
      [6740,'Above the creek','Cross on the upper deck. The lower road runs underneath the highway.'],
      [6940,'Park entrance','The second left brings the race back into the trees.'],
      [7400,'Under the highway','The lower road passes under the same deck before turning along the beach.'],
      [8200,'North Beach','The final straight runs between the highway and the sand.']]],
    ['Upper canyon','leo-canyon','The upper road starts roughly twice as high as the game stage. The alternate loses more than 300 m before its finish in the canyon.',[
      [0,'Ridge start','Begin high on the inland road.'],
      [1362,'Steep descent','The steepest section falls a little over nine per cent.'],
      [5112,'Shared turn','The study passes the race grid and reaches the opening combination near its own finish.']]],
    ['Eastbound','leo-sequit','A short sprint approaches from the west. It turns into the park and reaches North Beach without the long Mulholland descent.',[
      [350,'Highway approach','The Pacific stays on the right along the coastal road.'],
      [2072,'Turn inland','The sharp left leaves the highway for the park entrance.'],
      [2560,'Below the deck','The park road returns to the water under the bridge.']]]
  ]
};

function survey(code,race){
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
    const map=image(sheet),relief=image(pacificSheets[code][0]+'-relief');
    for(const {bounds:[w,s,e,n]} of [map,relief])
      assert(points.every(([,x,y])=>x>w&&x<e&&y>s&&y<n),key+' outside imagery');
    assert.equal(points.at(-1)[0],length);
    return {key,root,grid:0,surface:rank?null:'Track',label:rank?'Alternate study':'Playable race',
      spec:{name:title,structures:[],start,direction,end:!ring},points,listing:{summary},moments,map,relief,
      distance:length,count:points.length,measurements:root+'profiles/options.json'};
  }),locationFor(code));
}

const comparisons={
  BALD:[
    ['red10','The timber bridge',2,'Follow the road through the cut. The boards hide the deck from below. From the grove parking area the walking path crosses the top of the same span.'],
    ['red8','At the foot of the trees',3,'The trail runs beside the flared bases of the redwoods. The plants nearest the path leave a narrow strip of bare ground.'],
    ['red3','Ferns along the trail',1,'A low view brings the ferns up to eye level. The ground changes from forest litter to the packed path into the grove.'],
    ['red1','Mist on the ridge',9,'Atmospheric haze separates the distant trunks from the ones next to the road. The closest trunks keep a warmer strip of bark.'],
    ['extra2','Crown openings',4,'Look straight up from the old growth. The photograph records openings of different sizes. In the game the crowns come together above the walking route.']
  ],
  MEND:[
    ['men23','The sea arch',3,'The opening passes all the way through the headland. In free camera, lower the lens toward the water to see the far edge of the opening.'],
    ['men12','Little Lake Street',4,'These views face opposite ways along the approach to the village. The open fields give way to buildings as the road begins to rise.'],
    ['men14','Main Street',5,'Look at the shallow setbacks and changes in roof height. Airborne returns set the size and position of the larger roof shapes. Doors, paint and porches are drawn for the game.'],
    ['men16','Cove light',2,'From the bluff path, follow the foam between the rocks at the mouth of the cove. The water colour changes where the shelf falls away.'],
    ['men32','Across the bay',10,'Both views look past the grass toward the enclosed water. The southern shore sits below the open Pacific horizon.']
  ],
  PSUR:[
    ['sur16','Bixby Creek Bridge',1,'Follow the curve of the concrete rib under the straight deck. The narrow vertical supports get shorter toward the centre. The deck follows the surveyed highway across the ravine.'],
    ['sur52','Headlands from above',14,'The steep faces leave a thin strip of ledges above the surf. The wider game view shows the road between the exposed headlands.'],
    ['sur68','Hurricane Point',4,'Look back north along the cliff edge. The bridge shrinks to a thin horizontal stroke against the slope below the next ridge.'],
    ['sur126','Little Sur River',7,'A long strip of sand separates the river from the breakers. The game follows the waterline from one aerial survey. The opening changes as the sand moves.'],
    ['sur96','Point Sur',9,'From the highway, the dark rock appears to sit apart from the coastal hills. The station road crosses the low ground in front of it.'],
    ['sur98','The station skyline',10,'From below, the keeper buildings break the line of the crest. Follow the access path to see the lantern on the seaward side.']
  ],
  LEOC:[
    ['leo21','Two windows',10,'The central pier divides one rock outcrop into two openings. Move the free camera toward the water, then fly along the beach to line up the smaller window.'],
    ['leo5','The tower on the point',9,'A low tower and flag stand above the darker rock. The tower gives the beach a fixed landmark when looking back toward the highway.'],
    ['leo36','Canyon campsites',5,'The trees shelter the campground on the inland side of the highway. Tents and picnic tables give the sycamores a scale. Their positions are illustrative.'],
    ['leo37','South Beach',11,'Follow the wet edge of the sand into the distance. The game camera sits higher on the path, with the beach visible below it.'],
    ['leo34','The open strand',12,'Wide, pale sand marks the change from the rocky coves. The game view follows the last stretch of the race above North Beach.']
  ]
};

const {photos}=get('data/photos.json');
const plates=Object.fromEntries(Object.entries(photos).map(([key,p])=>[key,{
  ...p,stop:stops.find(s=>s.explore===p.code).id,date:p.cameraDate,license:p.terms,rights:p.licence
}]));
const photoStudy={
  comparisons,stops,root,plates,folder:'coast',
  cards:JSON.parse(read('web/gpu/parks/california/cameras.json')),
  widthMetres:{BALD:410,MEND:690,PSUR:980,LEOC:540},
  backdrop(code,camera,start){
    const prefix=pacificSheets[code][0];
    // Do not cross UTM zones when choosing a detailed window.
    const found=Object.entries(pacificWindows)
      .filter(([id,o])=>id.startsWith(prefix+'-')&&o.file.endsWith('.webp'))
      .sort(([,a],[,b])=>a.pitch-b.pitch)
      .find(([, {bounds:[w,s,e,n]}])=>[camera,start].every(([x,y])=>x>w+48&&x<e-48&&y>s+48&&y<n-48));
    return image(found?.[0]??prefix+'-wide');
  }
};

// The older grove circuit and the Explore trail have independent origins
// and point spacing. Draw each from its game coordinates on the same grid.
function groveMap(){
  const {atlas,utm}=california.BALD;
  const {rgb:{xmin,ymax,resolution,width,height}}=JSON.parse(read('geography/tour/terrain/REDW/info.json'));
  const point=([e,n])=>[(e-xmin)/resolution,(ymax-n)/resolution].map(v=>+v.toFixed(2));
  function visit(name){
    const {xy}=atlas.lines.find(l=>atlas.names[l.name]===name);
    return Array.from({length:xy.length/2},(_,i)=>point([utm[0]+xy[2*i],utm[1]-xy[2*i+1]]));
  }
  const [e,n]=JSON.parse(read('atlas/REDW/profile.dat')).origin;
  const lap=route('REDW').samples.map(({x,z})=>point([e+x,n-z]));
  const road=visit('Bald Hills Road'),walk=visit('Grove footbridge'),grove=visit('Lady Bird Johnson Grove');
  const parking=visit('Grove parking'),{walk:start}=atlas.stops[2];
  const [x,y]=point([utm[0]+start.x,utm[1]-start.z]);
  assert([...lap,...grove,...walk].every(([u,v])=>u>380&&u<1100&&v>470&&v<1020));
  assert.deepEqual(walk.at(-1),grove[0]);
  for(const path of [road,walk])assert(path.some(([a,b])=>Math.hypot(x-a,y-b)<4));
  const ink=(path,color,dash='none')=>{
    const d='M'+path.filter((_,i)=>i===path.length-1||i%(path===lap?12:2)===0).join(' ');
    return `<path d="${d}" stroke="#111" stroke-width="8"/>
      <path d="${d}" stroke="${color}" stroke-width="4" stroke-dasharray="${dash}"/>`;
  };
  const label=(title,x,y,leader)=>`<path d="${leader}" stroke="#fff" stroke-width="2"/>
    <text x="${x}" y="${y}" text-anchor="middle" font-size="26" fill="#fff" stroke="#151515" stroke-width="6" paint-order="stroke">${title}</text>`;
  const modes=[['both','Both'],['lap','Lap'],['visit','Explore'],['air','Aerial']];
  const layer=([key,title],i)=>`<div id="grove-${key}"${i?' hidden':''}>
    <svg width="100%" viewBox="375 462 730 565" role="img" aria-label="Lady Bird Johnson Grove · ${title} · North up">
      <image href="/references/redw.webp" width="${width}" height="${height}"/>
      <g fill="none" stroke-linecap="round" stroke-linejoin="round">
        ${!i||key==='visit'?ink(road,'white')+ink(parking,'white')+ink(walk,'white','6 9')+
          (i?ink(grove,'white','6 9'):'')+label('Bald Hills Road',634,936,'M732 931L816 925')+
          `<circle cx="${x}" cy="${y}" r="8" fill="#fff" stroke="#111" stroke-width="3"/>`+
          label('Footbridge',977,861,`M906 863L${x+9} ${y-6}`):''}
        ${!i||key==='lap'?ink(lap,'#ffd052'):''}
        ${key!=='air'?label('Lady Bird Johnson Grove',624,540,'M624 554L624 601'):''}
        <path d="M407 983v10h100v-10" stroke="#fff" stroke-width="3"/>
        <text x="457" y="972" font-size="23" text-anchor="middle" fill="white" stroke="#171717" stroke-width="5" paint-order="stroke">200 m</text>
      </g>
    </svg></div>`;
  return `<figure>${parkLine(locationFor('BALD'))}<div class="atlas-tabs switch" role="group" aria-label="Show on the grove aerial">
    ${modes.map(([key,title],i)=>`<button type="button" data-map="${key}" aria-controls="grove-${key}" aria-pressed="${!i}">${title}</button>`).join('')}</div>
    ${modes.map(layer).join('')}
    <figcaption>Yellow shows the race. Follow the white road to the dotted walk. USDA NAIP via USGS The National Map · 2 m grid · North up</figcaption></figure>`;
}

function local(race){
  if(race==='REDW')return h('Above Bald Hills Road',
    `The race takes three laps inside the grove. In Explore, ${guideLink('BALD','Into the redwoods')} ends near the crossing. Stand on the bridge to look down on the road. The kart stays on the lower level.`,
    groveMap(),
    gallery([
      ['california/bald-02-vista-golden','Looking up from the bend'],
      ['california/bald-02-walk','On the boards facing the grove'],
      ['california/bald-11-guide','The climb into the redwoods'],
      ['california/bald-06-vista-golden','The path beside Redwood Creek']
    ]));
  if(race==='MEND')return h('Where the lap leaves the shore',
    `On the first lap, Watch pulls out over the coast just before Goat Island. Take control and the camera stays behind the kart. To follow the longer route through town, open ${guideLink('MEND','Village return')}.`,
    gallery([
      ['california/stages-mend-bluff','Watch · The road and the water beyond it'],
      ['california/stages-mend-bluff-drive','Drive · The same pack under the pennants'],
      ['california/mend-14-vista-golden','Village roofs · Late light on the water tower'],
      ['california/mend-03-walk','On foot above the cove']
    ]));
  if(race==='PSUR')return h('Crossing Bixby Creek',
    `The same instant appears twice below. The Watch view follows the full span. From the kart the parapets frame the turn on the far bank. Start ${guideLink('PSUR','The two arches')} in Explore to cross both Rocky Creek and Bixby Creek without a timer.`,
    gallery([
      ['california/stages-psur-bixby','Watch · Looking inland across the bridge'],
      ['california/stages-psur-bixby-drive','Drive · Looking south along the deck'],
      ['california/stages-psur-rocky','The first crossing at Rocky Creek'],
      ['california/stages-psur-river','The last crossing at Little Sur River'],
      ['california/psur-11-vista-golden','Point Sur · Gallery and lantern at golden hour'],
      ['california/psur-11-vista-night','The same view after dark']
    ]));
  const [top,low]=lines.LEOC[0].levels;
  return h('One crossing, two levels',
    `Follow ${guideLink('LEOC','Out to the beach')} through both left turns. The route crosses the creek on Pacific Coast Highway, then loops back through the park beneath the same bridge. At the crossing, the two road surfaces are ${(top-low).toFixed(2)} m apart in the model.`,
    gallery([
      ['california/stages-leoc-deck','Pacific Coast Highway · On the upper deck'],
      ['california/stages-leoc-approach','Beach road · The opening ahead'],
      ['california/stages-leoc-underpass','Below the highway'],
      ['california/stages-leoc-ocean','Returning to the Pacific']
    ]))+
    h('At North Beach',
      gallery([
        ['california/stages-leoc-point','Watch · The bluff beyond the underpass'],
        ['california/stages-leoc-point-drive','Drive · Following the edge'],
        ['california/stages-leoc-flag','North Beach · At the line'],
        ['california/stages-leoc-beach','The finish camera above the sand']
      ]));
}

export function californiaStudy(race){
  const {id,name,explore:code}=stops.find(s=>s.race===race);
  assert(california[code]);
  return h('Photographs and game views',pairs(code,{...photoStudy,zone:code==='LEOC'?11:10}))+
    local(race)+
    h('Race and alternatives',
      'The first tab follows the race. Black traces the track above the grey terrain profile. The other tabs show routes studied for this park. Select a numbered point or move along the profile to see the corresponding bend.',
      survey(code,race),
      media('/coast/maps/'+id+'.webp',name+' · The surveyed line and a closer view'),
      `<div class="world-links">${file(californiaRefs(id)[0],'Route decisions')}${file(root+'maps/'+id+'.geojson','Map data')}${file(root+'profiles/sightlines.json','Camera measurements')}${file(root+'plates/README.md','Photo credits')}</div>`,
      '<div class="survey-credits">The game adapts the routes for racing and exploration. The maps describe access in Parkbound.</div>');
}
