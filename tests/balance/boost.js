const boostDefault=()=>({gate:99.9,gas:100,mode:'air',behind:85,first:5.5,duration:1.38})
const charge=boostDefault()
const drift={who:0,bend:62,seconds:1}
function boostPage(){
 const scale=META.scale[state.park]
 $('board').innerHTML='<div class="columns boostBoard">'+
 '<section class="card tank"><div class="between"><h2>When is the next boost ready?</h2>'+chip('Calculator')+'</div>'+
 '<div id="tankDisplay"></div>'+
 segments('mode',{air:'Clear road',draft:'Drafting',chase:'Chasing sixth'},charge.mode,'Driving situation')+
 control('gas','Throttle',charge.gas,0,100,.1)+
 '<div class="quick"><button type="button" id="full">Full gas</button><button type="button" id="dash">Dash at peak gas on Rally</button></div>'+
 '<div id="pursuit">'+control('behind','Distance behind sixth',charge.behind,0,145,1)+'</div>'+
 '<p class="caption" id="conditions"></p>'+
 '</section>'+
 '<section class="card knobs"><div class="between">'+titleWithIcon('tune','Test settings')+'<button type="button" class="link" id="restore">'+icon('refresh')+'Reset</button></div>'+
 control('gate','Road charge threshold',charge.gate,70,100,.1,'Minimum gas to earn open-road charge.')+
 control('first','First cell',charge.first,3,10,.1,'Time to refill an empty bank at speed.')+
 control('duration','Burst length',charge.duration,.6,2.4,.02,'An extra press spends another cell and extends the burst.')+
 '<div class="insight">'+icon('info')+'<span>For a full race, compare preset changes in Race balance. These sliders only change this calculation.</span></div>'+
 pulse('testGate','Compare a 90% threshold')+'</section></div>'+
 '<section class="card drift"><div class="between"><div><h2>Drift release</h2><p class="caption">Start at speed with full gas and an empty bank. Count only time on the ground, turning with the bend.</p></div>'+
 menu('drifter','Kart',allKarts,drift.who,pic('face',drift.who,'bear'))+'</div>'+
 '<div class="driftContent"><div class="dials">'+control('turn','Bend strength',drift.bend,0,100,1)+control('hold','Wheels down',drift.seconds,0,3,.05)+'</div><div id="release"></div></div></section>'+
 '<details class="card more"><summary>All the ways to earn and spend</summary><div class="notesGrid">'+
 '<p><b>Burst power</b>A stored cell can add up to '+num(10.35*3.6/scale)+' km/h to the speed limit. Acceleration takes time and tighter roads limit the gain. Compare one burst with lifting off in Kart pace.</p>'+
 '<p><b>Road charge</b>Starts above '+num(5*3.6/scale)+' km/h and reaches full rate at '+num(16*3.6/scale)+' km/h. You need a clean surface and contact. The second and third cells take '+META.refill[1]+' and '+META.refill[2]+' seconds.</p>'+
 '<p><b>Holding the gas</b>Above 90% gas, a clean, fast kart builds tire load. This helps carry speed through corners. That benefit reaches its full target at 99.5% gas, just below the 99.9% threshold for road charge.</p>'+
 '<p><b>Draft</b>Follow about '+num(2.27/scale)+'–'+num(16/scale)+' m behind a rival and stay within '+num(1.55/scale)+' m of their line. Add 0.263 cells per second. No draft credit during a slide.</p>'+
 '<p><b>Pursuit</b>More than '+num(46/scale)+' m behind sixth, add 0.095 to 0.191 cells per second on a clean, quick run. Draft credit takes priority. This helps fill the meter without changing top speed.</p>'+
 '<p><b>Close pass or ramp</b>A qualifying pass adds '+num(META.pass)+' cells. The same pair waits five seconds before another bonus. The Wind Window landing at Joshua Tree adds 0.65 cells if your boost has ended.</p>'+
 '<p><b>Sunburst</b>Refill up to two open cells even during a burst. Keep the item at full charge. While held, it takes up your one item slot.</p>'+
 '<p><b>Overlapping effects</b>Normal charging pauses during a stored burst. A drift kick, Gust or Firefly Trail can add a small extra push. Aurora pauses a stored burst and resumes the time left.</p>'+
 '</div></details>'
 const compute=()=>{
   Object.assign(charge,{gas:read('gas'),gate:read('gate'),behind:read('behind'),first:read('first'),duration:read('duration')})
   show('gas',perc(charge.gas/100,1));show('gate',perc(charge.gate/100,1));show('behind',num(charge.behind/scale,1)+' m')
   show('first',num(charge.first)+' s');show('duration',num(charge.duration,2)+' s')
   const input={...charge,gas:charge.gas/100,gate:charge.gate/100}
   const {base,bonus,times}=fillTimes(input)
   const stock=fillTimes({...input,gate:.999,first:META.refill[0]})
   $('pursuit').hidden=charge.mode!=='chase'
   const context=charge.mode==='draft'?'Drafting adds 0.263 cells per second.':charge.mode==='chase'?(bonus?'Pursuit adds '+bonus.toFixed(3)+' cells per second.':'Pursuit starts beyond '+num(46/scale)+' m behind sixth.'):'No drafting or pursuit bonus.'
   const explanation=base?'The road adds '+base.toFixed(3)+' cells per second.':'Throttle is below the threshold. Road charge is off.'
   const finite=Number.isFinite(times[0])
   $('tankDisplay').innerHTML='<div class="fillDisplay"><div><div class="over">From empty, after a burst</div><strong class="big">'+sTime(times[0])+'</strong><div class="caption">Current game at this throttle &nbsp;<b>'+sTime(stock.times[0])+'</b></div></div>'+pic('kart',0)+'</div>'+
   '<div class="chargeTime" aria-label="Cumulative refill times">'+times.map((x,i)=>'<div><div class="pieces '+(finite?'on':'')+'"></div><small>Cell '+(i+1)+'</small><b>'+(finite?sTime(x):'—')+'</b></div>').join('')+'</div>'+
   '<p class="formula">'+(finite?'Press to next press &nbsp; <b>'+sTime(charge.duration)+' + '+sTime(times[0])+' = '+sTime(times[0]+charge.duration)+'</b>':'No new charge under these conditions.')+'</p>'
   $('conditions').textContent=explanation+' '+context+' Assumes steady speed on clean road with no drift, hits or pickups. Burst length uses the nominal timer.'
 }
 watch(['gas','gate','first','duration','behind'],compute)
 press('mode',v=>{charge.mode=v;compute()})
 $('restore').onclick=()=>{Object.assign(charge,boostDefault());refresh('restore')}
 $('full').onclick=()=>{$('gas').value=100;compute()}
 $('dash').onclick=()=>{$('gas').value=98.9;compute()}
 $('testGate').onclick=()=>goTab('gap',{experiment:'gate',inspect:'test'})
 function release(){
    drift.bend=read('turn');drift.seconds=read('hold')
    show('turn',drift.bend+'%');show('hold',sTime(drift.seconds))
    const a=driftTrial(drift.who,drift.bend/100,drift.seconds)
    const peak=a.stage?META.kick[a.stage-1]*3.6/scale:0
    $('release').innerHTML='<div class="stages">'+a.times.map((v,i)=>'<div class="'+(a.stage>=i+1?'active':'')+'">'+
     'Stage '+(i+1)+bar((a.work-(META.cost[i-1]||0))/(META.cost[i]-(META.cost[i-1]||0)))+
     '<small>'+(isFinite(v)?sTime(v):'No bend')+'</small></div>').join('')+'</div>'+
     '<div class="rewards">'+metric('Kick duration',a.stage?sTime(META.time[a.stage-1]):'None')+
      metric('Extra speed cap',a.stage?'+'+num(peak)+' <i>km/h</i>':'—')+
      metric('Drift credit','+'+a.pending.toFixed(2)+' <i>cells</i>')+'</div>'+
      '<small>'+(a.stage?'The road can limit the kick. It still fires at full bank.':'Release after the first stage to get an immediate kick.')+' Credit shows the extra cells that fit after normal road charge. This test uses current game settings.</small>'
 }
 $('drifter').onchange=()=>{drift.who=read('drifter');refresh('drifter')}
 watch(['turn','hold'],release)
 compute();release()
}
