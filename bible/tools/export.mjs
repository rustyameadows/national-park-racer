// Convert the frames selected for publication without committing the test runs.
import {existsSync, mkdirSync, openSync, readSync, closeSync, renameSync} from 'node:fs';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {fileURLToPath} from 'node:url';
const exec = promisify(execFile);
process.chdir(fileURLToPath(new URL('..', import.meta.url)));
const list = process.argv.slice(2);
if (!list.length) throw new Error('Supply one or more capture groups.');
const groups = {
  ridge:[
    'Stages/SHEN-02-Middle-HUD','Stages/ABBT-02-Middle-HUD','Stages/LINN-04-Entry','Stages/GRSM-01-Middle-HUD',
    'SMKY/Letter','SMKY/Found','SMKY/Returned','ABBT/ABBT-Stamp','LINN/05-HUD','Split-LINN-Separated','SHEN/04-View','SHEN/02-Road-Local','ABBT/01-Road-Golden','LINN/00-Road-Rain','SMKY/09-Road-Local'],
  racefilm: ['JOTR','YOSE'],
  field: ['face','fork','moki','sand-road','sand-above','jump-road','jump-above','ambo','kels','artd'],
  study: ['day','golden','night','cases','assignments'],
  tricks: ['salute','roll','flip','short'].flatMap(move=>[move+'-air',move+'-land']),
  cover: ['JOTR-314-1','JOTR-435-0','ACAD-720-0','BRCA-1-0','MORA-314-0','YOSE-314-1','ACAD-720-1','BRCA-435-0','YOSE-720-0'],
  races: ['JOTR', 'OLYM', 'YOSE', 'BRCA', 'ROMO', 'WHSA', 'GRSM', 'YELL', 'ACAD', 'REDW', 'MORA', 'LAVO', 'SUCR', 'AMBO', 'KELS', 'ARTD', 'SHEN', 'ABBT', 'LINN'].map(c=>c+'-motion').concat('JOTR-grid','JOTR-pins','JOTR-power','JOTR-catch','ACAD-grid','MORA-grid','BRCA-grid'),
  weather: ['GRSM-motion','ACAD-motion','MORA-motion','JOTR-motion','WHSA-motion','OLYM-motion'],
  freestyle: ['01-Air','02-Skull-Rock-Gap','03-Freeze','04-Barrel-Roll'],
  menus: ['Desk','Drivers','Controls','Controller','Zero 2','Zero 2 controls','Zero 2 camera','Settings','Race setup','Items','Two controllers','4K Settings','United States','Quick Race','Split setup','Shared keyboard','Results','Activities','Passport','amboy-crater-Stage','amboy-crater-Region', 'Explore areas',
    'SHEN Record','ABBT Arrival','LINN Arrival','SMKY Visit','GRSM Split record',
    ...['skyline-drive','peaks-of-otter','linn-cove-viaduct','great-smoky-mountains'].flatMap(x=>[x+'-Stage',x+'-Region']), ...Array.from({length:10},(_,i)=>'Trip '+String(i+1).padStart(2,'0'))],
  split: ['Split-Grid','Split-Golden','Split-Day','Split-Finish','Split-Rain','Split-FirstFinish'],
  places: ['JOTR-Journal','JOTR-Drive','JOTR-Find','JOTR-Return','JOTR-Map','JUMB-Drive','OLYM-Find','OLYM-Return','YOSE-Return','SKUL-Drive'],
  utah: ['00-View','00-HUD','00-Atlas','01-View','02-View','03-View','08-View','Cedar-Passport','Rooster-Roll'],
  flight: ['JUMB-Air','SKUL-Air','VOGS-Air','YOSE-Air','OLYM-Air','JOTR-Foot','JOTR-Cockpit','JOTR-Compact-drive','JOTR-Compact-flight','YOSE-Ground','OLYM-Ground','JUMB-Ground'],
  studio: ['maple','june','gus','pip','vega','dash','fern','riff','mica','kip','scout','rio'].flatMap(name=>['hero','face','front','side','rear','cab','win','pass'].map(angle=>name+'-'+angle)).concat('maple-wheel','maple-badge')
};
let jobs=list.flatMap(group=>{
  if (!(group in groups)) throw new Error(group);
  return groups[group].map(name=>[group,name]);
});
let done=0;
async function worker(){
  while(jobs.length){
    const [group,name]=jobs.shift();
    // Read BlueRidge4K.sh output directly, retaining the book's stable image names.
    let source=name;
    if(group==='ridge'){
      if(name.startsWith('Split-'))source='Split/'+name;
      else if(/^SMKY\/(Letter|Found|Returned)$/.test(name))source=name.replace('SMKY/','SMKY-ranger/');
    }
    const from=(process.env.PARKBOUND_CAPTURES??'.work')+'/'+(['cover','study','tricks','field'].includes(group)?'studio':group)+'/'+source+'.png';
    const to='assets/'+group+'/'+name.replaceAll('/','-').toLowerCase().replaceAll(' ','-')+'.webp';
    if(existsSync(to) && !process.env.REFRESH) continue;
    const fd=openSync(from,'r'),header=Buffer.alloc(24);
    readSync(fd,header,0,24,0);closeSync(fd);
    if(header.readUInt32BE(16)!==3840||header.readUInt32BE(20)!==2160)throw new Error('Not 4K: '+from);
    mkdirSync('assets/'+group,{recursive:true});
    const quality = group==='menus' || group==='cover' || name==='JOTR-grid' ? 91 : 87;
    await exec('cwebp',['-quiet','-sharp_yuv','-metadata','icc','-m','5','-q',String(quality),from,'-o',to+'.tmp']);
    renameSync(to+'.tmp',to);
    if (++done%10===0) console.log(done, to);
  }
}
await Promise.all([worker(),worker(),worker()]);
console.log('Published frames',done);
