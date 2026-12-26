// Read the same catalogues used by the running game. A format change is a build
// error instead of a silent fallback to an older cast, course list or passport.
import {readFileSync,existsSync,mkdirSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {resolve} from 'node:path';
import assert from 'node:assert/strict';

export const here = fileURLToPath(new URL('..',import.meta.url));
export const repo = resolve(here,'..');
export const read = path => readFileSync(resolve(repo,path),'utf8');
const json = path => JSON.parse(read(path));
const dashboard = read('apple/Platform/Dashboard.swift');
const actors = read('apple/Renderer/DriverActing.swift');
const race = read('apple/Parkbound/RaceSession.swift');
const list = (s,key) => JSON.parse(s.match(new RegExp('\\b'+key+'\\s*=\\s*(\\[[^\\]]+\\])'))[1]);
const drivers = json('web/gpu/bundles/cast.json').drivers;
const species = list(dashboard,'species');
const tempo = list(actors,'tempo');
export const cues = list(actors,'cueNames');
const pairings = [...read('art/README.md').matchAll(/^\| (\d+) \| \[([^\]]+)\]\(key-art\/(.*?)\) · (.*?) \| \[(.*?) #(\d+)\]\(studies\/(.*?)\)/gm)];
const setup = race.split('private let tune:')[1].split('\n]')[0];
const tunes = [...setup.matchAll(/\.init\(([\d., ]+)\)/g)].map(m=>m[1].split(',').map(Number));
assert.equal(tunes.length, drivers.length);
assert.equal(pairings.length, drivers.length);
export const cast = drivers.map((d,i)=>{
  const [,id,name,art,animal,kart,no,study] = pairings[i];
  assert.equal(+id,i);
  assert.equal(d.name,name);
  assert.equal(species[i],animal);
  assert.equal(tunes[i].length,4);
  return {name,id:name.toLowerCase(),species:animal,kart,number:no,key:kart.toLowerCase().replaceAll(' ','-'),
    art,study,stats:tunes[i],tempo:tempo[i],parts:d.parts,shapes:d.shapes.reduce((n,s)=>n+s[2],0)};
});
export const trips = json('docs/road-trips/catalog.json').trips;
const routes = resolve(here,'.work/routes');
mkdirSync(routes,{recursive:true});
execFileSync('python3',['-B',resolve(repo,'apple/Tools/stage_routes.py'),repo,routes]);
export function route(code){
  const info = resolve(routes,code+'.json');
  const data = readFileSync(resolve(routes,code+'.dat'));
  const stage = existsSync(info) ? JSON.parse(readFileSync(info)) : null;
  const n = stage ? stage.count + 1 : data.length/28;
  const start = stage?.apron ?? 0;
  const scale = json('web/gpu/bundles/'+code+'.json').scale;
  const metres = stage?.length_gps ?? data.readFloatLE(24)/scale;
  // RaceRoute.swift stores scaled XYZ, survey station, turn, curvature and
  // length/station. Omit each stage's apron and runoff. Close only circuits.
  const samples = Array.from({length:n},(_,i)=>{
    const at=(start+i)*28;
    const [x,y,z]=[0,4,8].map(offset=>data.readFloatLE(at+offset)/scale);
    const metresIn=stage ? data.readFloatLE(at+12) : i*metres/n;
    return {x,y,z,metres:metresIn,station:stage?data.readFloatLE(at+24):i*metres*scale/n};
  });
  if(!stage)samples.push({...samples[0],metres,station:metres*scale});
  assert(Math.abs(samples[0].metres)<.002 && Math.abs(samples.at(-1).metres-metres)<.002,code);
  assert(samples.every((s,i)=>[s.x,s.y,s.z,s.metres].every(Number.isFinite)&&(!i||s.metres>samples[i-1].metres)),code);
  return {stage,metres,samples};
}
function line(code){
  const {stage,metres,samples}=route(code);
  const stride=Math.max(1,Math.floor(samples.length/450));
  const xy = samples.filter((_,i)=>!(i%stride)||i===samples.length-1).map(({x,z})=>[x,z]);
  const x=xy.map(p=>p[0]), y=xy.map(p=>p[1]);
  const cx=(Math.min(...x)+Math.max(...x))/2, cy=(Math.min(...y)+Math.max(...y))/2;
  const fit=Math.min(154/(Math.max(...x)-Math.min(...x)),90/(Math.max(...y)-Math.min(...y)));
  const points=xy.map(([x,y])=>[(84+(x-cx)*fit).toFixed(1),(52+(y-cy)*fit).toFixed(1)]);
  return {miles:(metres/1609.344).toFixed(2),stage:!!stage,first:points[0],last:points.at(-1),
          path:'M'+points.map(pair=>pair.join(',')).join(' ')+(stage?'':'Z')};
}
const weather = read('apple/Parkbound/Conditions.swift');
const forecasts = new Map([...weather.matchAll(/"(\w{4})":\("([^"]+)"/g)].map(([,code,title])=>[code,title]));
export const courses = [...dashboard.matchAll(/Course\("(\w+)","([^"]+)","([^"]+)","([^"]+)"\)/g)].map(
  ([,code,name,region,trail])=>({code,name,region,trail:trail.split('  ·')[0],forecast:forecasts.get(code)??'Sand gusts',...line(code)}));
assert.equal(courses.length, (dashboard.match(/^\s*Course\("/gm)||[]).length);
assert(courses.length>0 && cues.length && trips.length && cast.every(d=>d.tempo>0));
const source = read('apple/World/FreestyleChallenges.swift');
const moves = Object.fromEntries([...source.matchAll(/case \.(\w+): "([^"]+)"/g)].map(([,k,v])=>[k,v]));
function challenges(key){
  const section = source.match(new RegExp('static let '+key+':\\s*\\[Goal\\] = \\[([\\s\\S]+?)\\n    \\]'))[1]
    .replace(/^\s*(jumbo|cholla),/gm,(_,name)=>source.split('static let '+name+' = ')[1].split('\n    static')[0].trim()+',');
  const found=[...section.matchAll(/(?:Goal|stamp)\("([^"]+)",\s*"([^"]+)",\s*"([^"]+)",\s*(?:"([^"]+)"|\.(\w+))/g)]
    .map(([,id,title,hint,detail,move])=>({id,title,hint,detail:detail??moves[move]}));
  assert.equal(found.length,section.match(/(?:Goal|stamp)\(/g).length);
  assert(found.length && found.every(x=>x.detail) && new Set(found.map(x=>x.id)).size===found.length);
  return found;
}
export const passports = [['Joshua Tree','goals'],['Southern Utah','utahGoals'],['Amboy Crater','amboyGoals'],
  ['Kelso Dunes','kelsoGoals'],['Artists Drive','artistsGoals']].map(([name,key])=>({name,goals:challenges(key)}));
export const stampCount=passports.reduce((n,p)=>n+p.goals.length,0);

export const cases = [...read('apple/Parkbound/ExploreSession.swift').matchAll(/RangerCase\(site:\d+,kind:\d+,place:"[^"]+",icon:"[^"]+",\s*title:"([^"]+)",visitor:"([^"]+)",\s*letter:"([^"]+)",\s*clue:"([^"]+)",\s*thanks:"([^"]+)",patch:"([^"]+)"\)/g)]
  .map(([,title,visitor,letter,clue,thanks,patch])=>({title,visitor,letter,clue,thanks,patch}));
assert(cases.length && cases.length===read('apple/Parkbound/ExploreSession.swift').split('RangerCase(site:').length-1);
