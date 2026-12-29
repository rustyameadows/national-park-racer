// Run after a complete BlueRidge4K.sh, GrandCanyon4K.sh California4K.sh or GrandStaircase4K.sh or CanyonCountry4K.sh --live pass.
// Keep local capture paths out of the record. The window reports presentation
// intervals and GPU work separately, even when two cameras share a drawable.
import assert from 'node:assert/strict';
import {existsSync,readFileSync,writeFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {ridge,trips,canyon,california,staircase,mesa} from '../src/game.mjs';

const [dir,revision,series]=process.argv.slice(2);
const country=series==='--canyon-country';
const ca=series==='--california',stairs=series==='--grand-staircase';
assert(series===undefined||series==='--grand-canyon'||ca||stairs||country);
const az=series==='--grand-canyon';
const region=country?mesa:stairs?staircase:ca?california:az?canyon:ridge;
assert(dir && /^[a-f0-9]{40}$/.test(revision),'Use node game-guide/tools/measure-ridge.mjs REVIEW_DIR GAME_COMMIT [--grand-canyon|--california|--grand-staircase|--canyon-country]');
const read=name=>readFileSync(resolve(dir,name+'.log'),'utf8');
const device=read(existsSync(resolve(dir,'profile.log'))?'profile':'race').match(/^Metal • (.+) • 3840 × 2160 • 4 Watch races$/m)?.[1];
assert(device,'Missing native 4K Metal run');
const stops=trips.find(t=>t.id===(country?'canyon-country':stairs?'grand-staircase':ca?'california-dreamin':az?'grand-canyon-country':'blue-ridge-run')).stops;

// Preserve the two clocks as elapsed microseconds. The system clock and
// absolute simulation timestamps never leave the local review folder.
function intervals(log,name,frames) {
  const rows=log.split('\n');
  const start=rows.findIndex(r=>r.startsWith(name+' • textures '))+1;
  const end=rows.findIndex(r=>r.startsWith(name+' • 3840 × 2160'));
  assert(start>0 && rows[start]==='requested,acquired,presented,simulation,terrain',name+' requires --frame-times');
  const samples=rows.slice(start+1,end).filter(r=>/^\d+\.\d+,/.test(r)).map(line=>{
    const parts=line.split(',').map(Number);
    assert(parts.length===5 && parts.every(Number.isFinite),name+' invalid timing row');
    return [Math.round(parts[2]*1e6),Math.round(parts[3]*1e6)];
  });
  assert.equal(samples.length,frames,name+' missing timings');
  const delta=k=>samples.slice(1).map((row,i)=>row[k]-samples[i][k]);
  return {displayUs:delta(0),simulationUs:delta(1)};
}

function measurement(log,name){
  const lines=log.split('\n').filter(line=>line.startsWith(name+' • ')).map(line=>line.slice(name.length+3));
  function capture(part,pattern){
    const matches=lines.filter(s=>s.startsWith(part));
    assert.equal(matches.length,1,name+' '+part);
    const values=matches[0].match(pattern);
    assert(values,name+' '+matches[0]);
    const numbers=values.slice(1).map(Number);
    assert(numbers.every(Number.isFinite),name);
    return numbers;
  }
  const [commands,skipped,gpuMedian,gpuP95]=capture('textures',
    /^textures 3840x2160 • (\d+) commands, (\d+) skipped • GPU median ([\d.]+) ms, p95 ([\d.]+) ms$/);
  const [frames,fps,p50,p95,p99,max,motionP95]=capture('3840 × 2160',
    /^3840 × 2160 • (\d+) presents • ([\d.]+) fps • p50 ([\d.]+), p95 ([\d.]+), p99 ([\d.]+), max ([\d.]+) ms • \d+ over 25 ms • motion error p95 ([\d.]+) ms$/);
  assert(Math.abs(commands-frames)<=5 && gpuMedian>0 && gpuMedian<=gpuP95,name+' GPU trace');
  // Live tests request 16 seconds after warm-up. The main-actor timer can
  // wake a few presents late. Match the game's 15.5s minimum and allow for
  // rounding of the reported frame rate to one decimal place.
  assert(fps>0 && (frames-1)/(fps-0.05)>15.5 && (frames-1)/(fps+0.05)<18,name+' incomplete interval');
  assert(p50>0 && p50<=p95 && p95<=p99 && p99<=max,name+' interval distribution');
  return {frames,fps,p50,p95,p99,max,motionP95,skipped,gpuMedian,gpuP95,...(ca||az||stairs||country?intervals(log,name,frames):{})};
}
const solo=read('race-pacing'),split=read('split-pacing');
const races=stops.map(({race:code})=>({
  code,solo:measurement(solo,code),split:measurement(split,code+' × 2')
}));
const guides=stops.flatMap(({explore:code})=>{
  const log=read(code+'-pacing'),{atlas}=region[code];
  return atlas.guides.map(({stop})=>{
    const name=atlas.stops[stop].name;
    const distance=log.split('\n').find(s=>s.startsWith('PASS • '+name+' • '));
    const metres=Number(distance?.match(/ • (\d+) m • (?:regional|Blue Ridge) terrain$/)?.[1]);
    assert(metres>=48,code+' '+name+' missing completed drive');
    return {code,stop,name,metres,...measurement(log,name)};
  });
});
const record={revision,device,width:3840,height:2160,seconds:16,races,guides};
const dest=new URL('../measurements/'+(country?'canyon-country':stairs?'grand-staircase':ca?'california-dreamin':az?'grand-canyon-country':'blue-ridge')+'-4k.json',import.meta.url);
// Keep a run's samples together instead of writing one line per frame.
const json=JSON.stringify(record,null,2).replace(/("(?:displayUs|simulationUs)": )\[[\d,\s-]+\]/g,
  (row,key)=>key+row.slice(key.length).replace(/\s+/g,''));
writeFileSync(dest,json+'\n');
console.log(device+' • '+races.length+' solo and split races • '+guides.length+' guided drives');
