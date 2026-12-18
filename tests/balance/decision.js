// This calculator tests a single planning step. The race comparisons
// retain their recorded data, regardless of any slider changes here.
const decisionStart=()=>({mode:'later',cells:1.6,seconds:11,ahead:8,bend:.12})
const decision=decisionStart()
function testDecision(i,level,k){
 const name=META.crew[i], scale=META.scale[state.park]
 const wrapper=$('ask')
 if(k==='driving'){wrapper.hidden=true;return}
 wrapper.hidden=false
 wrapper.innerHTML='<summary>Would '+name+' boost now?</summary>'+
  '<p class="caption">Try one decision on the main road. '+name+' wants to go and has no active effects. What could still hold them back?</p>'+
  '<div class="decisionLayout"><div><div class="between">'+segments('intent',{launch:'First boost',later:'Next boost',pass:'Passing'},decision.mode,'Which decision to test')+
  '<button type="button" class="link" id="resetThink">'+icon('refresh')+'Reset</button></div>'+
  control('elapsed','<span id="whenLabel">Since last boost</span>',decision.seconds,0,18,.1)+
  control('supply','Banked boosts',decision.cells,0,3,.1)+
  control('ahead','Space ahead',decision.ahead,0,15,.1)+
  control('bend','Bend ahead',Math.round(decision.bend*100),0,100,1)+'</div>'+
  '<div class="verdict"><div class="headshot">'+pic('face',i)+'<div><span class="over">'+name+' · '+tests[k][0]+'</span><h3 id="answer" aria-live="polite"></h3></div></div>'+
  '<div id="signals"></div><small id="scope"></small></div></div>'
 function calculate(){
   Object.assign(decision,{cells:read('supply'),seconds:read('elapsed'),ahead:read('ahead'),bend:read('bend')/100})
   const {cells,seconds,bend,ahead,mode}=decision
   $('whenLabel').textContent=mode==='launch'?'Since the start':'Since last boost'
   show('supply',num(cells)+' / 3');show('elapsed',num(seconds)+' s');show('ahead',num(ahead/scale,2)+' m');show('bend',perc(bend))
   const r=shouldBoost({...decision,i,level,k})
   const rules=['At least one full cell','More than '+num(r.timer,2)+' s elapsed','More than '+num(r.room/scale,2)+' m clear','Bend below '+perc(r.release)]
   $('signals').innerHTML=rules.map((s,j)=>'<div class="between"><span>'+s+'</span><b class="check '+(r.checks[j]?'yes':'')+'">'+(r.checks[j]?'Ready':'Wait')+'</b></div>').join('')
   $('answer').textContent=r.ok?'Spend one cell':['Save up a charge','Wait for the timer','Make room first','Wait for the exit'][r.checks.indexOf(false)]
   $('scope').textContent=(mode==='pass'?'The rival has already pulled out to pass. ':'The rival has picked an opening in their own lane. ')+
      (mode==='launch'?'The first wait depends on the driver.':'The wait uses the middle of the driver’s timing range.')+
      ' This calculation assumes a steady bend. It leaves out jumps and other special cases.'
 }
 press('intent',key=>{decision.mode=key;calculate()})
 watch(['elapsed','supply','ahead','bend'],calculate)
 $('resetThink').onclick=()=>{Object.assign(decision,decisionStart());testDecision(i,level,k);$('resetThink').focus({preventScroll:true})}
 calculate()
}
