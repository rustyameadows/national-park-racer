import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {read,texas,trips,route} from './game.mjs';
import {section as h,esc,gallery,link,video,media} from './blocks.mjs';
import {pinList,related} from './atlas.mjs';
import {locationFor} from './locations.mjs';
import {pairs} from './comparisons.mjs';
import {guideLink} from './guide-maps.mjs';
import {bendLayers,bendNames,bendPhotos,bendCredit} from './route-maps.mjs';
import {file,seriesIntro,surveyTabs} from './field.mjs';

const root='geography/fieldwork/big-bend/';
const get=key=>JSON.parse(read(root+key));
const stops=trips.find(t=>t.id==='far-west-texas').stops;
const lines=get('profiles/options.json');
const measured=JSON.parse(read('bible/measurements/bend-lines.json'));
const sha=data=>createHash('sha256').update(data).digest('hex');
assert.equal(sha(read(root+'profiles/options.json')),measured.options_sha256);
for(const [code,s] of Object.entries(measured.courses)){
  assert.equal(s.trace_sha256,sha(readFileSync(new URL('../.work/routes/'+code+'.dat',import.meta.url))),code+' centreline');
  assert.equal(s.heights_m.length,lines[code][0].profile.length);
  assert(Math.abs(s.fitted_m-lines[code][0].length)<1);
}
export const texasRefs=id=>[
  'docs/road-trips/research/'+(id??'trip/far-west-texas')+'/brief.md',
  'docs/road-trips/research/area/big-bend/brief.md',
  root+'README.md',root+'data/photos.json',root+'imagery/register.json',root+'imagery/overview.json',
  root+'terrain/grids.json',root+'maps/layers.json',root+'profiles/options.json',
  'web/gpu/parks/big_bend/README.md','web/gpu/parks/big_bend/journeys.py','bible/tools/guide_maps.py',
  ...(id?[root+'maps/'+id+'.geojson',root+'data/laser.json',root+'profiles/sightlines.json',
    root+'profiles/sotol.json','web/gpu/parks/big_bend/cameras.json',
    'bible/measurements/bend-lines.json','bible/measurements/bend-plans.json','bible/measurements/bend-frames.json',
    'apple/Parkbound/RaceVerification.swift']:['bible/tools/RidgeFilm.swift',root+'regional_maps.py'])];

export const texasLead={
  BOQU:'Follow the yellow stripes over the low ridge. The road dips out of sight before the limestone crest, then drops toward the river. Stay on the main road past the overlook turn for the finish at the trailhead.',
  CHIS:'Climb from Green Gulch through the oaks. Brake before the first hairpin. The road crests at Panther Pass, then doubles back through the trees on its way into the basin.',
  ROSS:'Carry speed up to the crest at Sotol. A sharp change of direction below the vista leaves the road pointing back across the hillside. The last long descent runs toward Burro Mesa.',
  ELEN:'The bridge comes early. Cross the wash, follow the bends along the Rio Grande and watch for the break in the limestone wall. The last turn is at the Old Maverick junction.'
};
export const texasVisits={
  BOQU:'Start on the canyon floor for the riverbank. The road west leads through the tunnel to Rio Grande Village and the trees around Daniel’s Ranch. Canyon to canyon takes the long road across the park to Santa Elena.',
  CHIS:'Enter the mountains at Green Gulch or start at Panther Pass looking toward Casa Grande. From the basin, follow the path to Window View. The western sky appears between two rock shoulders.',
  ROSS:'Stop at Sotol Vista to pick out the gap at Santa Elena. Farther south, look for the two pointed summits of Mule Ears and the pale rock along Tuff Canyon. The full scenic drive continues to Castolon.',
  ELEN:'Leave the road at the overlook or start on the bank at Terlingua Creek. Old Maverick Road returns to the paved road in the north. The West side loop uses both surfaces.'
};
export const texasIntro=t=>seriesIntro(t,{
  BOQU:'3.42 mi · Low ridge to the river',
  CHIS:'3.90 mi · Climb and switchbacks',
  ROSS:'4.86 mi · The descent from Sotol',
  ELEN:'4.94 mi · River bends and the canyon mouth'
});

// The two field plates are in metres. Plot the actual racing centreline
// and the untimed through guide independently of the illustrated itinerary.
export function texasMap(t,native){
  const {bounds:[west,south,east,north],shape:[height,width]}=bendLayers.aerial;
  assert.deepEqual(bendLayers.relief.bounds,bendLayers.aerial.bounds);
  const [e,n]=texas.BOQU.utm,unit=(east-west)/1200;
  const xy=(x,z)=>[+((e+x-west)/unit).toFixed(2),+((north-n+z)/unit).toFixed(2)];
  const line=rows=>rows.map(([x,z])=>xy(x,z)).join(' ');
  const through=texas.BOQU.atlas.guides.findIndex(v=>v.title==='Canyon to canyon');
  const road=line(JSON.parse(read('bible/.work/paths/BOQU.json')).paths[through]);
  const anchors={BOQU:[1112,410,-1],CHIS:[636,88,1],ROSS:[408,230,1],ELEN:[196,474,1]};
  const legs=t.stops.map((s,i)=>{
    const coords=route(s.race).samples.map(p=>[p.x,p.z]);
    const [x,y]=xy(...coords[0]),[a,b,side]=anchors[s.race];
    const p=line(coords.filter((_,j)=>j%12===0||j===coords.length-1));
    const desc=esc(s.location+' · '+s.name);
    return `<a href="/${s.key}/" data-pin="${i}" aria-label="Open ${desc}">
      <title>${desc}</title>
      <polyline class="route-halo" points="${p}"/><polyline class="route-ink" points="${p}"/>
      <polyline class="route-target" points="${p}"/>
      <path class="leader" d="M${x} ${y} L${a} ${b}"/>
      <g transform="translate(${a} ${b})"><circle r="20"/><text class="number" y="8">${s.n}</text>
        <g text-anchor="${side>0?'start':'end'}">
          <text class="label island-location" x="${side*29}" y="-5">${esc(s.location)}</text>
          <text class="label bend-place" x="${side*29}" y="-7">${esc(s.compact)}</text>
          <text class="label" x="${side*29}" y="23">${esc(s.name)}</text>
        </g>
      </g></a>`;
  }).join('');
  const ruler=10000/unit;
  const plate=(k,label)=>k==='game'?native:`<div class="map-pair local-map park-stops">
    <div class="plate island-sheet bend-sheet">
      <img src="/bend/maps/${bendLayers[k].file}" width="${width}" height="${height}" loading="lazy" decoding="async" alt="${label} · Big Bend National Park, Texas · North up">
      <svg viewBox="0 0 1200 ${(north-south)/unit}" role="group" aria-label="Big Bend National Park · Open a course">
        <polyline class="route-halo" points="${road}"/><polyline class="approach" points="${road}"/>
        ${legs}
        <g transform="translate(48 88)"><path class="ruler" d="M0 -9 V0 H${ruler} V-9"/>
          <text class="label" x="${ruler/2}" y="-18" text-anchor="middle">10 km</text></g>
      </svg>
    </div>
    ${pinList(t,undefined,s=>' · '+s.course.miles+' mi')}</div>
    <p class="survey-credits">Solid lines show the four races. The dashed line follows Canyon to canyon in Explore. The climb into the Chisos branches off that road. North is up.
      ${k==='aerial'?bendCredit+' · Gray shows USGS relief beyond the imagery.':'USGS 3DEP · Shaded relief from the 16 m ground grid.'}
      ${file(root+'maps/layers.json','Map registration')}</p>`;
  const layers=[['game','Game map'],['aerial','Aerial'],['relief','Elevation']];
  return `<div class="island-maps" id="stops">
    <div class="atlas-tabs switch" role="group" aria-label="Far West Texas map">
      ${layers.map(([k,title],i)=>`<button type="button" data-map="${k}" aria-controls="bend-${k}" aria-pressed="${!i}">${title}</button>`).join('')}
    </div>
    ${layers.map(([k,title],i)=>`<div class="map-panel" id="bend-${k}"${i?' hidden':''}>${plate(k,title)}</div>`).join('')}
  </div>`;
}

export function texasTrip(){
  return h('Four races in motion',
    video('far-west-texas','texas/stages-boqu-01-middle-hud','Boquillas Canyon, Panther Pass, the descent from Sotol and Santa Elena · 10 seconds at 4K'),
    `The Watch camera follows Maple through all four stages. Each cut comes from a separate race. The recording runs at 60 frames per second. See ${link('graphics/quality#big-bend-at-4k','Mac timings for one and two players')}.`)+
    h('Between races',
      'Choose Next to keep the drivers and rules. Each seat has a separate total for 17.12 miles of racing. The clock stops between stages. Choose Explore to stay at a stop.',
      gallery([
        ['menus/boqu-record','Boquillas Canyon · The first finish'],
        ['menus/chis-arrival','Chisos Basin · The climb into the mountains'],
        ['menus/ross-explore','Ross Maxwell Scenic Drive · Exploring the west side'],
        ['menus/elen-split-record','Santa Elena Canyon · The trip totals for both drivers']
      ]))+
    h('Canyon to canyon',
      'All four stops open onto the same landscape. The 60 starts include 16 guided drives. You can take over at any point, leave the road and return to it on foot or by kart.',
      gallery([
        ['arrivals/BOQU-7','East tunnel · The approach from the village'],
        ['arrivals/CHIS-3','Panther Pass · Looking toward Casa Grande'],
        ['arrivals/ROSS-1','Sotol Vista · Santa Elena on the far rim'],
        ['arrivals/ELEN-6','Terlingua Creek · At the foot of that rim']
      ]),
      `Follow ${guideLink('BOQU','Canyon to canyon')} for 66.38 miles from east to west. Select <em>Same spot in reverse</em> to turn around on ${guideLink('ELEN','Back to Boquillas')}. Both directions are untimed.`,
      `For a shorter drive, take ${guideLink('CHIS','Over Panther Pass')} or ${guideLink('ROSS','Up to Sotol')}. The ${guideLink('ELEN','West side loop')} returns by gravel and pavement.`,
      `<div class="world-links">${related('world/field-guide','How we research a place')}${file(texasRefs()[0],'Route decisions')}${file(root+'README.md','Big Bend sources')}</div>`);
}

// Metres along each local option, independent of the original inventory
// station and of the distance reported by the racing HUD.
const studies={
  BOQU:[
    ['Eastbound','The longer road gives the pack room to spread out, then hides the final drop behind the ridge. The riverbank is a separate start in Explore.',[
      [0,'Village junction','The kart starts above the village. The approach through the limestone lies behind the grid.'],
      [2200,'The dip','The road dips before the climb. From the low point the lip screens the river.'],
      [2880,'Limestone crest','The highest sample on the race line is about 595 m above sea level.'],
      [4160,'Overlook fork','The short road to the bluff branches off the main line. Stay on the longer road.'],
      [5380,'Last wash','The road has lost about 35 m since the crest. The last stretch reaches the trailhead.']]],
    ['Toward the river','This short spur puts the cliff in front of the kart almost immediately. The game uses the bluff for a camera stop.',[
      [0,'Spur','The line leaves the ridge road above the river.'],
      [360,'Descent','The bluff falls away toward the overlook.'],
      [710,'Overlook','The short line ends before the turnaround. The canyon trailhead lies farther east.']]],
    ['Toward the village','The opening in the limestone gives the approach a clear landmark. The short tunnel belongs to the guided drive. Its road height is an estimate between laser observations at the two portals.',[
      [0,'Upper approach','Follow the long eastbound descent toward Rio Grande Village.'],
      [3060,'Inside the tunnel','The gray profile follows the rock above the kart. The black estimate passes beneath it for about 92 m.'],
      [3420,'East portal road','Below the opening, the ground and pavement profiles meet again.']]]
  ],
  CHIS:[
    ['Into the basin','This line includes the climb, the saddle and the tighter run down the far side. Start farther north in Explore for the full change from grass to woodland.',[
      [100,'Green Gulch','The road begins below the denser trees. There are more than 350 vertical metres to gain.'],
      [2460,'Tree zone','The trees begin to frame the road and break up the view of the slopes.'],
      [4300,'First hairpin','The turn leads to the final rise below the pass.'],
      [4840,'Panther Pass','The high point is about 1,756 m. The view toward Casa Grande is off the racing line.'],
      [5220,'Switchbacks','The road has tipped into the basin. Several bends are stacked close together on the slope.']]],
    ['From the desert','A long uninterrupted climb puts the transition into the oaks first. It ends below the pass and leaves out the switchbacks into the basin.',[
      [0,'Lower road','The lower study begins about 160 m below the race grid.'],
      [3180,'Shared line','The race joins this climb in Green Gulch.'],
      [7280,'Upper slope','The study ends with the saddle still ahead.']]],
    ['Downhill','The short descent passes through a small part of the basin. The tighter turns and buildings work as a side road in Explore.',[
      [0,'Upper spur','The lower road branches off below the switchbacks.'],
      [520,'Low turn','The road has lost about 58 vertical metres in half a kilometre.'],
      [598,'Run-out','The road rises slightly at the end of the study.']]]
  ],
  ROSS:[
    ['Southbound','The race climbs to the high grass and then loses about 328 m from crest to finish. The side road to the Sotol railing stays open in Explore.',[
      [0,'High grass','The opening climb hides most of the road beyond the crest.'],
      [1400,'Crest','The kart is about 1,300 m above sea level. The vista is on a short side road.'],
      [1960,'Vista turn','Leaving the spur behind puts the downhill directly in front of the kart.'],
      [3880,'Double back','The road changes direction sharply here. Read the arrows before committing to the next bend.'],
      [6980,'Lower road','The final sector runs across the open ground near Burro Mesa.']]],
    ['Toward Castolon','A longer, lower line connects two volcanic landmarks. The best views are off the main road, so the two overlooks have their own Explore starts.',[
      [100,'Mule Ears','The short drive to the twin spires turns away from the main line.'],
      [4180,'Low hills','The road turns across the folds of the desert floor.'],
      [7800,'Tuff Canyon','Pale volcanic rock borders the road near the short canyon.']]],
    ['Into the mesa','The smaller spur dips into a drainage and rises into a pocket of darker rock. Its tight end makes a natural turnaround for a free drive.',[
      [0,'Junction','The road leaves the longer descent.'],
      [680,'Wash','The lowest part of the spur lies early in the drive.'],
      [2640,'Mesa','The road climbs back toward the rock face.']]]
  ],
  ELEN:[
    ['Westbound','The river keeps coming back into view between the banks. The crossing and the late turn toward the mouth give the stage two distinct braking points.',[
      [480,'Bridge deck','The laser survey puts the wash about 4.3 m below the road. The kart rides across the deck.'],
      [2980,'Floodplain','This is the low point of the timed line.'],
      [3780,'River bends','The route runs along the edge of the greener river corridor.'],
      [7200,'Overlook','The road crests near the turn to the overlook. The cut in the high cliff is much easier to pick out here.'],
      [7440,'Maverick turn','The gravel road heads north. The timed road stays on pavement toward the canyon.']]],
    ['From Castolon','This section follows the water farther east. It ends before the bridge, leaving the wall and the approach to the canyon for a longer drive.',[
      [0,'Castolon','Start lower down the valley, close to the river.'],
      [900,'Low bank','There is very little change in elevation on this opening stretch.'],
      [4520,'Upper terrace','The next section of the road carries the timed stage.']]],
    ['Northbound','The opening miles of Old Maverick trade pavement for gravel. In Explore, this road continues north to the junction that closes the West side loop.',[
      [0,'Gravel','The road leads away from Santa Elena.'],
      [3360,'Open desert','The route crosses low ground between washes.'],
      [6120,'High ground','From here the road descends again before the end of the study.']]]
  ]
};
const laser=get('data/laser.json').sites;
function survey(code){
  return surveyTabs(lines[code].map(({title,profile,key:axis,start,length},rank)=>{
    const [direction,summary,labels]=studies[code][rank];
    const key=code.toLowerCase()+'-'+(rank+1);
    const tunnel=axis==='village';
    const structures=tunnel?[laser.tunnel.opening_m]:axis==='santa'&&!rank?[laser.creek.extent_m]:[];
    const points=profile.map(([s,e,n,h,estimate],i)=>[
      s,e,n,h,rank===0?measured.courses[code].heights_m[i]:tunnel?estimate:null,s+start,'Survey '+(s+start)+' m'
    ]);
    const moments=labels.map(([at,title,note])=>{
      const i=points.findIndex(p=>p[0]===at);
      assert(i>=0,key+' '+title);
      const source=title==='Inside the tunnel'||title==='Bridge deck'?'data/laser.json '+(tunnel?'tunnel':'creek'):
        `profiles/options.json ${axis} ${start+at} m`;
      return {i,title,note,source};
    });
    const sheet=bendLayers[key]??bendPhotos[bendNames[code]];
    const map={bounds:sheet.bounds,src:'/bend/'+(sheet.folder??'maps')+'/'+sheet.file,
      credit:bendCredit+' · '+((sheet.bounds[2]-sheet.bounds[0])/sheet.shape[1])+' m grid'+
        (sheet.terrain_pixels?' · Gray shows USGS relief.':'')};
    const [w,s,e,n]=map.bounds;
    assert(points.every(([,x,y])=>x>w&&x<e&&y>s&&y<n),key+' outside imagery');
    assert.equal(points.at(-1)[0],length);
    return {key,root,grid:0,surface:rank===0?'Track':tunnel?'Estimated road':null,
      label:rank?'Alternate study':'Race study',spec:{name:title,structures,start,direction,end:true},
      points,listing:{summary},moments,map,relief:{bounds:bendLayers.relief.bounds,src:'/bend/maps/relief.webp',
        credit:'USGS 3DEP · 16 m shaded relief'},distance:length,count:points.length,measurements:root+'profiles/options.json'};
  }),locationFor(code));
}

const comparisons={
  BOQU:[
    ['boquillas','Boquillas Overlook','parks/BOQU','Find the break left of the broad light face. The game raises the view above the scrub. A dark lower shelf leads into the cut.'],
    ['exhibit','Overlook sign',1,'The foreground is open gravel. The game uses a wooden sign where the park photograph shows an interpretive panel.'],
    ['canyon','Riverbank',4,'The water bends along a gravel bank at the foot of the wall. The game camera stands closer to the open end of the canyon.'],
    ['village','Green belt',2,'The real view looks down over wetlands. From the village overlook in the game, follow the trees along the river. The boardwalk lies outside this view.'],
    ['dugout','Dugout Wells',9,'The photograph shows the windmill at the shaded well. The game looks across the approach, where scattered trees interrupt the pale scrub.']
  ],
  CHIS:[
    ['window','Window View',8,'The sharp profile on the left and the rounded shoulder on the right frame a narrow opening. There is a sign at the opening in both views.'],
    ['lost','Casa Grande',3,'The photograph looks from the Lost Mine side. The game looks up from Panther Pass. Compare the steep fluted crown above the trees.'],
    ['arroyo','Green Gulch',0,'Open grass and widely spaced shrubs give way to a higher tree canopy. The game view starts on the road above the lower grassland.'],
    ['trees','Oak woodland',1,'The road cuts past an isolated tree in the photograph. In the game, groups of trees break up the view of the ridgeline.'],
    ['bibe27','Chisos skyline',4,'Compare the dark ridges against the paler grass and the pointed rock on the skyline. The field photograph has no surveyed camera location.']
  ],
  ROSS:[
    ['kit','Sotol Vista',1,'The flat summit of Kit Mountain stands in front of the distant wall. The small gap beyond it is the mouth of Santa Elena Canyon.'],
    ['tule','Tule Mountain',2,'A different bearing from the same overlook separates the nearer folded ridges from the flat-topped mountains in the distance.'],
    ['mule','Mule Ears',5,'Two dark spires rise above the lower shelf. The approach keeps a gap between the tips even at road level.'],
    ['burro','Burro Mesa',4,'The photograph is from the trail. The game camera stays farther back at the end of the road, looking toward the rock bands on either side of the drainage.'],
    ['tuff','Tuff Canyon',6,'The pale volcanic shelf borders the road. The photograph looks directly into the cut, while the game shows the approach across its upper edge.']
  ],
  ELEN:[
    ['santa','Santa Elena Overlook',4,'From the higher bank the wall appears almost continuous. The road approaches the gap from an angle before the last turn.'],
    ['elena','Trailhead',5,'Low trees obscure the foot of the wall. The road stops short of the walk. The game leaves the foreground open beside the trees.'],
    ['bibe21','Canyon mouth','parks/ELEN','The two rock faces converge above the water. The game opens the near bank and keeps the thin dark channel between the walls.'],
    ['bibe23','River corridor',6,'The real river photograph gives a regional reference for the strip of green along the water. Its exact bend is unconfirmed. The game view is at Terlingua Creek.'],
    ['bibe24','Ocotillo',0,'Look for the thin, branching canes and the red tips along the roadside. The game uses the flowers to break up the low scrub.']
  ]
};
const photoStudy={
  comparisons,stops,root,plates:get('data/photos.json').photos,folder:'bend',zone:13,
  cards:JSON.parse(read('web/gpu/parks/big_bend/cameras.json')),
  widthMetres:{BOQU:1020,CHIS:1180,ROSS:1470,ELEN:1100},
  backdrop(code,camera,start){
    const options=Object.values(bendPhotos).filter(p=>p.file).sort((a,b)=>a.pitch-b.pitch);
    const sheet=options.find(({bounds:[w,s,e,n]})=>[camera,start].every(([x,y])=>x>w+100&&x<e-100&&y>s+100&&y<n-100));
    return sheet?{bounds:sheet.bounds,src:'/bend/'+sheet.folder+'/'+sheet.file,credit:sheet.credit}:
      {bounds:bendLayers.aerial.bounds,src:'/bend/maps/aerial.webp',credit:bendCredit+' · Gray shows USGS relief.'};
  }
};

// Lower eye from the turnout. In each distance range keep the highest
// terrain angle along a ray, painting the more distant ridges first.
function skyline(){
  const {columns}=get('profiles/sotol.json').turn;
  const {low}=get('profiles/sightlines.json').ROSS.find(p=>p.name==='Sotol Vista');
  const x=az=>+(42+(az-248)*48).toFixed(2),y=angle=>+(24-angle*87).toFixed(2);
  const a=x(low.bearing);
  const band=(col,shade)=>`<path fill="${shade}" d="M42 208 L${columns.map(r=>x(r[0])+','+y(r[col])).join(' ')} L954 208 Z"/>`;
  return `<figure class="bend-horizon">
    <svg viewBox="0 0 996 248" role="img" aria-label="From Sotol Vista the foreground blocks the canyon floor at 255.86 degrees. A dip in the distant wall remains visible.">
      ${band(13,'#ddd')}${band(9,'#888')}${band(5,'#252525')}
      <path d="M${a} 41 V${y(low.target)}" fill="none" stroke="#111" stroke-dasharray="5 4" stroke-width="2"/>
      <path d="M${a} ${y(low.high)} V${y(low.target)}" stroke="white" stroke-width="2"/>
      <circle cx="${a}" cy="${y(low.target)}" r="4" fill="white"/>
      <g font-size="21" fill="currentColor">
        <text x="${a}" y="28" text-anchor="middle">Santa Elena · ${low.bearing}°</text>
        <text x="524" y="191" fill="white">Near ridge</text>
        <text x="703" y="112" fill="white">Canyon wall</text>
        ${[248,252,256,260,264,267].map(angle=>`<text x="${x(angle)}" y="236" text-anchor="middle">${angle}°</text>`).join('')}
      </g>
    </svg>
    <figcaption><span>Looking west from Sotol Vista, 1.15 m above the ground. The dot marks the canyon floor behind a ridge 7.55 km away. A break in the rim gives away the canyon’s position. Vertical angles are enlarged for clarity. ${file(root+'profiles/sotol.json','381 bearings')}</span></figcaption>
  </figure>`;
}

export function texasStudy(code){
  const id=stops.find(s=>s.explore===code).id;
  const inset=code==='ROSS'?h('The far rim',
    'From Sotol Vista, look past Kit Mountain to the notch in the cliff. The fourth race finishes near that opening, 23.51 km away.',
    gallery([['arrivals/ROSS-1','Sotol Vista · Long lens across the desert'],['arrivals/ELEN-4','Santa Elena · The same opening from the overlook']]),
    skyline()):'';
  return h('Photographs and game views',pairs(code,photoStudy))+inset+
    h('Race and alternatives',
      'The first line is the playable stage. The other two are local studies. The gray profile follows bare ground. The black line follows the centre of the track.'+
        (code==='BOQU'?' In the tunnel study, the black line estimates the road beneath the rock.':''),
      survey(code),
      media('/bend/maps/'+id+'.webp',stops.find(s=>s.id===id).name+' · Race, alternate routes and camera positions'),
      `<div class="world-links">${file(texasRefs(id)[0],'Route decisions')}${file(root+'maps/'+id+'.geojson','Map data')}${file(root+'profiles/sightlines.json','Camera measurements')}</div>`,
      '<div class="survey-credits">These maps describe the game. The kart roads, access and driving conditions are fictional.</div>');
}
