$('tabs').innerHTML=Object.entries(tabNames).map(([k,name])=>'<button type="button" data-t="'+k+'">'+icon(k)+'<span>'+name+'</span></button>').join('')
$('tabs').onclick=e=>{const a=e.target.closest('[data-t]');if(a&&a.dataset.t!==state.tab)goTab(a.dataset.t)}
$('brand').onclick=e=>{e.preventDefault();goTab('gap')}
$('help').onclick=$('methods').onclick=()=>{
  $('guide').showModal()
  $('dismiss').focus()
}
$('dismiss').onclick=()=>$('guide').close()
$('guide').onclick=e=>{if(e.target===$('guide'))$('guide').close()}
const trialsCount=Object.keys(RESULTS).length
$('foot').textContent='Godot '+META.engine+' · '+META.source+' · '+trialsCount.toLocaleString('en-US')+' simulated races'
$('details').innerHTML='<p>This is a local snapshot of the single-player game. You can compare experiments without changing the game. There is no player tracking.</p>'+
 '<h3>Start with a question</h3><p>To see how a rival caught up, pick a course and use <b>Rival boost</b> to jump through the front rival’s bursts. Switch between Rally and Test to inspect each. Small lightning bolts mark the start of stored boosts. Open <b>Race moments</b> for exact action times, including drift kicks and items. Select a row to jump to that part of the replay. The readout shows the next available speed sample. If a new rival takes the lead, the name and speed change.</p>'+
 '<h3>Which data is real?</h3><p>Race balance and AI drivers use '+trialsCount.toLocaleString('en-US')+' three-lap races run in Godot '+META.engine+' at 60 steps per second. Maple’s test script sends controller inputs 12 times per second. Everyone starts on the normal grid. The kart pace tests use the game’s engine on a level straight. The boost, drift, driver decision and item calculators use the conditions you choose.</p>'+
 '<p>Each full-race setting uses '+META.seeds.length+' item seeds per course and driving style. A seed gives each driver a repeatable random sequence. A different position, pickup or line can still change what they get. Without items a single run suffices. The two no-drift scripts also send identical inputs in Driving only.</p>'+
 '<h3>What the numbers mean</h3><p><b>Gap</b> is Maple’s progress minus that of the furthest rival, converted to course meters using the HUD scale. Both curves use the same clock. A line ends at the first finish and its last reading stays visible. Position uses Maple’s official finish. The replay samples each quarter second, so very brief effects may fall between readings.</p>'+
 '<p><b>Time within 10 m</b> counts ticks from the start to the first finish with at least one active rival within ten meters along the same route. <b>Longest solo stretch</b> measures the longest uninterrupted time outside that distance. Each run has equal weight in averages. The viewer uses 10 m for comparison. It has no effect on the AI.</p>'+
 '<p><b>Time leading</b> counts the share of the race Maple spent in first. A close lead means Maple held first with a rival within 10 m. A high value for time close can also mean driving in a pack well behind first place.</p>'+
 '<p><b>Boosts</b> counts stored cells spent up to the first finish. Separate kick counts cover drift releases. AI averages count each of the 11 rivals equally. Credit includes only what fit in the three-cell bank. Numbers may differ a little due to rounding.</p>'+
 '<h3>What will a rival do?</h3><p>In AI drivers, select a driver. Open the question below the passing rules to try a single decision. The calculator assumes the driver wants to spend, then checks the bank, timer, traffic and turn. A real opponent also looks for passes, judges an opening and sometimes saves a cell for a jump.</p>'+
 '<h3>What can change</h3><p>Race comparisons use separate copies of the game for each setting. Pick one change at a time. The drivers follow the same rules every lap. They reveal differences between settings without predicting a person’s win rate.</p>'+
 Object.entries(expl).filter(([k])=>styleNames[k]).map(([k,v])=>'<p><b>'+styleNames[k]+'.</b> '+v+'</p>').join('')+
 '<h3>Source</h3><p>Build '+META.source+'. Race rules come from race.gd, pilots.gd, drivetrain.gd, items.gd and collisions.gd. Course files supply track geometry. The driver script is tests/race_runs.gd. The observer and viewer live in tests/balance.</p>'
render()
