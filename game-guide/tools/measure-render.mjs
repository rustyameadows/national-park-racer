// Run after the 4K pass. These are GPU completion times from the app.
// They exclude presentation. Keep the separate live trace, even if a new
// render pass finishes while the physical display is asleep.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {trips,islands,texas,canyon,california,staircase,passage,sierra,mesa,here,route} from '../src/game.mjs';
import {angles,cameraHash} from '../src/island-angles.mjs';

const [dir,revision,mode]=process.argv.slice(2);
const island=mode==='--island-time';
const bend=mode==='--big-bend';
const arizona=mode==='--grand-canyon';
const coast=mode==='--california';
const stairs=mode==='--grand-staircase';
const high=mode==='--high-sierra';
const passageTrip=mode==='--pacific-passage';
const country=mode==='--canyon-country';
const cameraFile=high?'high_sierra':passageTrip?'pacific_passage':country?'canyon_country':stairs?'staircase':coast?'california':arizona?'grand_canyon':bend?'big_bend':null;
assert(island||bend||arizona||coast||stairs||high||passageTrip||country||mode===undefined);
const prefix=high?'sierra':passageTrip?'passage':country?'mesa':stairs?'staircase':coast?'california':arizona?'canyon':bend?'bend':'island';
const packs=high?sierra:passageTrip?passage:country?mesa:stairs?staircase:coast?california:arizona?canyon:bend?texas:islands;
const raceOnly=process.argv.includes('--frames-only');
assert(!raceOnly||island||bend||arizona||coast||stairs||high||passageTrip||country);
const id=high?'high-sierra':passageTrip?'pacific-passage':country?'canyon-country':stairs?'grand-staircase':coast?'california-dreamin':arizona?'grand-canyon-country':bend?'far-west-texas':island?'island-time':'blue-ridge-run';
assert(dir && /^[a-f0-9]{40}$/.test(revision),'Use node game-guide/tools/measure-render.mjs REVIEW_DIR GAME_COMMIT [--island-time|--big-bend|--grand-canyon|--california|--grand-staircase|--high-sierra|--pacific-passage|--canyon-country] [--frames-only]');
const read=name=>readFileSync(resolve(dir,name),'utf8');
const profile=read('profile.log'),split=read('split.log');
const device=profile.match(/^Metal • (.+) • 3840 × 2160 • 4 Watch races$/m)?.[1];
assert(device && split.includes('PASS • 4 split races with independent cameras'));
const raw=JSON.parse(read('Profile/race-smoke.json'));
const stops=trips.find(t=>t.id===id).stops;
const order=stops.map(s=>s.race);
assert.deepEqual(raw.map(r=>r.code),order);
const races=raw.map(({code,gpuMilliseconds:frames,driver})=>{
  assert.equal(frames.length,120);
  assert(frames.every(t=>Number.isFinite(t)&&t>0));
  assert(driver && profile.includes(code+' • '+driver+' • load'));
  const ordered=frames.slice().sort((a,b)=>a-b);
  const percentile=p=>Number(ordered[Math.ceil(p*frames.length/100)-1].toFixed(2));
  const solo={frames:frames.length,p50:percentile(50),p90:percentile(90),p95:percentile(95),p99:percentile(99)};
  assert(profile.includes(code+' • 120 sequential offscreen frames • GPU p50 '+solo.p50.toFixed(2)+', p95 '+solo.p95.toFixed(2)+', p99 '+solo.p99.toFixed(2)+' ms'));
  const both=split.split('\n').filter(l=>l.startsWith(code+' • both cameras, GPU '));
  assert.equal(both.length,1);
  const match=both[0].match(/GPU ([\d.]+) ms median, ([\d.]+) ms p90, (\d+) samples$/);
  assert(match,code);
  const [p50,p90,n]=match.slice(1).map(Number);
  assert(n>=45 && p50>0 && p90>=p50,code);
  return {code,solo,split:{frames:n,p50,p90}};
});
const record={revision,device,width:3840,height:2160,races};
if(high&&!raceOnly){
  // Keep the first pass, including every outlier. The six repeats launch
  // fresh processes and advance the same Watch race by the same ticks.
  const runs=[raw];
  for(let n=1;n<=6;n++){
    const log=read('Repeats/'+n+'.log');
    assert(log.startsWith('Metal • '+device+' • 3840 × 2160 • 4 Watch races'));
    assert(log.includes('PASS • 4 Watch races • 8 verified captures'));
    const run=JSON.parse(read('Repeats/'+n+'/race-smoke.json'));
    assert.deepEqual(run.map(r=>r.code),order);
    runs.push(run);
  }
  record.soloMotion=raw.map(({code,driver,station,speed},i)=>({
    code,driver,
    runs:runs.map(run=>{
      const r=run[i],frames=r.gpuMilliseconds;
      assert.equal(r.driver,driver);
      assert(Math.abs(r.station-station)<0.001&&Math.abs(r.speed-speed)<0.001,code+' replay differs');
      assert(frames.length===120&&frames.every(v=>Number.isFinite(v)&&v>0));
      return frames.map(v=>Math.round(v*1000));
    })
  }));
}
if((high||passageTrip||country)&&!raceOnly){
  function splitWindows(folder,logFile){
    const log=read(logFile);
    assert(log.includes('PASS • 4 moving split profiles'));
    return order.flatMap(code=>{
      const groups=JSON.parse(read(folder+'/'+code+'.json'));
      assert.deepEqual(groups.map(w=>w.name),['Grid','Lead','Separated','FirstFinish']);
      return groups.map(({name,startTick,endTick,startMetres,endMetres,gpuMilliseconds},i)=>{
        assert(endTick-startTick===119 && (!i||startTick>groups[i-1].endTick));
        assert([startMetres,endMetres].every(a=>a.length===2&&a.every(Number.isFinite)));
        const travel=endMetres.map((p,j)=>Math.abs(p-startMetres[j]));
        assert(Math.max(...travel)>1 && (i!==2||Math.min(...travel)>1),code+' '+name);
        assert(gpuMilliseconds.length===120&&gpuMilliseconds.every(v=>Number.isFinite(v)&&v>0));
        const ordered=gpuMilliseconds.slice().sort((a,b)=>a-b);
        const line=code+' • '+name+' • 120 split frames • GPU p50 '+ordered[59].toFixed(2)+
          ', p95 '+ordered[113].toFixed(2)+', p99 '+ordered[118].toFixed(2)+' ms';
        assert(log.includes(line),line);
        return {code,name,startTick,endTick,startMetres:startMetres.map(Math.round),
          endMetres:endMetres.map(Math.round),gpuUs:gpuMilliseconds.map(v=>Math.round(v*1000))};
      });
    });
  }
  record.splitMotion=splitWindows('SplitMotion','split-motion.log');
  if(high){
    for(let n=1;n<=6;n++){
      const folder='Repeats/split-'+n;
      const more=splitWindows(folder,folder+'.log');
      for(const [i,w] of more.entries()){
        const first=record.splitMotion[i];
        for(const key of ['code','name','startTick','endTick','startMetres','endMetres']){
          assert.deepEqual(w[key],first[key],w.code+' '+w.name+' changed in repeat '+n);
        }
        (first.repeats??=[]).push(w.gpuUs);
      }
    }
  }
}
if(stairs){
  // RaceVerification replaces the still only when the visible count grows.
  // Preserve that first peak, including the driver's measured screen position.
  const log=read('fold.log');
  const rows=[...log.matchAll(/^Burr (\d+) • (\d+)\/(\d+) visible$/gm)]
    .map(([,tick,n,total])=>({tick:+tick,n:+n,total:+total}));
  const best=rows.reduce((a,b)=>b.n>a.n?b:a);
  assert(best.n>=2 && log.includes('PASS • '+best.n+' separate rivals'));
  const rivals=[...log.matchAll(/^Burr (\d+) • driver (\d+) at (\d+),(\d+) • (\d+) m across • (\d+) m down • (\d+) pixels$/gm)]
    .filter(row=>+row[1]===best.tick)
    .map(([,tick,id,x,y,range,drop,changed])=>({driver:+id,x:+x,y:+y,range:+range,drop:+drop,changed:+changed}));
  assert.equal(rivals.length,best.n);
  assert.equal(new Set(rivals.map(r=>r.driver)).size,rivals.length);
  for(const r of rivals)assert(r.x>0 && r.x<3840 && r.y>0 && r.y<2160 && r.drop>=40 && r.changed>=12);
  const fold={revision,tick:best.tick,candidates:best.total,rivals};
  writeFileSync(new URL('../measurements/staircase-fold.json',import.meta.url),JSON.stringify(fold,null,2)+'\n');
}
if(island||bend||arizona||coast||stairs||high||passageTrip||country){
  // Every guide is profiled over its departure. Never infer a frame rate
  // for the whole journey or the display from these command-buffer times.
  record.guides=[];
  const cameras=cameraFile?readFileSync(resolve(here,'../web/gpu/parks/'+cameraFile+'/cameras.json')):null;
  record.cameraHash=cameras?createHash('sha256').update(cameras).digest('hex'):cameraHash;
  record.sweeps=[];
  const stability=[];
  // Read the remaining distance printed on the frame that was actually
  // captured. Racing continues throughout the twelve-frame warm-up.
  const tour=read('race.log'),views={};
  assert(tour.includes('PASS • every selected race section, pins, maps and finishes'));
  for(const {race,explore:code} of stops){
    const {stage}=route(race);
    const names=stage?.titles??Array(8).fill('lap 1');
    const captures=names.flatMap((name,i)=>['Entry','Middle'].map(key=>
      [race+'-'+String(i+1).padStart(2,'0')+'-'+key,name]));
    captures.push([race+'-Line',stage?names.at(-1):'lap 3']);
    const trace=createHash('sha256').update(readFileSync(resolve(here,'.work/routes',race+'.dat'))).digest('hex');
    views[race]={trace,frames:captures.map(([name,title])=>{
      const prefix=name+' • '+title+' • ';
      const row=tour.split('\n').find(l=>l.startsWith(prefix));
      assert(row&&/^\d+ m remaining$/.test(row.slice(prefix.length)),name);
      return [name,parseInt(row.slice(prefix.length),10)];
    })};
    if(raceOnly||(high&&code==='YOSE')||(passageTrip&&code==='OLYM'))continue;
    const log=read(code+'.log');
    const {atlas}=packs[code];
    assert(log.includes('PASS • '+atlas.stops.length+' '+packs[code].name+' starts'));
    const lines=log.split('\n').filter(line=>line.includes(' • guide • '));
    assert.equal(lines.length,atlas.guides.length,code);
    for(const {stop,title:name} of atlas.guides){
      const line=lines.find(s=>s.startsWith(name+' • guide • '));
      const match=line?.match(/ • 3840 × 2160 • 120 frames • GPU p50 ([\d.]+), p95 ([\d.]+), p99 ([\d.]+) ms$/);
      assert(match,code+' '+name);
      const [p50,p95,p99]=match.slice(1).map(Number);
      assert(p50>0&&p95>=p50&&p99>=p95);
      record.guides.push({code,stop,name,frames:120,p50,p95,p99});
    }
    const sweeps=JSON.parse(read('Angles/'+code+'/sweep.json'));
    assert.deepEqual(sweeps.map(s=>s.code),cameras?JSON.parse(cameras)[code].map((_,i)=>code+'-'+String(i).padStart(2,'0')):angles.filter(a=>a.code===code).map(a=>a.key));
    const pans=read(code+'-angles.log').split('\n').filter(l=>l.includes(' • panorama • 3840 × 2160 • 64 frames • GPU '));
    assert.equal(pans.length,sweeps.length);
    for(const row of sweeps){
      assert(row.test==='panorama'&&row.pairs===32&&row.width===3840&&row.height===2160,row.code);
      assert(row.over12>=0&&row.over12<=3&&row.over32>=0&&row.over32<=1&&row.rms>=0&&row.rms<=6&&row.p99>=0&&row.p99<=30,row.code);
      assert(row.sceneryPercent>=10&&row.sceneryEdgeAt900>=1,row.code);
      const pan=pans.find(s=>s.startsWith(row.code.slice(-2)+' • '));
      const metrics=pan?.match(/GPU p50 ([\d.]+), p95 ([\d.]+), p99 ([\d.]+) ms$/);
      assert(metrics,row.code);
      const [p50,p95,p99]=metrics.slice(1).map(Number);
      assert(p50>0&&p95>=p50&&p99>=p95);
      record.sweeps.push({...row,gpu:{frames:64,p50,p95,p99}});
    }
    const samples=JSON.parse(read(code+'/stability.json'));
    assert.equal(samples.length,atlas.stops.length*2);
    for(const {i} of atlas.stops){
      const name=code+'-'+String(i).padStart(2,'0');
      for(const test of ['fixed','moving']){
        const sample=samples.find(f=>f.code===name&&f.test===test);
        assert(sample&&sample.pairs===(test==='fixed'?16:32)&&sample.width===3840&&sample.height===2160,name);
        stability.push(sample);
      }
    }
  }
  writeFileSync(new URL('../measurements/'+prefix+'-frames.json',import.meta.url),JSON.stringify({revision,views},null,2)+'\n');
  if(raceOnly)process.exit(0);
  writeFileSync(new URL('../measurements/'+prefix+'-explore-motion.json',import.meta.url),JSON.stringify(stability,null,2)+'\n');
}
if(coast||stairs||high||passageTrip||country){
  // Replace the existing lap in place, then append new races once.
  const all=new URL('../measurements/races-4k.json',import.meta.url);
  const rows=JSON.parse(readFileSync(all,'utf8'));
  const runs=JSON.parse(read('Stability/stability.json'));
  assert.equal(runs.length,order.length*2);
  for(const code of order)for(const test of ['fixed','moving']){
    const matches=r=>r.code===code&&r.test===test;
    const run=runs.find(matches);
    assert(run&&run.width===3840&&run.height===2160&&run.pairs===(test==='fixed'?16:32));
    const i=rows.findIndex(matches);
    if(i<0)rows.push(run);
    else rows[i]=run;
  }
  writeFileSync(all,JSON.stringify(rows,null,2).replace(/"(\w+)": /g,'"$1" : '));
}
writeFileSync(new URL('../measurements/'+id+'-gpu.json',import.meta.url),JSON.stringify(record,null,2)+'\n');
console.log(device+' • '+races.length+' solo and split GPU profiles at 4K');
