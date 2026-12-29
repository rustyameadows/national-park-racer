// Nearby roads can share a travel itinerary and still have independent grids.
// Match each route to the actual timed samples before showing the overlays.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {read,trips,route,regions} from './game.mjs';
import {section as h,esc,icon,gallery,video,media,parkLine} from './blocks.mjs';
import {related} from './atlas.mjs';
import {locationFor} from './locations.mjs';
import {pairs} from './comparisons.mjs';
import {file} from './field.mjs';
import {localSheets,localSurvey,regionalIntro} from './local-sheets.mjs';

const sha=data=>createHash('sha256').update(data).digest('hex');
export function localTrip({id,prefix,classic,zone,flag,origin,sheets,layers,windows,credit,studies,comparisons,widthMetres,cuts,
                            local,story,poster,archive=[],insets={}}){
  const root='geography/fieldwork/'+id+'/';
  const park='web/gpu/parks/'+id.replaceAll('-','_')+'/';
  const get=k=>JSON.parse(read(root+k));
  const stops=trips.find(t=>t.id===id).stops;
  const lines=get('profiles/options.json');
  const measured=JSON.parse(read('bible/measurements/'+flag+'-lines.json'));
  assert.equal(sha(read(root+'profiles/options.json')),measured.options_sha256);
  assert.deepEqual(Object.keys(measured.courses),stops.filter(s=>s.race!==classic).map(s=>s.race));
  for(const {race:code} of stops){
    const plan=lines[code][0],{samples,metres}=route(code);
    const [e,n,h]=origin(code);
    if(code===classic){
      // Earlier loops use the original chart frame, which can differ from
      // the surrounding survey. Check every vertex before drawing the line.
      const chart='geography/tour/charts/'+code+'-line.csv';
      const rows=read(chart).trim().split('\n').slice(1);
      assert.equal(samples.length,rows.length+1,code+' closed circuit');
      for(const [i,row] of rows.entries()){
        const [,east,north,height]=row.split(',').map(Number);
        const {x,y,z}=samples[i];
        assert(Math.hypot(e+x-east,n-z-north,h+y-height)<.001,code+' chart at '+i);
      }
      const [start]=plan.profile;
      assert(Math.hypot(samples[0].x+e-start[1],n-samples[0].z-start[2],samples[0].y+h-start[4])<.1);
      assert(plan.ring&&Math.abs(plan.length-metres)<2);
      measured.courses[code]={heights_m:plan.profile.map(p=>p[4])};
      continue;
    }
    const s=measured.courses[code];
    assert.equal(s.trace_sha256,sha(readFileSync(new URL('../.work/routes/'+code+'.dat',import.meta.url))),code+' centreline');
    assert.equal(s.heights_m.length,plan.profile.length);
    assert(Math.abs(metres-plan.length)<.35,code+' survey distance');
    assert(Math.abs(s.fitted_m-metres)<metres*14e-6+.006,code+' timer');
    assert(s.cross_track_m<=.05&&s.max_offset_m<=.07,code+' position');
  }
  const brief=stop=>'docs/road-trips/research/'+(stop??'trip/'+id)+'/brief.md';
  const refs=stop=>[
    'geography/tour/charts/'+classic+'-line.csv',
    brief(stop),
    root+'README.md',root+'study.json',root+'data/photos.json',root+'data/vectors.json',root+'imagery/register.json',
    root+'maps/layers.json',root+'profiles/options.json',root+'profiles/reveal.json',root+'profiles/sightlines.json',
    park+'README.md',park+'journeys.py',park+'cameras.json','bible/tools/guide_maps.py','bible/tools/local_layers.py',
    'bible/measurements/'+flag+'-lines.json','bible/measurements/'+prefix+'-frames.json',
    'bible/measurements/'+prefix+'-plans.json','bible/measurements/'+id+'-gpu.json',
    ...(stop?[root+'maps/'+stop+'.geojson','apple/Parkbound/RaceVerification.swift']:
      ['bible/tools/RidgeFilm.swift','bible/tools/RaceSound.swift','bible/measurements/'+prefix+'-sound.json',
       'apple/Platform/DriveAudio.swift','apple/Platform/RoadTrips.swift']),...archive];
  function image(name){
    const o=layers[name]??windows[name];
    assert(o?.file.endsWith('.webp'),name);
    const source=name.endsWith('-relief')?'USGS 3DEP · 16 m grid with 32 m outer coverage':credit+' · '+o.pitch+' m grid';
    return {bounds:o.bounds,src:'/'+prefix+'/'+(layers[name]?'maps':'imagery')+'/'+o.file,credit:source};
  }
  const relief=code=>image(sheets[code][0].slice(0,3)+'-relief');
  const map=(t,native)=>localSheets(t,native,{root,prefix,origin:s=>origin(s.race),reliefFor:s=>relief(s.race),
    credit:hill=>hill?'USGS 3DEP · Shaded elevation':credit});
  const plates=Object.fromEntries(Object.entries(get('data/photos.json').photos).map(([key,p])=>[key,{
    ...p,stop:stops.find(s=>s.explore===p.code)?.id,date:p.cameraDate,license:p.terms,rights:p.licence
  }]));
  const cameras=JSON.parse(read(park+'cameras.json'));
  const photoStudy={
    comparisons,stops,root,plates,folder:prefix,zone,widthMetres,
    cards:Object.fromEntries(Object.entries(cameras).map(([code,rows])=>[code,rows.slice(0,regions[code].atlas.stops.length+1)])),
    resolveFrame(code,frame){
      const m=frame.match(/angles-([a-z]{4})-(\d+)-view$/);
      assert(m&&m[1]===code.toLowerCase());
      return cameras[code][+m[2]];
    },
    backdrop(code,camera,start){
      const found=Object.entries({...windows,...layers})
        .filter(([id,o])=>id.startsWith(sheets[code][0].slice(0,4))&&o.file.endsWith('.webp')&&!id.endsWith('-relief'))
        .sort(([,a],[,b])=>a.pitch-b.pitch)
        .find(([, {bounds:[w,s,e,n]}])=>[camera,start].every(([x,y])=>x>w+54&&x<e-54&&y>s+54&&y<n-54));
      return found?image(found[0]):relief(code);
    }
  };
  function trip(t){
    const data=JSON.parse(read('bible/measurements/'+prefix+'-sound.json'));
    const meters=data.map(([m])=>Math.round(m));
    assert(meters.length===720);
    for(let i=0;i<4;i++)assert(meters[180*i+179]-meters[180*i]>40,t.stops[i].name+' in motion');
    const station=`<span class="coast-station" data-film-stations="${meters.join(',')}"><b>${meters[0]}</b> m from the start</span>`;
    const review=prefix==='sierra'?`<span role="group" class="film-frames" aria-label="Review the film frame by frame">
      <button type="button" data-step="-1" aria-label="Previous frame" disabled>${icon('prev')}</button>
      <span>Frame <span data-frame>1</span> / ${meters.length}</span>
      <button type="button" data-step="1" aria-label="Next frame">${icon('next')}</button>
      <a class="frame-link" href="/world/trips/high-sierra/?frame=1#four-races-in-motion" title="Copy frame link" aria-label="Copy link to this frame">${icon('copy')}</a>
    </span>`:'';
    return h('Four races in motion',
      video(id,prefix+'/'+poster,t.name+' · 12 seconds at 4K60','Stereo',station+review),
      `<div class="cue-list coast-cues">${t.stops.map((s,i)=>`<button type="button" data-cue="${i*3}"><span>0:0${i*3}</span><span class="coast-subject"><small>${esc(s.compact)}</small>${esc(s.course.trail)}</span></button>`).join('')}</div>`,
      'Choose a race to jump to that part of the recording. The distance starts again at each park.')+
      story(t)+`<div class="world-links">${related('graphics/quality#'+id+'-at-4k','4K measurements')}${related('sound/environment#'+id,'Local sound')}${file(brief(),'Route decisions')}${file(root+'README.md','Field archive')}</div>`;
  }
  function study(code){
    const {id:stop,name}=stops.find(s=>s.race===code);
    const survey=localSurvey(code,code,{root,studies,lines,measured,
      image:key=>({...image(key),details:(insets[key]??sheets[code].slice(1)).map(image)}),
      reliefFor:()=>relief(code)});
    const shots=(cuts[code]??[]).flatMap(([key,label])=>{
      const frame=prefix+'/stages-'+code.toLowerCase()+'-'+key.toLowerCase();
      return [[frame,'Watch · '+label],[frame+'-drive','Drive · '+label]];
    });
    return (code===classic?'':h('Photographs and game views',pairs(code,photoStudy)))+
      local(code,plates,root)+
      (code===classic?h('The original survey',
        'The original circuit uses a smaller map centred on the walking loop. Compare the game terrain with the wider aerial to place the trail in the valley.',
        gallery([['flight/'+code.toLowerCase()+'-air',name+' · Above the loop'],
          ['/references/'+code.toLowerCase()+'.webp',name+' · USDA NAIP aerial via USGS The National Map']])):'')+
      (shots.length?h('Watch and drive','Compare the Watch camera and the view from behind the kart at the same spot.',gallery(shots)):'')+
      h('Race and alternatives',
        'The first tab follows the race. The solid line shows the track over the grey ground profile. The other tabs show two routes studied here. Select a point to move along the map and profile.',
        survey,media('/'+prefix+'/maps/'+stop+'.webp',name+' · Race line and local detail'),
        `<div class="world-links">${file(brief(stop),'Route decisions')}${file(root+'maps/'+stop+'.geojson','Map data')}${file(root+'profiles/sightlines.json','Camera stations')}</div>`);
  }
  return {intro:regionalIntro,trip,map,study,refs};
}

// Older walking loops predate the regional camera registry. Pair their
// actual footage with credited field references without inventing a pose.
export function trailPairs(prefix,code,plates,items){
  return items.map(([key,title,frame,caption])=>{
    const p=plates[key];
    assert.equal(p.code,code);
    return h(title,gallery([['/'+prefix+'/plates/'+key+'.webp',p.title+' · '+p.credit],[frame,caption]]),
      `<div class="survey-credits">${parkLine(locationFor(code))}<a href="${esc(p.page)}" target="_blank" rel="noreferrer">${esc(p.title)}</a> · ${esc(p.credit)} · <a href="${esc(p.license)}" target="_blank" rel="noreferrer">${esc(p.rights)}</a> · Resized and converted to WebP.</div>`);
  }).join('');
}
