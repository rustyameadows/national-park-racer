// A film is a set of cuts. Each frame has a measured distance along one
// race. The original four Watch films have unequal cuts and no audio log.
import assert from 'node:assert/strict';
import {read,route} from './game.mjs';
import {icon,esc,video} from './blocks.mjs';

const log=id=>JSON.parse(read('game-guide/measurements/'+id+'.json'));
const {reels}=log('course-archive');
const {stations:recent}=log('course-films');
const mixes={
  'california-dreamin':'california','grand-staircase':'staircase',
  'canyon-country':'mesa','pacific-passage':'passage','high-sierra':'sierra'
};
const cache=new Map();
const framesPerSecond=60;
const sheet='four-races-in-motion';

// The odometer uses the surface of the race. A surveyed route uses the
// ground trace printed on the map. Convert old odometer readings with
// the same neighbouring samples as RaceRoute.surveyMetres.
function survey(code,values,source){
  const {samples,scale,metres,stage}=route(code);
  const odometer=source==='surface'||(source==='archive'&&!stage);
  let k=1;
  const distances=values.map((value,i)=>{
    let d=value;
    if(odometer){
      const station=value*scale;
      while(k<samples.length-1&&samples[k].station<station)k++;
      const a=samples[k-1],b=samples[k];
      d=a.metres+(b.metres-a.metres)*(station-a.station)/(b.station-a.station);
    }
    assert(Number.isFinite(d)&&d>=0&&d<=metres+.01,code+' filmed distance '+d+' at '+i);
    return +d.toFixed(2);
  });
  assert(distances.at(-1)-distances[0]>30 && distances.every((d,i)=>!i||d>=distances[i-1]),code+' film order');
  return distances;
}
function tripCuts(t){
  if(cache.has(t.id))return cache.get(t.id);
  const file=t.id==='blue-ridge-run'?'blue-ridge':t.id;
  const archive=reels[file]?.cuts;
  const mix=mixes[file];
  const raw=archive?null:mix?log(mix+'-sound').map(row=>row[0]):recent.Mojave;
  assert(archive||mix||file==='mojave-madness',file+' film log');
  if(!archive)assert.equal(raw.length,180*t.stops.length,file);
  let first=0;
  const cuts=t.stops.map(({race:code,course,compact},i)=>{
    const take=archive?.[i];
    if(archive)assert.equal(take.code,code,file+' race '+i);
    const values=take?take.metres:raw.slice(i*180,i*180+180);
    const source=take?'archive':mix==='california'||mix==='staircase'?'surface':'survey';
    const cut={code,first,park:compact,title:course.trail,metres:survey(code,values,source)};
    first+=values.length;
    return cut;
  });
  const record={file,cuts,sound:archive?'Silent':'Stereo'};
  cache.set(t.id,record);
  return record;
}

export function filmLink(t,code){
  const {first}=tripCuts(t).cuts.find(c=>c.code===code);
  return `<a class="course-film-link" href="/${t.key}/?frame=${first+1}#${sheet}" aria-label="Watch this race in ${esc(t.name)}">Watch this race ${icon('next')}</a>`;
}
function frameButtons(path,frames,anchor){
  return `<span role="group" class="film-frames" aria-label="Review the film frame by frame">
    <button type="button" data-step="-1" aria-label="Previous frame" disabled>${icon('prev')}</button>
    <span>Frame <span data-frame>1</span> / ${frames}</span>
    <button type="button" data-step="1" aria-label="Next frame">${icon('next')}</button>
    <a class="frame-link" href="/${path}/?frame=1#${anchor}" title="Copy frame link" aria-label="Copy link to this frame">${icon('copy')}</a>
  </span>`;
}
function player({file,cuts,sound},path,poster,title,anchor=sheet){
  const codes=cuts.map(c=>c.code);
  const data=cuts.flatMap(c=>c.metres);
  const position=`<a class="film-position coast-station" data-filmed="${codes.join(',')}" data-film-stations="${data.join(',')}" href="/world/courses/${codes[0].toLowerCase()}/?metres=${data[0]}#profile"><b>${Math.round(data[0]).toLocaleString('en-US')}</b> m · View on map ${icon('next')}</a>`;
  const controls=position+frameButtons(path,data.length,anchor);
  const choices=cuts.map(({first,park,title})=>{
    const at=first/framesPerSecond;
    const time='0:'+String(Math.floor(at)).padStart(2,'0')+(at%1?String(at%1).slice(1):'');
    return `<button type="button" data-cue="${at}"><span>${time}</span><span class="coast-subject">${park?'<small>'+esc(park)+'</small>':''}${esc(title)}</span></button>`;
  });
  return video(file,poster,title,sound,controls)+`<div class="cue-list coast-cues${anchor===sheet?'':' lap-cues'}">${choices.join('')}</div>`;
}
export function tripFilm(t,poster,title){
  return player(tripCuts(t),t.key,poster,title);
}
export function soloFilm({code,trail},{clips,poster}){
  const file=code.toLowerCase(),anchor='on-the-course';
  const data=recent[code];
  assert.equal(data.length,180*clips.length);
  const cuts=clips.map((title,i)=>({title,code,first:i*180,metres:survey(code,data.slice(i*180,i*180+180),'survey')}));
  const film=player({file,cuts,sound:'Stereo'},'world/courses/'+file,'courses/stages-'+file+'-'+poster,trail+' · 4K60',anchor);
  return `<section class="lap-film" aria-labelledby="${anchor}"><h2 id="${anchor}" class="visually-hidden">On the course</h2>${film}</section>`;
}
