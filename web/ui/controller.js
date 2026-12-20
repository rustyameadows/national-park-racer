'use strict';
// Solo play and the menu follow the active pad. Split seats stay pinned.
const Controller=(()=>{
 const sheetEl=$('sheet'),root=document.documentElement;
 let last='',repeat=0,armed=false,unlock=null;
 const focus=el=>{if(!el)return;el.focus({preventScroll:true});el.scrollIntoView({block:'nearest',inline:'nearest'})};
 const visible=el=>el&&!el.disabled&&el.getClientRects().length>0;
 const home=()=>sheetEl.open?($('backGame')||$('keepPlaying')||$('backEdit')||$('resume')||$('checkDone')||$('body').querySelector('[aria-pressed=true]')||$('body').querySelector('button,select')||$('dismiss')):visible($('launch'))?$('launch'):$('race');
 function move(key,t){
  const el=document.activeElement;
  const box=sheetEl.open?sheetEl:$('desk');
  const items=Array.from(box.querySelectorAll('button,select,a,summary')).filter(visible);
  if(!items.includes(el))return focus(home());
  if(el.tagName==='SELECT'&&['left','right','ok'].includes(key)){
   el.selectedIndex=(el.selectedIndex+(key==='left'?-1:1)+el.options.length)%el.options.length;
   el.dispatchEvent(new Event('change'));return;
  }
  if(key==='ok'){
   if(playing&&sheetEl.open&&el.tagName==='BUTTON'){unlock=el;return}
   el.click();
   if(sheetEl.open&&!visible(el))focus(home());
   return;
  }
  const axes={left:[-1,0],right:[1,0],up:[0,-1],down:[0,1]};
  if(!(key in axes))return;
  const [sx,sy]=axes[key],a=el.getBoundingClientRect();
  let best=Infinity,goal=null;
  for(const candidate of items){
   if(candidate===el)continue;
   const b=candidate.getBoundingClientRect();
   const dx=b.x+b.width/2-a.x-a.width/2,dy=b.y+b.height/2-a.y-a.height/2;
   let along=dx*sx+dy*sy;
   if(along<4)continue;
   let across=Math.abs(dx*sy+dy*sx);
   const both=sy?(a.width+b.width)/2:(a.height+b.height)/2;
   const cost=along+across*.72+Math.max(0,across-both)*2.9;
   if(cost<best){best=cost;goal=candidate}
  }
  if(goal)focus(goal);
  else if(sheetEl.open)sheetEl.scrollBy({top:sy*160,behavior:'smooth'});
 }
 let pad=null,source=deviceTouch?'touch':'keyboard',pendingLoss='',noticeTimer,first=true;
 let downLast=false;
 const deviceName=p=>Pads.families[p.family];
 const pressed=p=>!!p&&!p.blocked&&Pads.signals(p);
 function flash(text){
  const el=$('deviceToast');
  el.textContent=text;el.hidden=false;
  clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>{el.hidden=true},2900);
 }
 function legends(){
  const use=pad&&source==='pad',key=i=>Legend.key(pad,i);
  document.documentElement.classList.toggle('using-pad',!!use);
  fieldAtlas?.hints(use?key:null,source==='touch');
  for(const el of document.querySelectorAll('[data-prompt]')){
   el.innerHTML=use?key(+el.dataset.prompt):'';
   el.hidden=!use;
  }
  const call=$('connectPad');
  call.classList.toggle('paired',!!pad);
  const connected=pad?Pads.connectedName(pad):'Connect controller';
  call.setAttribute('aria-label',connected);
  $('padLabel').textContent=connected;
  $('padMini').textContent=pad?(pad.family==='generic'?'Connected':pad.family==='hub'?'Hub':deviceName(pad)):'Connect';
  $('padIcon').innerHTML=pad?Legend.glyph(pad.family,18):Legend.glyph('xbox',18);
  if(playing){
   window.parkControl?.('prompts',Legend.engine(pad),!!use);
   window.parkControl?.('touch',useTouch());
   if($('touchbar').hidden===useTouch()||!lastView)touchView(lastView||mode,true);
  }
 }
 function input(next){
  if(next===source)return;
  source=next;legends();
 }
 function sync(){
  if(pad)pad=Pads.poll()[pad.index]||null;
  legends();
 }
 function unarm(){
  last='';armed=false;unlock=null;downLast=true;
  if(source==='pad')queueMicrotask(()=>{if(sheetEl.open)focus(home())});
 }
 function lostController(p){
  pendingLoss='';
  if(!playing)return;
  Guide.disconnect(p);
  if(pad)Pads.block(pad);
  $('deviceToast').hidden=true;
 }
 function choosePad(list){
  const prev=pad;
  const candidates=list.filter(Boolean);
  const match=prev&&list[prev.index];
  const kept=match?.id===prev?.id&&match?match:null;
  const lost=prev&&!kept;
  pad=kept&&Pads.signals(kept)?kept:candidates.find(Pads.signals)||kept||candidates[0]||null;
  const changed=prev?.index!==pad?.index||prev?.id!==pad?.id;
  if(changed){
   const wasPad=source==='pad';
   if(!Duo.live&&lost&&wasPad&&(playing||launching))pendingLoss=deviceName(prev);
   if(!pad)source=deviceTouch?'touch':'keyboard';
   else if(first||!prev||Pads.signals(pad))source='pad';
   legends();
   unarm();
   if(pendingLoss&&playing)lostController(pendingLoss);
   else{
    Guide.changed(pad,prev);
    if(playing&&!sheetEl.open&&pad)flash(Pads.connectedName(pad));
   }
   if(!sheetEl.open&&!playing&&!launching&&pad&&source==='pad')focus(home());
  }else if(pressed(pad))input('pad');
  if(first){
   first=false;legends();
   if(params.get('setup')==='controller'&&!playing&&!launching&&!sheetEl.open)Guide.start('desk',params.get('choose')==='1'?'setup':undefined);
  }
 }
 // The map is a direct manipulation surface. Its per-control latch allows
 // a held throttle or a steering input on entry, without losing B or zoom.
 let mapState=null;
 function mapInput(atlas,p,t){
  if(!p||p.blocked){mapState=null;return}
  const buttons=p.buttons.map(b=>Math.max(b?.pressed?1:0,b?.value||0));
  const axes=p.axes.slice();
  if(mapState?.atlas!==atlas||mapState.index!==p.index||mapState.id!==p.id){
   mapState={atlas,index:p.index,id:p.id,held:buttons.map(v=>v>.14),
    sticks:[0,2].map(i=>Math.hypot(axes[i],axes[i+1])>.21),before:buttons,clock:t,again:0};
   return;
  }
  const st=mapState,dt=Math.min(64,Math.max(0,t-st.clock));st.clock=t;
  for(let j=0;j<2;j++){
   const k=2*j;
   if(Math.hypot(axes[k],axes[k+1])<.21)st.sticks[j]=false;
   if(st.sticks[j])axes[k]=axes[k+1]=0;
  }
  for(let i=0;i<buttons.length;i++){
   if(buttons[i]<.14)st.held[i]=false;
   if(st.held[i])buttons[i]=0;
  }
  const before=st.before;st.before=buttons;
  if(source!=='pad')return;
  const edge=k=>buttons[k]>.5&&!(before[k]>.5);
  const command=name=>{
   if(['ok','driver','options','local','back'].includes(name))Pads.leaveMap(p);
   if(name==='back')sheetEl.close();else atlas.command(name);
  };
  if(edge(1)||edge(8)){command('back');return}
  if(atlas.wait)return;
  const action=['ok',null,'options','driver',null,null,null,null,null,'local','you','fit'];
  for(let i=0;i<action.length;i++){
   if(action[i]&&edge(i)){command(action[i]);return}
  }
  for(let n=12;n<16;n++){
   if(buttons[n]>.5){
    if(edge(n)||t>=st.again){
     st.again=t+(edge(n)?345:141);
     command(['up','down','left','right'][n-12]);
    }
    return;
   }
  }
  // Use the same mapped analog triggers as boost. Bumpers are a fallback
  // on raw pads that advertise neither analog trigger to the browser.
  const plus=Math.max(buttons[5],buttons[7]),minus=Math.max(buttons[4],buttons[6]);
  const hold=Math.max(0,plus-.14)-Math.max(0,minus-.14);
  atlas.move(axes[0],axes[1],axes[3],hold/.86,dt);
 }
 function read(p){
  if(!p||p.blocked)return '';
  const down=n=>Pads.active(p.buttons[n]);
  if(sheetEl.open&&activeSheet==='pause'&&down(2)&&$('snapshot'))return 'photo';
  if(playing&&sheetEl.open&&activeSheet==='pause'&&down(9))return 'resume';
  if(down(1)||down(8))return 'back';
  if(down(0)||down(9))return 'ok';
  if(down(2))return 'options';
  if(down(3))return 'driver';
  if(down(4))return 'prev';
  if(down(5))return 'next';
  if(down(12)||p.axes[1]<-.58)return 'up';
  if(down(13)||p.axes[1]>.58)return 'down';
  if(down(14)||p.axes[0]<-.58)return 'left';
  if(down(15)||p.axes[0]>.58)return 'right';
  return '';
 }
 function tick(t){
  requestAnimationFrame(tick);
  if(!document.hasFocus()||document.hidden){mapState=null;last='';armed=false;unlock=null;downLast=true;return}
  const list=Pads.poll();
  if(Duo.poll(list,t)){Flick.stop();return}
  choosePad(Duo.live?list.map(p=>p&&Duo.allowed(p.index)?p:null):list);
  Flick.tick(pad,t);
  if(launching||playing&&!sheetEl.open){last='';armed=false;unlock=null;downLast=true;return}
  if(sheetEl.open&&Guide.sections[activeSheet]){
   const down=!!pad&&Pads.active(pad.buttons[9]);
   const pressedStart=down&&!downLast&&!pad.blocked;
   downLast=down;
   if(Guide.testing(pad,t,pressedStart?9:-1)){
    last='';armed=false;unlock=null;return;
   }
  }
  const atlas=sheetEl.open&&activeSheet==='atlas'?fieldAtlas:null;
  if(atlas){mapInput(atlas,pad,t);return}
  const k=read(pad);
  if(!k){
   last='';armed=true;
   if(unlock){const fn=unlock;unlock=null;if(visible(fn))fn.click()}
   return;
  }
  if(!armed)return;
  const held=k===last;
  if(held&&(t<repeat||!['up','down','left','right'].includes(k)))return;
  repeat=t+(held?165:390);last=k;
  if(k==='resume'){unlock=$('resume');return}
  if(k==='photo'){unlock=$('snapshot');return}
  if(k==='back'){
   if(sheetEl.open){
    if(Guide.back())return;
    if(playing)unlock=$('dismiss');else sheetEl.close();
   }
   return;
  }
  if(!sheetEl.open&&['driver','options'].includes(k)){
   $(k).click();focus(home());return;
  }
  if(!sheetEl.open&&['prev','next'].includes(k)){
   const i=openParks.indexOf(tag);
   choose(openParks[(Math.max(i,0)+(k==='next'?1:openParks.length-1))%openParks.length]);
   focus(home());return;
  }
  move(k,t);
 }
 for(const ev of ['keydown','pointerdown'])document.addEventListener(ev,e=>{
  if(ev==='keydown'&&['Control','Alt','Shift','Meta'].includes(e.key))return;
  input(e.pointerType==='touch'?'touch':'keyboard');unlock=null;
 },true);
 sheetEl.addEventListener('close',()=>{
  mapState=null;
  if(activeSheet==='atlas')Pads.leaveMap(pad);
  else if(pad&&Pads.signals(pad))Pads.block(pad);
  unarm();
  if(pad&&source==='pad'&&!playing&&!launching)focus(home());
 });
 // A dialog can receive a non-cancelable native close request on a
 // repeated Escape. Return one level from the magnified view first.
 sheetEl.addEventListener('keydown',e=>{
  if(e.key==='Escape'&&activeSheet==='diagram'){
   e.preventDefault();
   if(!e.repeat)Guide.back();
  }
 });
 sheetEl.addEventListener('cancel',e=>{
  if(Guide.back())e.preventDefault();
 });
 window.parkMenu=()=>requestAnimationFrame(()=>{
  if(playing&&!sheetEl.open){sheet('pause');focus($('resume'))}
 });
 // Process unplug immediately. A quick reconnect can reuse the same
 // browser slot between animation frames, especially on a busy race.
 window.addEventListener('gamepaddisconnected',e=>{
  if(Duo.disconnected(e.gamepad.index))return;
  if(pad?.index===e.gamepad.index)choosePad(Pads.poll().map(p=>p?.index===e.gamepad.index?null:p));
 });
 window.addEventListener('focus',()=>{if(!document.hidden&&!Duo.live)choosePad(Pads.poll())});
 requestAnimationFrame(tick);
 return {get pad(){return pad},get source(){return source},input,sync,unarm,legends,
  ready(){legends();if(pendingLoss)lostController(pendingLoss)}};
})();
