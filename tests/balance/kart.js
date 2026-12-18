function kartPage(){
 const n=state.kart,m=state.compare
 const a=META.karts[n],b=META.karts[m]
 const chart=(who,side)=>'<div class="carView '+(side?'other':'')+'">'+
  '<div>'+menu(side?'match':'pick',side?'Compare with':'Driver',allKarts,who)+'<span>'+META.species[who]+' · '+META.handling[who]+'</span></div>'+pic('kart',who)+'</div>'
 const detail=(i,v)=>'<div class="tuneRow"><span>'+v+'</span>'+[a,b].map((k,j)=>'<b class="'+(j?'other':'')+'">'+perc(k.tune[i],1)+'</b>').join('')+'</div>'
 const outcomes=['Hold full gas for sixteen seconds. Gear shifts happen at road speeds, so the timing varies by kart.',
  'Use one stored boost at ten seconds. Watch how long the extra speed lasts after the burst.',
  'Release the gas at ten seconds and press it again one second later. See how long it takes to recover.']
 $('board').innerHTML='<div class="twoCars">'+chart(n,0)+chart(m,1)+'</div>'+
 '<div class="columns kartBoard"><section class="card curveCard"><div class="between"><h2>Speed over 16 seconds</h2>'+
 segments('engine',{0:'Full gas',1:'Boost',2:'Lift 1 s'},state.motor,'Pedal test')+'</div>'+
 '<p class="caption" id="testDescription"></p><div id="keySpeed" class="chartKey"></div>'+
 '<div id="speedGraph" class="plot"></div><div class="speedSlider"><input id="second" aria-label="Time in seconds" type="range" min="0" max="320" value="220" step="1"></div>'+
 '<p class="caption">Godot engine test at 60 Hz. The speedometer uses Joshua Tree’s scale. Other courses can display a different speed for the same engine limit.</p></section>'+
 '<section class="card dataKart"><h2>How they differ</h2><div class="tuneRow tableHead"><span>Relative to Maple</span><b>'+META.crew[n]+'</b><b class="other">'+META.crew[m]+'</b></div>'+
 ['Top speed','Launch pull','Steering','Drift charge'].map((v,i)=>detail(i,v)).join('')+
 '<div class="tuneRow"><span>Fifth gear</span><b>'+sTime(a.runs[0].shifts[4][0]/60)+'</b><b class="other">'+sTime(b.runs[0].shifts[4][0]/60)+'</b></div>'+
 '<div class="tuneRow"><span>98% of top speed</span><b>'+sTime(a.runs[0].near/60)+'</b><b class="other">'+sTime(b.runs[0].near/60)+'</b></div>'+
 '<div class="tuneRow"><span>Peak with boost</span><b>'+num(Math.max(...a.runs[1].trace)/10)+'</b><b class="other">'+num(Math.max(...b.runs[1].trace)/10)+'</b></div>'+
 [1,2].map((v,i)=>'<div class="tuneRow"><span>'+(i?'Lift 1 s':'One boost')+'</span>'+[a,b].map((kart,j)=>'<b class="'+(j?'other':'')+'">'+sign((kart.runs[v].travel.at(-1)-kart.runs[0].travel.at(-1))/100,1)+' m</b>').join('')+'</div>').join('')+
 '<small>Peak speeds in km/h. The last two rows show distance gained or lost by 16 s compared with holding full gas in the same kart.</small></section></div>'+
 '<details class="card more"><summary>When the five gears change</summary><p>Shifts take '+META.shift+' seconds. The gearbox shifts down at a lower speed than it shifts up, so small changes in speed won’t send it back and forth.</p><div class="gates">'+META.up.map((v,i)=>'<div>'+metric('Gears '+(i+1)+' / '+(i+2),num(v*3.6/META.scale.JOTR,1)+' <i>km/h up</i>',num(META.down[i]*3.6/META.scale.JOTR,1)+' km/h down')+'</div>').join('')+'</div></details>'
 function change(who,other,focus){
    state.kart=who;state.compare=who===other?(who===0?5:0):other;refresh(focus)
 }
 $('pick').onchange=()=>change(read('pick'),read('pick')===m?n:m,'pick')
 $('match').onchange=()=>change(read('match')===n?m:n,read('match'),'match')
 press('engine',key=>{state.motor=+key;render();$('engine').querySelector('[aria-pressed=true]').focus({preventScroll:true})})
 const tracks=[a,b].map(x=>x.runs[state.motor])
 $('testDescription').textContent=outcomes[state.motor]
 $('keySpeed').innerHTML=[n,m].map((who,i)=>'<div class="legendNumber">'+legend(META.crew[who],i?'alt':'')+'<b id="km'+i+'"></b><small id="gear'+i+'"></small><small class="roadRead" id="travel'+i+'"></small></div>').join('')+'<span class="quiet" id="ts"></span>'
 let g
 function update(){
   const idx=read('second'),x=g.xf(idx/20)
   $('ts').textContent=sTime(idx/20)
   $('second').style.setProperty('--x',perc(idx/320,2))
   $('speedCursor').setAttribute('x1',x);$('speedCursor').setAttribute('x2',x)
   tracks.forEach((s,i)=>{
    const y=s.trace[idx]/10
    $('km'+i).textContent=y.toFixed(1)+' km/h';$('gear'+i).textContent='Gear '+s.shifts.filter(k=>k[0]<idx*3||k[0]===0).at(-1)[1]
    const baseline=[a,b][i].runs[0].travel[idx]
    $('travel'+i).textContent=state.motor?sign((s.travel[idx]-baseline)/100,1)+' m vs full gas':num(s.travel[idx]/100)+' m covered'
    $('speed'+i).setAttribute('cx',x);$('speed'+i).setAttribute('cy',g.yf(y))
   })
   $('second').setAttribute('aria-valuetext',sTime(idx/20)+', '+META.crew[n]+' '+$('km0').textContent+', '+$('travel0').textContent+', '+META.crew[m]+' '+$('km1').textContent+', '+$('travel1').textContent)
 }
 function paint(w){
   const h=w<420?218:266,p={t:12,r:17,b:30,l:37}
   const xf=v=>p.l+(w-p.l-p.r)*v/16,yf=v=>h-p.b-(h-p.t-p.b)*v/140
   g={xf,yf,w,p}
   const window=state.motor===1?META.duration:state.motor===2?1:0
   const t=Array.from({length:w<420?5:9},(_,i)=>i*(w<420?4:2))
   const axes=strokes(w,h,p,0,140,[0,35,70,105,140],v=>v+' s',t,xf,yf,v=>v)
   $('speedGraph').innerHTML='<svg width="'+w+'" height="'+h+'" role="img" aria-label="Kart speed in kilometers per hour over sixteen seconds. Use the time slider to read speeds.">'+
    (window?'<rect x="'+xf(10)+'" y="'+p.t+'" height="'+(h-p.t-p.b)+'" width="'+(xf(window)-p.l)+'" fill="#fceaba"/>':'')+axes+
    tracks.map((r,i)=>'<path class="curve '+(i?'other':'')+'" d="'+linePath(r.trace.map((_,j)=>j/20),r.trace,xf,y=>yf(y/10))+'"/>').join('')+
    '<line class="needle" id="speedCursor" y1="'+p.t+'" y2="'+(h-p.b)+'"/><circle r="5" class="point" id="speed0"/><circle r="5" class="point other" id="speed1"/></svg>'
   update()
 }
 const point=e=>{
    $('second').value=clamp((e.clientX-$('speedGraph').getBoundingClientRect().left-g.p.l)/(g.w-g.p.r-g.p.l))*320
    update()
 }
 $('second').oninput=update
 $('speedGraph').onpointerdown=e=>{$('speedGraph').setPointerCapture(e.pointerId);point(e)}
 $('speedGraph').onpointermove=e=>{if(e.pointerType==='mouse'||e.buttons===1)point(e)}
 plotSize('speedGraph',paint)
}
