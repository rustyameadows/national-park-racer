// Run after the 4K pass. These are GPU completion times from the app.
// They exclude presentation. Keep the separate live trace, even if a new
// render pass finishes while the physical display is asleep.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {trips} from '../src/game.mjs';

const [dir,revision]=process.argv.slice(2);
assert(dir && /^[a-f0-9]{40}$/.test(revision),'Use node bible/tools/measure-render.mjs REVIEW_DIR GAME_COMMIT');
const read=name=>readFileSync(resolve(dir,name),'utf8');
const profile=read('profile.log'),split=read('split.log');
const device=profile.match(/^Metal • (.+) • 3840 × 2160 • 4 Watch races$/m)?.[1];
assert(device && split.includes('PASS • 4 split races with independent cameras'));
const raw=JSON.parse(read('Profile/race-smoke.json'));
const order=trips.find(t=>t.id==='blue-ridge-run').stops.map(s=>s.race);
assert.deepEqual(raw.map(r=>r.code),order);
const races=raw.map(({code,gpuMilliseconds:frames,driver})=>{
  assert.equal(frames.length,120);
  assert(frames.every(t=>Number.isFinite(t)&&t>0));
  assert(driver && profile.includes(code+' • '+driver+' • load'));
  frames.sort((a,b)=>a-b);
  const percentile=p=>Number(frames[Math.ceil(p*frames.length/100)-1].toFixed(2));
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
writeFileSync(new URL('../measurements/blue-ridge-gpu.json',import.meta.url),JSON.stringify(record,null,2)+'\n');
console.log(device+' • '+races.length+' solo and split GPU profiles at 4K');
