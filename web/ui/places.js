'use strict';
// These cards choose a starting point for Explore. They never replace the
// original trail visits or alter the race grid, track or progression.
const Departures=(()=>{
 let options=[],destination=0,listing=null,pending=null,checked=false,linkRequested=false;
 const slugOf=s=>s.name.toLowerCase().replace(/’/g,'').replaceAll(' ','-');
 const file=(code,i)=>'art/places/'+code+'-'+i+'.webp';
 const current=()=>options[destination];
 const away=()=>(destination>0||districtOnly(tag))&&current();
 const suffix=()=>away()?'&place='+slugOf(current()):'';
 function graphics(){
  if(!checked)return 'Checking hardware…';
  return listing?'WebGPU':'WebGL 2 compatibility';
 }
 function refresh(i){
  destination=i;
  const p=current(),home=parks[tag][2];
  const visible=options.length>0;
  const district=districtOnly(tag);
  const available=visible&&(i>0||district);
  const warning=(linkRequested||district)&&checked&&!available&&openParks.includes(tag);
  $('startNotice').hidden=!warning;
  if(warning)$('startNotice').textContent=district?'This drive needs WebGPU. Try another browser or pick one of the other parks.':listing?
    'That start is unavailable. Choose a starting point above.':
    'This link needs WebGPU. You can still explore '+home+' in this browser.';
  $('trail').textContent=available?p.name:home;
  $('trail').hidden=visible;
  $('startHere').hidden=!visible;
  $('atName').textContent=available?p.name:home;
  $('startHere').setAttribute('aria-label','Starting point · '+$('atName').textContent);
  $('launch').disabled=district&&checked&&!listing;
  $('race').disabled=$('duo').disabled=district&&checked&&!listing;
  $('ranger').hidden=district||available||!openParks.includes(tag);
  $('guide').hidden=(district&&!available)||!openParks.includes(tag)||(available&&!p.mode);
  $('guideLabel').textContent=available?'Guided drive':'Guided visit';
  $('guide').title=available?(p.minutes?'About '+p.minutes+' min. ':'')+'Steer or accelerate to take over':'Watch the park’s original trail tour';
  const art=available?file(tag,i):district?file(tag,0):'art/'+tag+(openParks.includes(tag)?'':'-race')+'.webp';
  $('panorama').style.backgroundImage='url('+art+')';
 }
 function choosePark(code,initial=false){
  options=listing&&openParks.includes(code)?listing.stopsFor(code,{}):[];
  const place=initial&&params.get('place');
  linkRequested=!!place;
  refresh(place?Math.max(0,options.findIndex(p=>slugOf(p)===place)):0);
 }
 function discover(){
  if(!pending)pending=check();
  return pending;
 }
 async function check(){
  try{
   if(params.get('renderer')==='gl'||!window.isSecureContext||!navigator.gpu)return;
   const [inventory,adapter]=await Promise.all([
    import('./gpu/itineraries.js'),navigator.gpu.requestAdapter({powerPreference:'high-performance'})
   ]);
   if(!adapter||adapter.info?.isFallbackAdapter)return;
   listing=inventory;
  }catch(e){console.warn('Full park selection unavailable.',e)}
  finally{
   checked=true;
   if(!playing&&(!launching||linkRequested))choosePark(tag,linkRequested);
   const status=$('graphicsMode');if(status)status.textContent=graphics();
  }
 }
 function cards(){
  const row=p=>'<button class="departure" aria-pressed="'+(p.i===destination)+'" data-place="'+p.i+'">'+
   '<img alt="" src="'+file(tag,p.i)+'">'+
   '<span><b>'+p.name+'</b><small>'+p.sub+'</small></span>'+
   (p.camp?'<em class="atCamp">'+listing.gateGlyph(p)+'Campground</em>':p.mode?'<em>'+(listing.gateGlyph(p)||icon(p.i||districtOnly(tag)?'right':'book'))+(p.i||districtOnly(tag)?'Guided drive'+(p.minutes?' · ~'+p.minutes+' min':''):'Guided visit')+'</em>':'')+'</button>';
  const order=[...options.filter(p=>p.mode),...options.filter(p=>!p.mode&&!p.camp),...options.filter(p=>p.camp)];
  return '<p class="placesLead">Choose where to start exploring. You can travel again from the park map.</p>'+
   '<div class="departures">'+order.map(row).join('')+'</div>';
 }
 function select(i){
  if(!options[i])return;
  linkRequested=false;
  refresh(i);
  history.replaceState(null,'',raceURL());
  $('sheet').close();
  $('launch').focus({preventScroll:true});
 }
 // The terrain, driving surface and camera must agree before the first
 // frame appears. Hold the same loading curtain until travel is confirmed.
 async function arrive(tour){
  const s=window.parkScene,r=s?.roam,p=r?.waypoints[destination];
  if(!p)throw Error('The selected starting point needs WebGPU.');
  $('message').textContent='Arriving at '+p.name+'…';
  $('amount').textContent='Loading nearby scenery';
  await new Promise(requestAnimationFrame);
  window.parkControl('pause',true);
  let finished=false;
  function progress(){
   if(finished)return;
   const site=r.formation;
   if(site?.total&&!site.ready){
    $('amount').textContent=Math.floor(100*site.read/site.total)+'% of landmark loaded';
   }
   requestAnimationFrame(progress);
  }
  progress();
  try{
   if(!await r.travel(p.x,p.z,p.heading,tour))throw Error('Starting point is unavailable.');
  }finally{
   finished=true;
   window.parkControl('pause',false);
  }
  const at=s.frames,start=performance.now();
  while(s.frames<at+2){
   if(s.failed||performance.now()-start>12000)throw Error('No first frame at the destination.');
   await new Promise(requestAnimationFrame);
  }
 }
 return {discover,graphics,waiting:()=>(linkRequested||districtOnly(tag))&&!checked,choosePark,current,away,suffix,cards,select,arrive,
  files:code=>listing&&openParks.includes(code)?listing.stopsFor(code,{}).map(p=>file(code,p.i)):[]};
})();
