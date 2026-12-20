'use strict';
// Normalize once before either Godot or the HTML menus see the controller.
// Never modify navigator or mix auxiliary axes (e.g. gyro) into the pedals.
const Pads=(()=>{
 const blank={pressed:false,touched:false,value:0};
 const clamp=n=>Number.isFinite(n)?Math.max(-1,Math.min(1,n)):0;
 const profiles=new Map(),neutral=new Map();
 const analog=value=>({value,pressed:value>.5,touched:value>.05});
 // Linux joydev exposes this hub as X Y Z RX RY RZ HAT_X HAT_Y.
 // Z and RZ are the two triggers. Their startup values can be zero,
 // including when the browser has not received a sample from them.
 const rawHat=p=>p.axes.length===8&&p.buttons.length===11;
 const linuxHub=p=>p.mapping!=='standard'&&p.axes.length>=6&&/Game Controller Hub/i.test(p.id);
 // Chromium can keep a raw axis at zero until it sees a centered sample.
 // This Hub's digital triggers jump from -1 to +1 without crossing zero.
 // Only the local Linux launcher can supply the missing two bits. Never
 // look for hardware on a remote host or for an unidentified controller.
 const localPath=location.hostname==='127.0.0.1'&&document.querySelector('meta[name="parkbound-local-hub"]')?.content;
 let local=null,retryAt=0;
 function closeLocal(){
  local?.source.close();
  local=null;
 }
 function localTriggers(p,consume){
  if(!localPath||typeof EventSource==='undefined'||!rawHat(p))return null;
  const inTest=$('sheet').open&&(['pad','remap','learn','calibrate'].includes(activeSheet)||
   (activeSheet==='diagram'&&$('detailArt')?.dataset.mode==='live'));
  if(document.hidden||!document.hasFocus()||!(inTest||playing&&(!$('sheet').open||activeSheet==='atlas'))
     ||(p.axes[2]!==0&&p.axes[5]!==0)){
   closeLocal();return null;
  }
  if(!local&&performance.now()>=retryAt){
   const source=new EventSource(localPath);
   const pad=local={source,index:p.index,down:null,blocked:0,pending:0};
   source.onmessage=event=>{
    if(pad!==local||!/^[0-3]$/.test(event.data))return;
    const now=Number(event.data);
    // A trigger held across focus, launch or reconnect must be released
    // before it can spend a charge. Preserve short taps between frames.
    if(pad.down===null)pad.blocked=now;
    else pad.pending|=now&~pad.down;
    pad.blocked&=now;
    pad.down=now;
   };
   source.onerror=()=>{
    if(pad===local){closeLocal();retryAt=performance.now()+2000}
   };
  }
  if(!local||local.index!==p.index||local.down===null)return null;
  const result=(local.down&~local.blocked)|local.pending;
  if(consume||inTest)local.pending=0;
  return result;
 }
 window.addEventListener('blur',closeLocal);
 window.addEventListener('pagehide',closeLocal);
 document.addEventListener('visibilitychange',()=>{if(document.hidden)closeLocal()});
 function trigger(p,i,bits){
  if(bits!==null&&p.axes[i]===0)return bits&(i===2?1:2)?analog(1):blank;
  // Ignore a trigger until its released endpoint has actually been seen.
  // Otherwise an uninitialized zero looks like a half-pressed pedal.
  const a=clamp(p.axes[i]);
  if(a<-.9)neutral.set(p.index,(neutral.get(p.index)||0)|(1<<i));
  if(!(neutral.get(p.index)&(1<<i))){
   // The first data on a digital Switch trigger may be a full pull.
   // A cold zero is ambiguous. A positive endpoint is a deliberate press.
   return a>.8?analog(1):blank;
  }
  return analog((a+1)/2);
 }

 // A browser may hide the make or expose a virtual device. Never guess the
 // brand from the number of buttons, or put a browser's device ID in storage.
 const families={xbox:'Xbox',switch:'Switch Pro',switch2:'Switch 2 Pro',ps5:'DualSense',ps4:'DualShock 4',ps:'PlayStation',bitdo:'8BitDo',hub:'Game Controller Hub',generic:'Controller'};
 const styles={xbox:'Xbox',ps5:'DualSense',ps4:'DualShock 4',switch:'Switch Pro',switch2:'Switch 2 Pro',bitdo:'8BitDo SN30 Pro',generic:'Other'};
 const hasEastA=style=>['switch','switch2','bitdo'].includes(style);
 const connectedName=p=>families[p.family]+(p.family==='xbox'?' controller':'')+' connected';
 function identify(p){
  const id=p.id||'';
  if(/Game Controller Hub/i.test(id))return 'hub';
  if(/8bitdo|SN30\s*Pro|^2dc8[-:]|Vendor:\s*2dc8\b/i.test(id))return 'bitdo';
  if(/Switch\s*2\s*Pro/i.test(id))return 'switch2';
  if(/Nintendo|Switch Pro|Pro Controller.*057e|Joy-Con|Vendor:\s*057e\b|^057e[-:]/i.test(id))return 'switch';
  if(/DualSense|PlayStation ?5|\bPS5\b|054c.*(?:0ce6|0df2)/i.test(id))return 'ps5';
  if(/DualShock|PlayStation ?4|\bPS4\b|054c.*(?:05c4|09cc|0ba0)/i.test(id))return 'ps4';
  if(/PlayStation|054c[-:]|Vendor:\s*054c\b|Sony.*Wireless Controller/i.test(id))return 'ps';
  if(/x[- ]?box|xinput|045e[-:]|Vendor:\s*045e\b/i.test(id))return 'xbox';
  return 'generic';
 }
 const identity=()=>Array.from({length:16},(_,i)=>i);
 const options=['auto','23','34','25','45'];
 const orders=['auto','xbox','switch'];
 const defaults=()=>({style:'auto',letters:'auto',layout:'auto',bind:identity(),triggers:[]});
 const settings=new Map();
 const choice=(values,x)=>values.includes(x)?x:values[0];
 const validTrigger=t=>t&&Number.isInteger(t.n)&&t.n>=2&&t.n<32&&(
  (t.type==='axis'&&Number.isFinite(t.rest)&&Math.abs(t.rest)<=1&&[1,-1].includes(t.dir))||
  (t.type==='button'&&(t.n===6||t.n===7)));
 function configuration(p,kind){
  // Remember a layout on this device only. Identical models share a layout.
  const shape=p.mapping==='standard'?'standard':'raw-'+p.buttons.length+'-'+p.axes.length;
  const key='layout2.'+kind+'.'+shape;
  if(!settings.has(key)){
   let old;
   try{old=JSON.parse(pref(key,'null'))}catch{}
   const cfg=defaults();
   if(!old&&p.mapping!=='standard'){
    cfg.letters=choice(orders,pref('buttons','auto'));
    cfg.layout=choice(options,pref('axes','auto'));
   }
   if(old){
    cfg.letters=choice(orders,old.letters);
    cfg.layout=choice(options,old.layout);
    cfg.style=choice(['auto',...Object.keys(styles)],old.style);
    if(Array.isArray(old.bind)&&old.bind.length===16&&identity().every(n=>old.bind.includes(n)))cfg.bind=old.bind;
    if(Array.isArray(old.triggers)&&old.triggers.length===2&&old.triggers.every(validTrigger))cfg.triggers=old.triggers;
   }
   // Retire the preview's positional setting on the named Hub. Its
   // original order is known, including when a Switch photo was picked.
   if(old?.identified)cfg.identified=true;
   if(kind==='hub'&&!cfg.identified)cfg.letters='auto';
   settings.set(key,cfg);
  }
  return {key,cfg:settings.get(key)};
 }
 function update(pad,changes){
  const cfg={...pad.cfg,...changes};
  settings.set(pad.key,cfg);
  const str=JSON.stringify(cfg);
  save(pad.key,str);
  return pref(pad.key,'')===str;
 }
 function reset(pad){return update(pad,defaults())}
 function exchange(pad,i,j){
  const bind=pad.cfg.bind.slice();
  [bind[i],bind[j]]=[bind[j],bind[i]];
  return update(pad,{bind});
 }
 function layoutFor(p,layout){
  if(layout!=='auto'&&Number(layout[1])<p.axes.length)return layout;
  if(p.mapping==='standard'||p.axes.length<5)return '23';
  if(!profiles.has(p.index)){
   const rest=i=>p.axes[i]<-.92;
   const fallback=rawHat(p)?'34':'23';
   profiles.set(p.index,rest(2)&&rest(5)?'34':rest(3)&&rest(4)?'25':rest(2)&&rest(3)?'45':fallback);
  }
  return profiles.get(p.index);
 }
 function calibrated(p,t,look){
  if(t.type==='button')return p.buttons[t.n]||blank;
  if(t.n>=p.axes.length||look.includes(String(t.n)))return blank;
  return analog(Math.max(0,Math.min(1,(clamp(p.axes[t.n])-t.rest)*t.dir/Math.max(.5,1-t.rest*t.dir))));
 }
 const active=b=>b?.pressed||b?.value>.5;
 const signals=p=>p.buttons.slice(0,16).some(active)||p.axes.some(a=>Math.abs(a)>.28);
 const seen=new Map(),guard=new Set(),starting=new Set(),launchButtons=new Map(),mapSticks=new Map();
 // A fast renderer can present the first frame before Godot has sampled
 // the controller. Suppress each already-held button through launch, then
 // free that one button on release. Steering and orbit stay independent.
 function armLaunch(racing){
  for(const pad of poll()){
   if(!pad)continue;
   const held=pad.buttons.map((b,i)=>!!(b?.pressed||b?.value>.18)&&(!racing||i!==0));
   if(held.some(Boolean))launchButtons.set(pad.index,held);
  }
 }
 // Close the atlas on a press, without waiting for a neutral controller.
 // Only the controls carried across the boundary need to be released.
 function leaveMap(pad){
  if(!pad)return;
  const held=pad.buttons.map(b=>!!(b?.pressed||b?.value>.14));
  if(held.some(Boolean))launchButtons.set(pad.index,held);
  const sticks=[0,2].map(i=>Math.hypot(pad.axes[i],pad.axes[i+1])>.16);
  if(sticks.some(Boolean))mapSticks.set(pad.index,sticks);
 }
 function forget(index){
  mapSticks.delete(index);
  if(local?.index===index)closeLocal();
  launchButtons.delete(index);profiles.delete(index);neutral.delete(index);seen.delete(index);guard.delete(index);starting.delete(index);
 }
 window.addEventListener('gamepaddisconnected',e=>forget(e.gamepad.index));
 window.addEventListener('gamepadconnected',e=>{
  // Some browsers reveal a gamepad on the same press that wakes it.
  // Do not let that press operate a menu, use an item or spend a boost.
  if(!seen.has(e.gamepad.index))starting.add(e.gamepad.index);
 });
 function adapt(p,engine=false){
  if(!p?.connected)return null;
  if(seen.has(p.index)&&seen.get(p.index)!==p.id)forget(p.index);
  const hub=linuxHub(p),kind=identify(p),{key,cfg}=configuration(p,kind);
  const bits=hub?localTriggers(p,$('sheet').open?!engine:engine):null;
  const look=hub?'34':layoutFor(p,cfg.layout);
  const standard=p.mapping==='standard';
  // The Linux Game Controller Hub reports the PRINTED Switch 2 buttons
  // as A,B,X,Y in slots 0..3. A native Switch pad reports B,A,Y,X in
  // physical order. Never infer the wire order from a picture selection.
  const swap=cfg.letters==='switch'||(cfg.letters==='auto'&&hasEastA(kind));
  const rawIndex=n=>swap&&n<4?n^1:n;
  const inputs=Array.from({length:17},(_,i)=>p.buttons[rawIndex(i)]||blank);
  const present=inputs.map((_,i)=>!!p.buttons[rawIndex(i)]);
  const compact=!standard&&[11,15].includes(p.buttons.length);
  let triggers=standard&&present[6]&&present[7];
  if(!standard){
   if(compact){
    [8,9,16,10,11,12,13,14,15].forEach((n,i)=>{
     inputs[n]=p.buttons[6+i]||blank;present[n]=!!p.buttons[6+i];
    });
   }
   triggers=hub||cfg.triggers.length===2&&cfg.triggers.every(t=>t.type==='axis'?
    t.n<p.axes.length&&!look.includes(String(t.n)):!compact&&!!p.buttons[t.n]);
   for(let i=0;i<2;i++){
    inputs[6+i]=hub?trigger(p,i===0?2:5,bits):triggers?calibrated(p,cfg.triggers[i],look):blank;
    present[6+i]=triggers;
   }
   if(rawHat(p)){
    const [x,y]=[clamp(p.axes[6]),clamp(p.axes[7])];
    [-y,y,-x,x].forEach((v,i)=>{inputs[12+i]=v>.5?analog(1):blank;present[12+i]=true});
   }
  }
  const buttons=cfg.bind.map(i=>inputs[i]);buttons.push(inputs[16]);
  // Draw after computing gameplay inputs. Model selection only moves the
  // indicator and its key hint, never the binding used by menus or Godot.
  const family=cfg.style==='auto'?(kind==='hub'?'switch2':kind):cfg.style;
  const east=hasEastA(family),position=n=>east&&n<4?n^1:n;
  const map=cfg.bind.map(position);
  const physical=inputs,available=present;
  if(east){
   for(const i of [0,2]){
    [physical[i],physical[i+1]]=[physical[i+1],physical[i]];
    [available[i],available[i+1]]=[available[i+1],available[i]];
   }
  }
  const axes=[p.axes[0],p.axes[1],p.axes[look[0]],p.axes[look[1]]].map(clamp);
  const pad={id:p.id,index:p.index,connected:true,mapping:'standard',timestamp:p.timestamp,buttons,axes,
   standard,hub,localHub:bits!==null,swap,layout:look,kind,family,physical,available,triggers,map,key,cfg};
  const input=signals(pad);
  if(!seen.has(p.index)){
   seen.set(p.index,p.id);
   if(input||starting.has(p.index))guard.add(p.index);
   starting.delete(p.index);
  }
  if(!input)guard.delete(p.index);
  const held=launchButtons.get(p.index);
  if(held){
   for(let i=0;i<held.length;i++){
    const b=buttons[i];
    if(!b?.pressed&&!(b?.value>.15))held[i]=false;
    if(held[i]&&engine)buttons[i]=blank;
   }
   if(!held.some(Boolean))launchButtons.delete(p.index);
  }
  const sticks=mapSticks.get(p.index);
  if(sticks){
   for(let j=0;j<2;j++){
    if(Math.hypot(axes[2*j],axes[2*j+1])<.16)sticks[j]=false;
    if(sticks[j]&&engine)axes[2*j]=axes[2*j+1]=0;
   }
   if(!sticks[0]&&!sticks[1])mapSticks.delete(p.index);
  }
  pad.blocked=guard.has(p.index);
  if(engine&&(pad.blocked||$('sheet').open||document.hidden||unfocused)){
   pad.axes=[0,0,0,0];pad.buttons=buttons.map(()=>blank);
  }
  return pad;
 }
 let unavailable=false;
 function raw(){
  try{
   unavailable=typeof navigator.getGamepads!=='function';
   return navigator.getGamepads?.()||[];
  }catch{unavailable=true;return []}
 }
 function poll(engine=false){
  const rawList=raw();
  const pads=Array.from(rawList,p=>adapt(p,engine));
  if(!unavailable)for(const i of seen.keys())if(!pads[i])forget(i);
  return pads;
 }
 window.parkPad=p=>adapt(p,true);
 window.parkGamepads=()=>poll(true);
 // Only accept a complete sweep of both camera axes. Ignore one-sided
 // resting triggers, tiny stick noise and known D-pad hats.
 let scan=null;
 window.parkSweep=index=>{
  const p=raw()[index];
  if(!p||linuxHub(p)||p.mapping==='standard'||p.axes.length<5){scan=null;return ''}
  if(!scan||scan.pad!==index)scan={pad:index,sides:[0,0,0,0]};
  for(let i=2;i<=5;i++){
   if(p.axes[i]<-.58)scan.sides[i-2]|=1;
   if(p.axes[i]>.58)scan.sides[i-2]|=2;
  }
  const pair=scan.sides.map((f,i)=>f===3?String(i+2):'').join('');
  if(pair.length>2)scan=null;
  return options.includes(pair)?pair:'';
 };
 return {poll,raw,signals,active,armLaunch,leaveMap,update,reset,exchange,families,styles,hasEastA,connectedName,
  block:pad=>{if(pad)guard.add(pad.index)},get unavailable(){return unavailable}};
})();
