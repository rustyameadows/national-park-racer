// Build a private copy of the six UI files with font calls routed through
// the Guide. The regular game project and its resources never import these.
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';

const folder=fileURLToPath(new URL('../.work/type-study/source/',import.meta.url));
mkdirSync(folder,{recursive:true});

function prepare(name,edit) {
  let text=readFileSync(new URL('../../apple/Platform/'+name+'.swift',import.meta.url),'utf8');
  // Refuse to silently miss or redirect a different UI element after a game edit.
  function change(find,replace){
    const parts=text.split(find);
    assert.equal(parts.length,2,name+' needs one match for '+find);
    text=parts[0]+replace+parts[1];
  }
  function role(label,call,key,pointSize) {
    const before=label+'.font('+call+')';
    const size=pointSize??call.slice(call.indexOf('(')+1,-1);
    change(before,label+'.font(TypeStudy.font("'+key+'", '+size+', '+call+'))');
  }
  function base(body,accent,arg='size'){
    for(const [key,font] of [[body,'Black'],[accent,'HeavyItalic']]){
      const call='.custom("Lato-'+font+'",fixedSize:'+arg+')';
      change(call,'TypeStudy.font("'+key+'", '+arg+', '+call+')');
    }
  }
  edit({role,base,change});
  writeFileSync(folder+name+'.swift',text);
}

prepare('Overlay',({base,role,change})=>{
  base('body','button');
  role('Text(title)','fast(49)','heading');
  role('Text(state.course.title)','fast(46)','destination');
  role('Text(text)','deskFont(21)','option');
  role('Text(value)','fast(21)','value');
  role('                            Text(state.name)','fast(32)','name');
  change('Text(state.menu[i]).font(fast(i == 1 ? 23:26))',
    'Text(state.menu[i]).font(TypeStudy.font(i == 1 ? "split" : "desk", i == 1 ? 23:26, fast(i == 1 ? 23:26)))');
  role('Text("Road trips")','fast(23)','desk');
  role('Text(text)','deskFont(16)','key');
});
prepare('RoadTrips',({base,role})=>{
  base('body','subhead','n');
  role('Text(heading)','rtTitle(45)','destination');
  role('Text(page.title)','rtFace(18)','nav');
  role('Text(p.name)','rtFace(compact ? 16:17)','stop');
  role('Text(RoadRegion.all[route].note)','rtFace(16)','description');
  role('Text(trips.primary)','rtFace(16)','nav');
});
prepare('RoadMapArt',({role,change})=>{
  change('.font(.custom(italic ? "Lato-HeavyItalic":"Lato-Black",fixedSize:size))',
    '.font(TypeStudy.font(size >= 15 ? "mapTitle" : "map", size, .custom(italic ? "Lato-HeavyItalic":"Lato-Black",fixedSize:size)))');
  role('Text(name)','.custom("Lato-HeavyItalic",fixedSize:14)','region','14');
});
prepare('RaceOverlay',({base,role,change})=>{
  base('hud','lap');
  role('Text(String(race.place))','racing(63)','rank');
  role('Text(String(state.speed))','racing(54)','speed');
  role('Text(raceTime(race.elapsed))','racing(30)','clock');
  role('Text(key)','block(15)','key');
  change('.tracking(-2).monospacedDigit()',
    '.tracking(TypeStudy.edition == "current" ? -2 : 0).monospacedDigit()');
});
prepare('ItemGuide',({base})=>base('hud','lap'));
prepare('FieldbookView',({base,role,change})=>{
  base('body','name');
  role('Text("Fieldbook")','titleFace(39)','heading');
  role('Text(item.title)','face(17)','nav');
  role('Text(job.title)','titleFace(36)','letterTitle');
  role('Text(job.title)','titleFace(21)','case');
  role('Text("— "+job.visitor)','face(17)','signature');
  const original='.system(size:23,weight:.medium,design:.serif)';
  change('.font('+original+').italic().lineSpacing(4)',
    '.font(TypeStudy.font("letter", 23, '+original+'.italic())).lineSpacing(4)');
});
