import assert from 'node:assert/strict';
import {cast,passports,read,stampCount} from './game.mjs';
import {slug} from './blocks.mjs';
import {views} from '../content/screens.mjs';
import {examples} from '../icons/examples.mjs';

export const iconURL='/interface/icons/';
export const catalog=read('game-guide/icons/catalog.csv');
const [header,...lines]=catalog.trimEnd().split(/\r?\n/);
assert.equal(header,'Group,Name,Source,Reference,Game use');
export const icons=lines.map(line=>{
  const fields=line.split(',');
  assert(fields.length===5&&fields.every(v=>v.trim()===v&&v.length&&!/^[=+\-@]/.test(v)),line);
  const [group,name,source,id,use]=fields;
  const kind=source==='SF Symbols'?'system':source==='Text'?'text':id.startsWith('park.')?'sign':'art';
  assert(/^[a-z0-9._+]+$/i.test(id),id);
  return {group,name,source,id,use,kind,files:[],stamps:[],cases:[],jobs:[]};
});
const byId=new Map(icons.map(item=>[item.id,item]));
assert.equal(icons.length,byId.size,'Repeated game icon');
assert.equal(icons.length,new Set(icons.map(item=>item.name)).size,'Repeated icon label');
const get=id=>{assert(byId.has(id),'Missing icon in icons/catalog.csv · '+id);return byId.get(id)};

const platform='apple/Platform/';
function record(id,file,line){
  const item=get(id);
  if(!item.files.some(ref=>ref.file===file))item.files.push({file,line});
  return item;
}
function register(id,file,source,needle){
  const offset=source.indexOf(needle);
  assert(offset>=0,'Missing source for '+id);
  return record(id,file,source.slice(0,offset).split('\n').length);
}

// Identify both direct Image/Label calls and the tables that drive them.
// Native symbol names, character codes and the in-game art remain distinct.
const files=['Dashboard','Overlay','DeskArt','Outings','ItemGuide','RaceOverlay','Flight','ExploreMap',
  'FieldbookMap','FieldbookView','RegionAtlas','RoadTrips','RoadSurveyView'].map(n=>platform+n+'.swift');
const desk=read(platform+'Overlay.swift');
assert(desk.includes('if i == 3 {')&&desk.includes('artwork("face_\\(state.trip.driver).webp")'));
const quoted=/"([a-z][a-z0-9]*(?:\.[a-z0-9]+)*)"/gi;
const plain=new Set(['photo','steeringwheel','sparkles','keyboard','circle','gobackward','wind',
  'link','waveform','scope','timer','checkmark','infinity','xmark','plus','minus']);
for(const file of files){
  for(const [i,line] of read(file).split('\n').entries()){
    if(line.trim().startsWith('//'))continue;
    if(line.includes('systemName:"arrowtriangle."')){
      for(const dir of ['up','right','down','left'])record('arrowtriangle.'+dir+'.fill',file,i+1);
    }
    if(!/systemName:|systemImage:|icon:|let icons =|\.init\("|symbol,family,ink|action\(index|tool\("|command\(state|return "|return flying|return \[/.test(line))continue;
    for(const [,name] of line.matchAll(quoted)){
      // The desk uses the selected driver's face instead of the fourth table entry.
      if(file.endsWith('/Dashboard.swift')&&line.includes('let icons =')&&name==='person.crop.circle.fill')continue;
      if(name.includes('.')&&!/\.(webp|png)$/.test(name)||plain.has(name)){
        if(name.startsWith('Parkbound.'))continue;
        record(name,file,i+1);
      }
    }
  }
}
// Each pause action owns its icon, including the Explore-only first row.
const dashboard=platform+'Dashboard.swift',model=read(dashboard);
const pauseRows=model.split('enum PauseRow: CaseIterable {')[1].split('\n    }')[0];
for(const [source,id] of pauseRows.matchAll(/case \.\w+: "([^"]+)"/g))register(id,dashboard,model,source);

const atlasFile='apple/World/ParkAtlas.swift',atlas=read(atlasFile);
const landmarks=atlas.split('var symbol:String {')[1].split('\n        }')[0];
for(const [,id] of landmarks.matchAll(/case \.\w+: "([^"]+)"/g))register(id,atlasFile,atlas,'"'+id+'"');

const outFile=platform+'Outings.swift',out=read(outFile);
const stamps=new Map([...out.matchAll(/case "([^"]+)":\s*\(symbol,family,ink\)\s*=\s*\("([^"]+)"/g)].map(m=>m.slice(1,3)));
const fallback=out.match(/default:\s*\(symbol,family,ink\)\s*=\s*\("([^"]+)"/)[1];
for(const {goals,name,code} of passports)for(const [column,goal] of goals.entries()){
  const item=get(stamps.get(goal.id)??fallback);
  item.stamps.push({title:goal.title,place:name,code,column,link:'/progression/freestyle/#'+slug(name)+'-'+goal.id,byDefault:!stamps.has(goal.id)});
}
assert.equal(icons.flatMap(i=>i.stamps).length,stampCount);
for(const icon of icons.filter(i=>i.kind==='sign'))assert(icon.stamps.length,icon.id);

const caseFile='apple/Parkbound/ExploreSession.swift',cases=read(caseFile);
const kinds=JSON.parse(cases.match(/static let names = (\[[^\]]+\])/)[1]);
for(const match of cases.matchAll(/RangerCase\(site:\d+,kind:(\d+),place:"([^"]+)",icon:"([^"]+)",\s*title:"([^"]+)",visitor:/g)){
  const [,kind,place,id,title]=match;
  register(id,caseFile,cases,match[0]).cases.push({title,place,object:kinds[kind]});
}
assert.equal(icons.flatMap(i=>i.cases).length,cases.match(/RangerCase\(site:/g).length);
const jobFile=platform+'FieldbookPhoto.swift',jobs=read(jobFile);
for(const match of jobs.matchAll(/^\s*add\("([^"]+)","([^"]+)"([^,]*),".+","([a-z0-9.]+)"(?:,|\))/gm)){
  const [line,,title,suffix,id]=match;
  register(id,jobFile,jobs,line.trim()).jobs.push(suffix?title.trimEnd()+' …':title);
}
for(const m of jobs.matchAll(/\.init\(id:"[^"]+",title:"([^"]+)",\s*brief:"[^"]+",\s*symbol:"([^"]+)"/g)){
  register(m[2],jobFile,jobs,m[0]).jobs.push(m[1]);
}
assert.equal(icons.flatMap(i=>i.jobs).length,jobs.match(/^\s*add\("/gm).length+1);

const controls=['GamePad','Overlay','Flight','RoadTrips','ExploreMap','RaceOverlay','FieldbookView','Outings'];
for(const item of icons.filter(i=>i.kind==='text')){
  item.char=String.fromCodePoint(parseInt(item.id.slice(2),16));
  for(const name of controls){
    const path=platform+name+'.swift',source=read(path);
    const match=source.split('\n').find(s=>s.includes('"')&&s.split('"').some((p,n)=>n%2&&p.includes(item.char)));
    if(match)register(item.id,path,source,match);
  }
}
const mapFile=platform+'RoadMapArt.swift',map=read(mapFile);
for(const [name,expr] of Object.entries({shield:'struct RoadShield',compass:'func compass(',pine:'func pine(',
  snow:'func mountain(',range:'func mountain(',butte:'func butte(',boat:'func boat(',cactus:'func cactus(',joshua:'if region==0 {'})){
  register('roadArt.'+name,mapFile,map,expr);
}
const exploreFile=platform+'ExploreMap.swift';
register('roadArt.position',exploreFile,read(exploreFile),'private func arrow(');
const itemsFile='apple/Parkbound/RaceSession.swift',items=read(itemsFile).split('enum RaceItem:')[1];
const order=items.match(/case ([\w, ]+)/)[1].split(', ');
const itemNames=JSON.parse(items.match(/var name: String \{\s*(\[[^\]]+\])/)[1]);
export const badges=[...order,'mystery'].map((key,i)=>{
  const file=platform+'ItemGuide.swift';
  const item=register('item.'+key,file,read(file),'artwork("icons.png")');
  if(i<order.length)assert.equal(item.name,itemNames[i]);
  return item;
});
assert.equal(badges.length,8);
export const faces=cast.map((d,i)=>{
  const item=register('face_'+i+'.webp',platform+'Overlay.swift',desk,'artwork("face_\\(state.trip.driver).webp")');
  assert.equal(item.name,d.name);
  item.driver=d.id;
  return item;
});
for(const [screen,pins] of Object.entries(examples)){
  const view=views.find(v=>v.key===screen);assert(view,screen);
  for(const [id,coords] of Object.entries(pins)){
    const item=get(id);
    assert(!item.example&&coords.length===2&&coords[0]>0&&coords[0]<3840&&coords[1]>0&&coords[1]<2160,id);
    item.example={view,coords};
  }
}

// These existing 4K contact sheets come from MenuVerification.verifyTrip.
// The Mac export centres each row of 94 pt stamps with a 10 pt gap.
const proofs={
  'high-sierra':['SEQU','KICA','TIOG'],
  'pacific-passage':['DIAB','DECP','EBEY'],
  'canyon-country':['GOOS','VALL','MOKI','NABR'],
  'staircase':['AMPH','HOGB','LCYN','BURR']
};
for(const item of icons){
  assert(item.files.length,'Unreferenced icon · '+item.id);
  if(item.example)continue;
  for(const [sheet,rows] of Object.entries(proofs)){
    const stamp=item.stamps.find(s=>rows.includes(s.code)&&!s.byDefault);
    if(!stamp)continue;
    const {column,code}=stamp;
    const count=passports.find(p=>p.code===code).goals.length;
    const coords=[1920+(column-(count-1)/2)*208,1141+(rows.indexOf(code)-(rows.length-1)/2)*464];
    item.example={view:{image:'menus/'+sheet+'-stamps'},stamp,coords};
    break;
  }
}
