const itemStart=()=>({place:10,gap:55,bank:1,recent:8,last:-1,repeat:1,dry:0,lock:false})
const item=itemStart()
function itemPage(){
 const scale=META.scale[state.park]
 const info=[
 'Stops the next hit for up to '+META.canopy+' seconds.',
 'Accelerates for '+META.firefly+' seconds and leaves a short wake others can use.',
 'A '+META.gust+' s surge pushes karts aside and takes 17% off their speed.',
 'A hit spins a rival for 0.72 s and cuts speed by 52%.',
 'Leaves a trap behind. A hit cuts speed by 42% and spins the kart for 0.56 s.',
 'A protected catch-up run. It starts winding down at sixth place.',
 'Restores up to two cells. Stays in your slot when all three are full.'
 ]
 $('board').innerHTML='<div class="columns itemBoard"><section class="card chances"><div class="between"><h2>Next pickup</h2>'+chip('Draw odds')+'</div>'+
  '<p class="caption">Every pin has the same draw at contact. Each of the four lanes restocks in '+META.restock+' s.</p>'+
  '<div class="prizes">'+META.itemNames.map((n,i)=>'<div class="prize">'+pic('pins',i)+'<div><div class="between"><b>'+n+'</b><strong id="chance'+i+'"></strong></div><div id="odds'+i+'"></div><small>'+info[i]+'</small></div></div>').join('')+'</div></section>'+
  '<section class="card controls"><div class="between">'+titleWithIcon('tune','At the pin')+'<button class="link" id="fresh">'+icon('refresh')+'Reset</button></div>'+
  control('rank','Race position',item.place,1,12,1)+control('gap6','Behind sixth',item.gap,0,120,1)+control('bank','Banked boosts',item.bank,0,3,.1)+
  '<div class="aurora" aria-live="polite" id="aurora"></div>'+
  '<details id="moreItems"><summary>Recent items and cooldowns</summary>'+
  control('since','Since last boost',item.recent,0,16,1,'At two or more cells, a recent spend can make Sunburst more likely than a full bank held for a long time.')+
  menu('last','Previous pickup',[[-1,'No previous item'],...META.itemNames.map((n,i)=>[i,n])],item.last)+
  tick('repeat','Same item twice in a row',item.repeat===2)+tick('dry','Two deep misses in a row',item.dry===2)+tick('lock','Aurora on cooldown',item.lock)+
  '<small>One repeat reduces a standard item’s weight to 32%. Two remove it for the next draw. Aurora rolls separately. A deep miss means a draw at least '+num(65/scale,1)+' m behind sixth while eligible for Aurora.</small></details>'+
  '<p class="caption">Course selection changes the distance scale. The item weights are shared by every park and driver.</p></section></div>'
 function draw(){
   Object.assign(item,{place:read('rank'),gap:read('gap6'),bank:read('bank'),recent:read('since'),last:read('last'),dry:$('dry').checked?2:0,lock:$('lock').checked,repeat:$('repeat').checked?2:1})
   const gap=item.place>6?item.gap:0
   $('gap6').disabled=item.place<=6
   $('dry').disabled=item.place<=6||item.lock
   $('repeat').disabled=item.last===-1||item.last===5
   $('since').disabled=item.bank<2
   const a=odds(item)
   show('rank',ordinal(item.place));show('gap6',item.place<=6?'In front group':num(gap/scale,1)+' m')
   show('bank',num(item.bank)+' / 3');show('since',item.recent===16?'16+ s':item.recent+' s')
   const pct=v=>v>0&&v<.0005?'<0.1%':perc(v,1)
   a.p.forEach((v,i)=>{
    $('chance'+i).textContent=pct(v)
    $('odds'+i).innerHTML=bar(v)
    $('odds'+i).closest('.prize').classList.toggle('unavailable',!v)
   })
   const reason=item.place<=6?'Only seventh through twelfth can draw Aurora.':item.lock?'A 13-second cooldown follows the end of a run.':
    a.p[5]===1?'Two eligible deep misses guarantee this draw.':gap===0?'You need a gap to sixth place.':
    'At this gap, the initial timer would be '+num(a.run,2)+' seconds. Brake to end early. Reaching the top six can shorten it.'
   $('aurora').innerHTML='<div class="between"><h3>Aurora Run</h3><b>'+pct(a.p[5])+'</b></div><p>'+reason+'</p>'
 }
 $('fresh').onclick=()=>{Object.assign(item,itemStart());refresh('fresh')}
 watch(['rank','gap6','bank','since','last','repeat','dry','lock'],draw)
 draw()
}
