const $=id=>document.getElementById(id)
const glyphs={
  gap:'M3 3v18h18M6 15l4-5 4 2 7-8M6 19l5-4 3 2 7-5',
  ai:'M12 12a4 4 0 1 1 0-8 4 4 0 0 1 0 8ZM5 21v-1a6 6 0 0 1 6-5h2a6 6 0 0 1 6 5v1M18 4a4 4 0 0 1 0 7m2 4q3 1 3 5M6 4a4 4 0 0 0 0 7M4 15q-3 1-3 5',
  boost:'M13 2 4 14h7l-1 8 10-13h-8Z',
  items:'m12 2 8.5 5V17L12 22l-8.5-5V7L12 2Zm0 10v10m-8-15 8 5 8-5M8 4.5l8 5',
  kart:'M3 18a10 10 0 1 1 18 0ZM12 15l5-6M5 12h1m12 0h1M8 7l1 1m3-3v1',
  down:'m7 10 5 5 5-5',right:'m9 6 6 6-6 6',arrow:'M4 12h16m-6-6 6 6-6 6',
  tune:'M3 7h4m4 0h10M3 17h10m4 0h4M9 5a2 2 0 1 1 0 4 2 2 0 1 1 0-4m6 10a2 2 0 1 1 0 4 2 2 0 1 1 0-4',
  play:'M7 4v16l13-8Z',pause:'M7 5h3v14H7ZM15 5h3v14h-3Z',
  skip:'M6 5v14l10-7ZM19 5v14',left:'m15 6-6 6 6 6',
  clock:'M20 13a8 8 0 1 1-16 0 8 8 0 0 1 16 0Zm-8-5v5l3 1M10 2h4',
  flag:'M5 21V4q4-3 8 0t8 0v10q-4 3-8 0t-8 0',
  refresh:'M4 10a8 8 0 1 1 1 7M4 5v5h5',info:'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM12 11v6m0-10v.3',
  mountain:'M2 19 9 6l4 7 3-5 6 11ZM7 10l2 2 2-2'
}
const icon=k=>'<svg aria-hidden="true" class="icon" viewBox="0 0 24 24" fill="'+(['play','pause'].includes(k)?'currentColor':'none')+'" stroke="currentColor" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"><path d="'+glyphs[k]+'"/></svg>'
const pic=(type,i,cls='')=>'<img src="'+META[type][i]+'" class="'+cls+'" alt="" draggable="false">'
const tabNames={gap:'Race balance',ai:'AI drivers',boost:'Boosts & drift',items:'Item odds',kart:'Kart pace'}
const styleNames={casual:'Boost, no drift',lift:'Boost, brief lifts',line:'Drift & boost',coast:'No boost or drift'}
if(!META.styles.includes('lift'))delete styleNames.lift
const expl={
 casual:'Full gas, light steering and items. Spend a charge when the road opens up. No drifting.',
 lift:'Same as Boost, no drift, with a half-second off the gas every seven seconds. Keep using boosts and items.',
 line:'Hold the gas, aim for the inside, drift and spend on exits. Use items promptly.',
 coast:'Use the same steering and items as the no-drift boost run, but save every charge. A saved Sunburst can occupy the item slot.'
}
const tests={
 stock:['Current Rally','Current','Default','Default','Three laps with all items and boosts. All karts share the same engine and charging rules.'],
 gate:['Earlier road charge','Throttle required','99.9%','90%','Let a kart refill on clean roads at 90% gas. Both front runners can then charge on straights. Maple still needs to hold the gas.'],
 pace:['Lead pair at 92%','Top pair’s base gas','89%','92%','Raise the baseline for Pip and Dash only. Dash can now briefly reach the existing road charge threshold.'],
 pace95:['Lead pair at 95%','Top pair’s base gas','89%','95%','Give Pip and Dash six more points of gas before bends and traffic. Their Rally line and decision timing stay the same.'],
 pace98:['Lead pair at 98%','Top pair’s base gas','89%','98%','Give Pip and Dash more gas on open roads. Their corners, passing decisions and boost timing still use Rally rules.'],
 pair:['Two expert drivers','Expert drivers','0','2','Pip and Dash take Expert lines, drift more and react faster. The other nine stay at Rally. The field keeps Rally boost timing.'],
 wait:['Quicker AI boost use','Wait between bursts','100%','75%','Shorten the normal delay for every rival. They still need a charge, a clear line and a reason to use it.'],
 burst:['Shorter boosts','Time per charge','1.38 s','1.10 s','Trim each stored burst by 0.28 seconds for everyone. Drift kicks and item timers stay the same.'],
 refill:['Slower first refill','First cell on road','5.5 s','7 s','Add 1.5 seconds to the empty cell on a clear road. Drafting, drift rewards and the next two cells stay the same.'],
 friendly:['Friendly','Difficulty','Rally','Friendly','Rivals lift earlier, take fewer risks and spend later. They share the same kart limits.'],
 expert:['Expert','Difficulty','Rally','Expert','Rivals hold more gas, react sooner, drift earlier and can earn charge on the road. They still have to make the pass.'],
 boosts:['Boosts only','Pickups','On','Off','Remove mystery pins for everyone. Keep all three cells, drift kicks and drafting. Rivals also spend sooner without items.'],
 driving:['Driving only','Items and bursts','On','Off','Remove pickups, boosts and release kicks. Kart tuning, physical drifts, collisions and slipstreams still matter.']
}
const keys=Object.keys(tests).filter(k=>META.scenarios.includes(k))
const parks=Object.fromEntries(META.parks.map(p=>[p.code,p]))
const H=location.hash.slice(1).split('/'),choose=(x,a,f)=>a.includes(x)?x:f
const restore=(x,m,f)=>choose(x,Object.keys(m),f)
const state={tab:restore(H[0],tabNames,'gap'),park:restore(H[1],parks,'JOTR'),style:restore(H[2],styleNames,'casual'),
 experiment:choose(H[3],keys.slice(1),keys.includes('pace98')?'pace98':'gate'),trial:choose(+H[4],META.seeds,META.seeds[0]),inspect:H[5]==='test'?'test':'stock',
 rival:choose(+H[6],Array.from({length:11},(_,i)=>i+1),3),kart:choose(+H[7],META.crew.map((_,i)=>i),0), compare:choose(+H[8],META.crew.map((_,i)=>i),5), motor:0, individual:H[9]==='single'}
const goTab=(tab,more={})=>{Object.assign(state,more,{tab});render();window.scrollTo({top:0,behavior:'instant'})}
const loc=()=>{try{history.replaceState(null,'','#'+[state.tab,state.park,state.style,state.experiment,state.trial,state.inspect,state.rival,state.kart,state.compare,state.individual?'single':'avg'].join('/'))}catch{}}
const keyOf=(k,seed=state.trial,p=state.park,s=state.style)=>[p,k==='driving'&&s==='coast'?'casual':s,k,['boosts','driving'].includes(k)?META.seeds[0]:seed].join('.')
const trial=(k,seed,p,s)=>RESULTS[keyOf(k,seed,p,s)]
const allRuns=(k,p=state.park)=>META.seeds.map(seed=>trial(k,seed,p))
const options=(pairs,v)=>pairs.map(([i,n])=>'<option value="'+i+'"'+(String(i)===String(v)?' selected':'')+'>'+n+'</option>').join('')
const menu=(id,label,pairs,value,thumb='')=>'<label class="pick '+(thumb?'hasThumb':'')+'">'+thumb+'<span class="over">'+label+'</span><select id="'+id+'">'+options(pairs,value)+'</select>'+icon('down')+'</label>'
const allKarts=META.crew.map((n,i)=>[i,n])
const control=(id,title,value,min,max,step,info='')=>'<div class="control"><label for="'+id+'">'+title+'<output id="'+id+'V"></output></label><input type="range" id="'+id+'" min="'+min+'" max="'+max+'" step="'+step+'" value="'+value+'">'+(info?'<small>'+info+'</small>':'')+'</div>'
const tick=(id,label,on=false)=>'<label class="tick"><input type="checkbox" id="'+id+'"'+(on?' checked':'')+'>'+label+'</label>'
const segments=(id,list,key,title)=>'<div class="seg" id="'+id+'" role="group" aria-label="'+title+'">'+Object.entries(list).map(([k,v])=>'<button type="button" data-id="'+k+'" aria-pressed="'+(String(key)===k)+'">'+v+'</button>').join('')+'</div>'
const press=(id,fn)=>$(id).onclick=e=>{const b=e.target.closest('button[data-id]');if(!b)return;for(const a of $(id).querySelectorAll('button'))a.setAttribute('aria-pressed',a===b);fn(b.dataset.id)}
const read=id=>+$(id).value
const watch=(ids,fn)=>{for(let id of ids)$(id).addEventListener('input',fn)}
function show(id,value){
 const el=$(id);$(id+'V').textContent=value
 if(el.type==='range'){
    el.setAttribute('aria-valuetext',value)
    el.style.setProperty('--x',perc((+el.value-(+el.min))/(+el.max-(+el.min)),2))
 }
}
const pulse=(id,name,kind='right')=>'<button id="'+id+'" type="button" class="link">'+name+icon(kind)+'</button>'
const chip=(s,cls='')=>'<span class="chip '+cls+'">'+s+'</span>'
const legend=(text,cls='')=>'<span class="key '+cls+'"><i></i>'+text+'</span>'
const metric=(label,v,note='')=>'<div class="stat"><span>'+label+'</span><strong>'+v+'</strong>'+(note?'<small>'+note+'</small>':'')+'</div>'
const bar=(fraction,cls='')=>'<span class="meter '+cls+'"><span style="width:'+perc(clamp(fraction),2)+'"></span></span>'
const labelVal=(a,b)=>'<div class="between kv"><span>'+a+'</span><b>'+b+'</b></div>'
const titleWithIcon=(k,title)=>'<h2 class="icTitle">'+icon(k)+title+'</h2>'
const courseMenu=()=>menu('course','Course',META.parks.map(p=>[p.code,p.park]),state.park,pic('thumb',state.park))
const styleMenu=()=>menu('driving','Maple’s inputs',Object.entries(styleNames),state.style,pic('face',0,'bear'))
const trialMenu=()=>menu('trial','Replay',META.seeds.map((s,i)=>[s,'Run '+(i+1)]),state.trial)
const testMenu=(all=false)=>'<label class="testPick"><span class="sr">'+(all?'Race settings':'Compare with Rally')+'</span><select id="variant">'+
  (all?options([['stock','Current Rally']],state.inspect):'')+
  [['Tuning tests',keys.filter(k=>!['stock','friendly','expert','boosts','driving'].includes(k))],['Game settings',['friendly','expert','boosts','driving']]].map(([label,ks])=>'<optgroup label="'+label+'">'+options(ks.map(k=>[k,tests[k][0]]),all&&state.inspect==='stock'?'stock':state.experiment)+'</optgroup>').join('')+'</select>'+icon('down')+'</label>'
function setupMenus(){
 if($('course'))$('course').onchange=e=>{state.park=e.target.value;refresh('course')}
 if($('driving'))$('driving').onchange=e=>{state.style=e.target.value;refresh('driving')}
 if($('trial'))$('trial').onchange=e=>{state.trial=+e.target.value;refresh('trial')}
 if($('variant'))$('variant').onchange=e=>{
   if(state.tab==='ai')state.inspect=e.target.value==='stock'?'stock':'test'
   if(e.target.value!=='stock')state.experiment=e.target.value
   refresh('variant')
 }
}
const subheads={
  gap:'Simulated races with Maple from fifth place. Three laps on dry roads.',
  ai:'See how eleven rivals drive, earn charge and choose a moment to pass.',
  boost:'Adjust one part of the boost system at a time on a clear stretch of road.',
  items:'See what a mystery pin can give you when you reach it with an empty slot.',
  kart:'Compare all twelve karts on the same level straight without traffic.'
}
let cleanup=()=>{},generation=0
function refresh(id){render();$(id)?.focus({preventScroll:true})}
function render(){
 cleanup();cleanup=()=>{};generation++
 const t=state.tab
 document.title=tabNames[t]+' · PARKBOUND Race lab'
 document.body.dataset.tab=t
 for(const a of $('tabs').children){if(a.dataset.t===t)a.setAttribute('aria-current','page');else a.removeAttribute('aria-current')}
 $('mast').innerHTML='<div><h1>'+tabNames[t]+'</h1><p>'+subheads[t]+'</p></div>'+
    (['gap','ai'].includes(t)?'<div class="filters">'+courseMenu()+styleMenu()+'</div>':t==='kart'?'':t==='items'||t==='boost'?'<div class="filters">'+courseMenu()+'</div>':'')
 $('error').hidden=true
 const go={gap:gapPage,ai:aiPage,items:itemPage,boost:boostPage,kart:kartPage}
 go[t]();setupMenus();loc()
}
function errorNotice(e){
 $('error').hidden=false;$('error').textContent='The selected chart could not load. '+e.message
 console.error(e)
}
function plotSize(id,draw){
 const el=$(id)
 let last=-1
 function update(){const w=Math.round(el.getBoundingClientRect().width);if(w===last||w<40)return;last=w;draw(w)}
 const ro=new ResizeObserver(update);ro.observe(el);update()
 const prev=cleanup;cleanup=()=>{prev();ro.disconnect()}
}
