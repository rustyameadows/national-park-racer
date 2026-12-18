// Only the HTML menus need a bridge. Godot owns both sticks and all
// gameplay, including the field map, while the canvas is active.
(()=>{
 const sheetEl=$('sheet'),root=document.documentElement;
 let last='',repeat=0,armed=false,wasDialog=false,unlock=null;
 const focus=el=>{if(!el)return;el.focus({preventScroll:true});el.scrollIntoView({block:'nearest',inline:'nearest'})};
 const visible=el=>el&&!el.disabled&&el.getClientRects().length>0;
 const home=()=>sheetEl.open?($('resume')||$('body').querySelector('[aria-pressed=true]')||$('body').querySelector('button,select')||$('dismiss')):visible($('launch'))?$('launch'):$('race');
 function move(key,t){
  const el=document.activeElement;
  const box=sheetEl.open?sheetEl:$('desk');
  const items=Array.from(box.querySelectorAll('button,select,a')).filter(visible);
  if(!items.includes(el))return focus(home());
  if(el.tagName==='SELECT'&&['left','right','ok'].includes(key)){
   el.selectedIndex=(el.selectedIndex+(key==='left'?-1:1)+el.options.length)%el.options.length;
   el.dispatchEvent(new Event('change'));return;
  }
  if(key==='ok'){
   if(playing&&sheetEl.open){unlock=el;return}
   el.click();
   if(sheetEl.open)focus(home());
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
  else if(sheetEl.open)$('body').scrollBy({top:sy*160,behavior:'smooth'});
 }
 let checking=false,viewHeld=false;
 function check(){
  const pads=window.parkGamepads().filter(Boolean);
  const pad=pads.find(p=>p.buttons.some(b=>b.pressed)||p.axes.some(a=>Math.abs(a)>.16))||pads[0];
  const buttons=pad?.hub?(pad.swap?'Swapped button labels':'Hub button labels'):pad?.swap?'A on right':'A at bottom';
  const layout=pad?.hub?(pad.localHub?'ZL + ZR via local Hub':'Linux hub')+' · Camera on 3 + 4'
   :pad?'Right stick '+pad.layout.split('').join(' + ')+(pad.standard?'':' · A / B for pedals'):'';
  const status=pad?buttons+' · '+layout:'Press a button on your controller to connect.';
  // The hub has a verified layout. Don't present its triggers as an
  // alternate camera stick, even with a saved guess from an older build.
  const axes=$('Axes');
  if(axes.disabled!==!!pad?.hub){
   axes.disabled=!!pad?.hub;
   axes.value=pad?.hub?'34':window.parkAxes();
  }
  if($('padStatus').textContent!==status)$('padStatus').textContent=status;
  for(let i=0;i<2;i++){
   const x=pad?.axes[i*2]||0,y=pad?.axes[i*2+1]||0;
   const dead=i?Math.hypot(x,y)<=.16:Math.max(Math.abs(x),Math.abs(y))<=.15;
   const radius=137/Math.max(1,Math.hypot(x,y));
   $('stick'+i).style.transform=dead?'none':'translate('+(x*radius)+'%,'+(y*radius)+'%)';
  }
  for(let i=0;i<12;i++)$('lamp'+i).classList.toggle('on',(pad?.buttons[i].value||0)>(i===6||i===7 ? .055 : .5));
  const choice=$('useStick'),pair=window.parkSweep(pad?.index??-1);
  choice.hidden=!pair||pair===pad?.layout;
  if(!choice.hidden&&choice.dataset.pair!==pair){
   choice.dataset.pair=pair;
   choice.textContent='Use detected stick '+pair.split('').join(' + ')+' · View';
  }
  const view=!!pad?.buttons[8]?.pressed;
  if(!choice.hidden&&view&&!viewHeld)choice.click();
  viewHeld=view;
  // Let the player press every face button without leaving the test.
  const pressed=!!pad?.buttons[9]?.pressed;
  if(!pressed)checking=true;
  if(pressed&&checking){checking=false;armed=false;window.parkSweep(-1);$('checkDone').click()}
 }
 function read(){
  for(const pad of window.parkGamepads()){
   if(!pad?.connected||pad.mapping!=='standard')continue;
   const down=n=>pad.buttons[n]?.pressed;
   if(sheetEl.open&&activeSheet==='pause'&&down(2)&&$('snapshot'))return 'photo';
   if(playing&&sheetEl.open&&down(9))return 'resume';
   if(down(1)||down(8))return 'back';
   if(down(0)||down(9))return 'ok';
   if(down(2))return 'options';
   if(down(3))return 'driver';
   if(down(4))return 'prev';
   if(down(5))return 'next';
   if(down(12)||pad.axes[1]<-.58)return 'up';
   if(down(13)||pad.axes[1]>.58)return 'down';
   if(down(14)||pad.axes[0]<-.58)return 'left';
   if(down(15)||pad.axes[0]>.58)return 'right';
  }
  return '';
 }
 function tick(t){
  requestAnimationFrame(tick);
  if(!document.hasFocus()||document.hidden||launching||(playing&&!sheetEl.open)){
   last='';armed=false;unlock=null;wasDialog=false;return;
  }
  if(sheetEl.open!==wasDialog){
   wasDialog=sheetEl.open;armed=false;
   if(wasDialog&&root.classList.contains('using-pad'))focus(home());
  }
  if(sheetEl.open&&activeSheet==='pad'){last='';armed=false;unlock=null;check();return}
  if(checking||viewHeld)window.parkSweep(-1);
  checking=false;viewHeld=false;
  const k=read();
  if(!k){
   last='';armed=true;
   if(unlock){const fn=unlock;unlock=null;if(visible(fn))fn.click()}
   return;
  }
  if(!armed)return;
  const held=k===last;
  if(held&&(t<repeat||!['up','down','left','right'].includes(k)))return;
  repeat=t+(held?165:390);last=k;
  root.classList.add('using-pad');
  if(k==='resume'){unlock=$('resume')||$('dismiss');return}
  if(k==='photo'){unlock=$('snapshot');return}
  if(k==='back'){
   if(sheetEl.open){
    if(playing)unlock=$('dismiss');else sheetEl.close();
   }
   return;
  }
  if(!sheetEl.open&&['driver','options'].includes(k)){
   $(k).click();focus(home());return;
  }
  if(!sheetEl.open&&(k==='prev'||k==='next')){
   const i=openParks.indexOf(tag);
   choose(openParks[(Math.max(i,0)+(k==='next'?1:openParks.length-1))%openParks.length]);
   focus(home());return;
  }
  move(k,t);
 }
 for(const ev of ['keydown','pointerdown'])document.addEventListener(ev,()=>{root.classList.remove('using-pad');unlock=null},true);
 window.parkMenu=()=>requestAnimationFrame(()=>{if(playing&&!sheetEl.open){root.classList.add('using-pad');sheet('pause');focus($('resume'))}});
 requestAnimationFrame(tick);
})();
