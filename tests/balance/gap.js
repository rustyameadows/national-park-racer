// Each displayed pair is a real recorded race. No curve fitting.
const states=['On gas','Boost','Drift kick','Gust','Firefly Trail','Firefly wake','Aurora Run','Draft','Spin','Blown aside']
const meanSeat=(r,i)=>avg(r.seats.slice(1),a=>a[i])
function measures(list){
 return {
  wins:list.filter(r=>r.finish===1).length, n:list.length,
  gap:avg(list,r=>r.gap),close:avg(list,r=>r.close/r.n),solo:avg(list,r=>r.alone/60),
  maple:avg(list,r=>r.seats[0][2]),ai:avg(list,r=>meanSeat(r,2)),
  time:avg(list,r=>r.flag),lead:avg(list,r=>r.seats[0][5]/r.n),
  pressure:avg(list,r=>r.pressure/r.n),leads:avg(list,r=>r.leads),
  place:avg(list,r=>r.finish)
 }
}
function comparison(){
 const k=state.experiment, t=tests[k]
 const a=measures(allRuns('stock')),b=measures(allRuns(k))
 const fixed=['boosts','driving'].includes(k)
 let cells=[
    ['Maple wins',a.wins+' / '+a.n,fixed?ordinal(b.place):b.wins+' / '+b.n],
    ['Gap at flag',sign(a.gap)+' m',sign(b.gap)+' m'],
    ['Time leading',perc(a.lead),perc(b.lead)],
    ['Within 10 m',perc(a.close),perc(b.close)],
    ['Longest solo stretch',num(a.solo,1)+' s',num(b.solo,1)+' s'],
    ['Maple boosts',num(a.maple),num(b.maple)],['Boosts per rival',num(a.ai),num(b.ai)]
 ]
 if(fixed)cells[0]=['Mean place',num(a.place,2),num(b.place,2)]
 return '<aside class="card tune">'+titleWithIcon('tune','Try a change')+testMenu()+
   '<div class="delta"><span>'+t[1]+'</span><b>'+t[2]+' '+icon('arrow')+' '+t[3]+'</b></div><p>'+t[4]+'</p>'+
   '<div class="measures"><table class="compare"><thead><tr><th>'+(fixed?'Averages':a.n===1?'One run':'All '+a.n+' runs')+'</th><th>'+legend('Rally')+'</th><th>'+legend('Test','alt')+'</th></tr></thead><tbody>'+
    cells.map(row=>'<tr><th scope="row">'+row[0]+'</th><td>'+row[1]+'</td><td>'+row[2]+'</td></tr>').join('')+
   '</tbody></table><small>'+(fixed?a.n+' Rally '+(a.n===1?'run':'runs')+' vs one fixed run without pickups.':a.n===1?'One pair with the same item seed.':a.n+' paired runs with the same item seeds.')+'</small></div></aside>'
}
function breakdown(){
 const tally=k=>measures(META.parks.flatMap(p=>['driving','boosts'].includes(k)?[trial(k,META.seeds[0],p.code)]:allRuns(k,p.code)))
 const rows=keys.map(k=>[k,tally(k)])
 return '<details id="changes"><summary>Compare all settings</summary><p class="caption">Same driving style across all courses. Select a row to inspect a test.</p><div class="settingsTable">'+
   '<div class="experimentRow tableHead"><span>Test</span><span>Wins</span><span>Within 10 m</span><span>Gap at flag</span><span>Maple boosts</span><span>Per rival</span></div>'+
   rows.map(([k,m])=>{
     const type=k==='stock'?'div':'button'
     return '<'+type+' class="experimentRow '+(k==='stock'?'baseline':'')+'" '+(k==='stock'?'':'data-exp="'+k+'" aria-pressed="'+(k===state.experiment)+'"')+'><span>'+tests[k][0]+'</span><span>'+m.wins+' / '+m.n+'</span><span>'+perc(m.close,1)+bar(m.close)+'</span><span>'+sign(m.gap)+' m</span><span>'+num(m.maple,1)+'</span><span>'+num(m.ai,1)+'</span></'+type+'>'
   }).join('')+'</div><small>For each full-race setting we tried '+META.seeds.length+' item seeds on each course. Without pickups, a single test per course gives the same result for every seed. Boost counts exclude drift kicks.</small></details>'
}
function compareStyles(){
 const test=state.experiment
 const fixed=['driving','boosts'].includes(test)
 const block=(style)=>{
   const [a,b]=['stock',test].map(k=>measures(META.parks.flatMap(p=>(k===test&&fixed?META.seeds.slice(0,1):META.seeds).map(seed=>trial(k,seed,p.code,style)))))
   const pairs=[[a.wins+' / '+a.n,b.wins+' / '+b.n],[perc(a.lead),perc(b.lead)],[perc(a.pressure,1),perc(b.pressure,1)],[num(a.leads,1),num(b.leads,1)]]
   return '<button class="styleRow" data-style="'+style+'" aria-pressed="'+(style===state.style)+'"><span>'+styleNames[style]+'</span>'+
      pairs.map(([u,v])=>'<span>'+u+icon('arrow')+'<em>'+v+'</em></span>').join('')+'</button>'
 }
 return '<details id="styles"><summary>Compare driving styles</summary><p class="caption">Current Rally vs <b>'+tests[test][0]+'</b>. Select a driving style to view its races.</p><div class="settingsTable">'+
  '<div class="styleRow tableHead"><span>Maple’s inputs</span><span>Wins</span><span>Time leading</span><span>Close lead</span><span>Times taking first</span></div>'+
  Object.keys(styleNames).map(block).join('')+'</div>'+
  '<small>Close lead is the share of the whole race Maple spent in first with a rival within 10 m. Each move from behind into first counts once, even if the lead only lasts a moment.</small></details>'
}
function makeTable(){
 const k=state.experiment, courses=META.parks.map(p=>{
   const pair=['stock',k].map(d=>measures(allRuns(d,p.code)))
   return {p,one:pair[0],two:pair[1]}
 })
 const collect=k=>META.parks.flatMap(p=>allRuns(k,p.code))
 let a=measures(collect('stock')),b=measures(collect(k))
 const fixed=['boosts','driving'].includes(k)
 const n=a.n
 return '<section class="card courseTable"><div class="between"><div><h2>Across '+courses.length+' courses</h2><p class="caption">'+styleNames[state.style]+' · Rally vs '+tests[k][0]+'</p></div><span class="quiet">'+(fixed?n+' baseline runs · '+courses.length+' fixed tests':n+' matched pairs')+'</span></div>'+
    '<div class="allStats">'+
    metric('Maple wins',a.wins+'<i> / '+a.n+'</i> '+icon('arrow')+' <em>'+ (fixed?b.wins/META.seeds.length:b.wins)+'</em><i> / '+(fixed?courses.length:b.n)+'</i>')+
    metric('Time within 10 m',perc(a.close,1)+' '+icon('arrow')+' <em>'+perc(b.close,1)+'</em>')+
    metric('Mean gap at flag',sign(a.gap)+' m '+icon('arrow')+' <em>'+sign(b.gap)+' m</em>')+
    '</div>'+compareStyles()+breakdown()+'<details id="parkList"><summary>Compare individual courses</summary><div class="trackTable">'+
    '<div class="trackRow tableHead"><span>Course</span><span>Mean place</span><span>Time close</span><span>Gap at flag</span></div>'+
    courses.map(({p,one:x,two:y})=>'<button class="trackRow" data-park="'+p.code+'" aria-pressed="'+(p.code===state.park)+'"><span>'+pic('thumb',p.code)+p.park+'</span>'+
     [[num(x.place,1),num(y.place,1)],[perc(x.close),perc(y.close)],[sign(x.gap)+' m',sign(y.gap)+' m']].map(([u,v])=>'<span>'+u+icon('arrow')+'<em>'+v+'</em></span>').join('')+'</button>').join('')+
    '</div></details></section>'
}
const cache=new Map()
async function unpack(key){
 if(cache.has(key))return cache.get(key)
 const body=Uint8Array.from(atob(TRACES[key]),c=>c.charCodeAt(0))
 const stream=new Blob([body]).stream().pipeThrough(new DecompressionStream('gzip'))
 const [s,moments]=await new Response(stream).json()
 const series={s,moments,n:s[0].length,end:s[0].at(-1)/100}
 if(cache.size>16)cache.delete(cache.keys().next().value)
 cache.set(key,series)
 return series
}
function nice(v){
 const base=10**Math.floor(Math.log10(v||1)), scaled=v/base
 return base*([1,1.5,2,2.5,3,4,5,6,8,10].find(n=>n>=scaled)||10)
}
function strokes(w,h,padding,start,end,ticks,sec,times,xf,yf,fmt){
 const {l,r,t,b}=padding
 let a=''
 for(const n of ticks){
   const y=yf(n)
   a+='<line class="gridline '+(n===0?'strong':'')+'" x1="'+l+'" x2="'+(w-r)+'" y1="'+y+'" y2="'+y+'"/>'+
   '<text class="axis" x="'+(l-10)+'" y="'+(y+4)+'" text-anchor="end">'+fmt(n)+'</text>'
 }
 for(const n of times){
   const x=xf(n)
   a+='<text class="axis" x="'+x+'" y="'+(h-b+22)+'" text-anchor="'+(n===0?'start':x>w-r-10?'end':'middle')+'">'+sec(n)+'</text>'
 }
 return a
}
function linePath(xs,ys,xf,yf){
 return xs.map((x,i)=>(i?'L':'M')+xf(x).toFixed(2)+','+yf(ys[i]).toFixed(2)).join('')
}
const toIndex=(trace,t)=>t>=trace.end?trace.n-1:clamp(Math.round((t-trace.s[0][0]/100)*4),0,trace.n-1)
const meterGap=v=>sign(v,Math.abs(v)<10?1:0)+' m'
function boostCells(v){
 return '<span class="cells" aria-label="'+num(v,1)+' of 3 charges">'+[0,1,2].map(x=>bar(v-x)).join('')+'</span>'
}
function snapshot(tr,idx){
 const s=tr.s, rival=s[3][idx]
 const identity=(n,side)=>{
   const effect=s[6+side][idx], v=s[4+side][idx],charge=s[8+side][idx]/10
   const action=effect?states[effect]:(side&&s[10][idx]<=0?'Lifting':'Driving')
   return '<div class="headshot">'+pic('face',n)+'<div><div class="strongText">'+META.crew[n]+'<span class="state '+(effect?'lit':'')+'">'+action+'</span></div>'+
     '<div class="speed">'+v+' km/h <span>·</span> '+(side?s[10][idx]+'% gas':ordinal(s[2][idx])+' place')+'</div></div>'+
      (state.inspect==='test'&&state.experiment==='driving'?'':boostCells(charge))+'</div>'
 }
 return identity(0,0)+identity(rival,1)
}
function gapPage(){
 const k=state.experiment, token=generation
 $('board').innerHTML='<div class="columns raceBoard"><section class="card chart">'+
 '<div class="between chartHead"><div><h2>Gap to the front rival</h2><p class="caption">Above zero, Maple leads. Below zero, a rival leads.</p></div>'+trialMenu()+'</div>'+
 '<div id="chartKey" class="chartKey"></div><div id="plot" class="plot" aria-busy="true"></div>'+
 '<div class="playbar"><button id="play" aria-label="Play at four times speed">'+icon('play')+'</button><output id="time"></output>'+
 '<input id="scrub" type="range" min="0" max="100" step=".01" value="100" aria-label="Race clock">'+
 '<button id="next" class="next">'+icon('skip')+'Rival boost</button></div>'+
 '<div class="follow"><div class="between"><span class="over" id="onTrack">On track</span>'+segments('focus',{stock:'Rally',test:'Test'},state.inspect,'Replay to inspect')+'</div>'+
 '<div id="live" class="duo"></div></div>'+
 '<details id="ledger"><summary>Race moments</summary><div class="logFilters"><b id="logName"></b>'+
 '<label><span class="sr">Driver</span><select id="whoActed"><option value="ai">Front rival</option><option value="player">Maple</option></select></label>'+
 '<label><span class="sr">Event type</span><select id="actionType"><option value="all">All actions</option><option value="1">Boosts</option><option value="2">Drift kicks</option><option value="items">Items</option></select></label></div>'+
 '<div class="logRow tableHead"><span>Time</span><span>Driver</span><span>Action</span><span>Gap</span><span>2 s later</span></div><div id="eventRows"></div>'+
 '<small>Pick a moment to move the replay. Gaps are Maple’s lead at the nearest sample and two seconds later. The front rival can change, and several effects can overlap.</small></details></section>'+comparison()+'</div>'+
 '<div id="footnote"><span>'+icon('info')+'<span>'+expl[state.style]+'</span></span>'+pulse('seeAI','See AI drivers')+'</div>'+makeTable()
 $('seeAI').onclick=()=>goTab('ai')
 $('styles').onclick=e=>{
   const button=e.target.closest('[data-style]')
   if(button)goTab('gap',{style:button.dataset.style})
 }
 $('changes').onclick=e=>{
  const b=e.target.closest('button[data-exp]')
  if(b)goTab('gap',{experiment:b.dataset.exp,inspect:'test'})
 }
 $('parkList').onclick=e=>{
  const b=e.target.closest('button[data-park]')
  if(b)goTab('gap',{park:b.dataset.park})
 }
 Promise.all([unpack(keyOf('stock')),unpack(keyOf(k))]).then(pair=>{
  if(token!==generation)return
  const span=Math.max(...pair.map(x=>x.end))
  const inspect=()=>pair[Number(state.inspect==='test')]
  const gameTime=()=>Math.min(span,read('scrub'))
  const getEvents=()=>inspect().moments.filter(m=>m[1]!==0&&m[2]===1)
  const range=$('scrub')
  range.max=span;range.value=span
  let geometry,raf=0,tickTime=0,currentFrame='',nowKey='',running=false
  $('plot').setAttribute('aria-busy','false')
  const names=['Current Rally',tests[k][0]]
  $('chartKey').innerHTML=names.map((name,i)=>'<div class="legendNumber">'+legend(name,i?'alt':'')+'<b id="gap'+i+'"></b></div>').join('')+'<span id="at" class="quiet"></span>'
  const log=$('ledger')
  let selected=null
  const action=m=>m[2]===1?'Boost':m[2]===2?'Drift kick':META.itemNames[m[2]-3]
  const clock=m=>time(m[0]/100)+'.'+String(m[0]%100).padStart(2,'0')
  function logRows(){
    const tr=inspect(),kind=$('actionType').value,side=$('whoActed').value
    const list=tr.moments.map((m,i)=>[m,i]).filter(([m])=>
      (side==='ai'?m[1]>0:m[1]===0)&&(kind==='all'||(kind==='items'?m[2]>=3:m[2]===+kind)))
    $('logName').textContent=names[+ (state.inspect==='test')]+' · Run '+(META.seeds.indexOf(state.trial)+1)
    $('eventRows').innerHTML=list.map(([m,i])=>{
      const t=m[0]/100
      const gap=at=>meterGap(tr.s[1][toIndex(tr,at)]/10)
      const symbol=m[2]>=3?pic('pins',m[2]-3):icon(m[2]===1?'boost':'refresh')
      return '<button type="button" class="logRow" data-event="'+i+'" aria-pressed="'+(m===selected)+'"><span>'+clock(m)+'</span><span>'+META.crew[m[1]]+'</span><span>'+symbol+action(m)+'</span><span>'+gap(t)+'</span><span>'+(t+2<=tr.end?gap(t+2):'—')+'</span></button>'
    }).join('')||'<p class="caption">No matching actions in this replay.</p>'
    $('eventRows').scrollTop=0
    selectRow()
  }
  function selectRow(){
    if(!log.open)return
    const on=$('eventRows').querySelector('[aria-pressed=true]')
    const target=selected&&$('eventRows').querySelector('[data-event="'+inspect().moments.indexOf(selected)+'"]')
    if(on&&target!==on)on.setAttribute('aria-pressed',false)
    if(target){
      target.setAttribute('aria-pressed',true)
      const box=$('eventRows'),y=target.offsetTop
      if(y<box.scrollTop||y+target.offsetHeight>box.scrollTop+box.clientHeight)
        box.scrollTop=y-.42*box.clientHeight
    }
  }
  function jump(event){
    const tr=inspect()
    // Land on the first sample at or after the action. The exact
    // tick is reported above the snapshot, even if the rival changed.
    const next=tr.s[0].findIndex(t=>t>=event[0])
    seek(next>=0?tr.s[0][next]/100:tr.end,event)
  }
  function trackLabel(){
    const label=selected?META.crew[selected[1]]+' · '+action(selected)+' · '+clock(selected):gameTime()>=inspect().end?'At the flag':'On track'
    if($('onTrack').textContent!==label)$('onTrack').textContent=label
  }
  log.ontoggle=()=>{if(log.open)logRows()}
  $('actionType').onchange=$('whoActed').onchange=logRows
  $('eventRows').onclick=e=>{
    const row=e.target.closest('[data-event]')
    if(!row)return
    jump(inspect().moments[+row.dataset.event])
    if($('plot').getBoundingClientRect().bottom<70)$('plot').scrollIntoView({block:'start'})
  }
  function paint(w){
    const h=w>800?264:w<400?201:244
    const limits={l:w<430?48:58,r:13,t:14,b:33}, {l,r,t,b}=limits
    const ymin=Math.min(0,...pair.flatMap(d=>d.s[1]))/10,ymax=Math.max(0,...pair.flatMap(d=>d.s[1]))/10
    const step=nice((ymax-ymin)/4.8),lo=Math.floor(ymin/step)*step,hi=Math.max(lo+step,Math.ceil(ymax/step)*step)
    const xf=n=>l+n/span*(w-r-l),yf=n=>h-b-(n-lo)/(hi-lo)*(h-t-b)
    geometry={l,xf,yf,r,w}
    let ticks=[],secs=[]
    for(let v=lo;v<=hi+.0001;v+=step)ticks.push(v)
    let stepX=[5,10,15,20,30,45,60,90,120,150,180,240].find(d=>d>=span/Math.max(3,Math.floor(w/75)))||300
    for(let x=0;x<=span;x+=stepX)secs.push(x)
    const axes=strokes(w,h,limits,lo,hi,ticks,time,secs,xf,yf,v=>num(v)+' m')
    const lines=pair.map(tr=>linePath(tr.s[0],tr.s[1],x=>xf(x/100),y=>yf(y/10)))
    $('plot').innerHTML='<svg viewBox="0 0 '+w+' '+h+'" width="'+w+'" height="'+h+'" role="img" aria-label="Maple’s lead in course meters over time. Use the race clock to inspect both runs.">'+
      '<defs><linearGradient id="shade" x2="0" y2="1"><stop stop-color="var(--green)" stop-opacity=".14"/><stop offset="1" stop-color="var(--green)" stop-opacity=".015"/></linearGradient></defs>'+
      axes+'<path d="'+lines[0]+'L'+xf(pair[0].end)+' '+yf(0)+' L'+l+' '+yf(0)+' Z" fill="url(#shade)"/>'+
      '<path d="'+lines[0]+'" class="curve"/><path d="'+lines[1]+'" class="curve other"/>'+
      '<g id="eventTicks"></g><line class="needle" y1="'+t+'" y2="'+(h-b)+'" id="needle"/>'+
      '<circle id="pt0" r="5.2" class="point"/><circle id="pt1" r="5.2" class="point other"/></svg>'
    setTicks();update()
  }
  function setTicks(){
    const events=getEvents()
    $('next').disabled=!events.length
    $('next').title=events.length?'Jump to the next stored boost used by the front rival':'No front rival spent a stored boost in this run'
    $('eventTicks').innerHTML=events.map(m=>{
      const x=geometry.xf(m[0]/100), y=geometry.yf(inspect().s[1][toIndex(inspect(),m[0]/100)]/10)
      return '<path class="event" transform="translate('+x+' '+y+')" d="m1-7-6 8h4l-1 6 7-9H0Z"/>'
    }).join('')
  }
  function update(){
    const when=gameTime(),tr=inspect()
    if(!geometry)return
    const {xf,yf}=geometry
    const x=xf(when)
    $('needle').setAttribute('x1',x);$('needle').setAttribute('x2',x)
    for(const [j,track] of pair.entries()){
      const i=toIndex(track,when)
      const v=track.s[1][i]/10
      const c=$('pt'+j)
      c.setAttribute('cx',xf(track.s[0][i]/100));c.setAttribute('cy',yf(v))
      $('gap'+j).textContent=meterGap(v)
    }
    const idx=toIndex(tr,when), tag=state.inspect+'-'+idx
    if(tag!==currentFrame){
      currentFrame=tag
      $('live').innerHTML=snapshot(tr,idx)
      const look=tr.s[3][idx]
      $('seeAI').onclick=()=>goTab('ai',{rival:look,individual:true})
    }
    trackLabel()
    const label=when>=tr.end?'Finish':'Lap '+clamp(1+Math.floor(tr.s[11][idx]/1000),1,3)+' of 3'
    if(nowKey!==label){$('at').textContent=label;nowKey=label}
    $('time').textContent=time(when)
    range.setAttribute('aria-valuetext',time(when)+', Rally '+$('gap0').textContent+', test '+$('gap1').textContent)
    range.style.setProperty('--x',perc(when/span,2))
  }
  function pause(){
    running=false;cancelAnimationFrame(raf);tickTime=0
    $('play').setAttribute('aria-label','Play at four times speed');$('play').innerHTML=icon('play')
  }
  function animate(ms){
    if(!running)return
    if(tickTime)range.value=Math.min(span,gameTime()+.004*Math.min(150,ms-tickTime))
    tickTime=ms;update()
    if(gameTime()>=span-.001)pause()
    else raf=requestAnimationFrame(animate)
  }
  function seek(t,m=null){
    if(running)pause()
    if(selected!==m){selected=m;selectRow()}
    range.value=clamp(t,0,span);update()
  }
  range.oninput=()=>seek(gameTime())
  $('play').onclick=()=>{
    if(running){pause();return}
    if(gameTime()>=span-.01)range.value=0
    selected=null;selectRow();running=true;$('play').innerHTML=icon('pause');$('play').setAttribute('aria-label','Pause replay')
    raf=requestAnimationFrame(animate)
  }
  $('next').onclick=()=>{
    const list=getEvents(),event=list.find(m=>m[0]>(selected?selected[0]:gameTime()*100))||list[0]
    if(event)jump(event)
  }
  press('focus',id=>{state.inspect=id;selected=null;loc();setTicks();update();if(log.open)logRows()})
  const el=$('plot')
  const point=e=>{const {w,l,r}=geometry;seek((e.clientX-el.getBoundingClientRect().left-l)/(w-l-r)*span)}
  el.onpointerdown=e=>{el.setPointerCapture(e.pointerId);point(e)}
  el.onpointermove=e=>{if(e.buttons===1||(!running&&e.pointerType==='mouse'))point(e)}
  plotSize('plot',paint)
  if(log.open)logRows()
  const prev=cleanup;cleanup=()=>{prev();running=false;cancelAnimationFrame(raf)}
 }).catch(errorNotice)
}
