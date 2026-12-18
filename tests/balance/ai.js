const sourceLabels=['Open road','Drafting','Drift release','Pursuit','Sunburst','Pass or jump']
const instincts=[
 'Builds a slipstream and tends to wait longer between boosts.',
 'Aims for the inside. Can spend a charge just as a hard corner opens.',
 'Looks for alternate paths where they exist and can save a boost for a jump.',
 'Needs less straight road and tends to spend earlier than other drivers.'
]
function seatAverage(rows,i){
 const seats=rows.map(r=>r.seats[i])
 return {
  gas:avg(seats,s=>s[0]/1000), spent:avg(seats,s=>s[2]), kicks:avg(seats,s=>s[3]),items:avg(seats,s=>s[4]),
  lead:avg(rows,r=>r.seats[i][5]/r.n), front:avg(rows,r=>r.seats[i][7]/r.n),
  earned:sourceLabels.map((_,j)=>avg(seats,s=>s[8][j]/100)), held:avg(seats,s=>s[9]/100),
  pickup:avg(seats,s=>s[10])
 }
}
function aiPage(){
 const k=state.inspect==='stock'?'stock':state.experiment
 const level=k==='friendly'?0:k==='expert'?2:1
 const fixed=['driving','boosts'].includes(k)
 const runs=state.individual||fixed?[trial(k)]:allRuns(k)
 const means=META.crew.map((_,i)=>seatAverage(runs,i))
 const indices=Array.from({length:11},(_,i)=>i+1).sort((a,b)=>means[b].front-means[a].front||means[b].gas-means[a].gas)
 const sampleCount=runs.length
 const has=k!=='driving'
 const bgroup=k==='pair'?'Two Expert planners among nine Rally rivals.':level===1?'Two front runners, six regulars and three cautious racers.':'All eleven rivals use the '+META.levels[level]+' driving profile.'
 const row=i=>'<button class="driverRow" data-seat="'+i+'" aria-pressed="'+(i===state.rival)+'"><span>'+pic('face',i)+'<b>'+META.crew[i]+'</b></span>'+
    '<span>'+perc(means[i].gas,1)+'</span><span>'+num(means[i].spent)+'</span><span>'+num(means[i].kicks)+'</span>'+
    '<span>'+perc(means[i].front)+bar(means[i].front)+'</span>'+icon('right')+'</button>'
 $('board').innerHTML='<div class="columns aiBoard"><section class="card roster"><div class="between"><h2>Rival field</h2>'+testMenu(true)+'</div>'+
  (fixed?'':'<div class="between sampleAI"><span class="over">Results</span>'+segments('chosenRun',Object.fromEntries([['all','Average'],...META.seeds.map((s,i)=>['s'+s,'Run '+(i+1)])]),state.individual?'s'+state.trial:'all','Review one run or all')+'</div>')+
  '<div class="driverRow tableHead"><span>Driver</span><span>Avg gas</span><span>Boosts</span><span>Drift kicks</span><span>Front AI</span></div>'+
  '<div id="racers">'+indices.map(row).join('')+'</div>'+
  '<p class="caption">'+bgroup+' Front AI is the share of time each driver was the highest placed rival. Gas averages count lifts and braking as zero. '+(fixed?'One fixed run without items.':state.individual?'Run '+(META.seeds.indexOf(state.trial)+1)+' only.':sampleCount===1?'One start.':'Means from '+sampleCount+' starts.')+'</p></section>'+
  '<section id="profile" class="card profile" aria-label="Selected driver"></section></div>'+
  '<section class="card decision"><h2>What triggers a pass?</h2><div id="rules"></div><details id="ask"></details></section>'
 function details(){
   let i=state.rival,m=means[i]
   const strong=k==='pair'&&[3,5].includes(i)
   const pl=strong?2:level
   const planA=plan(i,i,pl,k), planB=plan(i,i,pl,k,true)
   const tier=strong?'Expert driving':level===1?(planA.fast?'Front runner':planA.careful?'Cautious':'Regular'):META.levels[level]
   const title=META.crew[i]
   const total=sum(m.earned)
   const gasRange=perc(planA.low,1)+(planA.high>planA.low?' – '+perc(planA.high,1):'')
   const threshold=k==='gate'?.9:.999
   const empty=planA.high<threshold-1e-10
   const wait=([a,b])=>num(a,1)+(b-a>.03?'–'+num(b,1):'')+' s'
   const nextThink=([a,b])=>Math.round(Math.ceil(a)*1000/60)+'–'+Math.round(Math.ceil(b)*1000/60)+' ms'
   $('profile').innerHTML='<div class="driverIntro"><div><span class="over">'+tier+'</span><h2>'+title+'</h2><span>'+META.species[i]+' · '+styles[planA.style]+'</span></div>'+pic('kart',i)+'</div>'+
   '<div class="inset"><p>'+instincts[planA.style]+'</p>'+
   labelVal('Clear road gas',gasRange)+labelVal('Time between decisions',nextThink([planA.step,planA.step+2.6]))+
   (has?'<div class="insight">'+icon('boost')+'<span>'+ (empty?'Below the '+perc(threshold,1)+' road requirement even at peak gas.':'Can reach the '+perc(threshold,1)+' road requirement on a clear stretch.')+'</span></div>':'')+
   '<div class="between"><h3>Charge earned</h3><span class="quiet">Cells per race</span></div>'+
   '<div class="fuelRows"><div class="fuelHead"><span>Source</span><b>Maple</b><b>'+title+'</b></div>'+
   sourceLabels.map((l,j)=>'<div><span>'+l+'</span><b>'+num(means[0].earned[j],1)+'</b><b>'+num(m.earned[j],1)+'</b></div>').join('')+
   '<div class="fuelSum"><span>Total earned</span><b>'+num(sum(means[0].earned),1)+'</b><b>'+num(total,1)+'</b></div></div>'+
   '<small>'+(has?'Each starts with one cell. At the flag, '+title+' had '+num(m.held,1)+' left.':'Driving only disables stored boosts and drift kicks.')+'</small></div>'
   const rules=has?'<div><h3>Save for an opening</h3><p>After the first '+num(planA.first,2)+' seconds, '+title+' can spend on a clear, straight section. A pass or the final stretch gives an extra reason to go. A planned jump can override the wait.</p></div>'+
   '<div><h3>Space out bursts</h3><p>From the last spend, wait '+wait(planA.wait)+' normally or '+wait(planB.wait)+' above 2.8 cells. This is a decision timer. It doesn’t refill the meter.</p></div>':
   '<div><h3>Drive on engine power</h3><p>All twelve karts can use the slipstream. Neither stored bursts nor timed drift kicks are available.</p></div>'
   $('rules').innerHTML='<div><h3>Follow, then pull out</h3><p>Look up to '+num(22/META.scale[state.park],1)+' m ahead for traffic. A small speed difference favors drafting. Once committed, hold the passing side for '+num(.83+.095*(i%3),2)+' seconds.</p></div>'+rules+
      (!['driving','boosts'].includes(k)?'<div><h3>Use the right item</h3><p>Defend in as little as 0.16 s. Wait for a target before shooting. After 2.66 s, try to clear a held item. A full bank keeps Sunburst in reserve.</p></div>':'')
   testDecision(i,pl,k)
   for(const button of $('racers').children)button.setAttribute('aria-pressed',+button.dataset.seat===i)
 }
 if(!fixed)press('chosenRun',key=>{
   state.individual=key!=='all'
   if(state.individual)state.trial=+key.slice(1)
   render();$('chosenRun').querySelector('[aria-pressed=true]').focus({preventScroll:true})
 })
 $('racers').onclick=e=>{
   const b=e.target.closest('[data-seat]');if(!b)return
   state.rival=+b.dataset.seat;loc();details()
   if(window.innerWidth<850)$('profile').scrollIntoView({block:'start'})
 }
 details()
}
