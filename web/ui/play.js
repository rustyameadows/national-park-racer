'use strict';
const $=id=>document.getElementById(id);
const icon=name=>'<svg aria-hidden="true"><use href="#'+name+'"/></svg>';
const parks={
 JOTR:['Joshua Tree','California','Hidden Valley'],OLYM:['Olympic','Washington','Hall of Mosses'],YOSE:['Yosemite','California','Cook’s Meadow Loop'],
 BRCA:['Bryce Canyon','Utah','Navajo Loop'],ROMO:['Rocky Mountain','Colorado','Bear Lake Loop'],WHSA:['White Sands','New Mexico','Dune Life Nature Trail'],
 GRSM:['Great Smoky Mountains','Tennessee','Fighting Creek Nature Trail'],YELL:['Yellowstone','Wyoming','Mud Volcano Trail'],ACAD:['Acadia','Maine','Great Head Trail'],
 REDW:['Redwood','California','Lady Bird Johnson Grove'],MORA:['Mount Rainier','Washington','Nisqually Vista'],LAVO:['Lassen Volcanic','California','Lily Pond & Reflection Lake'],SUCR:['Sunset Crater Volcano','Arizona','Lava Flow Trail']};
const crew=['Maple','June','Gus','Pip','Vega','Dash','Fern','Riff','Mica','Kip','Scout','Rio'];
const species=['Black bear','Jackrabbit','Bison','River otter','Raven','Pronghorn','Red fox','Raccoon','Desert tortoise','Mountain goat','Bobcat','Roadrunner'];
const openParks=['JOTR','OLYM','YOSE'];
const slug=tag=>parks[tag][0].toLowerCase().replaceAll(' ','-');
const params=new URLSearchParams(location.search);
const requested=(params.get('tag')||params.get('park')||location.hash.slice(1).split('/').pop()||'').toLowerCase();
const pref=(name,def)=>{try{return localStorage.getItem('pb.'+name)??def}catch{return def}};
const save=(name,value)=>{try{localStorage.setItem('pb.'+name,value)}catch{}};
let tag=Object.keys(parks).find(k=>[slug(k),k.toLowerCase()].includes(requested))||'JOTR';
let driver=Math.max(0,crew.indexOf(pref('driver','Maple')));
let mute=pref('mute','0')==='1';
const deviceTouch=navigator.maxTouchPoints>0||matchMedia('(pointer:coarse)').matches;
let touch=pref('touch','auto'),quality=pref('quality','auto'),weather=0,night=false,difficulty=1;
let playing=false,launching=false,mode='drive',ready=false,lastView='',lock=false,wasSound=false,activeSheet='';
const useTouch=()=>touch==='yes'||(touch==='auto'&&deviceTouch);
const updateAudio=()=>{
 $('volume').setAttribute('aria-label',mute?'Enable sound':'Mute');
 $('volume').innerHTML=icon(mute?'muted':'sound');
 if(playing)window.parkControl?.('mute',mute);
};
function toggleMute(){mute=!mute;save('mute',mute?'1':'0');updateAudio()}
function choose(k,update=true){
 tag=k;
 const [name,state,trail]=parks[tag],canVisit=openParks.includes(tag);
 $('panorama').style.backgroundImage='url(art/'+tag+(canVisit?'':'-race')+'.webp)';
 $('name').textContent=name;
 $('name').classList.toggle('long',name.length>12);
 $('state').textContent=state+(tag==='SUCR'?'  ·  National Monument':'  ·  National Park');
 $('trail').textContent=trail;
 $('launch').hidden=$('guide').hidden=!canVisit;
 $('race').className=canVisit?'glass':'primary';
 $('race').innerHTML=icon('flag')+(canVisit?'Race':'Start race');
 $('kart').style.visibility=canVisit?'visible':'hidden';
 $('kart').parentElement.style.visibility=canVisit?'visible':'hidden';
 $('places').innerHTML=openParks.map(code=>'<button class="placeCard" data-tag="'+code+'" aria-pressed="'+(tag===code)+'"><img src="art/'+code+'-thumb.webp" alt="">'+parks[code][0]+'</button>').join('')+'<button id="more" aria-pressed="'+!canVisit+'" class="placeCard more">'+icon('flag')+'All races</button>';
 $('more').onclick=()=>sheet('tracks');
 if(update)history.replaceState(null,'',location.pathname+'?park='+slug(tag));
 document.title=name+' · Play PARKBOUND';
}
function chooseDriver(i){
 driver=i;$('face').src='art/face_'+i+'.webp';$('who').textContent=crew[i];$('kart').src='art/kart_'+i+'.webp';
 $('driver').setAttribute('aria-label','Change driver, currently '+crew[i]);
}
const row=(name,action,ex='')=>'<div class="row"><div><strong>'+name+'</strong>'+(ex?'<small>'+ex+'</small>':'')+'</div>'+action+'</div>';
const select=(id,labels,value)=>'<select aria-label="'+id+'" id="'+id+'">'+Object.entries(labels).map(([key,v])=>'<option '+(String(value)===key?'selected':'')+' value="'+key+'">'+v+'</option>').join('')+'</select>';
const btn=(name,id)=>'<button id="'+id+'">'+name+'</button>';
function controls(){
 const list=(!playing||mode!=='race'?[
 ['Explore','W A S D','Drive, reverse or walk'],['Look around','Drag / arrows','Recenter with R'],['Walk or drive','V','Press Z for the driver’s view'],['Field map','M','Click to drop a pin. Right-click to travel.'],['Free camera','Tab','Move with WASD. Rise with E and lower with Q. Space marks a spot, Enter travels there.'],['Guided visit','G','Use Q and E to visit the next or previous stop. Enter takes control.'],['Save a postcard','P','Download the current view']]:[]).concat(!playing||mode==='race'?[
 ['Race','W A S D','Steer and accelerate, or use the arrow keys'],['Hop and drift','Space','Hold through a turn and release'],['Boost / item','Shift / E','Spend a charge or use a badge'],['Auto drive','Tab','Take over at any time'],['Pause / restart','P / R','']]:[]);
 return '<p class="subtle">Keyboard, gamepad or touch. On a phone, turn sideways for the widest view. Use the on-screen buttons to steer and drive, and drag the scene to look around in Explore.</p>'+list.concat([['Weather / night','F / N','Conditions are simulated.'],['Leave park','Esc','You can also use the game menu.']]).map(([n,k,e])=>row(n,'<kbd>'+k+'</kbd>',e)).join('');
}
function sheet(which){
 activeSheet=which;
 if(playing&&!$('sheet').open){release();window.parkControl?.('pause',true)}
 $('heading').textContent=({tracks:'Choose a race',drivers:'Choose your driver',controls:'Controls',settings:'Trip settings',pause:parks[tag][0],info:'About PARKBOUND'})[which];
 const box=$('body');let txt='';
 if(which==='tracks')txt='<div class="grid">'+Object.entries(parks).map(([k,p])=>'<button aria-pressed="'+(tag===k)+'" data-course="'+k+'" class="option"><img src="art/'+k+'-thumb.webp" alt="">'+p[0]+'<span>'+p[2]+'</span></button>').join('')+'</div>';
 if(which==='drivers')txt='<div class="grid">'+crew.map((n,i)=>'<button class="option cast" data-driver="'+i+'" aria-pressed="'+(driver===i)+'"><img src="art/face_'+i+'.webp" alt="">'+n+'<span>'+species[i]+'</span></button>').join('')+'</div>';
 if(which==='controls')txt=controls();
 if(which==='settings'){
  txt=row('Graphics',select('Graphics',{auto:'Auto',lite:'Lite',high:'Detailed'},quality),'Lite reduces resolution and shadows for slower devices.')+
  row('Touch controls',select('Touch',{auto:'Auto',yes:'Always',no:'Off'},touch))+
  row('Time of day',select('Time',['Day','Night'],+night))+row('Weather',select('Weather',['Fair','Local weather','Rain','Snow'],weather))+
  row('Rivals',select('Rivals',['Friendly','Rally','Expert'],difficulty))+
  row('Play offline',btn('Save park','savePark'),'Keep this park’s game files on this device.')+
  '<p id="cacheMsg" role="status" class="subtle"></p>'+row('PARKBOUND',btn('About','about'),'Park sources and credits');
 }
 if(which==='info')txt='<p class="subtle">An independent game inspired by visits to America’s national parks. Real mapped routes and elevation data inform the landscapes. Racing lines, weather, jumping, off-trail driving and scenery are game adaptations. Follow posted park rules when visiting in person.</p><p class="subtle">Terrain and mapping include USGS 3DEP and National Park Service data. <a href="sources.txt" target="_blank" rel="noopener">Park research and credits</a></p><p class="subtle">Built with <a href="Godot-Notices.txt" target="_blank">Godot Engine</a> and <a href="Lato-licence.txt" target="_blank">Lato</a>. The game stores your settings and reusable park files in this browser.</p>';
 if(which==='pause'){
  txt='<p class="subtle">'+parks[tag][2]+' &nbsp; · &nbsp; '+(mode==='race'?'Race':'Explore')+'</p>'+
  row('Sound',btn(mute?'Off':'On','toggleSound'))+row('Touch controls',select('Touch',{auto:'Auto',yes:'Always',no:'Off'},touch))+
  row('Display',btn(document.fullscreenElement?'Windowed':'Full screen','full'))+row('How to play',btn('Controls','keys'))+
  (mode==='race'?row('Race',btn('Restart','restart'))+row('Auto drive',btn('Switch','autoDrive')):row('Weather and time','<div>'+btn('Weather','rain')+' '+btn('Day / night','day')+'</div>'))+
  '<div class="actions"><button id="resume" class="primary">Resume</button><button id="return" class="glass">Leave park</button></div>';
 }
 box.innerHTML=txt;box.scrollTop=0;$('sheet').scrollTop=0;
 if(!$('sheet').open)$('sheet').showModal();
 const bind=(id,fn)=>{if($(id))$(id).onclick=fn};
 const pick=(id,fn)=>{if($(id))$(id).onchange=()=>fn($(id).value)};
 pick('Graphics',v=>{quality=v;save('quality',v)});
 pick('Touch',v=>{touch=v;save('touch',v);if(playing){window.parkControl('touch',useTouch());touchView(lastView,true)}});
 pick('Time',v=>night=v==='1');pick('Weather',v=>weather=+v);pick('Rivals',v=>difficulty=+v);
 bind('about',()=>sheet('info'));bind('keys',()=>sheet('controls'));bind('toggleSound',()=>{toggleMute();$('toggleSound').textContent=mute?'Off':'On'});
 bind('full',async()=>{try{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen();$('sheet').close()}catch{$('full').textContent='Unavailable'}});
 bind('resume',()=>$('sheet').close());bind('return',exit);
 for(const [control,key] of [['restart','R'],['autoDrive','Tab'],['rain','F'],['day','N']])bind(control,()=>{$('sheet').close();setTimeout(()=>tap(key),110)});
 bind('savePark',offline);
}
$('dismiss').onclick=()=>$('sheet').close();
$('sheet').addEventListener('close',()=>{if(playing){window.parkControl?.('pause',false);$('canvas').focus()}});
$('sheet').addEventListener('click',e=>{if(e.target===$('sheet')){const r=$('sheet').getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)$('sheet').close()}});
$('help').onclick=()=>sheet('controls');$('options').onclick=()=>sheet('settings');$('volume').onclick=toggleMute;$('driver').onclick=()=>sheet('drivers');$('pause').onclick=()=>sheet('pause');
$('cancel').onclick=exit;
document.addEventListener('click',e=>{
 const b=e.target.closest('button');if(!b)return;
 const d=b.dataset;
 if(d.tag){choose(d.tag);document.querySelector('[data-tag="'+d.tag+'"]').focus({preventScroll:true})}
 if(d.driver!==undefined){chooseDriver(+d.driver);save('driver',crew[driver]);$('sheet').close()}
 if(d.course){choose(d.course);$('sheet').close();$('race').focus({preventScroll:true})}
 if(d.play)start(d.play);
});
function exit(){location.replace(location.pathname+'?park='+slug(tag))}
window.parkExit=exit;
const keysHeld=new Map();
function key(code,down){if(typeof window.parkControl==='function')window.parkControl('key',code,down)}
function tap(code){key(code,true);setTimeout(()=>key(code,false),160)}
function lift(i){const k=keysHeld.get(i);if(!k)return;keysHeld.delete(i);key(k[0],false);k[1].classList.remove('pressed')}
function release(){for(const i of [...keysHeld.keys()])lift(i)}
function touchView(state,force=false){
 if(state===lastView&&!force)return;
 release();lastView=state;
 const hide=!useTouch()||['map','tour','pause'].includes(state);
 $('touchbar').hidden=hide;if(hide)return;
 const item=([key,label,cls])=>'<button aria-label="'+({A:'Left',D:'Right',W:'Forward',S:'Back'}[key]||label)+'" class="'+(cls||'')+'" data-key="'+key+'">'+label+'</button>';
 $('steer').innerHTML=(state==='finish'?[]:[['A',icon('left')],['D',icon('right')]]).map(item).join('');
 const pedals=state==='finish'?[['Enter','Again','go']]:[...(state==='race'?[['Shift','Boost','aux'],['E','Item','aux'],['Space','Drift','aux']]:state==='air'?[['Q','Lower','aux'],['E','Rise','aux']]:[]),['S',state==='race'?'Brake':'Back'],['W','Go','go']];
 $('pedals').innerHTML=pedals.map(item).join('');
}
$('touchbar').addEventListener('pointerdown',e=>{
 const b=e.target.closest('[data-key]');if(!b)return;
 e.preventDefault();b.setPointerCapture(e.pointerId);keysHeld.set(e.pointerId,[b.dataset.key,b]);b.classList.add('pressed');key(b.dataset.key,true);
});
for(const ev of ['pointerup','pointercancel','lostpointercapture'])$('touchbar').addEventListener(ev,e=>lift(e.pointerId));
window.addEventListener('blur',release);
window.parkTick=(state,fps,measure)=>{window.live=[state,fps,measure];touchView(state)};
window.parkFail=message=>{
 if(ready)return;
 $('message').textContent=message;$('amount').textContent='';$('progress').hidden=true;
};
window.parkReady=()=>{
 if(ready)return;
 ready=window.ready=playing=true;launching=false;
 $('desk').hidden=true;$('play').classList.remove('booting');$('canvas').focus();
 updateAudio();touchView(lastView||mode,true);
};
async function start(kind){
 if(playing||launching)return;
 launching=true;mode=kind;
 const lite=quality==='lite'||(quality==='auto'&&(deviceTouch||(navigator.hardwareConcurrency||4)<=6));
 $('route').textContent=parks[tag][0]+'   /   '+({race:'Race',drive:'Explore',guided:'Guided visit'})[kind];
 $('load').hidden=false;$('cancel').focus();$('play').hidden=false;$('play').classList.add('booting');$('play').classList.toggle('racing',kind==='race');
 const c=$('canvas');c.width=lite?960:1440;c.height=c.width*9/16;
 if(!window.WebAssembly||!document.createElement('canvas').getContext('webgl2'))return window.parkFail('Enable hardware acceleration and WebGL 2 in your browser to play.');
 if(!window.DecompressionStream)return window.parkFail('Open this game in a current browser that supports compressed game files.');
 try{
  const script=document.createElement('script');script.src='park.js';
  await new Promise((resolve,reject)=>{script.onload=resolve;script.onerror=()=>reject(Error('Could not load the engine. Check your connection.'));document.head.append(script)});
  await runPark({code:tag,driver,explore:kind!=='race',guided:kind==='guided',drive_explore:kind==='drive',touch:useTouch(),autodrive:false,weather,night,difficulty,lite},(value,loaded,total)=>{
   $('progress').value=value;$('amount').textContent=(loaded/1e6).toFixed(1)+' / '+(total/1e6).toFixed(1)+' MB';
   $('message').textContent=value>.93?'Setting the scene…':value>.45?'Loading '+parks[tag][2]+'…':'Packing the kart…';
  });
 }catch(e){console.error(e);window.parkFail(navigator.onLine?'Couldn’t load this park. Check your browser and try again.':'Save this park while online to play it offline.')}
}
document.addEventListener('keydown',e=>{
 if(playing||launching||$('sheet').open)return;
 if(e.key==='ArrowLeft'||e.key==='ArrowRight'){
   e.preventDefault();const i=openParks.indexOf(tag);
   choose(openParks[(i+(e.key==='ArrowRight'?1:2))%3]);
 }else if(e.key==='Enter'&&!e.target.closest('button'))start(openParks.includes(tag)?'drive':'race');
});
choose(tag,false);chooseDriver(driver);updateAudio();
let registration=null;
if('serviceWorker' in navigator){
 registration=navigator.serviceWorker.register('./sw.js',{scope:'./'}).catch(()=>null);
}
async function offline(){
 const msg=$('cacheMsg'),button=$('savePark');
 if(!registration||!window.caches){msg.textContent='Offline access requires a browser with site storage enabled.';return}
 const codes=[...new Set([...parkFiles(tag,true),...(openParks.includes(tag)?[...parkFiles(tag,false),...Array.from({length:16},(_,i)=>tag+'z'+i)]:[])])];
 button.disabled=true;msg.textContent='Preparing local files…';
 try{
  const reg=await registration;
  if(!reg)throw Error('offline unavailable');
  await Promise.race([navigator.serviceWorker.ready,new Promise((_,fail)=>setTimeout(fail,12000))]);
  const cache=await caches.open('parkbound-sectors-1');
  let n=0;
  for(const code of codes){
   const [url,sz]=PACKS[code];const cached=await cache.match(url);
   if(!cached){const r=await fetch(url);if(!r.ok)throw Error('offline');const b=await r.arrayBuffer();if(b.byteLength!==sz)throw Error('size');await cache.put(url,new Response(b))}
   msg.textContent='Saving '+parks[tag][0]+' · '+(++n)+' of '+codes.length;
  }
  const shell=await caches.open('parkbound-local-art');
  await shell.addAll([...crew.map((_,i)=>'art/kart_'+i+'.webp'),...crew.map((_,i)=>'art/face_'+i+'.webp'),'art/'+tag+(openParks.includes(tag)?'':'-race')+'.webp']);
  msg.textContent=parks[tag][0]+' is saved. Reopen this link on this device to play offline.';
 }catch(e){msg.textContent='The browser couldn’t save every file. Check connection and site storage, then try again.'}
 button.disabled=false;
}
