import assert from 'node:assert/strict';
import {read,courses,trips} from './game.mjs';
import {esc,icon,num,slug,parkLine,viewLink} from './blocks.mjs';
import {placeFor,stopContext,sheets} from './locations.mjs';

const survey=read('apple/Platform/RoadSurvey.swift');
const regionSource=read('apple/Platform/RoadTrips.swift');
const catalog=JSON.parse(read('docs/road-trips/catalog.json'));
export const mapRefs=['docs/road-trips/catalog.json','apple/Platform/RoadTrips.swift','apple/Platform/RoadMapArt.swift','apple/Platform/RoadSurvey.swift','bible/src/locations.mjs'];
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
    return {...stop,...pin,...stopContext(stop),course,key,label,n:j+1,trip:trip.id};
  });
  const races=stops.filter(s=>s.race).length,visits=stops.filter(s=>s.explore).length;
  const coverage=[races?races+(races===1?' race':' races'):'',visits?visits+(visits===1?' Explore start':' Explore starts'):''].filter(Boolean).join(' · ')||'Itinerary preview';
  const parks=[...new Set(stops.map(s=>s.park))];
  const location=[...new Set(stops.map(s=>s.state))].join(' · ');
  return {...trip,n:i+1,region:home.detail,location,parks,note,key:'world/trips/'+trip.id,stops,coverage};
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
  return {...p,...placeFor(p.explore??p.race??id),id,n:i+1,key:'world/areas#'+id};
});
export const available=areas.filter(a=>a.explore);
export const categories=[
  ['trips','Road trips',routes],
  ['courses','Race courses',courses.map(c=>({...c,...placeFor(c.code),key:courseKey(c.code)}))],
  ['areas','Explore areas',areas]
];
const usLicense=regionSource.match(/Copyright 2013-2019 Michael Bostock[\s\S]*?THIS SOFTWARE\./)[0].replace(/\s+/g,' ');
const reliefNotice=regionSource.match(/United States 3DEP \(formerly NED\).*?elevation data\./)[0];
export const mapCredits=trip=>`<details class="map-credit"><summary>Map credits</summary>
  ${trip?`<p><a href="/atlas/${trip.id}.webp" target="_blank" rel="noreferrer">${esc(trip.name)} · Original game map ${icon('out')}</a></p>`:''}
  <p>Regional relief from Mapzen Terrain Tiles. ${esc(reliefNotice)}</p>
  <p>State boundaries from the U.S. Census Bureau, 2017, via us-atlas 3.0.1. ${esc(usLicense)}</p>
</details>`;
export const credits=mapCredits();
export const href=key=>'/'+key.replace('#','/#')+(key.includes('#')?'':'/');
const shape=`<path d="M-14-13 Q0-20 14-13 L14 1 Q13 11 0 15 Q-13 11-14 1Z"/>`;
function parkCaption({captionBox:[x,y,w],mapName,mapLocation,compact}){
  return `<g class="map-caption" transform="translate(${x} ${y})" text-anchor="middle">
    <rect width="${w}" height="48" rx="8"/>
    <text x="${w/2}" y="18">${esc(mapLocation)}</text>
    <text x="${w/2}" y="19.5" class="compact-name">${esc(compact)}</text>
    <text x="${w/2}" y="38">${esc(mapName)}</text>
  </g>`;
}
function map(key,name,links,selected,thumbnail=false){
  const {pins}=sheets[key];
  assert.equal(pins.length,links.length,key);
  const captioned=!!sheets[key].note;
  const targets=pins.map(({center:[x,y],name},i)=>{
    const s=links[i],caption=captioned?parkCaption(s):'';
    if(thumbnail)return caption;
    const title=[num(i+1),s.location,s.mapName??name].join(' · ');
    // Preserve the collision-adjusted center of each native shield. Both
    // the shield and its optional label open the same page.
    return `<a href="${href(links[i].key)}" data-pin="${i}" aria-label="${esc(title)}"${selected===i?' class="chosen"':''}>
      <title>${esc(title)}</title>${caption}
      <g transform="translate(${x} ${y})"><circle r="21"/><g class="lit">${shape}<text y="4" text-anchor="middle">${i+1}</text></g></g>
    </a>`;
  }).join('');
  return `<div class="plate"${thumbnail?' aria-hidden="true"':''}><img src="/atlas/${key}${captioned?'-base':''}.webp" width="4524" height="2916" alt="${esc(name)}" loading="lazy" decoding="async">
    <svg viewBox="0 0 754 486" role="group" aria-label="${esc(name)} · Open a pin">${targets}</svg></div>`;
}
export const pinList=(t,selected,extra=()=>'')=>`<ol class="pin-list">${t.stops.map((s,i)=>`<li><a href="${href(s.key)}" data-pin="${i}"${i===selected?' class="here"':''}>
  <span>${num(s.n)}</span>${parkLine(s.location,s.name)}<strong>${esc(s.name)}</strong><small>${esc(s.label+extra(s))}</small>${icon('next')}</a></li>`).join('')}</ol>`;
// Each regional sheet keeps one linkable place in the itinerary. The game
// sheet is the default, including on trips with no georeferenced option.
export function tripSheets(t,prefix,choices,draw){
  return `<figure class="island-maps" id="stops" data-map-view="game">
    <div class="map-choices"><div class="atlas-tabs switch" role="group" aria-label="${esc(t.name)} map">
      ${choices.map(([key,label],i)=>`<button type="button" data-map="${key}" aria-controls="${prefix}-${key}" aria-pressed="${!i}">${esc(label)}</button>`).join('')}
    </div>${viewLink(t.name+' map')}</div>
    ${choices.map(([key,label],i)=>`<div class="map-panel" id="${prefix}-${key}"${i?' hidden':''}>${draw(key,label)}</div>`).join('')}
  </figure>`;
}
export function tripMap(t,selected){
  return `<div class="map-pair local-map park-stops"${['island-time','grand-canyon-country','far-west-texas','california-dreamin','grand-staircase','canyon-country','pacific-passage','high-sierra'].includes(t.id)?'':' id="stops"'}>${map(t.id,t.name+' · '+t.region,t.stops,selected)}
    ${pinList(t,selected)}</div>`;
}
export function national(focus){
  const shown=focus?categories.filter(c=>c[0]===focus):categories;
  return `<div class="national">
    ${focus?'':`<div class="atlas-tabs switch" role="group" aria-label="Show on the map">${shown.map(([key,name],i)=>`<button type="button" data-map="${key}" aria-controls="map-${key}" aria-pressed="${i===0}">${name}</button>`).join('')}</div>`}
    ${shown.map(([key,name,list],index)=>`<div class="map-panel" id="map-${key}" ${index?'hidden':''}>
      <div class="map-pair national-${key}">${map(key,'United States · '+name,list)}
      <ol class="pin-list">${list.map((item,i)=>`<li><a href="${href(item.key)}" data-pin="${i}"><span>${num(i+1)}</span><strong><small class="park-line">${esc(item.location)}</small>${esc(item.name)}</strong>${icon('next')}</a></li>`).join('')}</ol>
      </div>
      ${focus?'':`<div class="map-details"><span>${key==='trips'?'Choose a pin or a trip name to open its four stops.':key==='courses'?'Each pin opens a playable race.':'Select a pin for its Explore area. Big Bend opens at Chisos Basin.'}</span></div>`}
    </div>`).join('')}
  </div>`;
}
export const related=(key,title)=>`<a class="forward" href="${href(key)}">${esc(title)} ${icon('next')}</a>`;
export const tripLinks=t=>`<ol class="stop-order">${t.stops.map(s=>`<li><a href="${href(s.key)}"><span>${num(s.n)}</span><div>${parkLine(s.location,s.name)}${esc(s.name)}</div></a></li>`).join('')}</ol>`;
export function tripCard(t){
  return `<div class="trip-entry" id="${slug(t.name)}" data-search="${esc(t.name)}">
    <a href="/${t.key}/" class="trip-entry-name">${map(t.id,t.name,t.stops,undefined,true)}
    <span>${num(t.n)} &nbsp; ${esc(t.region)} · ${esc(t.coverage)}</span><strong>${esc(t.name)}${icon('next')}</strong></a>${tripLinks(t)}</div>`;
}
