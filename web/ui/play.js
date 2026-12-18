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
const handling=['Balanced','Quick start','High speed','Nimble','Fast drifts','Top speed','Agile','Drift expert','Quick recovery','Strong launch','Precise','Sprinter'];
window.parkAutoGas=on=>autoGas=on;
const openParks=['JOTR','OLYM','YOSE'];
const slug=tag=>parks[tag][0].toLowerCase().replaceAll(' ','-');
const params=new URLSearchParams(location.search);
const requested=(params.get('tag')||params.get('park')||location.hash.slice(1).split('/').pop()||'').toLowerCase();
const pref=(name,def)=>{try{return localStorage.getItem('pb.'+name)??def}catch{return def}};
const save=(name,value)=>{try{localStorage.setItem('pb.'+name,value)}catch{}};
// Saves stay in this browser. Read the earlier item mask until the first
// journal write. Leave the original intact so the old build still works.
window.parkFinds=code=>Number(pref('lost.'+code,'0'))|0;
window.parkJournal=code=>pref('lost2.'+code,'');
window.parkKeepJournal=(code,journal)=>{
 save('lost2.'+code,journal);
 return window.parkJournal(code)===journal;
};
let tag=Object.keys(parks).find(k=>[slug(k),k.toLowerCase()].includes(requested))||'JOTR';
let driver=Math.max(0,crew.indexOf(pref('driver','Maple')));
let mute=pref('mute','0')==='1';
const deviceTouch=navigator.maxTouchPoints>0||matchMedia('(pointer:coarse)').matches;
let touch=pref('touch','auto'),quality=pref('quality','auto'),weather=0,night=false,difficulty=1,rearGrid=false,autoGas=false;
let playing=false,launching=false,mode='drive',ready=false,lastView='',lock=false,wasSound=false,activeSheet='';
const useTouch=()=>touch==='yes'||(touch==='auto'&&deviceTouch);
const updateAudio=()=>{
 $('volume').setAttribute('aria-label',mute?'Enable sound':'Mute');
 $('volume').innerHTML=icon(mute?'muted':'sound');
 if(playing)window.parkControl?.('mute',mute);
};
function toggleMute(){mute=!mute;save('mute',mute?'1':'0');updateAudio()}
// Bring the same earned artwork back to the travel desk after a visit.
function souvenirs(code,index){
 const flags=window.parkFinds(code);
 let patches=(flags|(flags>>6))&7, total=null;
 try{
  const book=JSON.parse(window.parkJournal(code)||'null');
  if(book?.version===2&&Array.isArray(book.pockets)&&Array.isArray(book.awards)){
   patches=book.awards.slice(0,3).reduce((mask,n,i)=>n>0?mask|(1<<i):mask,0);
   if(Number.isSafeInteger(book.returned))total=book.returned;
  }
 }catch{}
 if(!patches)return '';
 const earned=[0,1,2].filter(i=>patches&(1<<i));
 const label=(total??earned.length)+' returned in Lost &amp; Found';
 return '<span class="souvenirs" role="img" aria-label="'+label+'" title="'+label+'">'+earned.map(i=>'<i style="background-position:'+i*50+'% '+index*50+'%"></i>').join('')+'</span>';
}
function choose(k,update=true){
 tag=k;
 const [name,state,trail]=parks[tag],canVisit=openParks.includes(tag);
 $('panorama').style.backgroundImage='url(art/'+tag+(canVisit?'':'-race')+'.webp)';
 $('name').textContent=name;
 $('name').classList.toggle('long',name.length>12);
 $('state').textContent=state+(tag==='SUCR'?'  ·  National Monument':'  ·  National Park');
 $('trail').textContent=trail;
 $('ranger').hidden=!canVisit;
 $('launch').hidden=$('guide').hidden=!canVisit;
 $('race').className=canVisit?'glass':'primary';
 $('race').innerHTML=icon('flag')+(canVisit?'Race':'Start race');
 $('kart').style.visibility=canVisit?'visible':'hidden';
 $('kart').parentElement.style.visibility=canVisit?'visible':'hidden';
 $('places').innerHTML=openParks.map((code,index)=>'<button class="placeCard" data-tag="'+code+'" aria-pressed="'+(tag===code)+'"><img src="art/'+code+'-thumb.webp" alt="">'+parks[code][0]+souvenirs(code,index)+'</button>').join('')+'<button id="more" aria-pressed="'+!canVisit+'" class="placeCard more">'+icon('flag')+'All races</button>';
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
 const section=(name,rows)=>'<h3>'+name+'</h3><div class="controlGuide"><span>Action</span><span>Controller</span><span>Keyboard</span>'+
  rows.map(([n,p,k])=>'<strong>'+n+'</strong><kbd>'+p+'</kbd><kbd>'+k+'</kbd>').join('')+'</div>';
 let html='<div class="checkRow"><p>Left stick steers. Orbit the driver with the right stick. Release to hold the view, click to center.</p>'+btn('Test controller','checkPad')+'</div>';
 html+=section('Race &amp; Explore',[
  ['Accelerate','A','W'],['Brake / reverse','B','S'],['Steer','Left stick or ← →','A / D'],
  ['Boost','ZL / ZR / Y · LT / RT','Shift'],['Hop / drift','R / RB','Space'],['Look around','Right stick','Drag or arrows'],['Center camera','R3','R'],
  ['Look back','Hold X','Hold X'],['Change view','D-pad ↑','Z'],['Auto drive / guide','D-pad ↓','G'],['Map','View / −','M'],['Pause','Start','Esc or P']
 ]);
 if(!playing||mode==='race')html+=section('Race',[
  ['Use an item','L / LB','E'], ['Auto gas','Pause menu','T'],['Restart','Pause menu','F2']
 ]);
 if(!playing||mode==='race')html+='<p class="subtle">Keep A down and tap either rear trigger or Y. Each boost spends one charge. Release a drift in a bend, draft behind a kart or make a clean pass to earn more. If you fall well behind, driving cleanly at speed also fills the meter. Auto gas keeps the throttle open while you steer, drift and use the camera. B always brakes.</p>';
 if(!playing||mode!=='race'){
  html+=section('Explore',[
   ['Walk / drive','L3','V'],['Walk','Left stick','W A S D'],
   ['Lost &amp; Found','Tap LB','L'],['Free camera','Hold LB','Tab'],
   ['Photo','Pause, then X','O'],['Light / weather','Pause menu','N / F'],['Zoom','Pause menu','Wheel or + / −']
  ]);
  html+='<p class="subtle">Boost is unlimited in Explore. While accelerating, tap ZL, ZR or Y for a burst, or hold to keep boosting. Release the gas to coast. Braking ends the burst.</p>'+
   '<p class="subtle">On the map, use LB and RB to choose a lookout. Press A to visit or move the left stick to place a pin. RT travels to the cursor. D-pad right opens Lost &amp; Found.</p>'+
   '<p class="subtle">Walk or drive through any glowing find. Bring a whole bag to the ranger window for stamps and patches. New finds appear when you explore elsewhere. A ranger request earns an extra stamp. In Lost &amp; Found, LB or RB selects a hint or the station, A toggles directions, X starts nearby and Y toggles the radio.</p>'+
   '<p class="subtle">In free camera, fly with the left stick, aim with the right and change height with LB / RB or Q / E. Y or Space pins a spot. A or Enter travels there. B or Tab returns.</p>';
 }
 html+='<h3>Touch &amp; menus</h3><p class="subtle">In landscape, use the arrows to steer, hold Go to drive, hold Brake to reverse and drag the scene to look around. Hold Rear to look behind you. Tap the minimap to open it. In menus, use the D-pad, A to choose and B to go back. On the park screen Y opens drivers, X opens settings and LB / RB change parks.</p>';
 if(playing)html+='<button class="glass" id="toPause">Back to pause</button>';
 return html;
}
function controllerCheck(){
 const stick=(i,label,action)=>'<div><div class="stickWell"><i id="stick'+i+'"></i></div><strong>'+label+'</strong><small>'+action+'</small></div>';
 return '<p id="padStatus" role="status">Press a button on your controller to connect.</p>'+
  '<div class="padTest">'+stick(0,'Left stick','Steer')+'<div class="padLights">'+
  ['A · Gas','B · Brake','X · Rear','Y · Boost','L · Item','R · Drift','ZL · Boost','ZR · Boost','View','Start','L3','R3 · Center'].map((k,i)=>'<span id="lamp'+i+'">'+k+'</span>').join('')+
  '</div>'+stick(1,'Right stick','Camera')+'</div>'+
  '<p class="subtle">Circle the right stick once. Only the camera dot should move. You can try any alternate layout detected here.</p>'+
  '<button class="glass" hidden id="useStick">Use detected stick · View</button>'+
  row('Face buttons',select('Buttons',{auto:'Automatic',xbox:'A at bottom',switch:'A on right'},window.parkOrder()))+
  row('Right stick axes',select('Axes',{auto:'Automatic',23:'2 + 3',34:'3 + 4',25:'2 + 5',45:'4 + 5'},window.parkAxes()))+
  '<div class="actions"><button id="checkDone" class="primary">Done · Start</button></div>';
}
function sheet(which){
 activeSheet=which;
 if(playing&&!$('sheet').open){release();window.parkControl?.('pause',true)}
 $('heading').textContent=({tracks:'Choose a race',drivers:'Drivers',controls:'Controls',pad:'Controller check',settings:'Trip settings',pause:parks[tag][0],info:'About PARKBOUND'})[which];
 const box=$('body');let txt='';
 if(which==='tracks')txt='<div class="grid">'+Object.entries(parks).map(([k,p])=>'<button aria-pressed="'+(tag===k)+'" data-course="'+k+'" class="option"><img src="art/'+k+'-thumb.webp" alt="">'+p[0]+'<span>'+p[2]+'</span></button>').join('')+'</div>';
 if(which==='drivers')txt='<div class="grid drivers">'+crew.map((n,i)=>'<button class="option cast" data-driver="'+i+'" aria-pressed="'+(driver===i)+'"><img src="art/face_'+i+'.webp" alt="">'+n+'<span>'+species[i]+'<b>'+handling[i]+'</b>'+'</span></button>').join('')+'</div>';
 if(which==='controls')txt=controls();
 $('studio').hidden=which!=='drivers';
 if(which==='settings'){
  txt=row('Graphics',select('Graphics',{auto:'Full detail',high:'High resolution',lite:'Performance'},quality),'Full detail renders at 720p to 1080p to fit your display. High resolution uses 1080p to 1440p. Performance uses 540p with fewer effects.')+
  row('Touch controls',select('Touch',{auto:'Auto',yes:'Always',no:'Off'},touch))+
  row('Time of day',select('Time',['Day','Night'],+night))+row('Weather',select('Weather',['Fair','Local weather','Rain','Snow'],weather))+
  row('Rivals',select('Rivals',['Friendly','Rally','Expert'],difficulty))+
  row('Starting position',select('Grid',{front:'5th',back:'12th'},rearGrid?'back':'front'))+
  row('Auto gas',select('AutoGas',{off:'Off',on:'On'},autoGas?'on':'off'),'Race only. You steer and brake. Release the brake to accelerate.')+
  row('Race items',select('Items',{on:'On',off:'Off'},pref('items','on')))+
  row('Play offline',btn('Save park','savePark'),'Keep this park’s game files on this device.')+
  '<p id="cacheMsg" role="status" class="subtle"></p>'+row('PARKBOUND',btn('About','about'),'Park sources and credits');
 }
 if(which==='info')txt='<p class="subtle">An independent game inspired by visits to America’s national parks. Real mapped routes and elevation data inform the landscapes. Racing lines, weather, jumping, off-trail driving and scenery are game adaptations. The Lost &amp; Found outposts and radio stories are fictional. Follow posted park rules when visiting in person.</p><p class="subtle">Terrain and mapping include USGS 3DEP and National Park Service data. <a href="sources.txt" target="_blank" rel="noopener">Park research and credits</a></p><p class="subtle">Built with <a href="Godot-Notices.txt" target="_blank">Godot Engine</a> and <a href="Lato-licence.txt" target="_blank">Lato</a>. The game stores your settings, Lost &amp; Found progress and reusable park files in this browser.</p>';
 if(which==='pad')txt=controllerCheck();
 if(which==='pause'){
  const racing=mode==='race',ground=['drive','walk','air'].includes(lastView);
  const pair=(a,b)=>'<div class="toggleGroup">'+a+b+'</div>';
  txt='<p class="subtle">'+parks[tag][2]+' &nbsp; · &nbsp; '+(racing?'Race':'Explore')+'</p>'+
  row('Sound',btn(mute?'Off':'On','toggleSound'))+row('Touch controls',select('Touch',{auto:'Auto',yes:'Always',no:'Off'},touch))+
  row('Display',btn(document.fullscreenElement?'Windowed':'Full screen','full'))+row('How to play',btn('Controls','keys'))+
  (racing||ground?row('Camera',pair(btn('Recenter','center'),racing||lastView==='drive'?btn('Switch view','perspective'):'')):'')+
  (racing?row('Auto gas',select('AutoGas',{off:'Off',on:'On'},autoGas?'on':'off'))+row('Race',pair(btn('Auto drive','autoDrive'),btn('Restart','restart'))):
   (lastView==='map'?'':row('Postcard',btn('Take photo · X','snapshot'))+row('Zoom',pair(btn('−','outZoom'),btn('+','inZoom')))))+
  row('Weather and time',pair(btn('Weather','rain'),btn('Day / night','day')))+
  '<div class="actions"><button id="resume" class="primary">Resume</button><button id="return" class="glass">Leave park</button></div>';
 }
 box.innerHTML=txt;box.scrollTop=0;$('sheet').scrollTop=0;
 if(!$('sheet').open)$('sheet').showModal();
 const bind=(id,fn)=>{if($(id))$(id).onclick=fn};
 const pick=(id,fn)=>{if($(id))$(id).onchange=()=>fn($(id).value)};
 bind('checkPad',()=>sheet('pad'));bind('checkDone',()=>{sheet('controls');$('checkPad').focus()});bind('toPause',()=>sheet('pause'));
 pick('Buttons',window.parkOrder);pick('Axes',v=>{window.parkAxes(v);window.parkSweep(-1)});
 bind('useStick',()=>{
  const pair=$('useStick').dataset.pair;
  if(!pair)return;
  $('Axes').value=pair;window.parkAxes(pair);window.parkSweep(-1);$('useStick').hidden=true;
 });
 pick('Graphics',v=>{quality=v;save('quality',v)});
 pick('Touch',v=>{touch=v;save('touch',v);if(playing){window.parkControl('touch',useTouch());touchView(lastView,true)}});
 pick('Grid',v=>rearGrid=v==='back');
 pick('AutoGas',v=>{autoGas=v==='on';if(playing&&mode==='race')window.parkControl?.('auto_gas',autoGas)});
 pick('Items',v=>save('items',v));pick('Time',v=>night=v==='1');pick('Weather',v=>weather=+v);pick('Rivals',v=>difficulty=+v);
 bind('about',()=>sheet('info'));bind('keys',()=>sheet('controls'));bind('toggleSound',()=>{toggleMute();$('toggleSound').textContent=mute?'Off':'On'});
 bind('full',async()=>{try{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen();$('sheet').close()}catch{$('full').textContent='Unavailable'}});
 bind('resume',()=>$('sheet').close());bind('return',exit);
 for(const [control,key] of [['restart','F2'],['autoDrive','G'],['snapshot','O'],['inZoom','Equal'],['outZoom','Minus'],['rain','F'],['day','N'],['center','R'],['perspective','Z']])bind(control,()=>{$('sheet').close();setTimeout(()=>tap(key),110)});
 bind('savePark',offline);
}
$('dismiss').onclick=()=>$('sheet').close();
$('sheet').addEventListener('close',()=>{if(playing&&!unfocused){window.parkControl?.('pause',false);$('canvas').focus()}});
$('sheet').addEventListener('click',e=>{if(e.target===$('sheet')){const r=$('sheet').getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)$('sheet').close()}});
$('help').onclick=()=>sheet('controls');$('options').onclick=()=>sheet('settings');$('volume').onclick=toggleMute;$('driver').onclick=()=>sheet('drivers');$('pause').onclick=()=>sheet('pause');
$('cancel').onclick=exit;
document.addEventListener('click',e=>{
 const b=e.target.closest('button');if(!b)return;
 const d=b.dataset;
 if(d.tag){choose(d.tag);document.querySelector('[data-tag="'+d.tag+'"]').focus({preventScroll:true})}
 if(d.driver!==undefined){chooseDriver(+d.driver);save('driver',crew[driver]);$('sheet').close()}
 if(d.course){choose(d.course);$('sheet').close();$('race').focus({preventScroll:true})}
 if(d.play){if($('sheet').open)$('sheet').close();start(d.play)}
});
function exit(){location.replace(location.pathname+'?park='+slug(tag))}
window.parkExit=exit;
window.parkDriver=i=>{save('driver',crew[i]);exit()};
const keysHeld=new Map();
function key(code,down){if(typeof window.parkControl==='function')window.parkControl('key',code,down)}
function tap(code){key(code,true);setTimeout(()=>key(code,false),160)}
function lift(i){const k=keysHeld.get(i);if(!k)return;keysHeld.delete(i);key(k[0],false);k[1].classList.remove('pressed')}
function release(){for(const i of [...keysHeld.keys()])lift(i)}
function touchView(state,force=false){
 if(state===lastView&&!force)return;
 release();lastView=state;
 const hide=!useTouch()||['map','tour','pause','studio'].includes(state);
 $('touchbar').hidden=hide;if(hide)return;
 const item=([key,label,cls])=>'<button aria-label="'+({A:'Left',D:'Right',W:'Forward',S:state==='race'||state==='drive'?'Brake':'Back'}[key]||label)+'" class="'+(cls||'')+'" data-key="'+key+'">'+label+'</button>';
 const steering=[['A',icon('left')],['D',icon('right')]];
 if(state==='drive'||state==='race')steering.push(['X','Rear','aux']);
 $('steer').innerHTML=state==='finish'?'':steering.map(item).join('');
 const pedals=state==='finish'?[['Enter','Again','go']]:[...(state==='race'?[['Shift','Boost','aux'],['E','Item','aux'],['Space','Drift','aux']]:state==='drive'?[['Shift','Boost','aux'],['Space','Drift','aux']]:state==='air'?[['Q','Lower','aux'],['E','Rise','aux']]:[]),['S',state==='race'||state==='drive'?'Brake':'Back'],['W','Go','go']];
 $('pedals').innerHTML=pedals.map(item).join('');
}
$('touchbar').addEventListener('pointerdown',e=>{
 const b=e.target.closest('[data-key]');if(!b)return;
 e.preventDefault();b.setPointerCapture(e.pointerId);keysHeld.set(e.pointerId,[b.dataset.key,b]);b.classList.add('pressed');key(b.dataset.key,true);
});
for(const ev of ['pointerup','pointercancel','lostpointercapture'])$('touchbar').addEventListener(ev,e=>lift(e.pointerId));
// Support releasing a drag outside the canvas, cancelled gestures, and
// pointer lock being revoked by the browser without a Godot key event.
const gameCanvas=$('canvas');
// The CSS controls and 16:9 frame scale independently from the drawing
// buffer. Resize the real 3D target after orientation and full-screen changes.
function fitCanvas(){
 const pixels=$('frame').getBoundingClientRect().width*Math.min(2,devicePixelRatio||1);
 if(!pixels)return;
 const full=quality==='high';
 const w=quality==='lite'?960:Math.max(full?1920:1280,Math.min(full?2560:1920,Math.round(pixels/16)*16));
 if(gameCanvas.width!==w||gameCanvas.height!==w*9/16){
  gameCanvas.width=w;gameCanvas.height=w*9/16;
 }
}
let resizeDelay=0;
window.addEventListener('resize',()=>{
 if(!playing&&!launching)return;
 clearTimeout(resizeDelay);
 resizeDelay=setTimeout(fitCanvas,180);
});
gameCanvas.addEventListener('webglcontextlost',()=>{
 if(!playing&&!launching)return;
 release();
 $('desk').hidden=false;$('load').hidden=false;$('play').hidden=true;
 $('progress').hidden=true;
 $('message').textContent='The graphics connection was lost.';
 $('amount').textContent='Return to the park menu and start again.';
 $('cancel').focus();
});
window.parkPreparing=()=>{
 $('progress').value=.99;
 $('message').textContent='Getting ready to drive…';
 $('amount').textContent='Preparing lighting and effects';
};
let unfocused=false;
function suspend(){
 if(!playing||unfocused)return;
 unfocused=true;release();window.parkControl?.('blur');
}
function refocus(){
 if(!playing||!unfocused||document.hidden)return;
 unfocused=false;
 window.parkControl?.('focus',$('sheet').open);
 if(!$('sheet').open)gameCanvas.focus({preventScroll:true});
}
window.addEventListener('blur',suspend);
window.addEventListener('focus',refocus);
document.addEventListener('visibilitychange',()=>{if(document.hidden)suspend();else if(document.hasFocus())refocus()});
document.addEventListener('pointerlockchange',()=>{if(document.pointerLockElement!==gameCanvas)window.parkControl?.('unlock')});
document.addEventListener('pointerlockerror',()=>window.parkControl?.('unlock'));
gameCanvas.addEventListener('contextmenu',e=>e.preventDefault());
gameCanvas.addEventListener('pointerdown',e=>{
 if(!playing||$('sheet').open)return;
 // Embedded browsers can return pointer focus without a window focus event.
 refocus();
 gameCanvas.focus({preventScroll:true});
 if(!document.pointerLockElement&&gameCanvas.hasPointerCapture(e.pointerId)===false)gameCanvas.setPointerCapture(e.pointerId);
});
for(const ev of ['pointerup','pointercancel','lostpointercapture']){
 gameCanvas.addEventListener(ev,e=>{
  // Process map clicks in Godot before clearing the safety latch.
  if(e.isPrimary)requestAnimationFrame(()=>{if(!gameCanvas.hasPointerCapture(e.pointerId))window.parkControl?.('pointer_up')});
 });
}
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
 fitCanvas();
};
async function start(kind){
 if(playing||launching)return;
 launching=true;mode=kind;
 const lite=quality==='lite';
 $('load').style.setProperty('--park-image',$('panorama').style.backgroundImage);
 $('route').textContent=parks[tag][0]+'   /   '+({race:'Race',drive:'Explore',guided:'Guided visit',studio:'Model Studio'})[kind];
 $('load').hidden=false;$('cancel').focus();$('play').hidden=false;$('play').classList.add('booting');$('play').classList.toggle('racing',kind==='race');$('play').classList.toggle('studio',kind==='studio');
 fitCanvas();
 if(!window.WebAssembly||!document.createElement('canvas').getContext('webgl2'))return window.parkFail('Enable hardware acceleration and WebGL 2 in your browser to play.');
 if(!window.DecompressionStream)return window.parkFail('Open this game in a current browser that supports compressed game files.');
 try{
  const script=document.createElement('script');script.src='park.js';
  await new Promise((resolve,reject)=>{script.onload=resolve;script.onerror=()=>reject(Error('Could not load the engine. Check your connection.'));document.head.append(script)});
  await runPark({code:tag,driver,studio:kind==='studio',explore:kind==='drive'||kind==='guided',guided:kind==='guided',drive_explore:kind==='drive',touch:useTouch(),autodrive:false,weather,night,difficulty,rear_grid:rearGrid,auto_gas:autoGas,items:pref('items','on')!=='off',lite},(value,loaded,total)=>{
   $('progress').value=value;$('amount').textContent=(loaded/1e6).toFixed(1)+' / '+(total/1e6).toFixed(1)+' MB';
   $('message').textContent=value>.93?(kind==='studio'?'Lighting the studio…':'Building the landscape…'):value>.45?'Loading '+parks[tag][2]+'…':'Packing the kart…';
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
   for(const part of packParts(code)){
    await chunk(part,cache);
    if(!await cache.match(part[0]))throw Error('storage');
   }
   msg.textContent='Saving '+parks[tag][0]+' · '+(++n)+' of '+codes.length;
  }
  const shell=await caches.open('parkbound-local-art');
  await shell.addAll([...crew.map((_,i)=>'art/kart_'+i+'.webp'),...crew.map((_,i)=>'art/face_'+i+'.webp'),'art/'+tag+(openParks.includes(tag)?'':'-race')+'.webp']);
  msg.textContent=parks[tag][0]+' is saved. Reopen this link on this device to play offline.';
 }catch(e){msg.textContent='The browser couldn’t save every file. Check connection and site storage, then try again.'}
 button.disabled=false;
}
