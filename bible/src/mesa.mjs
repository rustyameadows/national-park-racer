// The four stages use one NAD83 UTM frame. Each guide retains its own distance axis.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {read,trips,mesa,mesaDisplay,route} from './game.mjs';
import {section as h,esc,gallery,link,video,media,columns,parkLine,icon} from './blocks.mjs';
import {related} from './atlas.mjs';
import {locationFor} from './locations.mjs';
import {pairs} from './comparisons.mjs';
import {guideLink} from './guide-maps.mjs';
import {mesaLayers,mesaWindows,mesaCredit} from './route-maps.mjs';
import {file} from './field.mjs';
import {localSheets,localSurvey,regionalIntro} from './local-sheets.mjs';

const root='geography/fieldwork/canyon-country/';
const park='web/gpu/parks/canyon_country/';
const get=key=>JSON.parse(read(root+key));
const stops=trips.find(t=>t.id==='canyon-country').stops;
const lines=get('profiles/options.json');
const measured=JSON.parse(read('bible/measurements/country-lines.json'));
const sha=data=>createHash('sha256').update(data).digest('hex');
assert.equal(sha(read(root+'profiles/options.json')),measured.options_sha256);
assert.deepEqual(Object.keys(measured.courses),stops.map(s=>s.race));
for(const {race,explore} of stops){
  const s=measured.courses[race],first=lines[explore][0];
  assert.equal(s.trace_sha256,sha(readFileSync(new URL('../.work/routes/'+race+'.dat',import.meta.url))),race+' centreline');
  assert.equal(s.heights_m.length,first.profile.length);
  const {stage}=route(race);
  assert(Math.abs(stage.length_gps-first.length)<.30,race+' survey distance');
  assert(Math.abs(s.fitted_m-stage.length_gps)<stage.length_gps*13e-6+.006,race+' timing distance');
  assert(s.cross_track_m<=.04&&s.max_offset_m<=.07,race+' position');
  assert.deepEqual(mesa[explore].utm,[594000,4126000,1500]);
}

const rights='<div class="survey-credits">Utah Geospatial Resource Center · <a href="https://gis.utah.gov/products/sgid/transportation/road-centerlines/" target="_blank" rel="noreferrer">SGID Utah Roads</a> · <a href="https://creativecommons.org/licenses/by/4.0/" target="_blank" rel="noreferrer">CC BY 4.0</a>. Selected, reprojected and aligned to aerial imagery. Additional roads, trails, water and elevations from USGS. The game sets widths, grades and connections. These maps describe play and give no access or travel guidance. No agency endorses the game.</div>';
export const mesaRefs=id=>[
  'docs/road-trips/research/'+(id??'trip/canyon-country')+'/brief.md',
  root+'README.md',root+'study.json',root+'data/photos.json',root+'data/vectors.json',root+'imagery/register.json',
  root+'imagery/orbits.json',root+'terrain/grids.json',root+'layers.py',root+'maps/layers.json',
  root+'profiles/options.json',root+'profiles/reveal.json',root+'profiles/sightlines.json',
  park+'README.md',park+'journeys.py',park+'cameras.json','bible/tools/guide_maps.py',
  ...(id?[root+'maps/'+id+'.geojson','bible/measurements/country-lines.json',
    'bible/measurements/mesa-plans.json','bible/measurements/mesa-frames.json',
    'apple/Parkbound/RaceVerification.swift']:['bible/tools/RidgeFilm.swift','bible/tools/RaceSound.swift',
    'bible/measurements/mesa-sound.json','apple/Platform/DriveAudio.swift','apple/Platform/RoadTrips.swift']),
  ...(id==='goosenecks'?[root+'data/water.json',park+'sanjuan.py','apple/Platform/VisitCamera.swift','bible/measurements/mesa-sunrise.json']:[]),
  ...(id==='natural-bridges'?[root+'data/laser.json',root+'data/openings.json','bible/tools/mesa_sections.py','bible/measurements/mesa-bridges.json',root+'arches.py',park+'stone.py','apple/Platform/VisitCamera.swift']:[])];

export const mesaLead={
  GOOS:'Utah 316 rises just enough to hide the river. Pass the ranger window, leave the pavement and follow the gravel east along the rim. The river doubles back below the last few turns.',
  VALL:'Castle Butte stands above the starting grid. The road falls in stages to a dry wash, then climbs for more than four miles toward the foot of Cedar Mesa. Look for the next race cut into the cliff ahead.',
  MOKI:'Start below the cliff on Utah 261. The centerline ends at the gravel. Brake before the first switchback and look for the higher road across the face. The pavement returns at the top, about 1,100 feet above the start.',
  NABR:'The road winds around White Canyon, past the turns for Sipapu, Kachina and Owachomo. Watch for the signs. The trees close around the last bend before the finish.'
};
export const mesaVisits={
  GOOS:'Start at San Juan overlook to see both sides of the same neck of rock. Walk along the rim or take the gravel road out to Rim camp. Near the tent, open Explore activities and choose Wake for sunrise.',
  VALL:'The full valley road reaches much farther east than the race. Start at Seven Sailors, follow the walls toward Battleship Rock and look up at Castle Butte from the bend. Valley to rim continues onto the Dugway.',
  MOKI:'Start on The shelf and look back toward the valley road. From the top, take the spur out toward Muley Point in Glen Canyon National Recreation Area. The walk ends above the San Juan River.',
  NABR:'The visitor center, solar panels and campsite sit near the start of the loop. Try the two viewpoints at Sipapu, walk to the Kachina overlook or start under Owachomo to see the thin roof against the sky.'
};
export const mesaIntro=regionalIntro;
function image(name){
  // The first metres of the spur lie north of the 4 m flight window.
  // Keep the wider 10 m mosaic under both insets. Never stretch a photograph.
  if(name==='mesa-spur')return {...image('mes-desert'),
    tiles:[image('mes-muley'),image('mes-cedar')],details:[image('mes-panorama')],
    credit:mesaCredit+' · 10 m regional, 4 m spur and 2 m junction'};
  const layer=mesaLayers[name]??mesaWindows[name];
  assert(layer?.file.endsWith('.webp'),name);
  const credit=name==='mes-relief'?'USGS 3DEP · 16 m shaded relief':
    name==='mes-wide'?'USGS Landsat · 2024 · 30 m':mesaCredit+' · '+layer.pitch+' m grid';
  return {bounds:layer.bounds,src:'/mesa/'+(mesaLayers[name]?'maps':'imagery')+'/'+layer.file,credit};
}

export const mesaMap=(t,native)=>localSheets(t,native,{
  root,prefix:'mesa',origin:({explore})=>mesa[explore].utm,reliefFor:()=>image('mes-relief'),
  credit:relief=>relief?'USGS 3DEP · 16 m across the plateau':mesaCredit
});

// All distances are measured from the grid of the selected option, including reversals.
const studies={
  GOOS:[
    ['East along the rim','mes-san-juan','The asphalt approach saves the first full view of the river for the turn onto the rim.',[
      [214,'The elbow','The first left gathers the pack while the canyon is still hidden.'],
      [2950,'Overlook','The asphalt ends by the visitor area. The bend in the San Juan appears below the gravel.'],
      [3615,'East rim','The open side of the road faces the river on the way to the last point.']]],
    ['From the junction','mes-san-juan','A longer paved approach gives the low desert more space and ends before the gravel run.',[
      [120,'High desert','Start on the long climb up Utah 316.'],
      [3830,'Alhambra Rock','The rock appears beyond the curve. The road keeps climbing.'],
      [5320,'Visitor area','The line stops on the paved side of the overlook.']]],
    ['West from the point','mes-san-juan','The reverse study opens above the river. The last half runs inland.',[
      [0,'Rim start','The canyon is visible from the first bend.'],
      [1500,'Turn inland','Leave the rim and meet the pavement.'],
      [3220,'Desert straight','The last rise hides the finish from the gravel.']]]
  ],
  VALL:[
    ['West to Utah 261','mes-gods','The longest timed road in the trip. From the low wash the climb to the highway gains roughly 180 m.',[
      [245,'Castle Butte','The tower is close enough to fill most of the sky.'],
      [8280,'Dry wash','The route reaches its low section. The climb starts on the other bank.'],
      [13376,'Cedar Mesa','Look for the light road across the face of the cliff.']]],
    ['From the east entrance','mes-gods','The eastern study brings the first group of towers into the race. These bends are in Explore.',[
      [1883,'Seven Sailors','The road turns past the long base of the formation.'],
      [8230,'Broadside','The whole length of Battleship Rock comes into view.'],
      [11255,'Castle Butte','End the stage where the full race has just begun.']]],
    ['Back up the wash','mes-gods','A shorter uphill race in reverse, contained in the middle of the valley.',[
      [0,'Wash','Leave the low ground beneath the west wall.'],
      [2940,'West of the wash','Here the bends give way to a broader view.'],
      [6620,'The notch','The last stretch climbs toward the gap between the towers.']]]
  ],
  MOKI:[
    ['Up Utah 261','mes-cedar','The race keeps the full stack of gravel bends, with paved sections at either end.',[
      [1235,'First return','Brake on the approach. The road doubles back across the same slope.'],
      [3060,'Valley window','Watch looks across the valley toward the gravel road below.'],
      [3920,'White cap','Both roads are visible from the upper bank.']]],
    ['Down Utah 261','mes-cedar','The descent puts the tightest braking zones below the driver.',[
      [0,'Mesa top','Start on high ground above the pale cap.'],
      [2245,'The shelf','The valley opens to the outside of the turn.'],
      [4070,'Last return','The first major uphill hairpin becomes the last downhill one.']]],
    ['Out to Muley Point','mesa-spur','The long gravel spur runs across the plateau. The drop into the San Juan stays beyond the finish.',[
      [0,'Mesa road','Leave the highway among the junipers.'],
      [4400,'Long shoulder','The broad crest carries most of the speed.'],
      [7685,'Muley Point','Explore continues on foot toward the view into Glen Canyon National Recreation Area.']]]
  ],
  NABR:[
    ['Along the one-way road','mes-bridges','Follow the three overlook turns. The game keeps the wheel line on the mesa and gives each opening its own ground view.',[
      [938,'Sipapu','A short walk leads away from the first turn to see the bridge across White Canyon.'],
      [5525,'Kachina','The road dips above the thickest of the three spans.'],
      [8680,'Owachomo','The thin roof is close to the final turn. The finish is a little farther on.']]],
    ['From the visitor center','mes-bridges','The longer route includes the approach and the climb back to the visitor area. The two ends stay separate.',[
      [0,'Approach','Set off near the visitor center.'],
      [6660,'Kachina','The road makes a low sweep toward the overlook.'],
      [13720,'High ground','The closing climb brings the road back to its starting elevation.']]],
    ['Through White Canyon','mes-bridges','A shorter section follows the contours around the first two bridges.',[
      [248,'Sipapu','Enter the curve almost at once.'],
      [3380,'Between overlooks','The road swings back around the head of the wash.'],
      [4835,'Kachina','The low bend comes just before the final rise.']]]
  ]
};
const survey=code=>localSurvey(code,code,{root,studies,lines,measured,image:name=>{
  const detail={GOOS:['rim','camp'],VALL:['seven','castle','wash','ship','west'],
    MOKI:['incline','hairpins'],NABR:['sipapu','kachina','owachomo']};
  return name==='mesa-spur'?image(name):{...image(name),details:detail[code].map(k=>image('mes-'+k))};
},reliefFor:()=>image('mes-relief')});

// Each pair shows the same feature. Only the second picture supplies a camera record.
const comparisons={
  GOOS:[
    ['go47','The river bends',0,'The near strip of stone narrows between two bends. Follow the water into the shadow to see where it turns back.'],
    ['go12','Inside a bend',10,'The sandstone beds repeat around the end of the point. Vegetation follows a much narrower strip at water level.'],
    ['go46','Light on the water',2,'The sun reaches one bank while the opposite wall stays in shade. The river still needs to read as one continuous line.'],
    ['go16','From above',13,'A road on the flat rim can be just a few steps from a drop of more than 900 feet. The game camera looks back over the end of Utah 316.']
  ],
  VALL:[
    ['va19','Castle Butte',0,'Compare the near-vertical crown with the wide apron of broken rock below it. The bend at the foot of the apron is the race start.'],
    ['va25','Seven Sailors',2,'A row of small blocks rides on the long base of the formation. The high point stays to one side.'],
    ['va13','Battleship Rock',5,'From broadside the long, nearly level deck is the strongest shape. At the ends the rock drops away in steps.'],
    ['va0','The valley floor',7,'Open ground separates the nearer pillars from the long wall of the valley. The low plants help judge that distance.'],
  ],
  MOKI:[
    ['du0','Approaching the mesa',1,'Look for the gravel cut across the red wall. The road to the shelf is visible from the pavement before the climb begins.'],
    ['du1','The gravel bench',7,'The pale diagonal marks the upper road. At the turn it nearly folds back onto itself.'],
    ['du23','The lower approach',0,'The long road below the cliff threads past several small washes. From this shelf the karts approach from the right.'],
    ['du9','The distant towers',6,'Look for the individual buttes above the valley floor. The layer of pale air behind them separates them from the horizon.'],
    ['du3','Edge of Cedar Mesa',8,'The pale cap turns into a series of darker ledges. The opening beyond them gives the climbing road its longest view.']
  ],
  NABR:[
    ['br41','Sipapu from above',5,'Look for the break in the beds across White Canyon. The pale crown merges with the opposite wall from this high angle.'],
    ['br152','Below Sipapu','mesa/angles-nabr-18-view','Below the lip the high arch takes up most of the view. The two sides fall away at different angles.'],
    ['br10','Kachina from above',8,'The crown is thick enough to conceal the opening from part of the rim. Follow the trees down toward the bend in the canyon.'],
    ['br11','Below Kachina','mesa/angles-nabr-19-view','Look up at the deep shadow and the shelf on the near wall. The game keeps a dry floor under the span.'],
    ['br137','Owachomo from above',0,'The narrow band of rock runs almost level until it reaches the slope. The far wall can be seen through the full width of the opening.'],
    ['br128','Under Owachomo',11,'The same thin span reads as a dark edge against the sky. This is the walking start below the bridge.']
  ]
};
const {photos}=get('data/photos.json');
const plates=Object.fromEntries(Object.entries(photos).map(([key,p])=>[key,{
  ...p,stop:stops.find(s=>s.explore===p.code).id,date:p.cameraDate,license:p.terms,rights:p.licence
}]));
const cameras=JSON.parse(read(park+'cameras.json'));
const photoStudy={
  comparisons,stops,root,plates,folder:'mesa',zone:12,
  // Arrivals followed by the park card. Additional rows are dedicated comparison angles.
  cards:Object.fromEntries(Object.entries(cameras).map(([code,rows])=>[code,rows.slice(0,mesa[code].atlas.stops.length+1)])),
  resolveFrame(code,frame){
    const match=frame.match(/^mesa\/angles-nabr-(18|19)-view$/);
    assert(match&&code==='NABR');
    return cameras[code][+match[1]];
  },
  widthMetres:{GOOS:490,VALL:540,MOKI:520,NABR:270},
  backdrop(code,camera,start){
    const found=Object.entries({...mesaWindows,...mesaLayers})
      .filter(([id,o])=>o.file.endsWith('.webp')&&!id.endsWith('-relief')&&!id.endsWith('-detail'))
      .sort(([,a],[,b])=>a.pitch-b.pitch)
      .find(([, {bounds:[w,s,e,n]}])=>[camera,start].every(([x,y])=>x>w+48&&x<e-48&&y>s+48&&y<n-48));
    return image(found?.[0]??'mes-wide');
  }
};

function bridgeProfiles(){
  const data=JSON.parse(read('bible/measurements/mesa-bridges.json'));
  assert.equal(data.source,sha(read('web/gpu/bundles/NABR-ridge.json')));
  assert.equal(data.register,sha(read(root+'data/openings.json')));
  const controls=get('data/openings.json').bridges;
  const drawings=[['sipapu','Sipapu','br152'],['kachina','Kachina','br11'],['owachomo','Owachomo','br128']].map(([key,title,point])=>{
    const rows=data.bridges[key],mid=rows[Math.floor(rows.length/2)];
    const {nps}=controls[key],thickness=Math.round(mid[1]-mid[2]);
    assert(mid[0]===0&&thickness===nps.thickness);
    // Same metres per unit on both axes and across the three drawings.
    // The shape stops at the nominal span. The closed ends continue into the banks.
    const xy=([along,top,low],i)=>[50+along,11+mid[1]-(i?low:top)].map(v=>v.toFixed(2)).join(',');
    const roof=rows.map(p=>xy(p,0)),base=rows.map(p=>xy(p,1));
    const label=title+' · '+nps.span+' m span · '+thickness+' m thick at center';
    return `<a href="/world/courses/nabr/?point=${point}#explore-views" aria-label="Compare ${label}" class="span-profile">
      <strong>${title} ${icon('next')}</strong>
      <svg viewBox="0 0 100 88" role="img" aria-label="${label}">
        <path d="M${roof.join(' ')} L${base.reverse().join(' ')} Z" fill="#e6e5e1" stroke="#171715" stroke-width=".65" stroke-linejoin="round"/>
        <path d="M50 11v${thickness}m-2 0h4M48 11h4" stroke="#151514" stroke-width=".8"/>
        <path d="M7 79v2h10v-2" fill="none" stroke="#161616" stroke-width=".58"/>
        <text x="20" y="82" font-size="4.6">10 m</text>
      </svg>
      <span>${nps.span} m span · ${thickness} m thick</span>
    </a>`;
  }).join('');
  return h('Three spans at the same scale',
    'The line at the center marks the thickness of each roof. Choose a bridge to compare the view underneath it with a photograph.',
    `<div class="span-profiles">${drawings}</div>`,
    'These sections follow the rock in the game. Laser measurements give the top edge. The underside follows the photographs and dimensions published by the National Park Service. The ends of each section continue into the banks.',
    `<div class="world-links">${file(root+'data/openings.json','Survey profiles')}${file('bible/measurements/mesa-bridges.json','Game profiles')}${file(park+'stone.py','Bridge geometry')}</div>`);
}

function across(){
  const [a,b]=[cameras.VALL[11],cameras.MOKI[0]];
  const km=(Math.hypot(a[0]-b[0],a[1]-b[1])/1000).toFixed(2);
  assert.equal(km,'1.89');
  // Open the same arrival shown in the game picker, with the two park labels intact.
  const views=[['VALL',11,'Looking up at the shelf'],['MOKI',0,'Looking back at the valley road']].map(([code,i,note])=>{
    const title=mesa[code].atlas.stops[i].name;
    return `<a class="mesa-view" href="/world/courses/${code.toLowerCase()}/#image-${code.toLowerCase()}-${i}">
      <img src="/images/arrivals/${code}-${i}.webp" width="3840" height="2160" loading="lazy" alt="${note}">
      ${parkLine(locationFor(code))}<strong>${esc(title)} ${icon('next')}</strong><span>${note}</span></a>`;
  });
  return h('Two sides of the climb',
    `The two cameras are ${km} km apart. Look for the pale cut in the cliff from the valley road, then look back from the turnout on the shelf. Choose either view to open that Explore start.`,
    columns(...views),
    `Take ${guideLink('VALL','Valley to rim')} to follow the road from the valley onto the switchbacks. For the ride down, choose ${guideLink('MOKI','From the top')}.`);
}

export function mesaTrip(t){
  const meters=JSON.parse(read('bible/measurements/mesa-sound.json')).map(([m])=>Math.round(m));
  const station=`<span class="coast-station" data-film-stations="${meters.join(',')}"><b>${meters[0]}</b> m from the start</span>`;
  return h('Four races in motion',
    video('canyon-country','mesa/stages-vall-castle','Canyon Country · 12 seconds at 4K60','Stereo',station),
    `<div class="cue-list coast-cues">${t.stops.map((s,i)=>`<button type="button" data-cue="${i*3}"><span>0:0${i*3}</span><span class="coast-subject"><small>${esc(s.compact)}</small>${esc(s.course.trail)}</span></button>`).join('')}</div>`,
    'Choose a stop to jump to its race. The counter follows Maple’s distance from that starting line.')+
    h('Between races',
      'Choose Next after each finish. The clock counts only the races. Each driver keeps a separate trip time in split screen. After a solo race, Explore here opens that park.',
      gallery([
        ['menus/goos-record','San Juan Rim · The first result'],
        ['menus/vall-arrival','The second starting line below Castle Butte'],
        ['menus/moki-explore','The shelf · Choosing an Explore start'],
        ['menus/nabr-arrival','Bridge View Drive · The fourth race'],
        ['mesa/stages-nabr-flag','The final flag'],
        ['menus/nabr-split-record','Two trip times after four finishes']
      ]))+
    across()+
    h('One landscape',
      `From the San Juan River to White Canyon, the four Explore entrances share one terrain map. Start on the gravel at ${link('world/courses/goos#rim-camp','Rim camp')} or take the short walk ${link('world/courses/nabr#image-nabr-11','under Owachomo')}.`,
      gallery([
        ['mesa/goos-dawn-sunrise','Morning at Rim camp'],
        ['mesa/vall-05-walk','Looking up from the valley floor'],
        ['mesa/moki-03-walk','The road at the first hairpin'],
        ['mesa/nabr-11-walk','The path under Owachomo'],
        ['mesa/nabr-11-vista-golden','Looking up from the path']
      ]),
      `<div class="world-links">${related('graphics/quality#'+(mesaDisplay?'mesa-live':'canyon-country-at-4k'),'4K measurements')}${related('sound/environment#canyon-country','Sound in Canyon Country')}${related('world/field-guide','How we research a place')}${file(mesaRefs()[0],'Route decisions')}${file(root+'README.md','San Juan County sources')}</div>`,rights);
}

const banks={
  GOOS:[['Overlook','The asphalt ends beside the canyon'],['Rim','The road runs east above the river']],
  VALL:[['Castle','The first bend below Castle Butte'],['Shelf','The approach to Cedar Mesa']],
  MOKI:[['FirstTurn','A return across the same slope'],['Valley','The road below the shelf'],['Cap','The high turn in the pale rock']],
  NABR:[['Sipapu','The first opening across White Canyon'],['Kachina','The deep roof above the trees'],['Owachomo','The last crossing above the canyon floor']]
};
function cameraCuts(code){
  const shots=banks[code].flatMap(([key,label])=>{
    const frame='mesa/stages-'+code.toLowerCase()+'-'+key.toLowerCase();
    return [[frame,'Watch · '+label],[frame+'-drive','Drive · '+label]];
  });
  return h('Watch and drive','Step through each pair to see the same part of the race from the Watch camera and behind the kart.',gallery(shots));
}

function local(code){
  if(code==='GOOS')return h('Rim camp',
    'Choose Rim camp in Explore. Near the tent open Explore activities and choose Wake for sunrise. The camera rises from the clearing as the first light reaches the other side of the San Juan. When it settles you can take a postcard or fly across the river.',
    video('rim-sunrise','mesa/goos-dawn-lantern','Rim camp · 16 seconds at 4K60','Stereo'),
    gallery([['mesa/goos-dawn-camp','Camp on the rim'],['mesa/goos-dawn-tent','The tent before first light'],['mesa/goos-dawn-pan','Turning toward the river'],['mesa/goos-dawn-horizon','The far wall'],['mesa/goos-dawn-rim','The edge of the rim'],['mesa/goos-dawn-above','Looking down on the bends']]))+
    h('The river below',
      'The water follows 36.25 km of the San Juan. The summer aerial photographs set the width of the channel. It falls 51.56 m from one end of the survey to the other. The game keeps the narrowest sections at least 28 m wide so the water stays visible from above.',
      `Take ${guideLink('GOOS','The rim road')} for a short drive along the edge. The longer ${guideLink('GOOS','From rim to valley')} leaves the rim for the foot of Utah 261.`,
      gallery([['mesa/goos-00-vista-golden','San Juan overlook · Raking light'],['mesa/goos-10-vista-golden','Red ledges · Following a single bend']]));
  if(code==='VALL')return h('East of the grid',
    `Follow ${guideLink(code,'East wall')} past Seven Sailors and Battleship Rock, then pick up ${guideLink(code,'Under the castle')} for the bend beneath the tower. The full valley road runs for 26.28 km. The race uses the western 14.78 km.`,
    gallery([['mesa/vall-07-vista-golden','Red ramparts · The gaps between the towers'],['mesa/vall-00-walk','On foot below Castle Butte'],['mesa/vall-11-vista-golden','The next climb · The last light on the shelf']]))+across();
  if(code==='MOKI')return across()+h('Out to Muley Point',
    `On top of Cedar Mesa, leave the paved road and take the ${guideLink(code,'Muley Point')} guide toward Glen Canyon National Recreation Area. From the turnout, walk to the ledge to see the San Juan far below.`,
    related('world/real-places#moki-dugway','Compare the switchbacks with the original Southern Utah survey'),
    gallery([['mesa/moki-14-guide','From the top · The first turn downhill'],['mesa/moki-15-guide','Across the junipers toward Muley Point'],['mesa/moki-11-walk','Muley Point · On foot at the ledge']]));
  return bridgeProfiles()+h('The visitor center and camp',
    `Walk to the solar panels or take the full ${guideLink('NABR','Bridge View loop')} past all three overlooks. Return to The campground for the second sunrise in Canyon Country.`,
    gallery([['mesa/nabr-02-walk','Solar trail'],['mesa/nabr-03-walk','The campground'],['mesa/nabr-dawn-tent','The tent before dawn'],['mesa/nabr-dawn-lantern','Light by the door'],['mesa/nabr-dawn-horizon','The mesa at dawn'],['mesa/nabr-dawn-sunrise','Morning above the trees']]));
}

export function mesaStudy(code){
  const {id,name}=stops.find(s=>s.explore===code);
  return h('Photographs and game views',pairs(code,photoStudy))+
    local(code)+cameraCuts(code)+
    h('Race and alternatives',
      'The first tab follows the playable stage. Black traces the track above the grey ground profile. The other tabs show two routes studied here. Follow a line on the map or select a point on the profile.',
      survey(code),
      media('/mesa/maps/'+id+'.webp',name+' · Race line and local detail'),
      `<div class="world-links">${file(mesaRefs(id)[0],'Route decisions')}${file(root+'maps/'+id+'.geojson','Map data')}${file(root+'profiles/sightlines.json','Camera measurements')}${file(root+'plates/README.md','Photo credits')}</div>`,rights);
}
