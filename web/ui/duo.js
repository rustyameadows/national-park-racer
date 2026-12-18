'use strict';
// Player assignments are temporary. Keep the browser index, including
// holes in the array and identical controllers. Never persist device IDs.
const Duo=(()=>{
 let seats=[],live=false,repair=false,otherGas=false,prev=new Map(),joinAt=0;
 const keyboard=-1;
 const complete=()=>seats.length===2&&seats.every(s=>s.device);
 const title=i=>'P'+(i+1);
 const current=()=>activeSheet==='duo'&&$('sheet').open;
 const inSeat=n=>seats.findIndex(s=>s.device?.index===n);
 const padLabel=p=>Pads.families[p.family]+(p.hub?' · Hub':'');
 const layout=()=>seats.map(s=>s.device.index);
 function open(){
  const saved=crew.indexOf(pref('coDriver','June'));
  const second=saved>=0&&saved!==driver?saved:(driver+1)%crew.length;
  seats=[{who:driver,device:null},{who:second,device:null}];
  repair=false;
  sheet('duo');
 }
 function render(){
  const cards=seats.map((s,i)=>'<article class="playerCard" id="seat'+i+'">'+
   '<div class="seatTop"><span>'+title(i)+' &nbsp; '+(i?'Right':'Left')+'</span><strong id="input'+i+'"></strong></div>'+
   '<div class="pickKart"><button id="prev'+i+'" aria-label="'+title(i)+' previous driver">'+icon('left')+'</button>'+
   '<img alt="" id="rider'+i+'"><button id="next'+i+'" aria-label="'+title(i)+' next driver">'+icon('right')+'</button></div>'+
   '<div class="playerName" id="racer'+i+'"></div><div class="ability" id="ability'+i+'"></div>'+
   '<div class="seatTools"><button id="device'+i+'"></button><button id="gas'+i+'" aria-pressed="false">Auto gas</button></div></article>').join('');
  return '<p class="pairCourse">'+icon('flag')+parks[tag][0]+' &nbsp; · &nbsp; '+formats[rules]+' &nbsp; · &nbsp; '+['Friendly','Rally','Expert'][difficulty]+'</p>'+
   '<div class="startGrid">'+cards+'</div><div class="duoLaunch"><div id="pairHelp" role="status"></div>'+
   '<button class="primary" id="startPair" disabled></button></div>'+
   (repair?'<button class="glass" id="stopPair">Leave park</button>':'');
 }
 function gas(i){return i?otherGas:autoGas}
 function setGas(i,on){
  if(i)otherGas=on;else autoGas=on;
  if(live&&playing)window.parkControl?.(i?'partner_gas':'auto_gas',on);
 }
 function draw(){
  if(!current())return;
  for(const [i,s] of seats.entries()){
   const d=s.device,pad=d?.index>=0,kb=d?.index===keyboard;
   const mark=$('input'+i);
   mark.innerHTML=!d?'Open':pad?Legend.glyph(d.family,18)+' '+padLabel(d):'Keyboard';
   $('seat'+i).classList.toggle('joined',!!d);
   const photo=$('rider'+i);
   const art='art/kart_'+s.who+'.webp';
   if(photo.getAttribute('src')!==art)photo.src=art;
   $('racer'+i).textContent=crew[s.who];
   $('ability'+i).textContent=species[s.who]+' · '+handling[s.who];
   $('prev'+i).hidden=$('next'+i).hidden=repair;
   const bind=$('device'+i);
   bind.textContent=d?'Leave seat':'Use keyboard';
   bind.disabled=(!d&&inSeat(keyboard)!==-1)||(repair&&d&&s.fixed);
   bind.setAttribute('aria-label',title(i)+' '+(d?'release '+(kb?'keyboard':'controller'):'use keyboard'));
   const auto=$('gas'+i);
   auto.setAttribute('aria-pressed',String(gas(i)));
   auto.setAttribute('aria-label',title(i)+' auto gas');
  }
  const ready=complete(),missing=seats.findIndex(s=>!s.device);
  const first=seats.find(s=>s.device?.index>=0)?.device;
  const go=$('startPair');
  go.disabled=!ready;
  go.innerHTML=(ready&&first?Legend.key(first,9):icon('flag'))+(repair?'Resume race':'Start race');
  const count=seats.filter(s=>s.device).length;
  const open=Pads.poll().filter(p=>p&&inSeat(p.index)<0);
  const accepted=[...new Set(open.map(p=>Legend.text(p,0)))].join(' or ')||'A or ✕';
  const start=[...new Set(seats.filter(s=>s.device?.index>=0).map(s=>Legend.text(s.device,9)))].join(' or ');
  const prompt=ready?(repair?'Both drivers are back.':'Both drivers are in.'):
   repair?'Race paused. Rejoin as '+title(missing)+'.':count?'Press '+accepted+' to join '+title(missing)+'.':'Press '+accepted+' on each controller, one at a time.';
  const tip=ready?(repair?'Press '+start+' to resume.':'Left or right picks a driver. Press '+start+' to race.'):
   count?(inSeat(keyboard)===-1?'Use a second controller or the keyboard.':'Use a controller for the other seat.'):'The first to join drives on the left. One person can use a keyboard.';
  $('pairHelp').innerHTML='<b>'+prompt+'</b><span>'+tip+'</span>';
 }
 function change(i,dir){
  if(repair)return;
  do{seats[i].who=(seats[i].who+crew.length+dir)%crew.length}while(seats[1-i].who===seats[i].who);
  draw();
 }
 function connect(i,d){
  if(d&&inSeat(d.index)!==-1)return;
  seats[i].device=d;
  draw();
 }
 function launch(){
  if(!complete())return;
  if(repair){
   const [left,right]=layout();
   window.parkControl('seats',left,right);
   repair=false;
   for(const s of seats)s.fixed=false;
   $('sheet').close();
   return;
  }
  live=true;
  chooseDriver(seats[0].who);
  save('driver',crew[driver]);
  save('coDriver',crew[seats[1].who]);
  $('sheet').close();
  start('race');
 }
 function buttons(p){
  const down=n=>Pads.active(p.buttons[n]);
  return [down(0),down(1),down(9),down(14)||down(4)||p.axes[0]<-.65,down(15)||down(5)||p.axes[0]>.65,down(3)];
 }
 function bind(){
  joinAt=0;
  prev.clear();
  for(const p of Pads.poll())if(p)prev.set(p.index,buttons(p));
  for(const [i,s] of seats.entries()){
   $('prev'+i).onclick=()=>change(i,-1);
   $('next'+i).onclick=()=>change(i,1);
   $('device'+i).onclick=()=>connect(i,s.device?null:{index:keyboard});
   $('gas'+i).onclick=()=>{setGas(i,!gas(i));draw()};
  }
  $('startPair').onclick=launch;
  if(repair)$('stopPair').onclick=exit;
  draw();
 }
 function disconnected(index){
  prev.delete(index);
  if(!live&&!current())return false;
  const i=inSeat(index);
  if(i>=0){
   seats[i].device=null;
   seats[i].fixed=false;
   if(live){
    repair=true;
    seats[1-i].fixed=!!seats[1-i].device;
    if(playing&&!current())sheet('duo');
   }
   draw();
  }
  return true;
 }
 function poll(list,t){
  if(!live&&!current())return false;
  for(const {device:d} of seats){
   if(d&&d.index>=0&&list[d.index]?.id!==d.id)disconnected(d.index);
  }
  if(!current()){
   if(repair&&playing)sheet('duo');
   // In a race only the two locked indices can navigate the pause menu.
   if($('sheet').open)return false;
   return true;
  }
  // If one press reaches two browser slots, the slot already in the
  // race gets priority. A repeated press cannot fill its own other seat.
  const joinedPress=list.some(p=>p&&inSeat(p.index)>=0&&buttons(p)[0]&&!prev.get(p.index)?.[0]);
  for(const p of list){
   if(!p)continue;
   const now=buttons(p),old=prev.get(p.index)||[];
   prev.set(p.index,now);
   const tap=n=>now[n]&&!old[n];
   const i=inSeat(p.index);
   if(i<0){
    // A hub may expose two copies of one physical press. Accept a
    // single claim at a time, and require a new press for the other.
    if(tap(0)&&!joinedPress&&!complete()&&t>=joinAt){
     connect(seats.findIndex(s=>!s.device),p);
     joinAt=t+180;
    }else if(!repair&&tap(1)&&seats.every(s=>!s.device))$('sheet').close();
    continue;
   }
   if(tap(2)&&complete()){launch();break}
   if(tap(1)&&!seats[i].fixed){connect(i,null);continue}
   if(tap(3)||tap(4))change(i,tap(4)?1:-1);
   if(tap(5)){setGas(i,!gas(i));draw()}
  }
  return true;
 }
 function ready(){
  if(repair)sheet('duo');
 }
 function options(){
  if(!live)return {};
  const [left,right]=layout();
  return {split_driver:seats[1].who,pad_left:left,pad_right:right,partner_gas:otherGas};
 }
 $('duo').onclick=open;
 $('sheet').addEventListener('cancel',e=>{if(repair)e.preventDefault()});
 $('sheet').addEventListener('keydown',e=>{
  if(!current()||e.repeat)return;
  const i=inSeat(keyboard);
  if(i!==-1&&['ArrowLeft','ArrowRight'].includes(e.key)){
   e.preventDefault();change(i,e.key==='ArrowLeft'?-1:1);
  }
 });
 return {render,bind,ready,disconnected,poll,options,setGas,gas,
  get live(){return live},get repair(){return repair},
  allowed:i=>!live||inSeat(i)>=0};
})();
