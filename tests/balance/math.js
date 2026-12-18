// Calculators use the units of race.gd. A course's HUD divides by scale_m.
const clamp=(x,lo=0,hi=1)=>Math.min(hi,Math.max(lo,x))
const mix=(a,b,t)=>a+t*(b-a)
const smooth=(lo,hi,v)=>{const t=clamp((v-lo)/(hi-lo));return t*t*(3-2*t)}
const avg=(rows,f=x=>x)=>rows.reduce((n,r)=>n+f(r),0)/rows.length
const sum=a=>a.reduce((v,x)=>v+x,0)
const num=(x,d=1)=>Number(x).toFixed(d).replace(/\.0+$/,'')
const perc=(v,places=0)=>num(100*v,places)+'%'
const sign=(n,d=0)=>Math.abs(n)<.5*10**-d?'0':(n<0?'−':'+')+Math.abs(n).toFixed(d)
const time=t=>Math.floor(t/60)+':'+String(Math.floor(t%60)).padStart(2,'0')
const ordinal=n=>n+({1:'st',2:'nd',3:'rd'}[n]||'th')
const sTime=t=>Number.isFinite(t)?num(t,2)+' s':'No charge'

// Constant conditions on a clear, level test segment. Charge is measured
// after each 60 Hz tick. Start after a fired burst has expired.
function fillTimes({gate,first,gas,mode,behind}){
 const cells=[first,...META.refill.slice(1)]
 const road=gas+1e-10>=gate
 const draft=mode==='draft'?.263:0
 const chase=mode==='chase'&&behind>46?.095+.096*smooth(46,126,behind):0
 const bonus=draft+chase
 let bank=0,t=0
 const times=[]
 for(let i=0;i<3;i++){
   const rate=(road?1/cells[i]:0)+bonus
   if(rate===0){times.push(Infinity);continue}
   // The secondary credit comes on the same tick even when road charge crosses a cell.
   const ticks=Math.ceil((i+1-bank-1e-9)*60/rate)
   bank=Math.min(3,bank+ticks*rate/60)
   t+=ticks;times.push(t/60)
 }
 return {times,bonus,base:road?1/first:0}
}
function driftTrial(driver,bend,duration){
 const rate=META.karts[driver].tune[3], eligible=bend>=.19
 const work=eligible?rate*mix(.67,1.2,smooth(.19,.85,bend)):0
 const seconds=Math.round(duration*60)/60
 const times=META.cost.map(c=>work?Math.ceil((c-.00001)*60/work)/60:Infinity)
 const stage=times.filter(t=>t<=seconds).length
 const pending=bend>.32?Math.min(3-seconds/META.refill[0],seconds*(1.09+.20*smooth(.87,1,bend))*rate*bend*mix(.48,1,smooth(.32,.94,bend))):0
 return {times,stage,pending,work:Math.min(META.cost[2],seconds*work)}
}
// Mirrors items.gd::_draw and _run without drawing a random number.
function odds({place,gap,bank,recent,last,repeat,dry,lock}){
 gap=place>6?gap:0
 let aurora=0
 if(place>6&&!lock){
   aurora=(place>=10?.075:.015)*smooth(0,18,gap)+smooth(13,87,gap)*(place<=8?.44:.61)
   if(gap>=65&&dry>=2)aurora=1
 }
 const weights=META.weights[place===1?0:place<=3?1:place<=6?2:place<=9?3:4].slice()
 if(bank>=2)weights[6]*=mix(.54,mix(.025,.38,1-smooth(5,15,recent)),smooth(2,3,bank))
 if(last>=0)weights[last]*=repeat>=2?0:.32
 const total=sum(weights)
 return {p:weights.map((w,i)=>i===5?aurora:w*(1-aurora)/total),run:clamp(1.45+.16*(place-5)+gap/19,1.1,META.maxRun)}
}
const styles=['Patient','Apex','Explorer','Sprinter']
// In these solo trials Maple occupies slot zero. s is the rival's slot,
// who is the rotated kart identity. The two may differ in a custom grid.
function plan(s,who,level,scenario,fullBank=false){
 const style=META.karts[who].style
 const fast=s===3||s===5, careful=[2,8,11].includes(s)
 const low=[.69+.027*(who%4),(fast?(scenario==='pace'?.92:scenario==='pace95'?.95:scenario==='pace98'?.98:.89):careful?.74:.803)+.014*(who%3),.957+.012*(who%4)][level]
 const high=clamp(low+[.06,.071,.02][level])
 const patience=style===3?.47:style===0?1.19:.92
 const full=(level<2||scenario==='pair')&&scenario!=='boosts'&&scenario!=='driving'
 const first=patience+.235*(who%6)+(full?.68*((who*5+1)%8):0)+(level===0?3.4:level===1||scenario==='pair'?2.25:0)
 const base=3.46+patience*2.54+.56*(who%4)+(full?4.55+.64*((who+1)%4):0)
 const wait=[base,base+(full?1.8:0)].map(t=>fullBank&&!full?4.48:t*(scenario==='wait'?.75:1)*(fullBank?.82:1))
 const release=.17+.15*level+(style===3?.11:0)
 const step=9-2.7*level+who%3
 return {style,low:clamp(low),high,fast,careful,first,wait,release,step}
}

// The last four tests in Pilots._split at a favorable opening on the
// main road. Assume a steady bend, no active effect or jump, and the
// midpoint of that driver's changing reaction. This is not a replay.
function shouldBoost({i,level,k,mode,cells,seconds,ahead,bend}){
 const p=plan(i,i,level,k,cells>2.8)
 const timer=mode==='launch'?p.first:avg(p.wait),room=mode==='pass'?4:5.5
 const checks=[cells>=1,seconds>timer+1e-9,ahead>room,bend<p.release-1e-9]
 return {timer,room,release:p.release,checks,ok:checks.every(Boolean)}
}
