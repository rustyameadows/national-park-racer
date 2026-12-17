'use strict';
// Normalize once before either Godot or the HTML menus see the controller.
// Never modify navigator or mix auxiliary axes (e.g. gyro) into the pedals.
(()=>{
 const blank={pressed:false,touched:false,value:0};
 const clamp=n=>Number.isFinite(n)?Math.max(-1,Math.min(1,n)):0;
 const profiles=new Map();
 let letters=pref('buttons','auto'),layout=pref('axes','auto');
 const profile=p=>{
  if(layout!=='auto'&&Number(layout[1])<p.axes.length)return layout;
  if(p.mapping==='standard'||p.axes.length<5)return '23';
  // A Linux joystick may expose two extra trigger axes before/between
  // the stick axes. Identify resting trigger pairs only on connection.
  if(!profiles.has(p.index)){
   const rest=i=>p.axes[i]<-.92;
   profiles.set(p.index,rest(2)&&rest(5)?'34':rest(3)&&rest(4)?'25':rest(2)&&rest(3)?'45':'23');
  }
  return profiles.get(p.index);
 };
 window.addEventListener('gamepaddisconnected',e=>profiles.delete(e.gamepad.index));
 window.parkPad=p=>{
  if(!p||!p.connected)return null;
  const axes=profile(p);
  const swap=letters==='switch'||(letters==='auto'&&/Nintendo|Switch Pro|Joy-Con|Vendor:\s*057e\b|^057e-/i.test(p.id));
  const buttons=Array.from({length:17},(_,i)=>p.buttons[i]||blank);
  if(p.mapping!=='standard'){
   // Unmapped axes have no reliable pedal identity. Some raw Linux
   // layouts even put Select and Start in the analog trigger slots.
   if(p.buttons.length===11||p.buttons.length===15){
    [buttons[8],buttons[9],buttons[16],buttons[10],buttons[11]]=buttons.slice(6,11);
    for(let i=0;i<4;i++)buttons[12+i]=p.buttons[11+i]||blank;
   }
   buttons[6]=buttons[7]=blank;
  }
  if(swap)[buttons[0],buttons[1],buttons[2],buttons[3]]=[buttons[1],buttons[0],buttons[3],buttons[2]];
  return {id:p.id,index:p.index,connected:true,mapping:'standard',timestamp:p.timestamp,buttons,
   axes:[p.axes[0],p.axes[1],p.axes[axes[0]],p.axes[axes[1]]].map(clamp),standard:p.mapping==='standard',swap,layout:axes};
 };
 const rawPads=()=>{try{return navigator.getGamepads?.()||[]}catch{return []}};
 window.parkGamepads=()=>Array.from(rawPads(),window.parkPad);
 // Only the controller check uses raw axes. A full sweep of both camera
 // axes rules out a one-sided resting trigger or incidental stick noise.
 let scan=null;
 window.parkSweep=index=>{
  const p=rawPads()[index];
  if(!p||p.axes.length<5){scan=null;return ''}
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
