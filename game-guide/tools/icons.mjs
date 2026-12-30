// The contact sheet for system symbols is local to the reader's Mac.
// Render Parkbound's own art and the text prompts separately for other hosts.
import {existsSync,readFileSync,writeFileSync,mkdirSync,copyFileSync,renameSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {release} from 'node:os';
import assert from 'node:assert/strict';

const guide=fileURLToPath(new URL('..',import.meta.url));
const scratch=join(guide,'.work/icons');
const read=file=>readFileSync(join(guide,file),'utf8');
const swift=file=>read('../apple/Platform/'+file+'.swift');
function between(s,left,right){
  const start=s.indexOf(left),end=s.indexOf(right,start);
  assert(start>=0&&end>start,'Check the Mac drawing code at '+left);
  return s.slice(start,end);
}
function program(){
  const map=swift('RoadMapArt'),outings=swift('Outings');
  const drawing=[
    between(outings,'private enum ParkSign:', 'struct RangerStamp:'),
    between(map,'private typealias P =','private func text('),
    between(map,'private func text(', '\n}\n')+'\n}',
    between(map,'private static func compass(','private static func countryside(').replace('static func','func'),
    between(map,'private struct RoadShield:', '/// Small screen-printed landscapes.')
  ].join('\n');
  return read('tools/IconSheet.swift').replace('// GAME_DRAWING_CODE',drawing)
    .replace('// GAME_JOSHUA_TREE',between(map,'line(&c,deep,6,[P(x:34,y:111)','} else { cactus('))
    .replace('// GAME_POSITION',between(swift('ExploreMap'),'var arrow = Path()','\n    }'));
}
const run=(tool,args)=>execFileSync('xcrun',['--sdk','macosx',tool,...args],
  {cwd:guide,stdio:'inherit',env:{...process.env,DEVELOPER_DIR:process.env.DEVELOPER_DIR||'/Applications/Xcode.app/Contents/Developer'}});
export function renderSheet(ids,columns){
  assert.equal(process.platform,'darwin');
  mkdirSync(scratch,{recursive:true});
  const code=program(),data=JSON.stringify(ids);
  const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,16);
  const source=join(scratch,'Proof.swift');
  const exe=join(scratch,'Proof-'+hash(code+release()));
  const file=join(scratch,hash(code+data+columns+release())+'.png');
  if(!existsSync(file)||!existsSync(file+'.json')){
    if(!existsSync(exe)){
      writeFileSync(source,code);
      run('swiftc',['-parse-as-library','-module-cache-path',join(guide,'.work/modules'),source,'-o',exe]);
    }
    writeFileSync(file+'.ids',data);
    execFileSync(exe,[file+'.ids',String(columns),file,join(guide,'../Lato-Black.ttf')],{stdio:'inherit'});
  }
  return {file,unavailable:JSON.parse(readFileSync(file+'.json'))};
}

export function iconSheets(icons,asset){
  const system=icons.filter(i=>i.kind==='system').map(i=>i.id).sort();
  const art=['park.','roadArt.','U+'].flatMap(prefix=>icons.filter(i=>i.id.startsWith(prefix)).map(i=>i.id).sort());
  const print=join(guide,'icons/parkbound.png');
  const order=join(guide,'icons/parkbound.json');
  if(process.argv.includes('--refresh-icons')){
    const sheet=renderSheet(art,8);
    assert.deepEqual(sheet.unavailable,[]);
    copyFileSync(sheet.file,print+'.next');
    renameSync(print+'.next',print);
    writeFileSync(order,JSON.stringify(art,null,2)+'\n');
  }
  assert.deepEqual(art,JSON.parse(readFileSync(order)),'Refresh the Parkbound icon sheet');
  asset(print,'icons/parkbound.png');
  const sheets=[{id:'parkbound',file:'/icons/parkbound.png',keys:art,columns:8}];
  const native=process.platform==='darwin' && existsSync('/Applications/Xcode.app/Contents/Developer') || !!process.env.DEVELOPER_DIR;
  let missing=new Set();
  if(native){
    const sheet=renderSheet(system,13);
    missing=new Set(sheet.unavailable);
    asset(sheet.file,'icons/system.png');
    sheets.push({id:'system',file:'/icons/system.png',keys:system,columns:13});
  }else{
    console.warn('Use a Mac with Xcode to see SF Symbols. The Guide still includes names and in-game examples.');
  }
  return {sheets,missing,native};
}
