'use strict';
// Motion is opt-in per hardware family. Only the foreground Linux game can
// request it. Buttons and sticks are always read through the normal path.
const Flick=(()=>{
 const base=document.querySelector('meta[name="parkbound-local-motion"]')?.content;
 const available=base==='/_parkbound/flick/'&&location.hostname==='127.0.0.1'&&!!window.EventSource;
 const pref='pb.flick.';
 const enabled=new Map();
 let channel=null, mode='', key='', status='', streak=0, last=-Infinity, retry=0;
 const messages={
  still:'Hold the controller still for a moment.',
  ready:'Ready. Flick up to test.',
  absent:'No sensor connection. Check the controller and try again.',
  missing:'The Linux motion reader needs SDL3. Both shoulders still jump.',
  nodata:'No motion readings. Try a USB cable or jump with the shoulders.',
  unsupported:'This connection has no motion sensor. Either shoulder still jumps.',
  ambiguous:'More than one matching pad. Connect just one to test motion.',
  checking:'Checking motion…'
 };
 function on(p){
  if(!p||!available)return false;
  if(!enabled.has(p.kind)){
   let saved=false;
   try{saved=localStorage.getItem(pref+p.kind)==='1'}catch{}
   enabled.set(p.kind,saved);
  }
  return enabled.get(p.kind);
 }
 function panel(p){
  if(!p||!available)return '';
  return '<div class="flickRow"><div><b>Motion jump</b><span id="flickStatus" role="status"></span></div>'+
   '<button class="guideButton secondary" type="button" id="flickSwitch" aria-pressed="'+on(p)+'">Motion '+(on(p)?'on':'off')+'</button></div>';
 }
 function show(p,t){
  const note=$('flickStatus'),button=$('flickSwitch');
  if(!note||!button)return;
  const checked=on(p),hot=checked&&t-last<820;
  let line='In Explore, flick up to jump or do a trick in the air.';
  if(checked){
   line=hot?'Flick detected!':messages[status]||messages.checking;
   if(p?.hub&&status==='absent')line='Reconnect once in the updated Hub. Turn on game output.';
   if(status==='ready'&&!hot&&streak)line='Ready · '+streak+(streak===1?' flick':' flicks')+' detected';
  }
  if(note.textContent!==line)note.textContent=line;
  const title=checked?'Motion on':'Motion off';
  if(button.textContent!==title)button.textContent=title;
  if(button.getAttribute('aria-pressed')!==String(checked))button.setAttribute('aria-pressed',String(checked));
  note.classList.toggle('hot',hot);
 }
 function close(){
  channel?.close();
  channel=null;
 }
 function stop(){
  close();key=mode=status='';retry=streak=0;last=-Infinity;
 }
 function toggle(){
  const p=Controller.pad;
  if(!available||!p)return;
  const next=!on(p);
  stop();
  enabled.set(p.kind,next);
  try{localStorage.setItem(pref+p.kind,next?'1':'0')}catch{}
  show(p,performance.now());
 }
 function state(){
  if(!document.hasFocus()||document.hidden||Duo.live||launching)return '';
  if($('sheet').open)return activeSheet==='pad'?'test':'';
  return playing&&ready&&window.live?.[0]==='drive'?'drive':'';
 }
 function tick(p,t){
  if(!available)return;
  const where=on(p)?state():'';
  if(!where){
   if(mode)stop();
   if($('flickStatus'))show(p,t);
   return;
  }
  const identity=p.index+'-'+p.kind;
  if(key!==identity||where!==mode){stop();key=identity;mode=where}
  if(!channel&&t>=retry){
   status='checking';
   const source=channel=new EventSource(base+p.kind);
   const fail=reason=>{
    if(channel!==source)return;
    close();status=reason;
    retry=performance.now()+(reason==='absent'?3300:12000);
   };
   source.onerror=()=>fail('absent');
   source.onmessage=event=>{
    if(channel!==source||state()!==where||Controller.pad?.index!==p.index||!on(p))return;
    const msg=event.data;
    if(msg==='still'||msg==='ready'||(msg==='absent'&&p.hub)){status=msg;return}
    if(msg!=='flick'){fail(Object.hasOwn(messages,msg)?msg:'absent');return}
    const now=performance.now();
    if(status!=='ready'||now-last<310)return;
    last=now;
    if(where==='test'){streak++;show(p,now)}
    else if(!Controller.pad.blocked)window.parkControl?.('flick');
   };
  }
  if(where==='test')show(p,t);
 }
 for(const name of ['blur','pagehide','gamepaddisconnected'])window.addEventListener(name,stop);
 document.addEventListener('visibilitychange',stop);
 return {panel,toggle,tick,stop};
})();
