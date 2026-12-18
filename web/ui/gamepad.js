'use strict';
// Normalize once before either Godot or the HTML menus see the controller.
// Never modify navigator or mix auxiliary axes (e.g. gyro) into the pedals.
(()=>{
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
 function localTriggers(p){
  if(!localPath||typeof EventSource==='undefined'||!rawHat(p))return null;
  const inTest=$('sheet').open&&activeSheet==='pad';
  if(document.hidden||!document.hasFocus()||!(inTest||playing&&!$('sheet').open)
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
  local.pending=0;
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
 let letters=pref('buttons','auto'),layout=pref('axes','auto');
 const profile=p=>{
  if(layout!=='auto'&&Number(layout[1])<p.axes.length)return layout;
  if(p.mapping==='standard'||p.axes.length<5)return '23';
  // A Linux joystick may expose two extra trigger axes before/between
  // the stick axes. Identify resting trigger pairs only on connection.
  if(!profiles.has(p.index)){
   const rest=i=>p.axes[i]<-.92;
   // Identical counts can belong to another device. Prefer the Linux
   // layout there, but keep detection and manual choice available.
   const fallback=rawHat(p)?'34':'23';
   profiles.set(p.index,rest(2)&&rest(5)?'34':rest(3)&&rest(4)?'25':rest(2)&&rest(3)?'45':fallback);
  }
  return profiles.get(p.index);
 };
 window.addEventListener('gamepaddisconnected',e=>{
  if(local?.index===e.gamepad.index)closeLocal();
  profiles.delete(e.gamepad.index);neutral.delete(e.gamepad.index);
 });
 window.parkPad=p=>{
  if(!p||!p.connected)return null;
  const hub=linuxHub(p);
  const bits=hub?localTriggers(p):null;
  const axes=hub?'34':profile(p);
  const swap=letters==='switch'||(letters==='auto'&&/Nintendo|Switch Pro|Joy-Con|Vendor:\s*057e\b|^057e-/i.test(p.id));
  const buttons=Array.from({length:17},(_,i)=>p.buttons[i]||blank);
  if(p.mapping!=='standard'){
   // Unmapped axes have no reliable pedal identity. Some raw Linux
   // layouts even put Select and Start in the analog trigger slots.
   if(p.buttons.length===11||p.buttons.length===15){
    [buttons[8],buttons[9],buttons[16],buttons[10],buttons[11]]=buttons.slice(6,11);
    for(let i=0;i<4;i++)buttons[12+i]=p.buttons[11+i]||blank;
   }
   buttons[6]=hub?trigger(p,2,bits):blank;
   buttons[7]=hub?trigger(p,5,bits):blank;
   if(rawHat(p)){
    const [x,y]=[clamp(p.axes[6]),clamp(p.axes[7])];
    [-y,y,-x,x].forEach((v,i)=>{if(v>.5)buttons[12+i]=analog(1)});
   }
  }
  if(swap)[buttons[0],buttons[1],buttons[2],buttons[3]]=[buttons[1],buttons[0],buttons[3],buttons[2]];
  return {id:p.id,index:p.index,connected:true,mapping:'standard',timestamp:p.timestamp,buttons,
   axes:[p.axes[0],p.axes[1],p.axes[axes[0]],p.axes[axes[1]]].map(clamp),standard:p.mapping==='standard',hub,localHub:bits!==null,swap,layout:axes};
 };
 const rawPads=()=>{try{return navigator.getGamepads?.()||[]}catch{return []}};
 window.parkGamepads=()=>Array.from(rawPads(),window.parkPad);
 // Only the controller check uses raw axes. A full sweep of both camera
 // axes rules out a one-sided resting trigger or incidental stick noise.
 let scan=null;
 window.parkSweep=index=>{
  const p=rawPads()[index];
  if(!p||linuxHub(p)||p.axes.length<5){scan=null;return ''}
  if(!scan||scan.pad!==index)scan={pad:index,sides:[0,0,0,0]};
  for(let i=2;i<=5;i++){
   if(p.axes[i]<-.58)scan.sides[i-2]|=1;
   if(p.axes[i]>.58)scan.sides[i-2]|=2;
  }
  const pair=scan.sides.map((f,i)=>f===3?String(i+2):'').join('');
  if(pair.length>2)scan=null;
  return ['23','34','25','45'].includes(pair)?pair:'';
 };
 window.parkOrder=value=>{if(value){letters=value;save('buttons',value)}return letters};
 window.parkAxes=value=>{if(value){layout=value;save('axes',value)}return layout};
})();
