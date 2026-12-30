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
const districts = (id,classic)=>Object.fromEntries(trips.find(t=>t.id===id).stops.filter(s=>s.explore!==classic).map(s=>{
  const chart = json('web/gpu/bundles/'+s.explore+'-ridge.json');
  assert.equal(chart.code,s.explore);
  assert.equal(chart.atlas.code,s.explore);
  return [s.explore,chart];
}));
export const ridge=districts('blue-ridge-run');
export const islands=districts('island-time');
export const texas=districts('far-west-texas');
export const canyon=districts('grand-canyon-country');
export const california=districts('california-dreamin');
export const staircase=districts('grand-staircase');
export const sierra=districts('high-sierra','YOSE');
export const passage=districts('pacific-passage','OLYM');
export const mesa=districts('canyon-country');
export const mesaDisplay=existsSync(resolve(here,'measurements/canyon-country-4k.json'));
export const staircaseDisplay=existsSync(resolve(here,'measurements/grand-staircase-4k.json'));
export const californiaDisplay=existsSync(resolve(here,'measurements/california-dreamin-4k.json'));
export const regions={...ridge,...islands,...canyon,...texas,...california,...staircase,...passage,...mesa,...sierra};
// Historic circuits and their Explore districts use separate survey frames.
export const staircaseRaces=Object.fromEntries(trips.find(t=>t.id==='grand-staircase')
  .stops.map(({race,explore})=>[race,staircase[explore]]));
export const californiaRaces=Object.fromEntries(trips.find(t=>t.id==='california-dreamin')
  .stops.map(({race,explore})=>[race,california[explore]]));
export const canyonRaces=Object.fromEntries(trips.find(t=>t.id==='grand-canyon-country')
  .stops.map(({race,explore})=>[race,canyon[explore]]));
const routes = resolve(here,'.work/routes');
mkdirSync(routes,{recursive:true});
execFileSync('python3',['-B',resolve(repo,'apple/Tools/stage_routes.py'),repo,routes]);
export function route(code){
  const info = resolve(routes,code+'.json');
  const data = readFileSync(resolve(routes,code+'.dat'));
  const profile = existsSync(info) ? JSON.parse(readFileSync(info)) : null;
  const stage = profile?.stage ? profile : null;
  const n = stage ? stage.count + 1 : data.length/28;
  const start = stage?.apron ?? 0;
  const scale = profile?.scale ?? json('web/gpu/bundles/'+code+'.json').scale;
  // The race simulation advances around the 3D surface. The marked lap
  // distance follows the horizontal survey, which can be slightly shorter.
  const length = stage?.length ?? data.readFloatLE(24);
  const metres = profile?.length_gps ?? length/scale;
  // RaceRoute.swift stores scaled XYZ, survey station, turn, curvature and
  // length/station. Omit each stage's apron and runoff. Close only circuits.
  const samples = Array.from({length:n},(_,i)=>{
    const at=(start+i)*28;
    const [x,y,z]=[0,4,8].map(offset=>data.readFloatLE(at+offset)/scale);
    const metresIn=profile ? data.readFloatLE(at+12) : i*metres/n;
    return {x,y,z,metres:metresIn,station:stage?data.readFloatLE(at+24):i*length/n};
  });
  if(!stage)samples.push({...samples[0],metres,station:length});
  assert(Math.abs(samples[0].metres)<.002 && Math.abs(samples.at(-1).metres-metres)<.002,code);
  assert(samples.every((s,i)=>[s.x,s.y,s.z,s.metres].every(Number.isFinite)&&(!i||s.metres>samples[i-1].metres)),code);
  return {stage,metres,samples,scale,length};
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
  ([,code,name,region,trail])=>({code,name,region,trail:trail.split('  ·')[texas[code]?1:0].trim(),forecast:forecasts.get(code)??'Sand gusts',...line(code)}));
assert.equal(courses.length, (dashboard.match(/^\s*Course\("/gm)||[]).length);
assert(courses.length>0 && cues.length && trips.length && cast.every(d=>d.tempo>0));
const source = read('apple/World/FreestyleChallenges.swift');
const moveText=block=>Object.fromEntries([...block.matchAll(/case \.(\w+): "([^"]+)"/g)].map(([,k,v])=>[k,v]));
const [arrivals,terrain]=source.split('struct TerrainGap: Sendable');
const moves=moveText(arrivals), finishes=moveText(terrain);
const approach=terrain.match(/Goal\(id,title,hint,"([^"]+)"\+finish\.instructions/)[1];
const lines=terrain.split('static let terrainGaps:')[1].split('] as [TerrainGap]')[0];
export const terrainGaps=new Map([...lines.matchAll(/\.init\("([A-Z]{4})","([^"]+)","([^"]+)",\[([-\d.]+),([-\d.]+)\],([-\d.]+),([.\d]+),([.\d]+),\.(\w+)\)/g)]
  .map(([,code,title,hint,x,z,bearing,takeoff,landing,move])=>{
    assert(finishes[move] && +landing>+takeoff,code);
    return [code,{id:code.toLowerCase()+'-gap',title,hint,detail:approach+finishes[move],
      point:[+x,+z],bearing:+bearing,move}];
  }));
assert.equal(terrainGaps.size,lines.match(/\.init\(/g).length);
// The salute happens after the airborne frame used for the rotations.
export const jumpFrame=code=>terrainGaps.get(code).move==='salute'?'salute':'air';
function challenges(key){
  const section = source.match(new RegExp('static let '+key+':\\s*\\[Goal\\] = \\[([\\s\\S]+?)\\n    \\]'))[1]
    .replace(/^\s*(jumbo|cholla),/gm,(_,name)=>source.split('static let '+name+' = ')[1].split('\n    static')[0].trim()+',');
  const found=[...section.matchAll(/(?:Goal|stamp)\("([^"]+)",\s*"([^"]+)",\s*"([^"]+)",\s*(?:"([^"]+)"|\.(\w+))/g)]
    .map(([,id,title,hint,detail,move])=>({id,title,hint,detail:detail??moves[move]}));
  assert.equal(found.length,section.match(/(?:Goal|stamp)\(/g).length);
  assert(found.length && found.every(x=>x.detail) && new Set(found.map(x=>x.id)).size===found.length);
  return found;
}
export const passports = [['Joshua Tree','goals','JOTR'],['Hall of Mosses','olymGoals','OLYM'],
  ['Cook’s Meadow','yoseGoals','YOSE'],['Southern Utah','utahGoals','VOGS'],['Amboy Crater','amboyGoals','AMBO'],
  ['Kelso Dunes','kelsoGoals','KELS'],['Artists Drive','artistsGoals','ARTD'],['Skyline Drive','skylineGoals','SHEN'],
  ['Peaks of Otter','otterGoals','ABBT'],['Linn Cove','linnGoals','LINN'],['Great Smoky Mountains','smokiesGoals','SMKY'],
  ...Object.entries({...islands,...canyon,...texas,...california,...staircase,...passage,...mesa,...sierra}).map(([code,pack])=>[pack.name,code.toLowerCase()+'Goals',code])].map(([name,key,code])=>{
    const goals=challenges(key);
    if(code!=='JOTR'){
      assert(terrainGaps.has(code),'Missing terrain jump for '+code);
      goals.push(terrainGaps.get(code));
    }
    return {name,code,goals};
  });
export const stampCount=passports.reduce((n,p)=>n+p.goals.length,0);

const visits = read('apple/Parkbound/ExploreSession.swift');
// The Explore picker wraps, so adding a new trip changes the shortcut at its first entry.
const stopList=visits.split('struct ExploreStop: Sendable {')[1].split('\n}')[0];
export const picker=[...stopList.matchAll(/\.init\(code:\s*"([A-Z0-9]{4})"/g)].map(m=>m[1]);
assert(picker.length===new Set(picker).size && Object.keys(regions).every(c=>picker.includes(c)));
assert.deepEqual(new Set(passports.map(p=>p.code)),new Set(picker.map(c=>['JUMB','SKUL'].includes(c)?'JOTR':c)));
assert.equal(passports.length,terrainGaps.size+1);
const stations = new Map([...visits.matchAll(/case ((?:"[A-Z]{4}",?)+): "([^"]+)"/g)]
  .flatMap(([,codes,place])=>JSON.parse('['+codes+']').map(code=>[code,place])));
const lettersAt = [...visits.matchAll(/"([A-Z]{4})":\[\s+RangerCase\(/g)];
assert.deepEqual(new Set(lettersAt.map(row=>row[1])),new Set(Object.keys(regions)));
export const cases = [...visits.matchAll(/RangerCase\(site:\d+,kind:\d+,place:"[^"]+",icon:"[^"]+",\s*title:"([^"]+)",visitor:"([^"]+)",\s*letter:"([^"]+)",\s*clue:"([^"]+)",\s*thanks:"([^"]+)",patch:"([^"]+)"\)/g)]
  .map(match=>{
    const [,title,visitor,letter,clue,thanks,patch]=match;
    const code=lettersAt.findLast(a=>a.index<match.index)?.[1]??'JOTR';
    const station=code==='JOTR'?'Hidden Valley':stations.get(code);
    assert(station,code);
    return {title,visitor,letter,clue,thanks,patch,code,station};
  });
const camera=read('apple/Platform/FieldbookPhoto.swift');
const briefsFor=packs=>Object.entries(packs).map(([code,pack])=>{
  const territory=camera.split('case "'+code+'":')[1].split(/case "|default:/)[0];
  const briefs=[...territory.matchAll(/add\("([^"]+)","([^"]+)","([^"]+)","[^"]+",(\d+)(?:,radius:\d+)?\)/g)]
    .map(([,id,title,description,stop])=>({id,title,description,stop:pack.atlas.stops[+stop].name}));
  assert.equal(briefs.length,code==='ABBT'||islands[code]||texas[code]||canyon[code]||california[code]||staircase[code]||sierra[code]||passage[code]||mesa[code]?4:3,code);
  assert.equal(cases.filter(c=>c.code===code).length,5);
  return {code,area:pack.name,briefs};
});

export const ridgeBriefs=briefsFor(ridge);
export const islandBriefs=briefsFor(islands);
export const sierraBriefs=briefsFor(sierra);
export const passageBriefs=briefsFor(passage);
export const mesaBriefs=briefsFor(mesa);
export const staircaseBriefs=briefsFor(staircase);
export const californiaBriefs=briefsFor(california);
export const canyonBriefs=briefsFor(canyon);
export const texasBriefs=briefsFor(texas);
assert(cases.length && cases.length===read('apple/Parkbound/ExploreSession.swift').split('RangerCase(site:').length-1);
