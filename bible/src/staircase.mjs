// One original loop and three stages. Keep the two survey origins separate.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {read,trips,staircase,staircaseDisplay,cast,route} from './game.mjs';
import {section as h,esc,gallery,link,video,media} from './blocks.mjs';
import {related} from './atlas.mjs';
import {locationFor} from './locations.mjs';
import {pairs} from './comparisons.mjs';
import {guideLink} from './guide-maps.mjs';
import {bryceRelief,stairLayers,stairWindows,stairCredit,stairSheets} from './route-maps.mjs';
import {file} from './field.mjs';
import {localSheets,localSurvey,regionalIntro} from './local-sheets.mjs';

const root='geography/fieldwork/grand-staircase/';
const get=key=>JSON.parse(read(root+key));
const stops=trips.find(t=>t.id==='grand-staircase').stops;
const lines=get('profiles/options.json');
const measured=JSON.parse(read('bible/measurements/staircase-lines.json'));
const sha=data=>createHash('sha256').update(data).digest('hex');
assert.equal(sha(read(root+'profiles/options.json')),measured.options_sha256);
assert.deepEqual(Object.keys(measured.courses),stops.map(s=>s.race));
for(const {race,explore} of stops){
  const s=measured.courses[race],first=lines[explore][0];
  assert.equal(s.trace_sha256,sha(readFileSync(new URL('../.work/routes/'+race+'.dat',import.meta.url))),race+' centreline');
  assert.equal(s.heights_m.length,first.profile.length);
  // Match the geometry checks in parks/staircase/verify.py. Short chords
  // inside a tight hairpin cut a little distance off the source centerline.
  const {stage}=route(race);
  if(stage){
    assert(Math.abs(stage.length_gps-first.length)<.30,race+' study distance');
    assert(Math.abs(s.fitted_m-stage.length_gps)<stage.length_gps*13e-6+.006,race+' sampled distance');
    assert(s.max_offset_m<(race==='BURR'?.24:.03),race+' position');
  }else assert(Math.abs(s.fitted_m-first.length)<.01);
}
const rights='<div class="survey-credits">UGRC SGID (data modified) · Utah roads and trails, including BLM records. Selected, clipped, reprojected and fitted to imagery and terrain. The game sets travel direction, connections, width and grade. <a href="https://creativecommons.org/licenses/by/4.0/" target="_blank" rel="noreferrer">CC BY 4.0</a> · <a href="https://gis.utah.gov/documentation/policy/license/#disclaimer" target="_blank" rel="noreferrer">Utah license and disclaimer</a>. No agency endorses the game.</div>';
export const staircaseRefs=id=>[
  'docs/road-trips/research/'+(id??'trip/grand-staircase')+'/brief.md',
  root+'README.md',root+'data/photos.json',root+'imagery/register.json',root+'imagery/orbits.json',
  root+'terrain/grids.json',root+'layers.py',root+'maps/layers.json',root+'profiles/options.json',
  'web/gpu/parks/staircase/README.md','web/gpu/parks/staircase/journeys.py','bible/tools/guide_maps.py',
  ...(id?[root+'maps/'+id+'.geojson',root+'data/laser.json',root+'profiles/sightlines.json',
    'web/gpu/parks/staircase/cameras.json','bible/measurements/staircase-lines.json',
    'bible/measurements/staircase-plans.json','bible/measurements/staircase-frames.json',
    'apple/Parkbound/RaceVerification.swift']:['bible/tools/RidgeFilm.swift','bible/tools/RaceSound.swift','bible/measurements/staircase-sound.json','apple/Platform/DriveAudio.swift','apple/Platform/RoadTrips.swift']),
  ...(id==='bryce-canyon'?['bryce/README.md','web/gpu/parks/staircase/stone.py']:[]),
  ...(id==='hogback'?[root+'data/hydrology.json','web/gpu/parks/staircase/cascades.py']:[]),
  ...(id==='long-canyon'?['apple/Platform/VisitCamera.swift','web/gpu/parks/staircase/camp.py','bible/measurements/staircase-sunrise.json']:[]),
  ...(id==='burr-trail-switchbacks'?[root+'profiles/reveal.json','bible/measurements/staircase-fold.json']:[])];

export const staircaseLead={
  BRCA:'From Sunset Point the first hairpins take you past Thor’s Hammer. Use the canyon floor to build speed for the climb through Wall Street. The return to the rim is the steepest part of the lap.',
  HOGB:'Cross the Escalante River, follow Calf Creek and climb out above the trees. At the top the road narrows to a strip of blacktop between two drops. The last ridge hides the finish.',
  LCYN:'Stay on Burr Trail Road for the full stage. The road bends into the shade of the Wingate walls, threads a dark alcove and reaches open sky above the towers. Brake before the last downhill turn.',
  BURR:'The gravel descent starts well before the switchbacks. Watch the opposite slope as you reach the lip. A kart that has just disappeared over the edge comes back into view on the next shelf.'
};
export const staircaseVisits={
  AMPH:'Take the footpath at Thor’s Hammer to see the shape of the cap. Look up from Wall Street, then go out to Bryce Point to see the same beds across the amphitheater. Behind the rim, the lodge road winds through the pines.',
  HOGB:'Cross the footbridge at Calf Creek and follow the trail to the pool at Lower Falls. The upper cascade has a separate approach from the high road. At Boulder the highway meets Burr Trail Road.',
  LCYN:'Leave the kart and follow the narrow path into Singing Canyon. Back on Burr Trail Road, the close walls open onto a stretch of slickrock. A short spur leads to camp, with a view east to the Henry Mountains.',
  BURR:'Walk out to Strike Valley Overlook to see the tilted beds from above. Take the switchbacks down to Notom–Bullfrog Road, then turn north along the valley or climb back up for a view of the whole descent.'
};
export const staircaseIntro=regionalIntro;

function image(name,window=false){
  const layer=window?stairWindows[name]:stairLayers[name]??stairWindows[name];
  assert(layer?.file.endsWith('.webp'),name);
  const credit=/-(relief|circuit)$/.test(name)?'USGS 3DEP · '+layer.pitch+' m shaded relief':
    name.endsWith('-wide')?'USGS Landsat · 2024 · 30 m':stairCredit+' · '+layer.pitch+' m grid';
  return {bounds:layer.bounds,src:'/staircase/'+(!window&&stairLayers[name]?'maps':'imagery')+'/'+layer.file,credit};
}

export const staircaseMap=(t,native)=>localSheets(t,native,{
  root,prefix:'staircase',origin:({explore})=>staircase[explore].utm,
  reliefFor:({explore})=>image(explore==='AMPH'?'bry-circuit':'ctr-relief'),
  credit:relief=>relief?'USGS 3DEP · 2 m at Bryce, 16 m across the eastern plateau':stairCredit
});

export function staircaseTrip(t){
  const meters=JSON.parse(read('bible/measurements/staircase-sound.json')).map(([m])=>Math.round(m));
  const station=`<span class="coast-station" data-film-stations="${meters.join(',')}"><b>${meters[0]}</b> m from the start</span>`;
  return h('Four races in motion',
    video('grand-staircase','staircase/stages-brca-01-middle','The Grand Staircase · 12 seconds at 4K60','Stereo',station),
    `<div class="cue-list coast-cues">${t.stops.map((s,i)=>`<button type="button" data-cue="${i*3}"><span>0:0${i*3}</span><span class="coast-subject"><small>${esc(s.compact)}</small>${esc(s.course.trail)}</span></button>`).join('')}</div>`,
    `Start in the switchbacks below Sunset Point. Watch the pack cross the crest on Scenic Byway 12. Listen for the ${link('sound/environment#the-grand-staircase','return of the motor sound')} between the walls of Long Canyon, then the gravel as the road doubles back on itself at Capitol Reef.`)+
    h('Between races',
      'Choose Next at the finish to keep your field and rules. Only the four local races count toward the trip time. In split screen each driver gets a separate total. Choose Explore here after a solo race to stay in the park.',
      gallery([
        ['menus/brca-record','Navajo Loop · The first result'],
        ['menus/hogb-arrival','The Hogback · The second race'],
        ['menus/lcyn-explore','Long Canyon · Choosing a start'],
        ['menus/burr-arrival','Capitol Reef National Park · The final stage'],
        ['staircase/stages-burr-flag','Burr Trail · The finish line'],
        ['menus/burr-split-record','Burr Trail · Two trip times']
      ]))+
    h('Across the Staircase',
      `From Bryce, take ${guideLink('AMPH','To Bryce Point')} to see the length of the amphitheater. For the long drive, start at the Escalante River and follow ${guideLink('HOGB','Across the Staircase')} through Boulder and Long Canyon to the floor of the Fold. The 54.3 miles connect three Explore areas. ${guideLink('BURR','Back across the Staircase')} runs the same road in reverse.`,
      gallery([
        ['staircase/amph-09-vista-golden','Below the rim at Peekaboo Loop'],
        ['staircase/hogb-12-vista-golden','Boulder · The turn onto Burr Trail Road'],
        ['staircase/lcyn-17-vista-golden','The road cut through Long Canyon'],
        ['staircase/stages-burr-fold','Looking down the Waterpocket Fold']
      ]),
      `For a quieter start, go to ${link('world/courses/lcyn#slickrock-camp','Slickrock camp')} and choose Wake for sunrise. To see the other racers from above, try the ${link('world/courses/burr#two-turns-below','upper switchbacks')}.`,
      `<div class="world-links">${related('graphics/quality#'+(staircaseDisplay?'staircase-live':'the-grand-staircase-at-4k'),'4K measurements')}${related('world/field-guide','How we research a place')}${file(staircaseRefs()[0],'Route decisions')}${file(root+'README.md','Utah sources')}</div>`,
      rights);
}


// Distances start at each option's own grid. The two reverse studies
// count up from zero even as the source road station decreases.
const studies={
  AMPH:[
    ['Clockwise from Sunset Point','bry-sunset','Three laps on the original Navajo Loop. The tight turns at the top sit almost on top of one another on the map.',[
      [100,'First return','The rim road disappears from view almost as soon as the field sets off.'],
      [840,'Canyon floor','The low point is about 143 m below the start. The line here gives the pack room to spread.'],
      [1700,'Back to the rim','The last set of turns brings almost the entire climb back into sight.']]],
    ['Toward Bryce Point','bry-amphitheater','A climb on the paved approach to the overlook. The turns have longer sightlines than the trail below Sunset Point.',[
      [240,'First dip','The road sits just below its starting height before beginning the climb.'],
      [1000,'Uphill bend','The steepest rise lies in the first half of the approach.'],
      [2900,'Bryce Point','The road finishes on the high side of the amphitheater.']]],
    ['South along the rim','bry-rim','A longer traverse between overlooks. The profile stays high above the hoodoos and rises in steps toward Inspiration Point.',[
      [0,'Fairyland','Start at the low end of the survey.'],
      [1260,'Break in the climb','The brief downhill interrupts the gradual rise.'],
      [4160,'Inspiration Point','The south end stands about 84 m higher than the start.']]]
  ],
  HOGB:[
    ['North on Scenic Byway 12','ctr-byway','The river bridge, valley climb and exposed ridge fit within a single run. The black line holds the bridge deck above the stream channel.',[
      [620,'Escalante River','The low point comes almost immediately. Look for the change from open rock to trees beside the bridge.'],
      [1260,'Slickrock turn','The first large change of direction folds the road back along the canyon.'],
      [3200,'Steep pitch','The road pitches up as the valley falls away.'],
      [8080,'The Hogback','The view opens on both sides. Follow the crown to the last ridge.']]],
    ['South toward the river','ctr-byway','Start on the high ground and descend into the valley. Reversing the approach puts the sharp turn near the end.',[
      [0,'High start','Look downhill along the line used for the climb.'],
      [4860,'Braking zone','This is the steep pitch in reverse.'],
      [6800,'Late turn','The tightest bend comes with less than half a kilometre left.']]],
    ['North to Boulder','ctr-byway','A rolling alternative beyond the ridge. Long open bends replace the first race’s sustained climb.',[
      [3080,'High ground','The elevation reaches its maximum before halfway.'],
      [3620,'Change of direction','The road turns through about 52 degrees in the measured bend.'],
      [6320,'Low ground','The last rise begins here.']]]
  ],
  LCYN:[
    ['East through Long Canyon','ctr-long','The race starts at the western narrows and stays on the unstriped road through the canyon. The height profile follows the floor beneath the cliffs.',[
      [940,'Inside wall','The road bends into shade while the sky is still visible above the rim.'],
      [4500,'Dark alcove','Follow the inside edge as the road curves along the wall.'],
      [6980,'Red ramparts','A long exposed face catches light above the road.'],
      [10400,'The opening','The sharpest turn is close to the finish, just past the high point.']]],
    ['East past Deer Creek','ctr-approach','A descent on Burr Trail Road west of The Gulch. Most of the braking falls at the end of the run.',[
      [0,'West bench','The course starts at the high end of the profile.'],
      [6940,'Creek turn','An almost right-angle bend takes the road through its low point.'],
      [7160,'Exit','The road immediately climbs the other bank.']]],
    ['West to The Gulch','ctr-long','Follow the shaded half of the canyon downhill into the open bend beyond the entrance.',[
      [0,'Under the wall','Start inside the canyon and head back toward the western gate.'],
      [5740,'Bottom of the descent','The road drops about 100 m before this turn.'],
      [5920,'The Gulch','The last bend carries the road back uphill.']]],
    ['East across Circle Cliffs','ctr-cliffs','The bench east of the canyon gives longer views of the high ground. The trace follows broad curves across shallow drainages.',[
      [0,'Open bench','Start beyond the enclosing walls.'],
      [7700,'Wash','The short descent cuts across an otherwise gradual climb.'],
      [8960,'Last long curve','The widest change of direction is about 32 degrees.']]]
  ],
  BURR:[
    ['East down the Waterpocket Fold','ctr-fold','Loose gravel on the bench gives way to a stack of short, steep returns. The field crosses the same view several times on its way to the narrows.',[
      [480,'West slope','One of the steepest pitches comes before the first hairpin.'],
      [3640,'The lip','The view reaches across the valley to the Henry Mountains.'],
      [4120,'First return','Look down the slope to pick up the next group of karts.'],
      [4480,'Folded back','The road turns through more than 180 degrees in the survey window.'],
      [4840,'Lower shelf','The upper road is now above the driver. The narrows still lie ahead.']]],
    ['West up the switchbacks','ctr-fold','The shorter reverse study starts on the valley side and climbs about 278 m. Losing speed in a turn affects the whole next straight.',[
      [1060,'Start of the climb','A short 16 percent pitch leads into the turns.'],
      [1720,'Tightest bend','Here the same return turns uphill, with rock filling the outside view.'],
      [4700,'Upper bench','The finish sits above the switchbacks.']]],
    ['North on Notom–Bullfrog Road','ctr-bend','The road follows the tilted beds along the valley. Crossings of the washes give this line its rhythm.',[
      [220,'Valley floor','The first wash marks the lowest point.'],
      [3840,'Turn along the beds','The sharpest change of direction comes near halfway.'],
      [7220,'North rise','The last crest gives a view back down the valley.']]]
  ]
};

const survey=(code,race)=>localSurvey(code,race,{
  root,studies,lines,measured,image,reliefFor:(key,i)=>image(key==='AMPH'&&i===0?'bry-circuit':stairSheets[key][0]+'-relief')
});


// These are feature comparisons. The bearing and footprint under each
// pair belong to the game camera, never the photographer.
const comparisons={
  AMPH:[
    ['bry285','Thor’s Hammer',1,'Look at the neck just below the cap. The game gives it two changes in width and keeps a strip of sky clear on either side.'],
    ['bry45','Inspiration Point',6,'The red fins repeat in rows down the slope. Gaps between them let the darker trees show through.'],
    ['bry67','Bryce Point',7,'Compare the pale band just under the tree line with the red floor of the bowl. The viewpoint looks back along the rim.'],
    ['bry60','Wall of Windows',8,'The photograph shows how thin a fin can become above an opening. In the game the sky is visible through a gap high on the wall.'],
    ['bry80','The amphitheater','parks/AMPH','The close spires merge into rows in the distance. The dark ribbons of trees trace the breaks between them.']
  ],
  HOGB:[
    ['hog116','Over the crest',0,'Follow the double yellow line. Where the shoulders narrow, both edges of the road meet open sky and the next bend briefly disappears.'],
    ['hog112','Calf Creek from above',9,'The channel winds through the pale domes below the road. Vegetation gathers in the bottom of the cut.'],
    ['hog100','Lower Calf Creek Falls',6,'The white ribbon starts in a notch and spreads before it hits the pool. The game camera stands at the foot of the wall.'],
    ['hog321','Escalante Natural Bridge',3,'The opening sits against a second dark wall. Moving past the trees separates the thin stone span from the surface behind it.'],
    ['hog206','The last saddle',10,'In the photograph a vehicle shows the width of the crest. In the game the painted edge lines carry that cue.']
  ],
  LCYN:[
    ['lng359','At road level',0,'There is no center stripe. The narrow strip of pavement and the vegetation beside the wash are the scale cues below the walls.'],
    ['lng360','The alcove',4,'Follow the darker streaks from the top of the overhang down toward the road. The game uses the same long vertical marks across the horizontal beds.'],
    ['lng292','The canyon from above',13,'The road and wash share a narrow floor. The aerial view shows how the line moves from one wall to the other.'],
    ['lng354','The exit towers',6,'The banded towers stand apart as the road emerges into open ground. The tops remain visible after the bend.'],
    ['lng158','Wolverine Loop',9,'The pavement gives way to a lighter track. Low shrubs leave a clear view across the bench to isolated outcrops.']
  ],
  BURR:[
    ['bur289','The switchbacks',0,'Look below the skyline. Each short line of gravel belongs to a different level of the same descent.'],
    ['bur183','Strike Valley',4,'The tilted layers run lengthwise along the valley. Move out to the overlook to see the spacing of the ridges beyond the Fold.'],
    ['bur182','Henry Mountains',1,'The far blue summits stay above the low foreground hills. They remain in view as the road turns toward the drop.'],
    ['bur169','Down the grade','parks/BURR','Trace the turns below the lip. The outer edge of each shelf briefly hides the next stretch of track.'],
    ['bur165','Two turns down',6,'A light face stands out against the darker rock of the cut. At this height you can see the gravel disappear around its base.']
  ]
};
const {photos}=get('data/photos.json');
const plates=Object.fromEntries(Object.entries(photos).map(([key,p])=>[key,{
  ...p,stop:stops.find(s=>s.explore===p.code).id,date:p.cameraDate,license:p.terms,rights:p.licence
}]));
const photoStudy={
  comparisons,stops,root,plates,folder:'staircase',
  cards:JSON.parse(read('web/gpu/parks/staircase/cameras.json')),
  widthMetres:{AMPH:210,HOGB:570,LCYN:460,BURR:580},
  backdrop(code,camera,start){
    const prefix=stairSheets[code][0];
    // Bryce has its own sheet. Two windows share a filename with a wider map.
    const found=Object.entries(stairWindows)
      .filter(([id,o])=>id.startsWith(prefix+'-')&&o.file.endsWith('.webp'))
      .sort(([,a],[,b])=>a.pitch-b.pitch)
      .find(([, {bounds:[w,s,e,n]}])=>[camera,start].every(([x,y])=>x>w+48&&x<e-48&&y>s+48&&y<n-48));
    return found?image(found[0],true):image(prefix+'-wide');
  }
};



// The full exposure and detail use one lossless 3840 × 2160 image.
// Keep each marker at the pixel tested against the empty stretch of road.
function sightline(){
  const {rivals}=JSON.parse(read('bible/measurements/staircase-fold.json'));
  rivals.sort((a,b)=>a.range-b.range);
  const margin=54;
  const top=Math.min(...rivals.map(r=>r.y))-margin;
  const bottom=Math.max(...rivals.map(r=>r.y))+margin;
  const size=Math.max(bottom-top,Math.ceil((Math.max(...rivals.map(r=>r.x))-Math.min(...rivals.map(r=>r.x))+2*margin)*.75));
  const x=Math.max(0,Math.min(...rivals.map(r=>r.x))-margin);
  const y=Math.max(0,Math.min(top,2160-size));
  const box=[Math.min(x,3840-size*4/3),y,size*4/3,size];
  const focus=rivals.find(r=>r.changed>200 && r.range>=190)??rivals[0];
  const frame='staircase/fold-burr-twoturns';
  const tag=r=>cast[r.driver].name+' · '+r.range+' m away, '+r.drop+' m below';
  return `<div class="switch-lens">
    <div class="switch-pair">
      ${media(frame,'Chase camera · Look along the lower left edge')}
      <figure>
        <svg role="img" aria-label="Detail of the lower shelf" viewBox="${box.join(' ')}">
          <image href="/images/${frame}.webp" width="3840" height="2160"/>
          <g class="switch-reticle" transform="translate(${focus.x} ${focus.y})" fill="none">
            <circle r="20" stroke="black" stroke-opacity=".72" stroke-width="4"/>
            <circle r="20" stroke="white" stroke-width="2.3"/>
          </g>
        </svg>
        <figcaption class="switch-detail" aria-live="polite">${esc(tag(focus))}</figcaption>
      </figure>
    </div>
    <div class="switch-rivals" role="group" aria-label="Find a racer on the lower shelf">
      ${rivals.map(r=>`<button type="button" aria-pressed="${r===focus}" data-focus-at="${r.x} ${r.y}" data-racer="${esc(tag(r))}">${esc(cast[r.driver].name)}</button>`).join('')}
    </div>
    <p class="survey-credits">Select a racer to locate their kart in the same frame. Distances are measured from the player’s kart. Rock hides part of the farthest kart. ${file('bible/measurements/staircase-fold.json','Sightline measurements')}</p>
  </div>`;
}

// ParkAtlas stores x east, z south in unscaled metres. The circuit's
// samples use the very same origin. Pixel (0,0) starts at the NW edge.
function atSunset(){
  const {atlas,utm}=staircase.AMPH;
  const {file,width,height,left,top}=bryceRelief;
  assert.deepEqual(utm,[397100,4164500,2300]);
  const point=(x,z)=>[+(x-left).toFixed(1),+(z-top).toFixed(1)];
  const lap=route('BRCA').samples.map(({x,z})=>point(x,z));
  assert(lap.every(([x,y])=>x>=0&&y>=0&&x<width&&y<height));
  const walk=name=>{
    const {xy}=atlas.lines.find(l=>atlas.names[l.name]===name);
    return Array.from({length:xy.length/2},(_,i)=>point(xy[2*i],xy[2*i+1]));
  };
  const paths=['Rim Trail','Sunset Point descent','Queen’s Garden','Two Bridges','Peekaboo connector','Peekaboo Loop'].map(walk);
  const stroke=(points,course=false)=>{
    const step=course?8:1;
    const d='M'+points.filter((_,i)=>i%step===0||i===points.length-1).join(' ')+(course?' Z':'');
    return `<path d="${d}" stroke="#201c17" stroke-width="${course?11:9}"/>
      <path d="${d}" stroke="${course?'#ffd052':'#fff'}" stroke-width="${course?6:5}" stroke-dasharray="${course?'none':'8 10'}"/>`;
  };
  const side=paths.map(p=>stroke(p)).join(''),loop=stroke(lap,true),trail=stroke(walk('Navajo Loop'));
  function pin(id,tx,ty,side){
    const {name,walk}=atlas.stops[id];
    const [x,y]=point(walk.x,walk.z);
    assert(x>=170&&x<=1210&&y>=250&&y<=1130,name);
    const line='M'+(tx+(side==='end'?16:-16))+' '+(ty-11)+'L'+x+' '+y;
    return `<a href="#image-amph-${id}" data-arrival aria-label="Open the view from ${esc(name)}">
      <path d="${line}" stroke="#1b1915" stroke-width="7"/><path d="${line}" stroke="white" stroke-width="3"/>
      <circle cx="${x}" cy="${y}" r="10" fill="white" stroke="#191512" stroke-width="5"/>
      <text x="${tx}" y="${ty}" text-anchor="${side}" fill="white" stroke="#191512" stroke-width="8" paint-order="stroke">${esc(name)}</text>
    </a>`;
  }
  const labels=pin(0,435,456,'end')+pin(1,763,475,'start')+pin(2,428,685,'end')+
    pin(3,892,762,'start')+pin(5,853,307,'end');
  const modes=[['both','Both'],['lap','Race'],['walk','On foot'],['land','Relief']];
  const layer=([key,title],i)=>`<div id="rim-${key}"${i?' hidden':''}>
    <svg width="100%" viewBox="132 205 1110 970" role="group" aria-label="Navajo Loop · ${title} · North up">
      <image href="/references/${file}" width="${width}" height="${height}"/>
      <g fill="none" stroke-linecap="round" stroke-linejoin="round">
        ${key==='both'||key==='walk'?side:''}${key==='walk'?trail:key!=='land'?loop:''}
        ${key==='land'?'':labels}
        <path d="M189 1103v10h200v-10" stroke="black" stroke-width="10"/>
        <path d="M189 1103v10h200v-10" stroke="white" stroke-width="4"/>
        <text x="289" y="1081" text-anchor="middle" fill="white" stroke="#191512" stroke-width="7" paint-order="stroke">200 m</text>
      </g>
    </svg>
  </div>`;
  return `<figure class="rim-study">
    <div class="atlas-tabs switch" role="group" aria-label="Show on the Bryce Canyon relief">
      ${modes.map(([key,title],i)=>`<button type="button" data-map="${key}" aria-controls="rim-${key}" aria-pressed="${!i}">${title}</button>`).join('')}
    </div>
    ${modes.map(layer).join('')}
    <figcaption>Yellow follows the race. The dotted lines show footpaths. Select a name to open the game view. USGS 3DEP · 1 m relief · North up</figcaption>
  </figure>`;
}

function local(race){
  if(race==='BRCA')return h('From the rim to the floor',
    `In the race, the first sight of Thor’s Hammer lasts a few seconds. In Explore, start at the Hammer on foot to line up a photograph. For the opposite view go to Peekaboo Loop, then take ${guideLink('AMPH','The lodge loop')} behind the rim.`,
    atSunset(),
    gallery([
      ['staircase/amph-01-walk','The trail at Thor’s Hammer'],
      ['staircase/amph-01-vista-golden','The cap against the evening sky'],
      ['staircase/amph-07-vista-golden','Bryce Point · Looking back along the rim'],
      ['staircase/amph-10-vista-golden','Light through the lodge windows']
    ]));
  if(race==='HOGB')return h('From the river to the ridge',
    `The road crosses the tree line along the river on a level deck. Open ${guideLink('HOGB','Over the crest')} to drive the high stretch at your own pace. Take the footbridge at Calf Creek to reach the falls.`,
    gallery([
      ['staircase/stages-hogb-river','Watch · The bridge and the banks of the river'],
      ['staircase/stages-hogb-river-drive','Drive · Approaching the river'],
      ['staircase/stages-hogb-crest','Watch · Both sides of the ridge'],
      ['staircase/stages-hogb-crest-drive','Drive · The road at the crown'],
      ['staircase/hogb-05-walk','On the footbridge over Calf Creek'],
      ['staircase/hogb-06-walk','In the shade below Lower Calf Creek Falls']
    ]));
  if(race==='LCYN')return h('Slickrock camp',
    `Choose Explore at Long Canyon and start at 09 · Slickrock camp. Open Explore activities beside the tent, where Wake for sunrise is already selected. Confirm to begin. The lantern lights the canvas as the view turns toward Mount Pennell. After sixteen seconds you have the free camera. Take a picture or go back to your kart.`,
    video('slickrock-sunrise','staircase/dawn-pennell','Slickrock camp · 16 seconds at 4K60','Stereo'),
    `Rusty’s Utah trip inspired the camp. The clearing, tent and sunrise are staged for this visit. To approach along the road, take ${guideLink('LCYN','Back to the tent')}.`,
    gallery([
      ['staircase/dawn-camp','Wake for sunrise · The activity appears at camp'],
      ['staircase/dawn-tent','The light below the fly'],
      ['staircase/dawn-pan','Looking past the tent toward the road'],
      ['staircase/dawn-horizon','The eastern sky before sunrise'],
      ['staircase/dawn-henry','Henry Mountains · The view east'],
      ['staircase/dawn-morning','Morning light across the bench']
    ]))+
    h('Through the walls',
      `The clock runs through the full canyon. Follow ${guideLink('LCYN','Through Long Canyon')} in Explore for a slower pass. The narrow opening at Singing Canyon leads to a path you can take on foot.`,
      gallery([
        ['staircase/stages-lcyn-narrows','Watch · The full width of the floor'],
        ['staircase/stages-lcyn-narrows-drive','Drive · Close to the inside wall'],
        ['staircase/stages-lcyn-wingate','Watch · Above the brush'],
        ['staircase/stages-lcyn-wingate-drive','Drive · Red wall on the bend'],
        ['staircase/lcyn-03-walk','On foot inside Singing Canyon']
      ]));
  assert.equal(race,'BURR');
  return h('Two turns below',
    'A stretch of the road comes into view on the left before the first return. Several racers are already more than 40 metres below the player. Follow their line until it disappears behind the near wall.',
    sightline(),
    `Brake at the lip, pass the first return and look back up at the shelf. In Explore, take ${guideLink('BURR','Up the switchbacks')} to reverse the view.`,
    gallery([
      ['staircase/stages-burr-lip','Watch · Before the drop'],
      ['staircase/stages-burr-lip-drive','Drive · The near shoulder'],
      ['staircase/stages-burr-return','Watch · The first return'],
      ['staircase/stages-burr-return-drive','Drive · Turn back toward the cliff'],
      ['staircase/stages-burr-shelf','Watch · The lower shelf'],
      ['staircase/stages-burr-shelf-drive','Drive · Below the rim'],
      ['staircase/stages-burr-climb','Looking up the grade'],
      ['staircase/burr-04-walk','On foot · Across the Fold from Strike Valley Overlook']
    ]));
}

export function staircaseStudy(race){
  const {id,name,explore:code}=stops.find(s=>s.race===race);
  assert(staircase[code]);
  return h('Photographs and game views',pairs(code,{...photoStudy,zone:12}))+
    local(race)+
    h('Race and alternatives',
      'The first tab follows the race. Black traces the track above the grey terrain profile. The other tabs show routes studied for this park. Select a numbered point or move along the profile to see the corresponding bend.',
      survey(code,race),
      media('/staircase/maps/'+id+'.webp',name+' · The surveyed line and a closer view'),
      `<div class="world-links">${file(staircaseRefs(id)[0],'Route decisions')}${file(root+'maps/'+id+'.geojson','Map data')}${file(root+'profiles/sightlines.json','Camera measurements')}${file(root+'plates/README.md','Photo credits')}</div>`,
      '<div class="survey-credits">Routes, paths and the campsite describe the game. They do not establish access on the ground.</div>',rights);
}
