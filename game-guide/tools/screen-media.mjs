// Rerender the Interface contact sheet from the committed native captures.
// --captures refreshes menu and Studio frames. --gameplay uses the Mac game’s own exports.
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {mkdirSync, readFileSync, readdirSync, renameSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
import assert from 'node:assert/strict';
import {screens, views} from '../content/screens.mjs';

const run=promisify(execFile);
process.chdir(fileURLToPath(new URL('../',import.meta.url)));
const full=key=>'assets/'+key+'.webp';
const source=process.env.PARKBOUND_CAPTURES || '.work';
const folder=process.env.PARKBOUND_MENUS || join(source,'menus');

async function encode(file,destination,preview=false){
  const options=preview ? ['-resize','800','450','-q','88'] : ['-q','96'];
  if(!preview){
    const header=readFileSync(file).subarray(0,24);
    assert.equal(header.toString('ascii',1,4),'PNG',file);
    assert.deepEqual([header.readUInt32BE(16),header.readUInt32BE(20)],[3840,2160],file);
  }
  await run('cwebp',['-quiet','-m','5','-sharp_yuv','-metadata','icc',...options,file,'-o',destination+'.next']);
  renameSync(destination+'.next',destination);
}
async function writeAll(jobs){
  async function worker(){
    while(jobs.length)await encode(...jobs.shift());
  }
  await Promise.all([worker(),worker()]);
}
const controllersOnly=process.argv.includes('--controllers');
if(controllersOnly){
  const tester=screens.find(s=>s.id==='tester');
  const files=readdirSync(folder);
  await writeAll(tester.views.map(({image})=>{
    const key=image.split('/')[1];
    const name=files.find(file=>file.toLowerCase().replaceAll(' ','-')===key+'.png');
    assert(name,'Missing Mac controller view for '+image);
    return [join(folder,name),full(image)];
  }));
  console.log('Captured',tester.views.length,'controller views.');
}
if(process.argv.includes('--captures')){
  const names=readdirSync(folder);
  // Refresh all menu shots. Small text changes like the course count
  // are easy to miss even when nearly all the pixels are identical.
  const menuShots=views.map(v=>v.image).filter(i=>i.startsWith('menus/')).concat('menus/moki-explore');
  const menus=menuShots.map(key=>{
    const file=names.find(n=>'menus/'+n.toLowerCase().replaceAll(' ','-')===key+'.png');
    assert(file,'Missing Mac menu capture for '+key);
    return [join(folder,file),full(key)];
  });
  mkdirSync('assets/interface',{recursive:true});
  const shots=views.filter(v=>v.image.startsWith('interface/'));
  await writeAll([
    ...shots.map(({image})=>['.work/studio/'+image+'.png',full(image)]),
    ...menus
  ]);
  console.log('Captured',shots.length+menuShots.length,'Mac views.');
}
if(process.argv.includes('--gameplay')){
  const prefixes={mesa:'goos-',passage:'crossing-',canyon:'stages-'};
  const shots=views.filter(({image})=>!/^(menus|interface)\//.test(image));
  const jobs=shots.map(({image})=>{
    const [dir,slug]=image.split('/');
    const prefix=prefixes[dir]??'';
    assert(slug.startsWith(prefix),image);
    const path=join(source,dir);
    const file=readdirSync(path).find(s=>s.toLowerCase()===slug.slice(prefix.length)+'.png');
    assert(file,'Missing 4K capture for '+image);
    return [join(path,file),full(image)];
  });
  await writeAll(jobs);
  console.log('Captured',shots.length,'gameplay views.');
}
mkdirSync('previews',{recursive:true});
const previews=controllersOnly ? screens.filter(s=>s.id==='tester') : screens;
await writeAll(previews.map(({id,views})=>[full(views[0].image),'previews/'+id+'.webp',true]));
console.log('Prepared',previews.length,'screen previews.');
