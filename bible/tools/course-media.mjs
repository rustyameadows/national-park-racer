// Run after the 4K tours and the matching Studio passes. See WORLD.md.
// Only the selected, full-size pictures belong in the book.
import {route,here} from '../src/game.mjs';
import {resolve,join} from 'node:path';
import {readFileSync,writeFileSync,mkdirSync,renameSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import assert from 'node:assert/strict';

const [input,revision,kind='all']=process.argv.slice(2);
assert(input && /^[0-9a-f]{40}$/.test(revision) && ['all','views','plans','weather','films','starts','archive'].includes(kind));
const load=f=>JSON.parse(readFileSync(join(here,'measurements',f+'.json')));
const plans=load('course-plans');
const grid=[...Object.keys(plans),'AKAK','HILO','HAVO','COCR','BOQU','CHIS','ROSS','ELEN','WACA','WUPA','SUCR','GRCA'];
const target=join(here,'assets/courses');
mkdirSync(target,{recursive:true});
const tasks=[],views={};
function image(folder,name,out=name,quality=92){
  const file=resolve(input,folder,name+'.png');
  const data=readFileSync(file);
  assert.equal(data.toString('ascii',1,4),'PNG');
  assert.deepEqual([data.readUInt32BE(16),data.readUInt32BE(20)],[3840,2160],name);
  tasks.push({file,quality,dest:join(target,out.toLowerCase()+'.webp')});
}
if(kind==='all'||kind==='views'){
  for(const code of Object.keys(plans)){
    const {stage}=route(code);
    const reshot=['ROMO','YELL','ACAD'].includes(code);
    const folder=reshot?'Retakes':'Tour';
    const log=readFileSync(resolve(input,reshot?'Retakes':'.',code+'.log'),'utf8');
    assert(log.includes('PASS • '+code+' • '),code);
    const sectors=stage?.titles??Array(8).fill('lap 1');
    const shots=sectors.flatMap((name,i)=>['Entry','Middle'].map(s=>[code+'-'+String(i+1).padStart(2,'0')+'-'+s,name]));
    shots.push([code+'-Line',stage?sectors.at(-1):'lap 3']);
    const trace=createHash('sha256').update(readFileSync(join(here,'.work/routes',code+'.dat'))).digest('hex');
    views[code]={trace,frames:shots.map(([key,title])=>{
      const start=key+' • '+title+' • ';
      const rows=log.split('\n').filter(line=>line.startsWith(start));
      assert(rows.length===1&&/^\d+ m remaining$/.test(rows[0].slice(start.length)),key);
      image(folder,key,'stages-'+key);
      return [key,parseInt(rows[0].slice(start.length),10)];
    })};
  }
  for(const key of ['JOTR-01-Middle','AMBO-04-Middle','KELS-06-Middle','ARTD-08-Middle']){
    image('Tour',key+'-HUD','stages-'+key+'-HUD',94);
  }
}
if(kind==='all'||kind==='weather')for(const code of grid)for(const suffix of ['grid','grid-local'])image('Grid',code+'-'+suffix);
if(kind==='all'||kind==='plans')for(const code of Object.keys(plans))image('Plan',code+'-Plan',undefined,94);
if(kind==='all'||kind==='starts'){
  for(const code of ['JOTR','AMBO','KELS','ARTD']){
    const {atlas}=JSON.parse(readFileSync(join(here,'.work/paths',code+'.json')));
    const log=readFileSync(resolve(input,'Starts',code+'.log'),'utf8');
    assert(log.includes('PASS • '+atlas.stops.length+' '),code+' Explore verification');
    for(const stop of atlas.stops){
      const n=String(stop.i).padStart(2,'0');
      assert(log.includes(n+' • '+stop.name),code+' '+n+' '+stop.name);
      if(code==='JOTR'&&[0,20].includes(stop.i))image('Settled',code+'-'+stop.i+'-Drive',code+'-'+stop.i);
      else image('Starts/'+code,n+'-Drive',code+'-'+stop.i);
    }
  }
}
if(kind==='all'||kind==='archive'){
  // The first four trip films use variable-length shots and predate
  // RaceSound. Bind the new Watch logs to the reviewed movie bytes.
  const reels={};
  for(const [key,slug] of Object.entries({ridge:'blue-ridge',island:'island-time',texas:'far-west-texas',canyon:'grand-canyon-country'})){
    const cuts=JSON.parse(readFileSync(resolve(input,'Archive',key,'film-map.json')));
    assert.equal(cuts.length,4);
    assert.equal(cuts.flatMap(t=>t.metres).length,key==='canyon'?720:600);
    const sha256=createHash('sha256').update(readFileSync(join(here,'movies',slug+'.mp4'))).digest('hex');
    reels[slug]={sha256,cuts};
  }
  writeFileSync(join(here,'measurements/course-archive.json'),JSON.stringify({revision,reels})+'\n');
}
if(kind==='all'||kind==='films'){
  const stations={},quality={};
  for(const name of ['ROMO','WHSA','YELL','ACAD','MORA','LAVO','Mojave']){
    const log=JSON.parse(readFileSync(resolve(input,'Films',name,name+'.json')));
    assert.equal(log.length,name==='Mojave'?720:360,name);
    const slug=name==='Mojave'?'mojave-madness':name.toLowerCase();
    const encoded=readFileSync(join(here,'movies',slug+'.mp4'));
    const minimum=(ext,field,limit)=>{
      const source=readFileSync(join(here,'.work','course-'+slug+'.'+ext),'utf8');
      const rows=source.trim().split('\n');
      assert.equal(rows.length,log.length,slug+' '+ext+' frames');
      const values=rows.map((row,i)=>{
        assert(row.startsWith('n:'+(i+1)+' '),slug+' '+ext+' frame '+i);
        const value=Number(row.split(field+':')[1].split(' ')[0]);
        assert(Number.isFinite(value)&&value>=limit,slug+' '+field+' '+(i+1));
        return value;
      });
      return Math.min(...values);
    };
    quality[slug]={sha256:createHash('sha256').update(encoded).digest('hex'),frames:log.length,
      minPSNR_Y:minimum('psnr','psnr_y',38),minSSIM:minimum('ssim','All',.96)};
    stations[name]=log.map(([m],i)=>{
      const d=+m.toFixed(2);
      assert(d>=0&&(i%180===0||d>+log[i-1][0].toFixed(2)),name+' frame '+(i+1));
      return d;
    });
  }
  writeFileSync(join(here,'measurements/course-films.json'),JSON.stringify({revision,quality,stations})+'\n');
}
console.log('Verified '+tasks.length+' originals at 3840 × 2160');
const run=promisify(execFile);
let n=0;
async function work(){
  while(tasks.length){
    const {file,dest,quality}=tasks.shift();
    await run('cwebp',['-quiet','-m','5','-sharp_yuv','-metadata','icc','-q',String(quality),file,'-o',dest+'.tmp']);
    renameSync(dest+'.tmp',dest);
    if(++n%20===0)console.log(n+' exported');
  }
}
await Promise.all([work(),work(),work()]);
if(Object.keys(views).length)writeFileSync(join(here,'measurements/course-frames.json'),JSON.stringify({revision,views},null,2)+'\n');
console.log('Finished '+n+' plates');
