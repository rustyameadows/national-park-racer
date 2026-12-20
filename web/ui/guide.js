'use strict';
// Pairing happens in the OS. The guide never requests Bluetooth, HID or
// USB access. It waits for a gamepad the browser already makes visible.
const Guide=(()=>{
 const osNames={windows:'Windows',mac:'Mac',ios:'iPhone or iPad',android:'Android',chrome:'Chromebook',linux:'Linux',other:'Other device'};
 const machine=()=>{
  const ua=[navigator.userAgentData?.platform,navigator.userAgent,navigator.platform].join(' ');
  if(/iPhone|iPad|iPod/i.test(ua)||/Mac/i.test(ua)&&navigator.maxTouchPoints>1)return 'ios';
  if(/android/i.test(ua))return 'android';
  if(/CrOS/i.test(ua))return 'chrome';
  if(/Win32|Windows/i.test(ua))return 'windows';
  if(/Mac/i.test(ua))return 'mac';
  return /Linux/i.test(ua)?'linux':'other';
 };
 const paths={
  windows:'Settings → Bluetooth &amp; devices → Add device → Bluetooth',
  mac:'System Settings → Bluetooth',
  ios:'Settings → Bluetooth',
  android:'Settings → Connected devices → Pair new device',
  chrome:'Settings → Bluetooth → Pair new device',
  linux:'Settings → Bluetooth',
  other:'Bluetooth settings → Add a device'
 };
 const apple='https://support.apple.com/en-us/111099';
 const guides={
  windows:'https://support.microsoft.com/en-us/windows/hardware/bluetooth/pair-a-bluetooth-device-in-windows',
  mac:'https://support.apple.com/guide/games/connect-a-game-controller-devf8cec167c/mac',ios:apple,
  android:'https://support.google.com/android/answer/9075925?hl=en',
  chrome:'https://support.google.com/chromebook/answer/2587653?hl=en',
  linux:'https://help.gnome.org/gnome-help/bluetooth-connect-device.html'
 };
 const models={
  xbox:{name:'Xbox',sub:'Xbox One & Series',pair:'Turn it on. Hold the small <b>Pair</b> button on top until the Xbox light blinks quickly.',find:'Xbox Wireless Controller',tip:'Some older Xbox One pads need a cable or an Xbox wireless adapter. Check that your model supports Bluetooth.',home:'Turn on the Xbox. Press Pair on the console, then hold Pair on the controller until the light flashes. You can also reconnect with a USB data cable.',link:'https://support.xbox.com/en-US/help/hardware-network/controller/connect-xbox-wireless-controller-to-pc'},
  ps5:{name:'PlayStation',sub:'DualSense & DualShock 4',pair:'With the controller off and unplugged, hold <b>Create</b> and <b>PS</b> together until the light bar blinks.',find:'DualSense Wireless Controller',tip:'The small Create button is just left of the touchpad. It may appear as Wireless Controller on your device.',home:'Connect it to the powered-on PS5 with a USB data cable and press the PS button.',link:'https://www.playstation.com/en-us/support/hardware/pair-dualsense-controller-bluetooth/'},
  ps4:{name:'PlayStation',sub:'DualShock 4',pair:'With the controller off and unplugged, hold <b>Share</b> and <b>PS</b> together until the light bar flashes.',find:'Wireless Controller',tip:'Share is just left of the touchpad. If it wakes your console, turn it off and try again.',home:'Connect it to the powered-on PS4 with a USB data cable and press the PS button.',link:'https://www.playstation.com/en-us/support/hardware/ps4-pair-dualshock-4-wireless-with-pc-or-mac/'},
  switch:{name:'Nintendo',sub:'Switch Pro Controller',pair:'Hold the small <b>SYNC</b> button beside the USB-C port until the player lights start moving.',find:'Pro Controller',tip:'These steps are for the original Switch Pro. Computer support varies. A single Joy-Con has fewer controls.',home:'On Switch, choose Controllers → Change Grip/Order and hold SYNC on the Pro Controller. You can also plug it into the powered dock.',link:'https://www.nintendo.com/au/support/articles/nintendo-switch-pro-controller-diagram/'},
  switch2:{name:'Nintendo',sub:'Switch 2 Pro',tip:'Nintendo officially supports this controller on Switch 2 only. Browser support depends on your system and adapter.',home:'Connect the controller by USB to the powered Switch 2 dock while the console is docked.',link:'https://en-americas-support.nintendo.com/app/answers/detail/a_id/68224/'},
  bitdo:{name:'8BitDo',sub:'SN30 Pro',find:'8BitDo SN30 Pro',tip:'These instructions are for the Bluetooth SN30 Pro. For another model, select Other. The controller may appear as an Xbox or PlayStation pad depending on its mode.',home:'With the Bluetooth SN30 Pro off, hold Y and Start for Switch mode. On Switch choose Controllers → Change Grip/Order, then hold Pair on the pad for three seconds.',link:'https://support.8bitdo.com/'},
  generic:{name:'Other controller',sub:'USB, wireless or adaptive',pair:'Put your controller in <b>pairing mode</b> using its instructions. Look for a blinking light.',find:'your controller',tip:'If it came with a USB receiver, plug that in instead. Some pads have a PC or XInput mode.',home:'Use your console’s controller settings to pair again. Some controllers can remember more than one device.'}
 };
 const sections={diagram:'Controller views',setup:'Connect a controller',pair:'Connect a controller',pad:'Test controller',identify:'Check face buttons',remap:'Customize buttons',learn:'Choose a button',confirm:'Swap buttons?',calibrate:'Set up triggers',reset:'Restore defaults?',recover:'Controller disconnected'};
 const actions=['Accelerate','Brake / reverse','Look back','Boost','Item / jump','Drift / jump','Boost · left','Boost · right','Map','Pause','Walk / drive','Center camera','View / zoom in','Guide / zoom out','Steer left','Steer right'];
 const controlNames=['Gas','Brake','Rear','Boost','Item / jump','Drift / jump','Boost','Boost','Map','Pause','Walk','Center'];
 let os=machine(),model='xbox',transport='bt',origin='',lost='',target=-1,other=-1,viewHeld=false,testTime=0;
 let seenTriggers=0,flash='',cal=null,face=null,returnTab='pad',captureUntil=0;
 const current=()=>Controller.pad;
 const link=(url,title)=>'<a href="'+url+'" target="_blank" rel="noopener noreferrer">'+title+' ↗</a>';
 const chevron='<svg class="chev" viewBox="0 0 20 20" aria-hidden="true"><path d="m7 4 6 6-6 6"/></svg>';
 const logo='<svg class="tooth" viewBox="0 0 64 28" aria-hidden="true"><circle cx="37" cy="10" r="9" fill="#fbc258"/><path d="m1 27 17-19 7 6L33 6l8 10 4-4 18 15Z" fill="#357265"/><path d="m13 14 5-6 7 6-6-1-2 2Z" fill="#f8efd3"/></svg>';
 function action(id,text,css='secondary'){
  return '<button class="guideButton '+css+'" id="'+id+'">'+text+'</button>';
 }
 const callout=(text,ok=false)=>'<div class="pairSignal'+(ok?' good':'')+'" role="status"><i></i>'+text+'</div>';
 const ready=()=>current()?callout(Pads.connectedName(current()),true):
  callout(Pads.unavailable?'Gamepad access is unavailable in this browser.':'Already paired? Press a button in this tab.');
 const share=()=>'<button class="textLink" id="copyGuide">Copy setup link</button>';
 function picker(){
  const options=[
   ['xbox','xbox','Xbox','Series X|S &amp; Xbox One'],
   ['ps5','ps5','PlayStation','DualSense &amp; DualShock 4'],
   ['switch','switch2','Nintendo','Switch Pro &amp; Switch 2 Pro'],
   ['bitdo','bitdo','Other controllers','8BitDo SN30 Pro &amp; more']
  ];
  return '<p class="guideLead">Which controller do you have?</p><div class="padGrid">'+options.map(([f,art,name,sub])=>
   '<button class="padChoice" data-model="'+f+'"><span class="plate">'+PadArt.draw(art)+'</span>'+
    '<span class="choiceInfo"><b>'+name+'</b><small>'+sub+'</small></span>'+chevron+'</button>').join('')+
   '</div><div class="guideFooter">'+ready()+share()+'</div><div class="guideFallback"><button class="textLink" id="skipSetup">Play with keyboard or touch</button></div>';
 }
 function tabs(id,list,value){
  return '<div class="pairTabs">'+Object.entries(list).map(([v,n])=>'<button id="'+id+v+'" data-'+id+'="'+v+'" aria-pressed="'+(value===v)+'">'+n+'</button>').join('')+'</div>';
 }
 // Both the setup instructions and live test open the same larger plates.
 // Keep this view transient. It must never select or remap a controller.
 let detail;
 const magnify='<svg aria-hidden="true" viewBox="0 0 24 24"><circle cx="10" cy="10" r="7"/><path d="m15 15 6 6M7 10h6m-3-3v6"/></svg>';
 function preview(kind,mode,start){
  const live=mode==='live';
  return '<button id="showDiagram" class="plate diagramLink'+(live?' livePlate':'')+
   '" aria-label="Enlarge '+PadArt.label(kind)+' and see all views" title="Front, top and back">'+
   PadArt.draw(kind,mode,start)+'<span class="magnify">'+magnify+'</span></button>';
 }
 const startButton=()=>({windows:3,mac:1,ios:0,android:0})[os];
 const guideMode=()=>model==='generic'||model==='switch2'&&transport==='bt'?'pick':transport;
 function enlarge(){
  const test=activeSheet==='pad',kind=test?current()?.family||'generic':model;
  const mode=test?'live':guideMode(),view=PadArt.first(kind,mode);
  detail={from:activeSheet,kind,mode,view,scroll:$('sheet').scrollTop,adjust:$('adjust')?.open};
  sheet('diagram');
  focusHere('angle'+view);
 }
 function shrink(){
  sheet(detail.from);
  if($('adjust'))$('adjust').open=!!detail.adjust;
  $('sheet').scrollTop=detail.scroll;
  focusHere('showDiagram');
 }
 function diagram(){
  const {kind,mode,view,from}=detail;
  const diagram=PadArt.illustration(kind,view,mode,startButton());
  return '<div class="viewTools">'+action('shrinkPad',from==='pad'?'‹ Controller test':'‹ Connection guide','backLink')+
   tabs('angle',PadArt.views,view)+'</div>'+
   '<div class="plate enlargedPlate" id="detailArt" data-mode="'+mode+'">'+diagram+'</div>';
 }
 function pairing(){
  const m=models[model],ps=model.startsWith('ps'),nintendo=model.startsWith('switch'),bt=transport==='bt';
  const sn=model==='bitdo',other=model==='generic',switch2=model==='switch2';
  const platform=({mac:'macos',ios:'apple',windows:'windows',android:'android'})[os];
  const manual=sn&&platform?'https://manual.8bitdo.com/sn30pro/sn30pro_bluetooth_'+platform+'.html':m.link;
  const help=os==='ios'||os==='mac'?(model==='xbox'?'https://support.apple.com/en-us/111101':ps?'https://support.apple.com/en-us/111100':manual):manual;
  const start=startButton();
  const combo=start==null?'Choose your device mode in the SN30 Pro manual.':
   'With the controller off, hold <b>'+Legend.name('bitdo',start)+' + Start</b> to turn it on.';
  const setup=sn?combo+' Hold the small <b>Pair</b> button on top for three seconds.':m.pair;
  const target=sn&&os==='mac'?'Wireless Controller':m.find;
  const fallback=bt||switch2?m.tip:'A cable that only charges won’t work. Try another cable or USB port. Wired support depends on your device and controller.';
  const steps=switch2?[
    'Nintendo supports the <b>Switch 2 Pro</b> on Switch 2 only. Your browser may not see it over '+(bt?'Bluetooth.':'USB.'),
    'If your system or adapter already recognizes it as a gamepad, leave it connected. For an original Pro Controller, choose <b>Switch Pro</b>.'
   ]:bt?[setup,'Open <b>'+paths[os]+'</b>. Choose <b>'+target+'</b> and confirm.'+
    (os==='windows'?'<a class="settingsLink" href="ms-settings:bluetooth">Open Bluetooth settings ↗</a>':'')]:
   ['Use a <b>USB data cable</b> that fits your controller. If it came with a wireless receiver, you can try that instead.',
    'Connect it directly to your device. Turn the controller on and give it a moment to appear.'];
  steps.push('Return to this tab and <b>press a face button</b>. The controller test opens automatically.');
  const versions=ps?{ps5:'DualSense',ps4:'DualShock 4'}:nintendo?{switch:'Switch Pro',switch2:'Switch 2 Pro'}:
   sn||other?{bitdo:'SN30 Pro',generic:'Other'}:null;
  const label=other?'Other controllers':sn?'8BitDo':model==='xbox'?'Xbox Wireless':m.name;
  const drawing=preview(model,guideMode(),start);
  return '<div class="pairTools">'+action('pickAgain','‹ Controllers','backLink')+select('Device',osNames,os)+'</div>'+
   '<div class="pairBody"><section class="pairPreview">'+drawing+'<h3>'+label+'</h3>'+
   (versions?tabs('edition',versions,model):'')+'</section><div class="pairSteps">'+tabs('via',{bt:'Bluetooth',usb:'USB cable'},transport)+
   '<ol>'+steps.map(t=>'<li>'+t+'</li>').join('')+'</ol></div></div>'+
   '<div class="guideFooter">'+ready()+(current()?action('showTester','Test controller','primary'):share())+'</div>'+
   '<details><summary>Having trouble?</summary><p>'+fallback+'</p><p>Click this tab, then press and release a button. If nothing happens, try another browser. Keyboard and touch always work without pairing.</p>'+
   '<div class="sourceLinks">'+(guides[os]?link(guides[os],osNames[os]+' help'):'')+(help?link(help,model==='switch'?'Button diagram':'Controller help'):'')+'</div></details>'+
   '<details><summary>Back to your console</summary><p>'+m.home+'</p></details>';
 }
 function inspector(p){
  const f=p?.family||'generic',slot=p?.cfg;
  const canLearn=p&&!p.standard&&!p.hub;
  const lamps=controlNames.map((n,i)=>'<span id="lamp'+i+'">'+Legend.key(p,i)+n+'</span>').join('');
  const end=origin==='controls'?'Back to controls':origin==='pause'?'Back to pause':origin==='recover'?'Back to game':'Back to parks';
  const check=p&&p.available[0]&&p.available[1]&&p.cfg.bind.slice(0,4).every((n,i)=>n===i);
  const layout=p?'<label class="padProfile">Layout '+select('PadStyle',{auto:'Automatic',...Pads.styles},slot.style)+'</label>':'';
  return '<div class="testHeader"><div id="padStatus" role="status" class="testStatus"></div>'+layout+'</div>'+
   '<div class="liveLayout">'+preview(f,'live')+'<div class="padLights">'+lamps+'</div></div>'+
   (p&&['generic','ps'].includes(f)?'<p class="profileHelp">Your browser hides the model. Choose the closest layout above.</p>':'')+
   '<p id="triggerTip" class="tip" role="status"></p>'+Flick.panel(p)+
   '<div class="testActions">'+(check?action('matchFace',p.family.startsWith('ps')?'Check ✕ and ○':'Check A and B','backLink'):'')+
   (p?action('editBindings','Customize buttons'):action('openGuide','Connect controller'))+
   action('checkDone',(p?Legend.key(p,9):'')+end,'primary')+'</div>'+
   (p?'<details id="adjust"><summary>Layout and troubleshooting</summary>'+
    '<p>Changing the picture keeps your controls in place. '+(check?'Check the face buttons if gas and brake feel reversed.':'Use Customize buttons to change your assignments.')+'</p>'+
    row('Right stick axes',select('Axes',{auto:'Automatic',23:'2 + 3',34:'3 + 4',25:'2 + 5',45:'4 + 5'},p.hub?'34':slot.layout),
     p.hub?'The Linux Hub uses 3 + 4.':'If looking around feels wrong, circle the right stick without touching the triggers.')+
    (canLearn?row('Rear triggers',btn('Set up triggers','rawTriggers'),'For a controller with unrecognized trigger signals.'):'')+
    '<p>If a test light stays dark, try a USB data cable or a different browser. You can use the face button for Boost with the gas held down.</p>'+
    '<div class="guideFooter">'+action('openGuide','Pair another controller','backLink')+share()+'</div></details>':'')+
   '<button class="guideButton primary" hidden id="useStick"></button><p id="mapNotice" role="status"></p>';
 }
 function remap(p){
  const bindings=actions.map((n,i)=>'<button class="binding" data-assign="'+i+'" '+(p.available[p.map[i]]?'':'disabled')+'><span>'+n+'</span>'+Legend.key(p,i)+'</button>').join('');
  const storage=flash||'Choose an action, then press the button you want. Changes stay in this browser for this layout.';
  return '<p class="guideLead" role="status">'+storage+'</p><div class="bindings">'+bindings+'</div>'+
   '<div class="testActions">'+action('defaults','Restore defaults')+action('remapDone','Done','primary')+'</div>';
 }
 function assign(p){
  return '<div class="capture"><div class="plate">'+PadArt.draw(p.family,'live')+'</div><h3>'+actions[target]+'</h3>'+
   '<p id="waiting" role="status">Release the buttons, then press one to assign it.</p>'+
   action('backEdit','Cancel')+'</div>';
 }
 function confirm(p){
  const entry=(i,j)=>'<div class="swapRow">'+actions[i]+'<span>'+Legend.key(p,i)+' → '+Legend.key(p,j)+'</span></div>';
  return '<p class="guideLead">This also changes the matching shortcuts in menus and both game modes.</p>'+entry(target,other)+entry(other,target)+
   '<div class="testActions">'+action('backEdit','Cancel')+action('swapKeys','Swap buttons','primary')+'</div>';
 }
 function identify(p){
  // Use the lettering on the real controller to distinguish a virtual
  // adapter from a native pad, without trusting the model displayed here.
  const ps=p.family.startsWith('ps');
  face={labels:ps?['Cross','Circle','Square','Triangle']:['A','B','X','Y'],slots:[],ready:false,done:false};
  return '<div class="capture"><div class="plate">'+PadArt.draw(p.family)+'</div>'+
   '<h3 id="facePrompt">Release the buttons</h3>'+
   '<p id="waiting" role="status">Use the buttons printed on your controller.</p>'+
   '<div class="testActions">'+action('backPad','Cancel')+
   '<button class="guideButton primary" hidden id="applyFace">Use these buttons</button></div></div>';
 }
 function identifyStep(p){
  const source=Pads.raw()[p.index];
  if(!source)return;
  const held=source.buttons.map((b,i)=>Pads.active(b)?i:-1).filter(i=>i>=0);
  const [a,b,x,y]=face.labels;
  if(!held.length){
   if(face.slots.length===2){
    const correct=p.swap===(face.slots[0]===1);
    face.done=true;
    note('facePrompt',correct?'Buttons match':'Match these buttons?');
    note('waiting',a+' accelerates, '+b+' brakes or reverses, '+x+' looks back and '+y+' boosts.');
    if(correct){note('backPad','Done');focusHere('backPad')}
    else{$('applyFace').hidden=false;focusHere('applyFace')}
    return;
   }
   if(!face.ready)note('facePrompt','Press '+face.labels[face.slots.length]);
   face.ready=true;
   return;
  }
  if(!face.ready)return;
  face.ready=false;
  if(held.length!==1||held[0]>1||face.slots.includes(held[0])){
   note('facePrompt','Try again');
   note('waiting','Release the buttons. Use the two different face buttons, one at a time.');
   return;
  }
  face.slots.push(held[0]);
  note('facePrompt','Release '+face.labels[face.slots.length-1]);
  note('waiting','Nothing changes until you confirm.');
 }
 function calibrate(){
  return '<p class="guideLead">Keep both sticks centered. We’ll check each trigger separately.</p>'+
   '<div class="capture"><div class="plate">'+PadArt.illustration(current().family,'top','live')+'</div><p role="status" id="waiting">Release both triggers.</p>'+
   '<div class="testActions">'+action('backPad','Cancel')+'<button class="guideButton primary" hidden id="saveTriggers">Save triggers</button></div></div>';
 }
 function recovery(p){
  const label=playing&&mode==='race'?'race':mode==='studio'?'studio session':'visit';
  return '<div class="capture">'+logo+'<p>Your '+label+' is paused.</p>'+
   (p?callout(Pads.connectedName(p),true):callout('Reconnect your '+lost+' and press a button.'))+
   '<div class="testActions">'+(p?action('backGame',Legend.key(p,0)+' Resume','primary'):action('openGuide','Connection help'))+
   action('keepPlaying','Use keyboard or touch',p?'secondary':'primary')+'</div>'+action('recoverPause','Pause menu','backLink')+'</div>';
 }
 function render(which){
  const p=current();
  switch(which){
   case 'diagram':return diagram();
   case 'setup':return picker();
   case 'pair':return pairing();
   case 'pad':return inspector(p);
   case 'remap':return remap(p);
   case 'learn':return assign(p);
   case 'confirm':return confirm(p);
   case 'calibrate':return calibrate();
   case 'identify':return identify(p);
   case 'recover':return recovery(p);
   case 'reset':return '<p class="guideLead">Restore the buttons and stick settings for this controller layout? This also clears trigger calibration.</p><div class="testActions">'+action('backEdit','Cancel')+action('applyReset','Restore defaults','primary')+'</div>';
  }
  return '';
 }
 function start(from='desk',page=current()?'pad':'setup'){
  origin=from;flash='';seenTriggers=0;
  sheet(page);
 }
 function disconnect(name){
  lost=name;origin='recover';sheet('recover');
 }
 function finish(){
  if(['pause','controls','recover'].includes(origin)){
   sheet(origin);
   if(origin==='controls')$('checkPad')?.focus({preventScroll:true});
  }else $('sheet').close();
 }
 function back(){
  if(!sections[activeSheet])return false;
  if(activeSheet==='diagram')shrink();
  else if(['learn','confirm','reset'].includes(activeSheet)){flash='';sheet('remap')}
  else if(['remap','calibrate','identify'].includes(activeSheet))sheet('pad');
  else if(activeSheet==='pair')sheet('setup');
  else if(activeSheet==='recover')sheet('pause');
  else finish();
  return true;
 }
 function focusHere(id){$(id)?.focus({preventScroll:true})}
 function refresh(id){
  const top=$('sheet').scrollTop,expand=$('adjust')?.open;
  sheet(activeSheet);
  if($('adjust'))$('adjust').open=!!expand;
  $('sheet').scrollTop=top;
  if(id)focusHere(id);
 }
 function persist(ok,message){
  flash=ok?message:'Storage is blocked. Changes apply to this visit only.';
  if($('mapNotice'))$('mapNotice').textContent=flash;
 }
 function change(config,keep){
  if(!current())return;
  const saved=Pads.update(current(),config);
  Controller.sync();
  refresh(keep);
  persist(saved,'Layout updated.');
 }
 function changed(p,previous){
  if(!$('sheet').open)return;
  if(activeSheet==='diagram'){
   seenTriggers=0;flash='';
   sheet(p||detail.from==='pad'?'pad':'pair');
  }else if(['pair','setup'].includes(activeSheet)){
   if(p&&p!==previous){seenTriggers=0;sheet('pad')}
   else refresh();
  }else if(['pad','remap','learn','confirm','calibrate','identify','reset'].includes(activeSheet)){
   seenTriggers=0;
   flash='';sheet('pad');
  }else if(activeSheet==='recover')sheet('recover');
  else if(activeSheet==='controls')refresh();
 }
 function bind(which){
  if(!sections[which])return;
  const on=(id,fn)=>{if($(id))$(id).onclick=fn};
  const pick=(id,fn)=>{if($(id))$(id).onchange=()=>fn($(id).value)};
  document.querySelectorAll('#body [data-model]').forEach(button=>button.onclick=()=>{
   model=button.dataset.model;transport='bt';sheet('pair');
  });
  on('showDiagram',enlarge);
  if(which==='diagram'){
   $('heading').textContent=PadArt.label(detail.kind);
   on('shrinkPad',shrink);
   for(const tab of document.querySelectorAll('#body [data-angle]')){
    tab.onclick=()=>{
     if(tab.dataset.angle===detail.view)return;
     detail.view=tab.dataset.angle;
     const {kind,view,mode}=detail;
     $('detailArt').innerHTML=PadArt.illustration(kind,view,mode,startButton());
     for(const option of tab.parentElement.children)option.setAttribute('aria-pressed',option===tab);
     if(mode==='live')draw(current());
    };
   }
   if(detail.mode==='live')draw(current());
  }
  for(const type of ['edition','via']){
   document.querySelectorAll('#body [data-'+type+']').forEach(button=>button.onclick=()=>{
    if(type==='edition')model=button.dataset.edition;
    else transport=button.dataset.via;
    refresh(button.id);
   });
  }
  pick('Device',v=>{os=v;refresh('Device')});
  on('copyGuide',async()=>{
   const url=new URL(location.pathname,location.origin);
   url.searchParams.set('setup','controller');
   const b=$('copyGuide');
   try{
    await navigator.clipboard.writeText(url.href);
    b.textContent='Setup link copied';
   }catch{
    // The local link stays local. Offer manual selection if clipboard is off.
    const link=document.createElement('a');link.href=url.href;link.textContent=url.href;
    link.className='selectLink';b.replaceWith(link);
    const selection=window.getSelection();selection?.selectAllChildren(link);
   }
  });
  on('flickSwitch',Flick.toggle);
  on('showTester',()=>sheet('pad'));on('checkDone',finish);on('skipSetup',finish);
  on('openGuide',()=>sheet('setup'));on('pickAgain',()=>sheet('setup'));
  on('backGame',()=>{$('sheet').close()});on('keepPlaying',()=>{
   Controller.input(deviceTouch?'touch':'keyboard');$('sheet').close();
  });
  on('recoverPause',()=>sheet('pause'));
  on('editBindings',()=>{flash='';sheet('remap')});
  on('backEdit',()=>{flash='';sheet('remap')});
  on('defaults',()=>sheet('reset'));
  on('applyReset',()=>{
   persist(Pads.reset(current()),'Default controls restored.');
   Controller.sync();sheet('remap');
  });
  on('remapDone',()=>{if(returnTab==='controls')sheet('controls');else sheet('pad')});
  on('backPad',()=>sheet('pad'));
  on('matchFace',()=>sheet('identify'));
  on('applyFace',()=>{
   if(!face?.done||face.slots.length!==2)return;
   const ok=Pads.update(current(),{letters:face.slots[0]===1?'switch':'xbox',identified:true});
   Pads.block(current());Controller.sync();sheet('pad');
   persist(ok,'Face buttons matched. Try gas and brake.');
  });
  on('rawTriggers',()=>sheet('calibrate'));
  on('saveTriggers',()=>{
   if(!cal||cal.items.length!==2)return;
   const ok=Pads.update(current(),{triggers:cal.items});
   seenTriggers=0;Controller.sync();sheet('pad');
   persist(ok,'Triggers ready. Try them one at a time.');
  });
  on('swapKeys',()=>{
   const p=current();
   if(!p||target<0||other<0)return;
   persist(Pads.exchange(p,target,other),actions[target]+' and '+actions[other].toLowerCase()+' swapped.');
   Pads.block(p);Controller.sync();sheet('remap');
   document.querySelector('[data-assign="'+target+'"]')?.focus();
  });
  document.querySelectorAll('#body [data-assign]').forEach(b=>b.onclick=()=>{
   target=Number(b.dataset.assign);
   other=-1;captureUntil=performance.now()+160;sheet('learn');
  });
  if(which==='pad'){
   returnTab='pad';
   viewHeld=true;testTime=performance.now();window.parkSweep(-1);
   if(current()){
    $('Axes').disabled=current().hub;
    $('PadStyle').setAttribute('aria-label','Controller layout');
    pick('Axes',v=>change({layout:v,triggers:[]},'Axes'));
    pick('PadStyle',v=>change({style:v},'PadStyle'));
    on('useStick',()=>{const v=$('useStick').dataset.pair;if(v)change({layout:v,triggers:[]},'Axes')});
   }
   inspect(current());
  }
  if(which==='calibrate')cal={items:[],time:performance.now()+430};
 }
 function draw(p){
  for(const el of $('body').querySelectorAll('[data-physical]')){
   const value=p?.physical[el.dataset.physical]?.value||0;
   el.classList.toggle('lit',value>.12);
  }
  for(const knob of $('body').querySelectorAll('[data-axis]')){
   const i=+knob.dataset.axis,x=p?.axes[2*i]||0,y=p?.axes[2*i+1]||0;
   const dead=i?Math.hypot(x,y)<=.16:Math.max(Math.abs(x),Math.abs(y))<=.15;
   const r=Math.max(1,Math.hypot(x,y));
   const reach=+knob.dataset.reach/r;
   knob.classList.toggle('moving',!dead);
   knob.style.transform=dead?'none':'translate('+(x*reach)+'px,'+(y*reach)+'px)';
  }
 }
 function note(id,text){
  const el=$(id);if(el&&el.textContent!==text)el.textContent=text;
 }
 function inspect(p){
  const now=performance.now();
  draw(p);
  const status=p?Pads.connectedName(p)+(p.localHub?' · ZL + ZR via local Hub':''):
   (Pads.unavailable?'Controller access unavailable. Try opening the game in your browser.':'Press a button on your controller to connect.');
  note('padStatus',status);
  $('padStatus').classList.toggle('good',!!p);
  for(let i=0;i<12;i++)$('lamp'+i).classList.toggle('on',(p?.buttons[i]?.value||0)>(i===6||i===7?.055:.5));
  if(!p){note('triggerTip','Try a face button with the game in focus.');return}
  if(p.physical[6]?.value>.55)seenTriggers|=1;
  if(p.physical[7]?.value>.55)seenTriggers|=2;
  const boost=Legend.text(p,3);
  const msg=!p.triggers?'Rear triggers aren’t mapped. Set them up below or use '+boost+' for boost.':
   seenTriggers===3?'Both triggers registered. Try steering and looking around.':
   now-testTime<9500?'Move the sticks and squeeze each trigger. The controls should light up separately.':
   (seenTriggers===0?'No trigger input yet. ':seenTriggers===1?'Try the right trigger. ':'Try the left trigger. ')+'You can also boost with '+boost+'.';
  note('triggerTip',msg);
  const choice=$('useStick'),pair=window.parkSweep(p.index);
  choice.hidden=!pair||pair===p.layout;
  if(!choice.hidden&&choice.dataset.pair!==pair){
   choice.dataset.pair=pair;
   choice.textContent='Use detected stick '+pair.split('').join(' + ')+' · '+Legend.text(p,8);
  }
  const view=!!p.buttons[8]?.pressed;
  if(!choice.hidden&&view&&!viewHeld)choice.click();
  viewHeld=view;
 }
 function capture(p,t){
  draw(p);
  const keys=p.buttons.slice(0,16).map((b,i)=>Pads.active(b)?i:-1).filter(i=>i>=0);
  if(!keys.length){
   if(t>=captureUntil){captureUntil=0;note('waiting','Press the button you want to use.')}
  }else if(captureUntil||keys.length!==1){
   captureUntil=t+90;note('waiting','Release all buttons, then press just one.');
  }else if(keys[0]===target){
   note('waiting','Already assigned. Try another button or cancel.');captureUntil=t+90;
  }else{
   other=keys[0];Pads.block(p);sheet('confirm');
  }
 }
 // Nonstandard pads only. Require a deliberate excursion and release on
 // two distinct inputs. Never turn steering, the camera or a hat into gas.
 function calibrateStep(p,t){
  draw(p);
  const r=Pads.raw()[p.index];
  if(!r||t<cal.time||cal.items.length===2)return;
  const side=cal.items.length?'right':'left';
  if(!cal.base){
   cal.base=Array.from(r.axes);
   note('waiting','Press and release the '+side+' trigger.');
   return;
  }
  if(cal.next){
   const b=cal.next;
   const value=b.type==='axis'?r.axes[b.n]:r.buttons[b.n].value;
   if((value-b.rest)*b.dir>.22)return;
   if(b.type==='axis')b.rest=Number(value.toFixed(2));
   cal.items.push(b);cal.next=null;cal.base=null;cal.time=t+230;
   if(cal.items.length===2){
    note('waiting','Both triggers found. Save to try them.');
    $('saveTriggers').hidden=false;
    focusHere('saveTriggers');
   }
   return;
  }
  const possible=[];
  for(let i=2;i<Math.min(32,r.axes.length);i++){
   if(p.layout.includes(String(i))||r.buttons.length===11&&r.axes.length===8&&i>=6)continue;
   const diff=r.axes[i]-cal.base[i];
   if(Math.abs(diff)>.72)possible.push({type:'axis',n:i,rest:cal.base[i],dir:Math.sign(diff)});
  }
  if(![11,15].includes(r.buttons.length))for(let n of [6,7]){
   if(Pads.active(r.buttons[n]))possible.push({type:'button',n,rest:0,dir:1});
  }
  if(!possible.length){
   if(t-cal.time>7000)note('waiting','No new signal yet. Try the '+side+' trigger again, or cancel to keep face-button boost.');
   return;
  }
  const next=possible[0];
  if(cal.items.some(s=>s.n===next.n&&s.type===next.type)){
   note('waiting','That was the first trigger. Try the right one.');return;
  }
  cal.next=next;
  note('waiting','Release the '+side+' trigger.');
 }
 function testing(p,t,pressed){
  if(activeSheet==='diagram'&&detail.mode==='live'){
   draw(p);
   if(pressed===9)shrink();
  }else if(activeSheet==='pad'){
   inspect(p);
   if(pressed===9)finish();
  }else if(activeSheet==='learn')capture(p,t);
  else if(activeSheet==='identify'&&!face.done)identifyStep(p);
  else if(activeSheet==='calibrate'&&cal.items.length<2)calibrateStep(p,t);
  else return false;
  return true;
 }
 return {sections,render,bind,start,changed,back,disconnect,testing,
  edit:()=>{returnTab='controls';origin='controls';flash='';sheet('remap')}};
})();
