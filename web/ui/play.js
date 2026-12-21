'use strict';
const $=id=>document.getElementById(id);
const icon=name=>'<svg aria-hidden="true"><use href="#'+name+'"/></svg>';
const parks={
 JOTR:['Joshua Tree','California','Hidden Valley'],OLYM:['Olympic','Washington','Hall of Mosses'],YOSE:['Yosemite','California','Cook’s Meadow Loop'],
 BRCA:['Bryce Canyon','Utah','Navajo Loop'],ROMO:['Rocky Mountain','Colorado','Bear Lake Loop'],WHSA:['White Sands','New Mexico','Dune Life Nature Trail'],
 GRSM:['Great Smoky Mountains','Tennessee','Fighting Creek Nature Trail'],YELL:['Yellowstone','Wyoming','Mud Volcano Trail'],ACAD:['Acadia','Maine','Great Head Trail'],
 REDW:['Redwood','California','Lady Bird Johnson Grove'],MORA:['Mount Rainier','Washington','Nisqually Vista'],LAVO:['Lassen Volcanic','California','Lily Pond & Reflection Lake'],SUCR:['Sunset Crater Volcano','Arizona','Lava Flow Trail'],
 AMBO:['Amboy Crater','California','The Crater'],KELS:['Kelso Dunes','California','The Dunes'],ARTD:['Death Valley','California','Artists Drive'],
 VOGS:['Valley of the Gods','Utah','Moki Dugway']};
const crew=['Maple','June','Gus','Pip','Vega','Dash','Fern','Riff','Mica','Kip','Scout','Rio'];
const species=['Black bear','Jackrabbit','Bison','River otter','Raven','Pronghorn','Red fox','Raccoon','Desert tortoise','Mountain goat','Bobcat','Roadrunner'];
const handling=['Balanced','Quick start','High speed','Nimble','Fast drifts','Top speed','Agile','Drift expert','Quick recovery','Strong launch','Precise','Sprinter'];
window.parkAutoGas=(on,second=false)=>{if(second)Duo.setGas(1,on);else autoGas=on};
const stages={AMBO:'4.32 km',KELS:'3.25 km',ARTD:'14.08 km'};
const districtOnly=code=>code==='VOGS'||!!stages[code];
const openParks=['JOTR','OLYM','YOSE','VOGS','AMBO','KELS','ARTD'];
const slug=tag=>parks[tag][0].toLowerCase().replaceAll(' ','-');
const params=new URLSearchParams(location.search);
const localStamp=document.querySelector('meta[name="parkbound-local-build"]')?.content;
const installedBuild=/^[A-F0-9]{8}$/.test(localStamp||'')?localStamp:'';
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
// Older saves used on/off for items. A playtest link can select a
// format once without changing the player's normal choice.
const formats={on:'Full race',off:'Boosts only',driving:'Driving only'};
const links={full:'on',boosts:'off',driving:'driving'};
const descriptions={
 on:'Drive through a mystery pin to reveal your item. Save a Sunburst even at full boost.',
 off:'Earn boosts by drifting, drafting and passing cleanly. No item pickups.',
 driving:'All 12 karts race on driving skill alone. Drifts and slipstreams still work.'
};
const requestedFormat=params.get('race');
let rules=Object.hasOwn(links,requestedFormat)?links[requestedFormat]:pref('items','on');
if(!Object.hasOwn(formats,rules))rules='on';
function raceURL(){
 const race=Object.keys(links).find(name=>links[name]===rules);
 const renderer=params.get('renderer');
 return location.pathname+'?park='+slug(tag)+Departures.suffix()+(params.has('race')?'&race='+race:'')+
  (['gl','gpu'].includes(renderer)?'&renderer='+renderer:'');
}
const deviceTouch=navigator.maxTouchPoints>0||matchMedia('(pointer:coarse)').matches;
let touch=pref('touch','auto'),quality=pref('quality','auto'),weather=0,night=false,difficulty=1,rearGrid=false,autoGas=false;
let playing=false,launching=false,mode='drive',ready=false,lastView='',lock=false,wasSound=false,activeSheet='';
const useTouch=()=>!Duo.live&&(touch==='yes'||(touch==='auto'&&deviceTouch&&Controller.source!=='pad'));
const updateAudio=()=>{
 $('volume').setAttribute('aria-label',mute?'Enable sound':'Mute');
 $('volume').innerHTML=icon(mute?'muted':'sound');
 if(playing)window.parkControl?.('mute',mute);
};
function toggleMute(){mute=!mute;save('mute',mute?'1':'0');updateAudio()}
// Bring the same earned artwork back to the travel desk after a visit.
function souvenirs(code,index){
 if(districtOnly(code))return '';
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
 Departures.choosePark(k,!update);
 $('name').textContent=name;
 $('name').classList.toggle('long',name.length>12);
 $('state').textContent=state+(tag==='AMBO'?'  ·  National Natural Landmark':tag==='KELS'?'  ·  Mojave National Preserve':tag==='VOGS'?'  ·  Cedar Mesa':tag==='SUCR'?'  ·  National Monument':'  ·  National Park');
 $('launch').hidden=!canVisit;
 $('race').hidden=$('duo').hidden=tag==='VOGS';
 $('race').className=canVisit?'glass':'primary';
 $('race').innerHTML=(canVisit?'':'<span data-prompt="0" hidden></span>')+icon('flag')+(canVisit?'Race':'Start race');
 $('race').title=stages[tag]?trail+' · '+stages[tag]+' · Point to point':'Race';
 $('kart').style.visibility=canVisit?'visible':'hidden';
 $('kart').parentElement.style.visibility=canVisit?'visible':'hidden';
 $('places').innerHTML=openParks.map((code,index)=>'<button class="placeCard" data-tag="'+code+'" aria-pressed="'+(tag===code)+'"><img src="art/'+code+'-thumb.webp" alt="">'+parks[code][0]+souvenirs(code,index)+'</button>').join('')+'<button id="more" aria-pressed="'+!canVisit+'" class="placeCard more">'+icon('flag')+'All races</button>';
 $('more').onclick=()=>sheet('tracks');
 if(update){history.replaceState(null,'',raceURL());Controller.legends()}
 document.title=name+' · Play PARKBOUND'+(installedBuild?' · '+installedBuild:'');
}
function chooseDriver(i){
 driver=i;$('face').src='art/face_'+i+'.webp';$('who').textContent=crew[i];$('kart').src='art/kart_'+i+'.webp';
 $('driver').setAttribute('aria-label','Change driver, currently '+crew[i]);
}
const row=(name,action,ex='')=>'<div class="row"><div><strong>'+name+'</strong>'+(ex?'<small>'+ex+'</small>':'')+'</div>'+action+'</div>';
const select=(id,labels,value,title=id)=>'<select aria-label="'+title+'" id="'+id+'">'+Object.entries(labels).map(([key,v])=>'<option '+(String(value)===key?'selected':'')+' value="'+key+'">'+v+'</option>').join('')+'</select>';
const btn=(name,id)=>'<button id="'+id+'">'+name+'</button>';
let previewFamily='xbox';
function controls(){
 const livePad=Duo.live?null:Controller.pad,layout=livePad?.family||previewFamily;
 const p=livePad||{family:layout,available:Array(16).fill(true),map:Array.from({length:16},(_,i)=>Pads.hasEastA(layout)&&i<4?i^1:i)};
 const k=(...ids)=>ids.filter(i=>i>15||p.available[p.map[i]]).map(i=>Legend.key(p,i)).join(' ')||'–';
 const section=(name,rows)=>'<h3>'+name+'</h3><div class="controlGuide"><span>Action</span><span>'+Pads.families[layout]+'</span><span>Keyboard</span>'+
  rows.map(([n,p,key])=>'<strong>'+n+'</strong><kbd>'+p+'</kbd><kbd>'+key+'</kbd>').join('')+'</div>';
 const status=livePad?Pads.connectedName(livePad):select('PreviewButtons',Pads.styles,layout);
 let html=Duo.live?'<div class="controlTools">Button layout '+select('PreviewButtons',Pads.styles,layout)+'</div>':'<div class="controlTools">'+status+btn('Test controller','checkPad')+
  (livePad?btn('Customize buttons','directEdit'):btn('Connect controller','setupFromHelp'))+'</div>';
 html+=section(playing?(mode==='race'?'Driving':'Explore'):'Race &amp; Explore',[
  ['Accelerate',k(0),'W'],['Brake / reverse',k(1),'S'],['Steer',k(16,14,15),'A / D'],
  ...(playing&&mode==='race'&&rules==='driving'?[]:[['Boost',k(6,7,3),'Shift']]),...(playing&&mode==='race'?[['Hop / drift',k(5),'Space']]:[]),['Look around',k(17),'Drag or arrows'],['Center camera',k(11),'R'],
  ['Look back','Hold '+k(2),'Hold X'],['Change view',k(12),'Z'],['Auto drive / guide',k(13),'G'],['Map',k(8),'M'],['Pause',k(9),'Esc or P']
 ]);
 if(!playing||mode==='race'){
  html+=section(formats[rules],[
   ...(!playing?[['Hop / drift',k(5),'Space']]:[]),...(rules==='on'?[['Use an item',k(4),'E']]:[]),['Auto gas','Pause menu','T'],['Restart','Pause menu','F2']
  ]);
  html+='<p class="subtle">Hold the gas through five automatic gears. Lifting sheds speed quickly. Draft behind a rival, then pull out on full gas to pass.</p>';
  if(rules==='off')html+='<p class="subtle">The whole field races with earned boosts and no item pickups.</p>';
  if(rules!=='driving')html+='<p class="subtle">Hold Hop while steering through a bend. Watch the three drift marks by the speedometer. Release for a kick, even with a full meter. Longer drifts give a stronger kick.</p><p class="subtle">Stay on the gas. At speed, an empty meter earns a boost in 5.5 seconds, even in first place. Draft, drift or pass closely to refill faster. Tap boost to spend one charge.</p>';
  if(rules==='on')html+='<p class="subtle">Each question-mark pin reveals a random item. Leaders get more defenses. In 7th to 12th, a bigger gap to sixth improves your odds of Aurora Run.</p><p class="subtle">Carry one item at a time. A Sunburst stays put even at full charge. Spend a boost or two, then use it to refill.</p>';
  if(rules==='driving')html+='<p class="subtle">All 12 drivers race without boosts or items. Carry speed into the wind jump to take the shortcut.</p>';
 }
 if(!playing||mode!=='race'){
  html+=section('Explore',[
   ['Walk / drive',k(10),'V'],['Walk',k(16),'W A S D'],['Run',k(3),'Shift'],
   ['Jump / pose in air',k(4,5),'Space'],['High jump','Hold '+k(4,5)+' then release','Hold Space, release'],
   ['Lost &amp; Found','Hold '+k(13),'L'],['Free camera','Hold '+k(12),'Tab'],
   ['Postcard','Pause, then '+k(2),'O'],['Light / weather','Pause menu','N / F'],['Zoom','Pause menu','Wheel or + / −']
  ]);
  html+='<p class="subtle">Hold either trigger to accelerate and boost from a stop. Let go to coast. Brake to cancel. Boost is unlimited in Explore.</p><p class="subtle">Tap either shoulder for a hop. Hold until the jump bar fills, then release to clear a higher ledge. Tap again in midair for a pose.</p>'+
   ((!playing||window.parkScene?.roam)?section('WebGPU park map',[
    ['Pan map',k(16),'Drag or W A S D'],['Zoom',k(17)+' or '+k(6,7),'Wheel or − / +'],
    ['Browse stops',k(12,13),'↑ / ↓'],['Browse drives',k(14,15),'← / →'],
    ['Select map point',k(0),'Click'],
    ['Go here',k(0),'Enter'],['Guided drive',k(3),'G'],['Drop a pin',k(2),'P'],
    ['Find me',k(10),'R'],['Fit park',k(11),'Home'],['Trail guide',k(9),'T'],['Resume',k(1,8),'M or Esc']
   ]):'')+section('Guided visit &amp; trail guide',[
    ['Take over',k(0),'Enter'],['Choose a lookout',k(4,5),'Q / E'],['Visit or pin',k(0),'Enter / click'],
    ['Travel to cursor',k(7),'Right-click'],['Lost &amp; Found',k(15),'L'],['Return to loop',k(14),'T']
   ])+section('Lost &amp; Found',[
    ['Select hint',k(4,5),'Q / E'],['Get directions',k(0),'Enter'],['Start nearby',k(2),'I'],['Toggle radio',k(3),'K']
   ])+'<p class="subtle">Find glowing items and bring a bag to the ranger window for stamps and patches. Returning a requested item earns an extra stamp.</p>'+
   section('Free camera',[
    ['Move / aim',k(16,17),'W A S D / drag'],['Lower / rise',k(4,5),'Q / E'],['Pin a spot',k(3),'Space'],['Travel here',k(0),'Enter'],['Return',k(1),'Tab']
   ]);
 }
 html+=section('Menus',[
  ['Move',k(16),'Tab'],['Choose',k(0),'Enter'],['Back',k(1),'Esc'],['Drivers',k(3),'Select driver'],['Settings',k(2),'Settings'],['Change park',k(4,5),'← / →']
 ]);
 if(!Duo.live)html+='<h3>Touch</h3><p class="subtle">Turn your device sideways for more room. Hold Go, tap the arrows to steer and drag to look around. Hold Brake to reverse. Tap the minimap to open it.</p>';
 if(playing)html+='<button class="glass" id="toPause">Back to pause</button>';
 return html;
}
let fieldAtlas;
window.parkAtlas=()=>{if(playing&&window.parkScene?.roam&&!$('sheet').open)sheet('atlas')};
function sheet(which){
 if(fieldAtlas){fieldAtlas.dispose();fieldAtlas=null}
 activeSheet=which;
 if(playing&&!$('sheet').open){release();window.parkControl?.('pause',true)}
 $('sheet').dataset.page=which;
 $('heading').textContent=Guide.sections[which]||({places:parks[tag][0]+'  /  Starting point',atlas:parks[tag][0],duo:Duo.repair?'Reconnect controller':'Split-screen race',tracks:'Choose a race',drivers:'Drivers',controls:'Controls',pad:'Controller check',settings:'Trip settings',pause:parks[tag][0],info:'About PARKBOUND'})[which];
 const box=$('body');let txt='';
 $('dismiss').hidden=Duo.repair;
 if(which==='duo')txt=Duo.render();
 if(which==='places')txt=Departures.cards();
 if(which==='tracks')txt='<div class="grid">'+Object.entries(parks).filter(([k])=>k!=='VOGS').map(([k,p])=>'<button aria-pressed="'+(tag===k)+'" data-course="'+k+'" class="option"><img src="art/'+k+'-thumb.webp" alt="">'+p[0]+'<span>'+p[2]+(stages[k]?' · '+stages[k]:'')+'</span></button>').join('')+'</div>';
 if(which==='drivers')txt='<div class="grid drivers">'+crew.map((n,i)=>'<button class="option cast" data-driver="'+i+'" aria-pressed="'+(driver===i)+'"><img src="art/face_'+i+'.webp" alt="">'+n+'<span>'+species[i]+'<b>'+handling[i]+'</b>'+'</span></button>').join('')+'</div>';
 if(which==='controls')txt=controls();
 $('studio').hidden=which!=='drivers';
 if(which==='settings'){
  const graphics=playing?(window.parkScene?'WebGPU':'WebGL 2 compatibility'):Departures.graphics();
  txt=row('3D renderer','<span id="graphicsMode">'+graphics+'</span>',installedBuild?'Linux build '+installedBuild:'')+row('Graphics',select('Graphics',{auto:'Full detail',high:'High resolution',lite:'Performance'},quality),'Full detail renders at 720p to 1080p to fit your display. High resolution uses 1080p to 1440p. Performance uses 540p with fewer effects.')+
  row('Touch controls',select('Touch',{auto:'Auto',yes:'Always',no:'Off'},touch))+
  row('Time of day',select('Time',['Day','Night'],+night))+row('Weather',select('Weather',['Fair','Local weather','Rain','Snow'],weather))+
  row('Rivals',select('Rivals',['Friendly','Rally','Expert'],difficulty))+
  row('Starting position',select('Grid',{front:'5th',back:'12th'},rearGrid?'back':'front'))+
  row('Auto gas',select('AutoGas',{off:'Off',on:'On'},autoGas?'on':'off'),'Race only. You steer and brake. Release the brake to accelerate.')+
  row('Race format',select('Items',formats,rules,'Race format'),'<span id="formatHint" aria-live="polite">'+descriptions[rules]+'</span>')+
  (installedBuild?'':row('Play offline',btn('Save park','savePark'),'Keep this park’s game files on this device.')+
  '<p id="cacheMsg" role="status" class="subtle"></p>')+row('PARKBOUND',btn('About','about'),'Park sources and credits');
 }
 if(which==='info')txt='<p class="subtle">An independent game inspired by visits to America’s national parks. Real mapped routes and elevation data inform the landscapes. Racing lines, weather, jumping, off-trail driving and scenery are game adaptations. The Lost &amp; Found outposts and radio stories are fictional. Follow posted park rules when visiting in person.</p><p class="subtle">Terrain and mapping include USGS 3DEP and National Park Service data. <a href="sources.txt" target="_blank" rel="noopener">Park research and controller illustrations</a></p><p class="subtle">Built with <a href="Godot-Notices.txt" target="_blank">Godot Engine</a> and <a href="Lato-licence.txt" target="_blank">Lato</a>. Button symbols adapted from <a href="https://kenney.nl/assets/input-prompts" target="_blank" rel="noopener noreferrer">Kenney Input Prompts</a> (CC0). The game stores your settings, Lost &amp; Found progress and reusable park files in this browser.</p>';
 if(Guide.sections[which])txt=Guide.render(which);
 if(which==='pause'){
  const racing=mode==='race',ground=['drive','walk','air'].includes(lastView);
  const pair=(a,b)=>'<div class="toggleGroup">'+a+b+'</div>';
  const region=window.parkScene?.roam;
  const place=region?region.locality():mode==='studio'?'':parks[tag][2];
  const subtitle=[place,racing?formats[rules]:mode==='studio'?'Model Studio':'Explore',window.parkScene?'WebGPU':'WebGL 2'].filter(Boolean);
  txt='<p class="subtle">'+subtitle.join(' &nbsp; · &nbsp; ')+'</p>'+
  row('Sound',btn(mute?'Off':'On','toggleSound'))+(Duo.live?'':row('Touch controls',select('Touch',{auto:'Auto',yes:'Always',no:'Off'},touch)))+
  row('Display',btn(document.fullscreenElement?'Windowed':'Full screen','full'))+row('How to play',btn('Controls','keys'))+
  (Duo.live?'':row('Controller',btn(Controller.pad?'Test controller':'Connect controller','pausePad')))+
  (!Duo.live&&(racing||ground)?row('Camera',pair(btn('Recenter','center'),racing||lastView==='drive'?btn('Switch view','perspective'):'')):'')+
  (Duo.live?row('P1 · Auto gas',select('AutoGas',{off:'Off',on:'On'},autoGas?'on':'off'))+
   row('P2 · Auto gas',select('SecondGas',{off:'Off',on:'On'},Duo.gas(1)?'on':'off'))+
   row('Race',btn('Restart','restart'),'Press down on your D-pad for Auto drive. Click your right stick to recenter.'):
   racing?row('Auto gas',select('AutoGas',{off:'Off',on:'On'},autoGas?'on':'off'))+row('Race',pair(btn('Auto drive','autoDrive'),btn('Restart','restart'))):
   (lastView==='map'?'':row('Postcard',btn('Take photo '+(Controller.source==='pad'?Legend.key(Controller.pad,2):'· O'),'snapshot'))+row('Zoom',pair(btn('−','outZoom'),btn('+','inZoom')))))+
  (window.parkScene?.roam?row('Explore',pair(btn('Park map','allPlaces'),btn('Trail guide','trailGuide'))):'')+
  row('Weather and time',pair(btn('Weather','rain'),btn('Day / night','day')))+
  '<div class="actions"><button id="resume" class="primary">Resume</button><button id="return" class="glass">Leave park</button></div>';
 }
 box.innerHTML=txt;box.scrollTop=0;$('sheet').scrollTop=0;
 if(!$('sheet').open)$('sheet').showModal();
 const bind=(id,fn)=>{if($(id))$(id).onclick=fn};
 const pick=(id,fn)=>{if($(id))$(id).onchange=()=>fn($(id).value)};
 bind('checkPad',()=>Guide.start('controls','pad'));
 bind('pausePad',()=>Guide.start('pause'));
 bind('directEdit',Guide.edit);
 bind('setupFromHelp',()=>Guide.start('controls','setup'));
 pick('PreviewButtons',v=>{previewFamily=v;sheet('controls');$('PreviewButtons').focus()});
 bind('toPause',()=>sheet('pause'));
 bind('allPlaces',()=>sheet('atlas'));
 bind('trailGuide',()=>{$('sheet').close();window.parkControl('trail_map')});
 if(which==='atlas'){
  fieldAtlas=window.parkScene.roam.showMap($('sheet'),box);
  fieldAtlas.hints(Controller.source==='pad'?i=>Legend.key(Controller.pad,i):null,Controller.source==='touch');
 }
 if(which==='duo')Duo.bind();
 Guide.bind(which);
 Controller.unarm();
 pick('Graphics',v=>{quality=v;save('quality',v)});
 pick('Touch',v=>{touch=v;save('touch',v);if(playing){window.parkControl('touch',useTouch());touchView(lastView,true)}});
 pick('Grid',v=>rearGrid=v==='back');
 pick('AutoGas',v=>{autoGas=v==='on';if(playing&&mode==='race')window.parkControl?.('auto_gas',autoGas)});
 pick('SecondGas',v=>Duo.setGas(1,v==='on'));
 pick('Items',v=>{
  rules=v;save('items',v);$('formatHint').textContent=descriptions[v];
  history.replaceState(null,'',raceURL());
 });
 pick('Time',v=>night=v==='1');pick('Weather',v=>weather=+v);pick('Rivals',v=>difficulty=+v);
 bind('about',()=>sheet('info'));bind('keys',()=>sheet('controls'));bind('toggleSound',()=>{toggleMute();$('toggleSound').textContent=mute?'Off':'On'});
 bind('full',async()=>{try{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen();$('sheet').close()}catch{$('full').textContent='Unavailable'}});
 bind('resume',()=>$('sheet').close());bind('return',exit);
 for(const [control,key] of [['restart','F2'],['autoDrive','G'],['snapshot','O'],['inZoom','Equal'],['outZoom','Minus'],['rain','F'],['day','N'],['center','R'],['perspective','Z']])bind(control,()=>{$('sheet').close();setTimeout(()=>tap(key),110)});
 bind('savePark',offline);
}
$('startHere').onclick=()=>sheet('places');
$('connectPad').onclick=()=>Guide.start();
$('dismiss').onclick=()=>{if(!Duo.repair)$('sheet').close()};
$('sheet').addEventListener('close',()=>{
 if(fieldAtlas){fieldAtlas.dispose();fieldAtlas=null}
 if(playing&&!unfocused){window.parkControl?.('pause',false);$('canvas').focus()}
});
$('sheet').addEventListener('click',e=>{if(!Duo.repair&&e.target===$('sheet')){const r=$('sheet').getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)$('sheet').close()}});
$('help').onclick=()=>sheet('controls');$('options').onclick=()=>sheet('settings');$('volume').onclick=toggleMute;$('driver').onclick=()=>sheet('drivers');$('pause').onclick=()=>sheet('pause');
$('cancel').onclick=exit;
document.addEventListener('click',e=>{
 const b=e.target.closest('button');if(!b)return;
 const d=b.dataset;
 if(d.place!==undefined)Departures.select(+d.place);
 if(d.tag){choose(d.tag);document.querySelector('[data-tag="'+d.tag+'"]').focus({preventScroll:true})}
 if(d.driver!==undefined){chooseDriver(+d.driver);save('driver',crew[driver]);$('sheet').close()}
 if(d.course){choose(d.course);$('sheet').close();$('race').focus({preventScroll:true})}
 if(d.play){if($('sheet').open)$('sheet').close();start(d.play)}
});
function exit(){location.replace(raceURL())}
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
 const racing=[...(rules!=='driving'?[['Shift','Boost','aux']]:[]),...(rules==='on'?[['E','Item','aux']]:[]),['Space','Drift','aux']];
 const pedals=state==='finish'?[['Enter','Again','go']]:[...(state==='race'?racing:state==='drive'?[['Shift','Boost','aux'],['Space','Jump','aux']]:state==='air'?[['Q','Lower','aux'],['E','Rise','aux']]:[]),['S',state==='race'||state==='drive'?'Brake':'Back'],['W','Go','go']];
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
 if(graphicsLost)return;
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
// Keep the original simulation paused through a lost 3D device. A failed
// restart stays on this screen. Only the player can abandon the current run.
let graphicsLost=false;
window.parkRenderError=error=>{
 if(graphicsLost)return;
 graphicsLost=true;
 console.warn('WebGPU stopped',error);
 playing=false;launching=true;window.ready=false;
 release();
 if(document.pointerLockElement===gameCanvas)document.exitPointerLock();
 if($('sheet').open)$('sheet').close();
 window.parkControl?.('pause',true);
 $('desk').hidden=false;$('play').hidden=true;$('load').hidden=false;
 $('progress').hidden=true;
 const amount=$('amount');
 amount.textContent='';amount.classList.add('recovery');
 const retry=document.createElement('button'),fallback=document.createElement('button');
 const held=ready&&window.parkScene&&window.parkControl;
 $('message').textContent=held?'Game paused. The graphics connection dropped.':'The graphics connection dropped.';
 if(held){
  retry.id='reconnectGPU';retry.className='primary';retry.textContent='Reconnect and resume';
  retry.onclick=async()=>{
   retry.disabled=true;
   $('message').textContent='Restoring the view…';
   try{
    const next=await window.parkScene.reconnect();
    window.parkScene=next;
    window.parkControl('new_renderer');
    await next.device.queue.onSubmittedWorkDone();
    if(next.failed||!next.frames)throw Error('No view was restored');
    graphicsLost=false;unfocused=false;
    $('desk').hidden=true;$('play').hidden=false;
    amount.replaceChildren();amount.classList.remove('recovery');
    playing=true;window.ready=true;launching=false;
    fitCanvas();gameCanvas.focus({preventScroll:true});
    window.parkControl('focus',Duo.repair||document.hidden);
    updateAudio();touchView(lastView||mode,true);Duo.ready();
    if(document.hidden||!document.hasFocus())suspend();
   }catch(e){
    console.warn('Could not restore graphics',e);
    $('message').textContent='Still paused. Try again or go back to parks.';
    retry.disabled=false;retry.focus();
   }
  };
  amount.append(retry);
 }
 fallback.id='useGL';fallback.className='glass';fallback.textContent='Open WebGL 2 menu';
 fallback.onclick=()=>{
  const url=new URL(location.href);
  url.searchParams.set('renderer','gl');url.searchParams.delete('place');
  location.assign(url);
 };
 amount.append(fallback);
 (held?retry:$('cancel')).focus();
};
window.parkFail=message=>{
 if(ready||graphicsLost)return;
 $('message').textContent=message;$('amount').textContent='';$('progress').hidden=true;
};
// The keyboard trail shortcuts can return from a remote start instantly.
// Hold simulation while the original loop is fetched for the first time.
window.parkLoadTrail=async scene=>{
 const valid=()=>!graphicsLost&&scene===window.parkScene&&!scene.stopped;
 if(!valid())return;
 playing=false;launching=true;release();
 if(document.pointerLockElement===gameCanvas)document.exitPointerLock();
 if($('sheet').open)$('sheet').close();
 window.parkControl('pause',true);
 $('desk').hidden=false;$('play').hidden=true;$('load').hidden=false;
 $('progress').removeAttribute('value');$('progress').hidden=false;
 $('message').textContent='Loading '+parks[tag][2]+'…';
 $('amount').textContent='Preparing the trail';
 $('cancel').focus();
 while(valid()){
  try{
   await scene.roam.trailMesh.load();
   if(!valid())return;
   $('desk').hidden=true;$('play').hidden=false;
   playing=true;launching=false;
   fitCanvas();gameCanvas.focus({preventScroll:true});
   unfocused=document.hidden||!document.hasFocus();
   window.parkControl('focus',unfocused);
   updateAudio();touchView(lastView||mode,true);
   return;
  }catch(error){
   if(!valid())return;
   $('amount').textContent='Waiting for scenery. Retrying…';
   await new Promise(res=>setTimeout(res,2700));
  }
 }
};
let arriving=false;
window.parkReady=async()=>{
 if(ready||arriving||graphicsLost)return;
 if((mode==='guided'||mode==='drive')&&Departures.away()){
  arriving=true;
  try{await Departures.arrive(mode==='guided')}
  catch(e){
   console.warn('Could not start the trip',e);
   window.parkFail(!window.parkScene&&!districtOnly(tag)?'This starting point needs WebGPU. Choose the first trail to use compatibility mode.':'This starting point couldn’t load. Check your connection or choose another stop.');
   return;
  }finally{arriving=false}
 }
 if(graphicsLost)return;
 Pads.armLaunch(mode==='race');
 ready=window.ready=playing=true;launching=false;
 $('desk').hidden=true;$('play').classList.remove('booting');$('canvas').focus();
 updateAudio();touchView(lastView||mode,true);Controller.ready();Duo.ready();
 fitCanvas();
};
async function start(kind){
 if(tag==='VOGS'&&kind==='race'){sheet('tracks');return}
 if(playing||launching)return;
 launching=true;mode=kind;
 if(Departures.waiting()&&['guided','drive'].includes(kind))await Departures.discover();
 const alternate=(kind==='drive'||kind==='guided')&&!!Departures.away();
 const duoOptions=Duo.options();
 $('play').classList.toggle('pairedRace',Duo.live);
 const lite=quality==='lite';
 $('load').style.setProperty('--park-image',$('panorama').style.backgroundImage);
 $('route').textContent=parks[tag][0]+'   /   '+({race:(Duo.live?'2P · ':'')+formats[rules],drive:'Explore',guided:alternate?'Guided drive':'Guided visit',studio:'Model Studio'})[kind];
 $('load').hidden=false;$('cancel').focus();$('play').hidden=false;$('play').classList.add('booting');$('play').classList.toggle('racing',kind==='race');$('play').classList.toggle('studio',kind==='studio');
 fitCanvas();
 if(!window.WebAssembly||!document.createElement('canvas').getContext('webgl2'))return window.parkFail('Enable hardware acceleration and WebGL 2 in your browser to play.');
 if(!window.DecompressionStream)return window.parkFail('Open this game in a current browser that supports compressed game files.');
 try{
  const script=document.createElement('script');script.src='park.js';
  await new Promise((resolve,reject)=>{script.onload=resolve;script.onerror=()=>reject(Error('Could not load the engine. Check your connection.'));document.head.append(script)});
  await runPark({code:tag,departure:alternate?Departures.current().i:0,driver,quality,...duoOptions,studio:kind==='studio',explore:kind==='drive'||kind==='guided',guided:kind==='guided'&&!alternate,drive_explore:kind==='drive'||alternate,touch:useTouch(),autodrive:false,weather,night,difficulty,rear_grid:rearGrid,auto_gas:autoGas,items:rules==='on',boosts:rules!=='driving',lite},(value,loaded,total)=>{
   if(graphicsLost)return;
   $('progress').value=value;$('amount').textContent=(loaded/1e6).toFixed(1)+' / '+(total/1e6).toFixed(1)+' MB';
   $('message').textContent=value>.93?(kind==='studio'?'Lighting the studio…':'Building the landscape…'):value>.45?'Loading '+(alternate?Departures.current().name:parks[tag][2])+'…':'Packing the kart…';
  });
 }catch(e){console.error(e);window.parkFail(districtOnly(tag)&&/WebGPU/i.test(String(e))?'This destination needs WebGPU. Choose a browser with hardware acceleration enabled.':navigator.onLine?'Couldn’t load this park. Check your browser and try again.':'Save this park while online to play it offline.')}
}
document.addEventListener('keydown',e=>{
 if(playing||launching||$('sheet').open)return;
 if(e.key==='ArrowLeft'||e.key==='ArrowRight'){
   e.preventDefault();const i=openParks.indexOf(tag);
   choose(openParks[(i+(e.key==='ArrowRight'?1:openParks.length-1))%openParks.length]);
 }else if(e.key==='Enter'&&!e.target.closest('button'))start(openParks.includes(tag)?'drive':'race');
});
choose(tag,false);chooseDriver(driver);updateAudio();Departures.discover();
let registration=null;
if(!installedBuild&&'serviceWorker' in navigator){
 registration=navigator.serviceWorker.register('./sw.js',{scope:'./'}).catch(()=>null);
}
async function offline(){
 const msg=$('cacheMsg'),button=$('savePark');
 if(!registration||!window.caches){msg.textContent='Offline access requires a browser with site storage enabled.';return}
 const codes=districtOnly(tag)?['wasm','pck','gauge',...(stages[tag]?[tag+'play']:[])]:[...new Set([...parkFiles(tag,true),...(openParks.includes(tag)?[...parkFiles(tag,false),...Array.from({length:16},(_,i)=>tag+'z'+i)]:[])])];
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
  if(window.isSecureContext&&navigator.gpu&&new URLSearchParams(location.search).get('renderer')!=='gl'){
   const physics=districtOnly(tag)?new Set(codes):new Set([...supportFiles(tag,true),...(openParks.includes(tag)?supportFiles(tag,false):[])]);
   for(const id of physics){
    if(codes.includes(id))continue;
    for(const part of packParts(id)){
     await chunk(part,cache);
     if(!await cache.match(part[0]))throw Error('storage');
    }
   }
   const {saveGPU}=await import('./gpu/offline.js');
   await saveGPU(tag,openParks.includes(tag),cache,chunk,(n,total)=>{
    msg.textContent='Saving '+parks[tag][0]+' scenery · '+n+' of '+total;
   });
  }
  const shell=await caches.open('parkbound-local-art');
  await shell.addAll([...Departures.files(tag),...crew.map((_,i)=>'art/kart_'+i+'.webp'),...crew.map((_,i)=>'art/face_'+i+'.webp'),'art/'+tag+(openParks.includes(tag)?'':'-race')+'.webp']);
  msg.textContent=parks[tag][0]+' is saved. Reopen this link on this device to play offline.';
 }catch(e){msg.textContent='The browser couldn’t save every file. Check connection and site storage, then try again.'}
 button.disabled=false;
}
