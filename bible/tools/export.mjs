// Convert the frames selected for publication without committing the test runs.
import {readFileSync, existsSync, mkdirSync, openSync, readSync, closeSync, renameSync} from 'node:fs';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {angles} from '../src/island-angles.mjs';
import {fileURLToPath} from 'node:url';
const exec = promisify(execFile);
process.chdir(fileURLToPath(new URL('..', import.meta.url)));
const list = process.argv.slice(2);
if (!list.length) throw new Error('Supply one or more capture groups.');
// From the Island Time 4K pass. The comparison cameras live in
// measurements/island-views.json and use the same region renderer.
const views=Object.fromEntries(angles.map(({frame,file})=>[frame,file]));
const plans=JSON.parse(readFileSync('measurements/island-plans.json','utf8'));
const {views:tour}=JSON.parse(readFileSync('measurements/island-frames.json','utf8'));
const {views:bend}=JSON.parse(readFileSync('measurements/bend-frames.json','utf8'));
const {views:arizona}=JSON.parse(readFileSync('measurements/canyon-frames.json','utf8'));
const {views:coast}=JSON.parse(readFileSync('measurements/california-frames.json','utf8'));
const {views:stairs}=JSON.parse(readFileSync('measurements/staircase-frames.json','utf8'));
const {views:county}=JSON.parse(readFileSync('measurements/mesa-frames.json','utf8'));
const {views:sierra}=JSON.parse(readFileSync('measurements/sierra-frames.json','utf8'));
const {views:passage}=JSON.parse(readFileSync('measurements/passage-frames.json','utf8'));
const groups = {
  sierra:[
    'YOSE-View-421','YOSE-View-1007',
    ...Object.keys(sierra).flatMap(code=>[code+'-Grid',code+'-Grid-Local',code+'-Plan']),
    ...Object.values(sierra).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    'Stages/SEQU-01-Middle-HUD','Stages/KICA-03-Middle-HUD','Stages/YOSE-05-Middle-HUD','Stages/TIOG-04-Middle-HUD',
    ...['SEQU-Grove','SEQU-Meadow','SEQU-Approach','SEQU-Trunk','SEQU-Cleared','KICA-Zumwalt','KICA-Sentinel','KICA-Fork','TIOG-Grass','TIOG-River','TIOG-Dana'].flatMap(key=>['Stages/'+key,'Stages/'+key+'-Drive']),
    'Split-SEQU-Lead','Split-KICA-Separated','Split-YOSE-Lap','Split-TIOG-FirstFinish',
    ...['SEQU','KICA','TIOG'].flatMap(code=>[17,18,19].map(i=>'Angles/'+code+'/'+i+'-View')),
    ...['00-Atlas','00-Road-Local','00-Vista-Golden','07-Vista-Golden','07-Vista-Night','01-Walk','04-Walk','07-Walk','10-Walk','13-Guide','14-Guide','15-Guide','SEQU-Stamp','SEQU-Passport','Letter','Found','Returned'].map(key=>'SEQU/'+key),
    ...['00-Road-Local','01-Walk','03-Walk','06-Walk','09-Walk','13-Guide','14-Guide','16-Guide'].map(key=>'KICA/'+key),
    ...['00-Road-Local','02-Walk','05-Walk','10-Walk','12-Walk','13-Guide','14-Guide','15-Guide'].map(key=>'TIOG/'+key)
  ],
  passage:[
    ...Object.keys(passage).flatMap(code=>[code+'-Grid',code+'-Grid-Local',code+'-Plan']),
    ...Object.values(passage).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    'Stages/DIAB-01-Middle-HUD','Stages/DECP-07-Middle-HUD','Stages/EBEY-04-Middle-HUD','Stages/OLYM-01-Middle-HUD',
    ...['DIAB-Dam','DIAB-Arm','DIAB-Overlook','DECP-Canoe','DECP-Long','DECP-Lake','EBEY-Bluff','EBEY-Beach','EBEY-Farm'].flatMap(key=>['Stages/'+key,'Stages/'+key+'-Drive']),
    'Stages/DECP-Island','Stages/EBEY-Flag','Split-DIAB-Lead','Split-DECP-Separated','Split-EBEY-Lap','Split-OLYM-FirstFinish',
    ...['Solo-00-HUD','Solo-05','Solo-09','Solo-14-HUD','Pair-01','Pair-04-HUD'].map(key=>'Crossing/'+key),
    'Angles/DIAB/17-View','Angles/DIAB/18-View','Angles/DECP/17-View','Angles/DECP/18-View','Angles/EBEY/17-View','Angles/EBEY/18-View',
    ...['00-Atlas','00-Road-Local','00-Vista-Golden','03-Walk','04-Walk','06-Vista-Golden','10-Walk','10-Vista-Golden','13-Guide','14-Guide','DIAB-Stamp','DIAB-Passport','Letter','Found','Returned'].map(key=>'DIAB/'+key),
    ...['00-Road-Local','00-Vista-Golden','02-Walk','03-Walk','05-Vista-Golden','07-Vista-Golden','09-Walk','13-Guide','16-Guide'].map(key=>'DECP/'+key),
    ...['00-Road-Local','03-Vista-Golden','04-Walk','06-Walk','10-Vista-Golden','11-Walk','11-Vista-Night','12-Walk','13-Guide','14-Guide','15-Guide'].map(key=>'EBEY/'+key)
  ],
  mesa:[
    ...Object.keys(county).flatMap(code=>[code+'-Grid',code+'-Grid-Local',code+'-Plan']),
    ...Object.values(county).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    'Stages/GOOS-01-Middle-HUD','Stages/VALL-01-Middle-HUD','Stages/MOKI-08-Middle-HUD','Stages/NABR-02-Middle-HUD',
    ...['GOOS-Overlook','GOOS-Rim','VALL-Castle','VALL-Shelf','MOKI-FirstTurn','MOKI-Valley','MOKI-Cap','NABR-Sipapu','NABR-Kachina','NABR-Owachomo']
      .flatMap(key=>['Stages/'+key,'Stages/'+key+'-Drive']),
    'Stages/NABR-Flag','Split-GOOS-Lead','Split-VALL-Separated','Split-MOKI-Separated','Split-NABR-FirstFinish',
    ...['Camp','Tent','Lantern','Pan','Horizon','Rim','Sunrise','Above'].map(key=>'GOOS-Dawn/'+key),
    ...['Tent','Lantern','Horizon','Sunrise'].map(key=>'NABR-Dawn/'+key),
    'Angles/GOOS/18-View','Angles/VALL/18-View','Angles/MOKI/18-View','Angles/NABR/18-View','Angles/NABR/19-View',
    ...['00-Atlas','00-Walk','00-Road-Local','00-Vista-Golden','09-Walk','09-Vista-Golden','10-Vista-Golden','13-Guide','16-Guide','GOOS-Stamp','GOOS-Passport','Letter','Found','Returned'].map(key=>'GOOS/'+key),
    ...['00-Road-Local','00-Walk','00-Vista-Golden','05-Walk','07-Vista-Golden','11-Vista-Golden','14-Guide','16-Guide'].map(key=>'VALL/'+key),
    ...['00-Road-Local','00-Walk','00-Vista-Golden','03-Walk','04-Vista-Golden','11-Walk','13-Guide','14-Guide','15-Guide'].map(key=>'MOKI/'+key),
    ...['00-Road-Local','00-Vista-Golden','02-Walk','03-Walk','03-Vista-Golden','05-Vista-Golden','08-Vista-Golden','11-Walk','11-Vista-Golden','11-Vista-Night','13-Guide','15-Guide'].map(key=>'NABR/'+key)
  ],
  staircase:[
    ...Object.keys(stairs).flatMap(code=>[code+'-Grid',code+'-Grid-Local']),
    'Stages/BRCA-01-Middle-HUD','Stages/HOGB-08-Middle-HUD','Stages/LCYN-02-Middle-HUD','Stages/BURR-06-Middle-HUD',
    ...['HOGB-River','HOGB-Crest','LCYN-Narrows','LCYN-Wingate','BURR-Lip','BURR-Return','BURR-Shelf']
      .flatMap(key=>['Stages/'+key,'Stages/'+key+'-Drive']),
    'Stages/BURR-Fold','Stages/BURR-Flag','Stages/BURR-Climb','Fold/BURR-TwoTurns',
    'Split-BRCA-Lap','Split-HOGB-Separated','Split-LCYN-Separated','Split-BURR-FirstFinish',
    ...['Camp','Tent','Lantern','Pan','Horizon','Henry','Pennell','Sunrise','Morning','Above'].map(key=>'Dawn/'+key),
    'AMPH/00-Atlas','AMPH/01-Walk','AMPH/01-Vista-Golden','AMPH/09-Vista-Golden','AMPH/10-Vista-Golden','AMPH/07-Vista-Golden','AMPH/06-Road-Local','AMPH/13-Guide','AMPH/15-Guide',
    'AMPH/AMPH-Stamp','AMPH/AMPH-Passport','AMPH/Letter','AMPH/Found','AMPH/Returned',
    'HOGB/01-Vista-Golden','HOGB/05-Walk','HOGB/06-Walk','HOGB/12-Vista-Golden','HOGB/08-Road-Local','HOGB/09-Vista-Golden','HOGB/13-Guide','HOGB/16-Guide',
    'LCYN/03-Walk','LCYN/08-Vista-Golden','LCYN/17-Vista-Golden','LCYN/04-Vista-Golden','LCYN/08-Walk','LCYN/08-Vista-Night','LCYN/00-Road-Local','LCYN/13-Guide','LCYN/15-Guide',
    'BURR/04-Walk','BURR/06-Road-Local','BURR/06-Vista-Golden','BURR/14-Guide','BURR/16-Guide',
    ...Object.values(stairs).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    ...Object.keys(stairs).map(code=>code+'-Plan')
  ],
  california:[
    ...Object.keys(coast).flatMap(code=>[code+'-Grid',code+'-Grid-Local']),
    'Stages/REDW-01-Middle-HUD','Stages/MEND-02-Middle-HUD','Stages/PSUR-06-Middle-HUD','Stages/LEOC-10-Middle-HUD',
    'Stages/MEND-Bluff','Stages/MEND-Bluff-Drive','Stages/PSUR-Bixby','Stages/PSUR-Bixby-Drive','Stages/PSUR-Rocky','Stages/PSUR-River',
    'Stages/LEOC-Deck','Stages/LEOC-Approach','Stages/LEOC-Underpass','Stages/LEOC-Ocean','Stages/LEOC-Point','Stages/LEOC-Point-Drive','Stages/LEOC-Flag','Stages/LEOC-Beach',
    'Split-MEND-Lap','Split-LEOC-Separated','Split-LEOC-FirstFinish',
    'BALD/00-Atlas','BALD/02-Vista-Golden','BALD/02-Walk','BALD/11-Guide','BALD/12-Guide','BALD/06-Vista-Golden',
    'BALD/BALD-Stamp','BALD/Letter','BALD/Found','BALD/Returned','BALD/04-Road-Local',
    'MEND/14-Vista-Golden','MEND/03-Walk','MEND/12-Guide','MEND/05-Road-Local',
    'PSUR/10-Walk','PSUR/16-Guide','PSUR/11-Vista-Night','PSUR/11-Vista-Golden','PSUR/09-Road-Local',
    'LEOC/10-Walk','LEOC/12-Walk','LEOC/15-Guide','LEOC/10-Vista-Golden','LEOC/08-Road-Local',
    ...Object.values(coast).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    ...Object.keys(coast).map(code=>code+'-Plan')
  ],
  canyon:[
    'Approach',
    'Stages/WACA-01-Middle-HUD','Stages/SUCR-04-Middle-HUD','Stages/WUPA-06-Middle-HUD','Stages/GRCA-07-Middle-HUD',
    'Stages/SUCR-Grid','Stages/GRCA-Flag','Stages/GRCA-Climb','Stages/GRCA-Rim','Split-WUPA-Separated','Split-GRCA-FirstFinish',
    'WACA/00-Atlas','WACA/11-Guide','WACA/WACA-Stamp','WACA/Letter','WACA/Found','WACA/Returned','WACA/04-Road-Local','BONI/09-Road-Local','WUPA/05-Road-Local','GRCA/03-Road-Local',
    'WACA/09-Vista-Golden','WACA/09-Walk','BONI/04-Walk','BONI/07-Vista-Golden','BONI/14-Guide',
    'WUPA/07-Vista-Golden','WUPA/14-Guide','GRCA/14-Guide','GRCA/09-Walk','GRCA/10-Walk','GRCA/10-Vista-Night',
    ...Object.values(arizona).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    ...Object.keys(arizona).map(code=>code+'-Plan')
  ],
  texas:[
    'Stages/BOQU-01-Middle-HUD','Stages/CHIS-05-Middle-HUD','Stages/ROSS-04-Middle-HUD','Stages/ELEN-03-Middle-HUD',
    'BOQU/00-Atlas','BOQU/11-Guide','BOQU/BOQU-Stamp','BOQU/Letter','BOQU/Found','BOQU/Returned','BOQU/04-Road-Local','Split-ELEN-Separated',
    'CHIS/01-Road-Local','ROSS/03-Road-Local','ELEN/06-Road-Local',
    'BOQU/07-Vista-Golden','CHIS/03-Vista-Golden','ROSS/01-Vista-Golden','ELEN/06-Vista-Golden','ELEN/04-Vista-Night',
    ...Object.values(bend).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    ...Object.keys(bend).map(code=>code+'-Plan')
  ],
  island:[
    'Stages/AKAK-05-Middle-HUD','Stages/HILO-03-Middle-HUD','Stages/HAVO-05-Middle-HUD','Stages/COCR-03-Middle-HUD',
    'AKAK/Letter','AKAK/Found','AKAK/Returned','AKAK/01-HUD','COCR/00-HUD','COCR/COCR-Stamp','Split-COCR-Separated',
    'AKAK/04-Road-Local','HILO/00-Road-Local','HAVO/03-Road-Local','COCR/07-Road-Local',
    ...Object.values(tour).flatMap(({frames})=>frames.map(([name])=>'Stages/'+name)),
    'COCR/08-Vista-Golden','HILO/00-Atlas',...Object.keys(views),...Object.keys(plans).map(code=>code+'-Plan')
  ],
  ridge:[
    'Stages/SHEN-02-Middle-HUD','Stages/ABBT-02-Middle-HUD','Stages/LINN-04-Entry','Stages/GRSM-01-Middle-HUD',
    'SMKY/Letter','SMKY/Found','SMKY/Returned','ABBT/ABBT-Stamp','LINN/05-HUD','Split-LINN-Separated','SHEN/04-View','SHEN/02-Road-Local','ABBT/01-Road-Golden','LINN/00-Road-Rain','SMKY/09-Road-Local'],
  racefilm: ['JOTR','YOSE'],
  field: ['face','fork','moki','sand-road','sand-above','jump-road','jump-above','ambo','kels','artd'],
  study: ['day','golden','night','cases','assignments'],
  tricks: ['salute','roll','flip','short'].flatMap(move=>[move+'-air',move+'-land']),
  cover: ['JOTR-314-1','JOTR-435-0','ACAD-720-0','BRCA-1-0','MORA-314-0','YOSE-314-1','ACAD-720-1','BRCA-435-0','YOSE-720-0'],
  races: ['JOTR', 'OLYM', 'YOSE', 'BRCA', 'ROMO', 'WHSA', 'GRSM', 'YELL', 'ACAD', 'REDW', 'MORA', 'LAVO', 'SUCR', 'AMBO', 'KELS', 'ARTD', 'SHEN', 'ABBT', 'LINN', 'AKAK', 'HILO', 'HAVO', 'COCR', 'BOQU', 'CHIS', 'ROSS', 'ELEN', 'WACA', 'WUPA', 'GRCA', 'MEND', 'PSUR', 'LEOC', 'HOGB', 'LCYN', 'BURR', 'GOOS', 'VALL', 'MOKI', 'NABR', 'DIAB', 'DECP', 'EBEY', 'SEQU', 'KICA', 'TIOG'].map(c=>c+'-motion').concat('JOTR-grid','JOTR-pins','JOTR-power','JOTR-catch','ACAD-grid','MORA-grid','BRCA-grid'),
  weather: ['GRSM-motion','ACAD-motion','MORA-motion','JOTR-motion','WHSA-motion','OLYM-motion'],
  freestyle: ['01-Air','02-Skull-Rock-Gap','03-Freeze','04-Barrel-Roll'],
  menus: ['Desk','Drivers','Controls','Controller','Zero 2','Zero 2 controls','Zero 2 camera','Settings','Race setup','Items','Two controllers','4K Settings','United States','Quick Race','Split setup','Shared keyboard','Results','Activities','Passport','amboy-crater-Stage','amboy-crater-Region', 'Explore areas',
    'JOTR Record','AMBO Arrival','ARTD Split record',
    'High Sierra Stamps','SEQU Record','KICA Arrival','YOSE Visit','TIOG Arrival','TIOG Split record',
    ...['sequoia','kings-canyon','tioga-pass'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'Pacific Passage Stamps','DIAB Record','DECP Arrival','EBEY Visit','OLYM Arrival','OLYM Split record',
    ...['diablo-lake','deception-pass','ebeys-landing'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'Canyon Country Stamps','GOOS Record','VALL Arrival','MOKI Explore','NABR Arrival','NABR Split record',
    ...['goosenecks','valley-of-the-gods','moki-dugway','natural-bridges'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'Staircase Stamps','BRCA Record','HOGB Arrival','LCYN Explore','BURR Arrival','BURR Split record',
    ...['bryce-canyon','hogback','long-canyon','burr-trail-switchbacks'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'REDW Record','MEND Arrival','PSUR Explore','LEOC Arrival','LEOC Split record',
    ...['redwood','mendocino-headlands','point-sur','leo-carrillo'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'WACA Record','SUCR Arrival','WUPA Explore','GRCA Arrival','GRCA Split record',
    ...['walnut-canyon','sunset-crater','wupatki','grand-canyon-south-rim'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'BOQU Record','CHIS Arrival','ROSS Explore','ELEN Arrival','ELEN Split record',
    ...['boquillas-canyon','chisos-basin','ross-maxwell','santa-elena-canyon'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'AKAK Record','HILO Arrival','HAVO Arrival','COCR Visit','COCR Split record',
    ...['akaka-falls','hilo-bay','hawaii-volcanoes','chain-of-craters'].flatMap(x=>[x+'-Stage',x+'-Region']),
    'SHEN Record','ABBT Arrival','LINN Arrival','SMKY Visit','GRSM Split record',
    ...['skyline-drive','peaks-of-otter','linn-cove-viaduct','great-smoky-mountains'].flatMap(x=>[x+'-Stage',x+'-Region']), ...Array.from({length:10},(_,i)=>'Trip '+String(i+1).padStart(2,'0'))],
  split: ['Split-Grid','Split-Golden','Split-Day','Split-Finish','Split-Rain','Split-FirstFinish'],
  places: ['JOTR-Journal','JOTR-Drive','JOTR-Find','JOTR-Return','JOTR-Map','JUMB-Drive','OLYM-Find','OLYM-Return','YOSE-Return','SKUL-Drive'],
  utah: ['00-View','00-HUD','00-Atlas','01-View','02-View','03-View','08-View','Cedar-Passport','Rooster-Roll'],
  flight: ['JUMB-Air','SKUL-Air','VOGS-Air','YOSE-Air','OLYM-Air','JOTR-Foot','JOTR-Cockpit','JOTR-Compact-drive','JOTR-Compact-flight','YOSE-Ground','OLYM-Ground','JUMB-Ground'],
  records: ['canyon-country-bests','canyon-country-solo-best','canyon-country-split-best'],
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
    // Read the regional passes directly, retaining the book's stable image names.
    let source=name;
    if(group==='ridge'||group==='island'||group==='texas'||group==='canyon'||group==='california'||group==='staircase'||group==='sierra'||group==='passage'||group==='mesa'){
      if(name.startsWith('Split-'))source='Split/'+name;
      else if(/^(SMKY|AKAK|BOQU|WACA|BALD|AMPH|SEQU|DIAB|GOOS)\/(Letter|Found|Returned)$/.test(name))source=name.replace('/','-ranger/');
    }
    const islandRace=group==='races' && /^(AKAK|HILO|HAVO|COCR)-motion$/.test(name);
    const sierraRace=group==='races' && /^(SEQU|KICA|TIOG|YOSE)-motion$/.test(name);
    const passageRace=group==='races' && /^(DIAB|DECP|EBEY|OLYM)-motion$/.test(name);
    const mesaRace=group==='races' && /^(GOOS|VALL|MOKI|NABR)-motion$/.test(name);
    const staircaseRace=group==='races' && /^(BRCA|HOGB|LCYN|BURR)-motion$/.test(name);
    const californiaRace=group==='races' && /^(REDW|MEND|PSUR|LEOC)-motion$/.test(name);
    const canyonRace=group==='races' && /^(WACA|SUCR|WUPA|GRCA)-motion$/.test(name);
    const texasRace=group==='races' && /^(BOQU|CHIS|ROSS|ELEN)-motion$/.test(name);
    const base=process.env.PARKBOUND_CAPTURES??'.work';
    let folder=base+'/'+(['cover','study','tricks','field'].includes(group)?'studio':group);
    if(group==='menus' && process.env.PARKBOUND_MENUS)folder=process.env.PARKBOUND_MENUS;
    if(group==='sierra'||sierraRace||group==='passage'||passageRace){
      folder=group==='sierra'||sierraRace?(process.env.PARKBOUND_SIERRA??base+'/sierra'):(process.env.PARKBOUND_PASSAGE??base+'/passage');
      if(sierraRace||passageRace)folder+='/Profile';
      if((group==='sierra'||group==='passage') && /^[A-Z]{4}-Grid(-Local)?$/.test(name)){
        folder+=name.endsWith('-Local')?'/Forecast':'/Profile';
        source=name.slice(0,4)+'-grid';
      }
      if(name.endsWith('-Plan')||name.startsWith('YOSE-View-'))folder+='/Plans';
    }
    if(group==='staircase'||staircaseRace||group==='mesa'||mesaRace){
      folder=group==='mesa'||mesaRace?(process.env.PARKBOUND_MESA??base+'/mesa'):(process.env.PARKBOUND_STAIRCASE??base+'/staircase');
      if(staircaseRace||mesaRace)folder+='/Profile';
      if((group==='staircase'||group==='mesa') && /^[A-Z]{4}-Grid(-Local)?$/.test(name)){
        folder+=name.endsWith('-Local')?'/Forecast':'/Profile';
        source=name.slice(0,4)+'-grid';
      }
      if(name.endsWith('-Plan'))folder+='/Plans';
    }
    if(group==='california'||californiaRace){
      folder=process.env.PARKBOUND_CALIFORNIA??base+'/california';
      if(californiaRace)folder+='/Profile';
      if(group==='california' && /^[A-Z]{4}-Grid(-Local)?$/.test(name)){
        folder+=name.endsWith('-Local')?'/Forecast':'/Profile';
        source=name.slice(0,4)+'-grid';
      }
      if(name.endsWith('-Plan'))folder=process.env.PARKBOUND_CALIFORNIA_PLANS??folder+'/Plans';
    }
    if(group==='canyon'||canyonRace){
      folder=process.env.PARKBOUND_CANYON??base+'/canyon';
      if(canyonRace)folder+='/Profile';
      if(name.endsWith('-Plan'))folder=process.env.PARKBOUND_CANYON_PLANS??folder+'/Plans';
    }
    if(group==='texas'||texasRace){
      folder=process.env.PARKBOUND_TEXAS??base+'/texas';
      if(texasRace)folder+='/Profile';
      if(name.endsWith('-Plan'))folder=process.env.PARKBOUND_BEND_PLANS??folder+'/Plans';
    }
    if(group==='island'||islandRace){
      folder=process.env.PARKBOUND_ISLAND??base+'/island';
      if(islandRace)folder+='/Profile';
      if(name.endsWith('-Plan'))folder=process.env.PARKBOUND_PLANS??folder+'/Plans';
      if(Object.hasOwn(views,name)){
        folder=process.env.PARKBOUND_ANGLES??folder+'/Angles';
        source=views[name];
      }
    }
    const from=folder+'/'+source+'.png';
    const to='assets/'+group+'/'+name.replaceAll('/','-').toLowerCase().replaceAll(' ','-')+'.webp';
    if(existsSync(to) && !process.env.REFRESH) continue;
    if(group==='menus' && process.env.REFRESH==='arrivals' && !/ (Arrival|Visit)$/.test(name))continue;
    if(group==='menus' && process.env.REFRESH==='trips' && !/^Trip \d{2}$/.test(name))continue;
    if(group==='menus' && process.env.REFRESH==='mojave' &&
       !/^(JOTR Record|AMBO Arrival|ARTD Split record|Trip 01)$/.test(name))continue;
    if(group==='races' && process.env.REFRESH==='sierra' && !sierraRace)continue;
    if(group==='menus' && process.env.REFRESH==='sierra' &&
       !/^(High Sierra Stamps|SEQU |KICA |YOSE |TIOG |sequoia-|kings-canyon-|tioga-pass-|Trip 08$|United States$|Quick Race$|Explore areas$|Passport$)/.test(name))continue;
    if(group==='races' && process.env.REFRESH==='passage' && !passageRace)continue;
    if(group==='menus' && process.env.REFRESH==='passage' &&
       !/^(Pacific Passage Stamps|DIAB |DECP |EBEY |OLYM |diablo-lake-|deception-pass-|ebeys-landing-|Trip 05$|United States$|Quick Race$|Explore areas$|Passport$)/.test(name))continue;
    if(group==='menus' && process.env.REFRESH==='mesa' &&
       !/^(Canyon Country Stamps|GOOS |VALL |MOKI |NABR |goosenecks-|valley-of-the-gods-|moki-dugway-|natural-bridges-|Trip 03$|United States$|Quick Race$|Explore areas$|Passport$)/.test(name))continue;
    if(group==='menus' && process.env.REFRESH==='staircase' &&
       !/^(Staircase Stamps|BRCA |HOGB |LCYN |BURR |bryce-canyon-|hogback-|long-canyon-|burr-trail-switchbacks-|Trip 04$|United States$|Quick Race$|Explore areas$|Passport$)/.test(name))continue;
    if(group==='races' && process.env.REFRESH==='mesa' && !mesaRace)continue;
    if(group==='races' && process.env.REFRESH==='staircase' && !staircaseRace)continue;
    if(group==='menus' && process.env.REFRESH==='california' &&
       !/^(REDW |MEND |PSUR |LEOC |redwood-|mendocino-headlands-|point-sur-|leo-carrillo-|Trip 02$|United States$|Quick Race$|Explore areas$|Passport$)/.test(name))continue;
    if(group==='races' && process.env.REFRESH==='island' && !islandRace)continue;
    if(group==='races' && process.env.REFRESH==='california' && !californiaRace)continue;
    if(group==='races' && process.env.REFRESH==='canyon' && !canyonRace)continue;
    if(group==='races' && process.env.REFRESH==='texas' && !texasRace)continue;
    const fd=openSync(from,'r'),header=Buffer.alloc(24);
    readSync(fd,header,0,24,0);closeSync(fd);
    if(header.readUInt32BE(16)!==3840||header.readUInt32BE(20)!==2160)throw new Error('Not 4K: '+from);
    mkdirSync('assets/'+group,{recursive:true});
    const quality = group==='sierra'||sierraRace||group==='passage'||passageRace||group==='mesa'||mesaRace||group==='staircase'||staircaseRace||group==='california'||californiaRace||group==='canyon'||canyonRace ? 94 : group==='records' || group==='menus' || group==='cover' || name==='JOTR-grid' ? 91 : 87;
    await exec('cwebp',['-quiet','-sharp_yuv','-metadata','icc','-m','5',...(name==='Fold/BURR-TwoTurns'?['-lossless']:['-q',String(quality)]),from,'-o',to+'.tmp']);
    renameSync(to+'.tmp',to);
    if (++done%10===0) console.log(done, to);
  }
}
await Promise.all([worker(),worker(),worker()]);
console.log('Published frames',done);
