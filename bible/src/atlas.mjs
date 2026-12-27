import assert from 'node:assert/strict';
import {read,courses,trips} from './game.mjs';
import {esc,icon,num,link,slug} from './blocks.mjs';

const sheets=JSON.parse(read('bible/measurements/atlas.json'));
const survey=read('apple/Platform/RoadSurvey.swift');
const regionSource=read('apple/Platform/RoadTrips.swift');
const catalog=JSON.parse(read('docs/road-trips/catalog.json'));
export const mapRefs=['docs/road-trips/catalog.json','apple/Platform/RoadTrips.swift','apple/Platform/RoadMapArt.swift','apple/Platform/RoadSurvey.swift'];
export const tripRefs=[...mapRefs,'docs/Parkbound-Road-Trips-and-Destinations.md'];
// RoadStudy order is also the order of its terrain and destination codes.
// The Smokies have separate course and area keys in the trip catalogue.
const studyIDs=[...survey.split('var index:')[0].matchAll(/\w+ = "([a-z-]+)"/g)].map(m=>m[1]);
const codes=JSON.parse(survey.match(/var code:String \{ (\[[^\]]+\])\[index\]/)[1]);
assert.equal(studyIDs.length,codes.length);
const studies=new Map(studyIDs.map((id,i)=>[id,codes[i]]));
export const courseKey=code=>'world/courses/'+code.toLowerCase();
export const routes=trips.map((trip,i)=>{
  const {pins,note}=sheets[trip.id];
  const home=sheets.trips.pins[i];
  assert.equal(home.name,trip.name);
  assert(regionSource.includes(note)&&regionSource.includes(home.detail),trip.id);
  assert.equal(pins.length,trip.stops.length);
  const stops=trip.stops.map((stop,j)=>{
    const pin=pins[j],code=studies.get(stop.id);
    assert.equal(pin.name,stop.name);
    assert.equal(pin.race,stop.race??code);
    assert.equal(pin.explore,stop.explore??code);
    const course=pin.race && courses.find(c=>c.code===pin.race);
    assert(!pin.race || course,stop.id);
    const key=course?courseKey(pin.race):'world/stops/'+stop.id;
    const kind=course?(course.stage?'Stage':'Circuit'):'';
    const label=[kind,pin.explore?'Explore':''].filter(Boolean).join(' + ') || 'Map preview';
    return {...stop,...pin,course,key,label,n:j+1,trip:trip.id};
  });
  const races=stops.filter(s=>s.race).length,visits=stops.filter(s=>s.explore).length;
  const coverage=[races?races+(races===1?' race':' races'):'',visits?visits+(visits===1?' Explore start':' Explore starts'):''].filter(Boolean).join(' · ')||'Itinerary preview';
  return {...trip,n:i+1,region:home.detail,note,key:'world/trips/'+trip.id,stops,coverage};
});
export const stops=routes.flatMap(t=>t.stops);
export const otherRaces=courses.filter(c=>!stops.some(s=>s.race===c.code));
assert.equal(new Set(stops.map(s=>s.key)).size,stops.length);
assert.deepEqual(sheets.courses.pins.map(p=>p.race),courses.map(c=>c.code));
assert.equal(sheets.trips.pins.length,routes.length);
export const areas=sheets.areas.pins.map((p,i)=>{
  const row=catalog.areas[i];
  if(row){
    assert.equal(row.name,p.name);
    assert.equal(row.explore,p.explore);
  }else assert.equal(studies.get(stops.find(s=>s.race===p.race)?.id),p.explore);
  const id=row?.id || stops.find(s=>s.race===p.race).id;
  return {...p,id,n:i+1,key:'world/areas#'+id};
});
export const available=areas.filter(a=>a.explore);
export const categories=[
  ['trips','Road trips',routes],
  ['courses','Race courses',courses.map(c=>({...c,key:courseKey(c.code)}))],
  ['areas','Explore areas',areas]
];
const usLicense=regionSource.match(/Copyright 2013-2019 Michael Bostock[\s\S]*?THIS SOFTWARE\./)[0].replace(/\s+/g,' ');
const reliefNotice=regionSource.match(/United States 3DEP \(formerly NED\).*?elevation data\./)[0];
export const credits=`<details class="map-credit"><summary>Map credits</summary>
  <p>Regional relief from Mapzen Terrain Tiles. ${esc(reliefNotice)}</p>
  <p>State boundaries from the U.S. Census Bureau, 2017, via us-atlas 3.0.1. ${esc(usLicense)}</p>
</details>`;
const href=key=>'/'+key.replace('#','/#')+(key.includes('#')?'':'/');
const shape=`<path d="M-14-13 Q0-20 14-13 L14 1 Q13 11 0 15 Q-13 11-14 1Z"/>`;
function map(key,name,links,selected){
  const {pins}=sheets[key];
  assert.equal(pins.length,links.length,key);
  const targets=pins.map(({center:[x,y],box:[lx,ly,w,h],name},i)=>{
    const title=num(i+1)+' · '+name;
    // Preserve the collision-adjusted center of each native shield. Both
    // the shield and its optional label open the same page.
    return `<a href="${href(links[i].key)}" data-pin="${i}" aria-label="${esc(title)}"${selected===i?' class="chosen"':''}>
      <title>${esc(title)}</title>${w?`<rect x="${lx}" y="${ly}" width="${w}" height="${h}" rx="6"/>`:''}
      <g transform="translate(${x} ${y})"><circle r="21"/><g class="lit">${shape}<text y="4" text-anchor="middle">${i+1}</text></g></g>
    </a>`;
  }).join('');
  return `<div class="plate"><img src="/atlas/${key}.webp" width="4524" height="2916" alt="${esc(name)}" loading="lazy" decoding="async">
    <svg viewBox="0 0 754 486" role="group" aria-label="${esc(name)} · Open a pin">${targets}</svg></div>`;
}
export function tripMap(t,selected){
  return `<div class="map-pair local-map">${map(t.id,t.name+' · '+t.region,t.stops,selected)}
    <ol class="pin-list">${t.stops.map((s,i)=>`<li><a href="${href(s.key)}" data-pin="${i}"${i===selected?' class="here"':''}>
      <span>${num(s.n)}</span><strong>${esc(s.name)}</strong><small>${esc(s.label)}</small>${icon('next')}</a></li>`).join('')}</ol></div>`;
}
export function national(focus){
  const shown=focus?categories.filter(c=>c[0]===focus):categories;
  return `<div class="national">
    ${focus?'':`<div class="atlas-tabs switch" role="group" aria-label="Show on the map">${shown.map(([key,name],i)=>`<button type="button" data-map="${key}" aria-controls="map-${key}" aria-pressed="${i===0}">${name}</button>`).join('')}</div>`}
    ${shown.map(([key,name,list],index)=>`<div class="map-panel" id="map-${key}" ${index?'hidden':''}>
      <div class="map-pair national-${key}">${map(key,'United States · '+name,list)}
      <ol class="pin-list">${list.map((item,i)=>`<li><a href="${href(item.key)}" data-pin="${i}"><span>${num(i+1)}</span><strong>${esc(item.name)}</strong>${icon('next')}</a></li>`).join('')}</ol>
      </div>
      ${focus?'':`<div class="map-details"><span>${key==='trips'?'Choose a pin or a trip name to open its four stops.':key==='courses'?'Each pin opens a playable race.':'Purple pins mark proposals and the Big Bend idea.'}</span></div>`}
    </div>`).join('')}
  </div>`;
}
export const related=(key,title)=>`<a class="forward" href="${href(key)}">${esc(title)} ${icon('next')}</a>`;
export const tripLinks=t=>`<div class="stop-order">${t.stops.map(s=>link(s.key,s.name)).join(' <span aria-hidden="true">→</span> ')}</div>`;
export function tripCard(t){
  return `<div class="trip-entry" id="${slug(t.name)}" data-search="${esc(t.name)}">
    <a href="/${t.key}/" class="trip-entry-name"><img loading="lazy" alt="" width="4524" height="2916" src="/atlas/${t.id}.webp">
    <span>${num(t.n)} &nbsp; ${esc(t.region)} · ${esc(t.coverage)}</span><strong>${esc(t.name)}${icon('next')}</strong></a>${tripLinks(t)}</div>`;
}
