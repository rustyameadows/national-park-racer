extends SceneTree
## Flat-track instrument checks. All forces, contacts, pickups and input
## processing are from the same fixed-step components the game uses.
const Race:=preload("res://race.gd")
const Track:=preload("res://tests/handling.gd").Track
const Kit:=preload("res://items.gd")
const Stick:=preload("res://kart_controls.gd")
const H:=Race.H
var total:=0
var failed:=0

func check(ok:bool,note:String)->void:
	total+=1
	if ok:return
	failed+=1
	if failed<=16:print("FAIL  ",note)

func rig(speed:=0.,driver:=0)->Race:
	var r:=Race.new(Track.new())
	r.items.seed_draws(144)
	r.automatic=false
	r.pilots.driver=driver
	r.time=6.
	r.bell=0
	for j in Race.DRIVERS:
		r.meters[j]=float(-60-12*j)
		r.lane[j]=0.
		r.intention[j]=0.
		r.speed[j]=speed
	r.meters[0]=0.
	return r

func motor()->void:
	var r:=rig()
	var levels:=[]
	for frame in 186:
		r.advance(1.)
		if frame in [0,14,29,59,119,185]:levels.append(snappedf(r.speed[0],.01))
	check(levels[0]<.1 and levels[1]>2. and levels[2]<7. and levels[3]>10. and levels[3]<13. and levels[4]>20. and levels[4]<22. and levels[5]>27. and levels[5]<30.,"digital gas ramps progressively")
	var v:=r.speed[0]
	for j in 60:
		var previous:=r.speed[0]
		r.advance(0.)
		check(r.speed[0]<previous-.135 and r.speed[0]>previous-.21,"lifting sheds speed progressively, starting on the first tick")
	check(v-r.speed[0]<11. and v-r.speed[0]>9.,"one second of roll")
	print("Engine at 1,15,30,60,120,186 ticks ",levels,"   coast 1s ",snappedf(r.speed[0],.01))
	for gas:float in [0.,1.]:
		var a:=rig(42.)
		var b:=rig(42.)
		a.reserve=1.
		var peak:=.0
		for j in 90:
			a.advance(gas,0.,false,j==0)
			b.advance(gas)
			peak=maxf(peak,a.speed[0])
		var advantage:=a.meters[0]-b.meters[0]
		print("Boost  gas ",gas,"  peak ",snappedf(peak,.01),"  advantage in 1.5s ",snappedf(advantage,.01))
		check(peak>56. and peak<58. and advantage>(13. if gas else 29.) and advantage<(17. if gas else 34.) and a.boost==0.,"boost adds clear passing distance without dominating top gear")
		check(a.speed[0]>52.,"release retains momentum")
		for tick in 95:a.advance(gas)
		check((a.speed[0]>46. and a.speed[0]<48.) if gas else (a.speed[0]>26. and a.speed[0]<35.),"overspeed rolls back toward cruise or coasts through it")
	var launch:=rig()
	launch.reserve=1.
	launch.advance(0.,0.,false,true)
	check(launch.speed[0]>.32 and launch.speed[0]<.4 and launch.reserve==0.,"boost from standstill does work")
	launch.advance(-1.,0.,false,true)
	check(launch.speed[0]<.5 and launch.items.boosts[0]==1,"braking wins and no second spend without charge")

func profiles()->void:
	var first_second:=[]
	var top:=[]
	var steering:=[]
	var store:=[]
	for who in Race.DRIVERS:
		var r:=rig(0.,who)
		for j in Race.DRIVERS:
			check(r.tune(j)==Race.TUNE[(who+j)%Race.DRIVERS],"CPU and player carry the same driver tuning")
		for j in 60:r.advance(1.)
		first_second.append(snappedf(r.speed[0],.01))
		for j in 660:r.advance(1.)
		top.append(snappedf(r.speed[0],.01))
		for j in 18:r.advance(1.,.58)
		steering.append(snappedf(r.lane[0],.001))
		r=rig(30.,who)
		r.route.turn=.74
		for tick in 60:r.advance(1.,.38,true)
		r.advance(1.)
		store.append(snappedf(r.reserve,.001))
		check(is_finite(r.speed[0]) and r.speed[0]>20.,"every kart drivable")
	check(first_second.find(first_second.max())==1 and first_second.max()-first_second.min()>2.7,"June has fastest launch")
	check(top.find(top.max())==5 and top.max()/top.min()>1.05,"Dash has highest top gear")
	check(steering.find(steering.max())==6 and steering.min()>.0,"Fern has most steering bite")
	check(store.find(store.max())==7 and store.min()>.2,"Riff banks fastest")
	print("Launch  ",first_second,"\nTop  ",top,"\nSteering  ",steering,"\nDrift  ",store)

func pad_grid()->void:
	var c:=Stick.new()
	var r:=Race.new(Track.new())
	r.items.seed_draws(144)
	r.automatic=false
	r.back_row()
	var behind:=r.meters[0]
	r.back_row()
	check(r.rank==12 and behind==r.meters[0] and behind<Array(r.meters.slice(1)).min(),"last grid is unique and stable")
	var gas:=1<<JOY_BUTTON_A
	while r.time<r.countdown-H:
		c.mix(H,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,gas)
		r.advance(c.drive)
		check(r.reserve==1. and r.speed[0]==0.,"one visible starting charge, no rolling start")
	r.advance(1.)
	for s:Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
		r.reserve=3.
		var before:=r.items.boosts[0]
		for tick in 10:
			c.mix(H,Vector2.ZERO,Vector2.RIGHT,s,gas)
			r.advance(c.drive,c.steer,c.drift,c.take(c.FAST),c.take(c.ACTION))
		check(r.boost>1. and r.items.boosts[0]==before+1 and r.reserve==2. and r.speed[0]>2.,"a held trigger costs one charge, gas stays live")
		c.mix(H,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,gas)

func attacks()->void:
	# All targets have ordinary pilot control and are already moving.
	for d:float in [3.35,15.,35.,52.]:
		var r:=rig(32.)
		r.meters[1]=d
		r.lane[1]=.25 if d<4. else 2.35
		r.power=Kit.STONE
		var before:=0.
		var after:=0.
		var max_angle:=0.
		var hit_at:=-1.
		for j in 195:
			var old:=r.speed[1]
			r.advance(1.,0.,false,false,j==0)
			if r.items.tagged[1]==r.time:
				hit_at=j*H
				before=old
				after=r.speed[1]
			max_angle=maxf(max_angle,absf(r.items.spin(1,r.time)))
		print("Stone at ",d,"  hit(s) ",snappedf(hit_at,.01),"  speed ",snappedf(before,.1)," -> ",snappedf(after,.1),"  turn ",snappedf(max_angle,.01))
		check(r.items.tags_by[0]==1 and r.items.result_target==1 and hit_at>=0.,"Stone connects once at "+str(d))
		check(after>0. and after<before*.61 and max_angle>5.9,"impact turns and slows moving rival")
		check(r.items.spin(1,r.time)==.0 and r.speed[1]>after,"recovery releases the driver")
	var a:=rig(35.)
	var b:=rig(35.)
	for scenario in [a,b]:
		scenario.meters[1]=10.
		scenario.lane[1]=.4
	a.power=Kit.GUST
	var shift:=.0
	for tick in 47:
		a.advance(1.,0.,false,false,tick==0)
		b.advance(1.)
		shift=maxf(shift,absf(a.lane[1]-b.lane[1]))
	var gain:=a.meters[0]-b.meters[0]
	var loss:=b.meters[1]-a.meters[1]
	print("Gust  caster gain ",snappedf(gain,.01),"  target loss ",snappedf(loss,.01),"  lateral shift ",snappedf(shift,.01))
	check(a.items.shoves_by[0]==1 and a.items.result_target==1,"gust one hit per target")
	check(shift>1.2 and gain>3. and loss>1.6,"gust changes both lines and closes distance")
	var w:=rig(32.)
	w.meters[1]=-6.
	w.power=Kit.WEED
	for j in 34:w.advance(1.,0.,false,false,j==0)
	check(w.items.tags_by[0]==1 and absf(w.items.spin(1,w.time))>2.,"trap spins pursuing driver")
	var fork:=rig(30.)
	fork.meters[1]=22.
	fork.branch[1]=1
	fork.meters[2]=-3.
	check(fork.items._target(fork,0)==-1,"do not home at racers behind or on another branch")

func catch_up()->void:
	var budgets:=[]
	for gap:float in [10.,80.,168.,252.,370.]:
		var r:=rig(33.)
		for i in range(1,Race.DRIVERS):
			r.meters[i]=gap+i*7.
			r.lane[i]=-1.5 if i%2 else 1.5
		r.power=Kit.AURORA
		r.items.activate(r,0)
		var budget:=r.items.aurora[0]-r.time
		budgets.append(snappedf(budget,.01))
		check(r.meters[0]==0. and r.speed[0]==33.,"activation does not move or place the kart")
		if gap>252.:continue
		var ticks:=0
		while r.items.aurora[0]>r.time and ticks<920:
			var last:=r.meters[0]
			r.advance(1.)
			check(r.meters[0]-last<1.65 and r.meters[0]-last>.0,"passes must cover real road")
			ticks+=1
		print("Aurora  gap ",gap,"  time ",snappedf(ticks*H,.01),"  end position ",r.rank)
		check(r.rank<=8 and r.rank>=3 and r.rescues[0]==0,"automatic run closes on the midfield")
	check(budgets[0]<budgets[1] and budgets[1]<budgets[2] and budgets[2]<budgets[3] and budgets[4]<=Kit.MAX_RUN and Kit.MAX_RUN<=14.5,"different spreads give different recovery times, with a cap")
	for mode in ["brake","off","natural"]:
		var r:=rig(30.)
		r.reserve=1.
		r.power=Kit.AURORA
		r.advance(1.,0.,false,true,true)
		check(r.boost==0. and r.items.aurora[0]>r.time,"protect a simultaneous boost from being spent under Aurora")
		if mode=="brake":r.advance(-1.)
		elif mode=="off":r.items.clear_board(r.time)
		else:
			for j in 78:r.advance(1.)
		check(r.items.aurora[0]<=r.time and r.boost>1. and r.boost<=Kit.BOOST_TIME+.0001,"resume exactly one charge after "+mode)
	# Rank comes from actual progress, even if the HUD still reports
	# twelfth from the preceding frame or several karts hold an item.
	var field:=rig(35.)
	var kit:=field.items
	kit.seed_draws(23)
	field.rank=12
	field.meters[0]=350.
	field.meters[1]=500.
	for j in 64:check(kit._draw(field,0)!=Kit.AURORA,"second cannot draw Aurora")
	for i in range(2,9):
		kit.held[i]=Kit.SUN
		field.meters[i]=500.
	field.rank=1
	var recovered:=false
	for j in 3:
		if kit._draw(field,0)==Kit.AURORA:recovered=true
	check(recovered,"rivals with full inventory count toward the widening gap")
	kit.clear_board(field.time)
	check(kit.held.count(-1)==Race.DRIVERS and kit.catches.is_empty(),"board reset clears every held item")

func road_refill()->void:
	# A leader who never drafts, drifts or draws items can always get
	# back to a usable charge. The clock starts when the last burst ends.
	for full in [false,true]:
		var run:=rig(35.)
		run.items.enabled=full
		# A carried spare blocks new draws and must stay unused.
		if full:run.power=Kit.SUN
		run.reserve=1.
		run.advance(1.,0.,false,true)
		var ready_ticks:=0
		var calls:=0
		for tick in 600:
			if run.reserve>=1.:break
			run.advance(1.)
			if run.boost>.0:check(run.reserve==.0,"no running credit during a burst")
			else:ready_ticks+=1
			calls+=run.events.count("charge1")
		check(run.rank==1 and run.items.pickups[0]==0 and run.items.boosts[0]==1,"clear lead with no external power")
		if full:check(run.power==Kit.SUN and run.items.uses[0]==0,"running refill keeps a spare Sunburst")
		check(run.reserve==1. and ready_ticks==roundi(Kit.ROAD_SECONDS[0]/H) and calls==1,"first charge is spendable on time, once")
		run.advance(1.,.0,false,true)
		check(run.reserve==.0 and run.items.boosts[0]==2 and run.boost>1.,"second trigger press spends the new cell")
		print("Road recharge | pickups ",full," | first cell ",snappedf(ready_ticks*H,.01)," s")
	# Identical pedals and road conditions give identical refill rates.
	var field:=rig(32.)
	field.meters.fill(.0)
	field.items.midfield=.0
	for cell in 3:
		var ticks:=roundi(Kit.ROAD_SECONDS[cell]/H)
		for tick in ticks:
			field.time+=H
			for i in Race.DRIVERS:field.items.earn(field,i,false,.0,1.)
			if tick==ticks-2:check(field.reserve<cell+1.,"partial cell stays partial")
		for i in Race.DRIVERS:check(field.items.bank[i]==cell+1.,"shared road credit for driver %d cell %d"%[i,cell+1])
	for tick in 120:field.items.earn(field,0,false,.0,1.)
	check(field.reserve==3. and field.events==["charge1","charge2","charge3"],"full bank is capped with one cue per cell")
	var gains:=[]
	for mode in ["gas","partial","draft","chase","brake","coast","idle","reverse","hop","shoulder","water","impact","gust","spin","aurora","tow","disabled"]:
		var r:=rig(32.)
		var pedal:=1.
		match mode:
			"partial":pedal=.82
			"draft":r.items.drafting[0]=1
			"chase":r.items.midfield=136.
			"brake":pedal=-1.
			"coast":pedal=.0
			"idle":r.speed[0]=.0
			"reverse":r.speed[0]=-4.
			"hop":r.air_height[0]=.6
			"shoulder":r.loose[0]=.4
			"water":r.water[0]=.5
			"impact":r.hit[0]=.4
			"gust":r.items.blown[0]=r.time+2.
			"spin":r.items.stagger[0]=r.time+2.
			"aurora":r.items.aurora[0]=r.time+2.
			"tow":r._fall(0)
			"disabled":r.set_boosts(false)
		for tick in 60:
			r.time+=H
			r.items.earn(r,0,false,.0,pedal)
		gains.append(r.reserve)
		if gains.size()>4:check(r.reserve==.0,"no free road refill during "+mode)
	check(is_equal_approx(gains[0],1./Kit.ROAD_SECONDS[0]) and gains[1]==.0,"full throttle earns the running charge")
	check(gains[2]>gains[3] and gains[3]>gains[0],"drafting and pursuit each beat solo charging")
	print("One second on gas / partial / draft / pursuit ",gains.slice(0,4))

func pursuit()->void:
	var r:=rig(35.)
	var solo:=rig(35.)
	for i in range(1,12):r.meters[i]=160.+10.*i
	# No preset rank changes, extra throttle or invisible pull.
	for tick in 54:
		r.advance(1.)
		solo.advance(1.)
		check(r.speed[0]==solo.speed[0] and r.meters[0]==solo.meters[0],"no passive speed correction")
	check(r.reserve>solo.reserve+.1 and is_equal_approx(solo.reserve,54.*H/Kit.ROAD_SECONDS[0]) and r.items.chasing[0],"pursuit adds to the solo road charge")
	var saved:=r.reserve
	r.lane[0]=4.
	for tick in 42:r.advance(1.)
	check(r.reserve-saved<.01,"no sustained charge from gravel")
	var field:=rig(30.)
	var kit:=field.items
	for i in range(1,12):
		field.meters[i]=345.+i*10.
		kit.row[i]=1
	field.meters[0]=177.9
	field.advance(1.)
	check(not kit.gates[1].has("kind") and field.power==-1,"even recovery is unknown until collection")
	field.lane[0]=Kit.COLUMNS[1]
	for tick in 125:
		field.advance(1.)
		if field.power>=0:break
	check(field.power>=0 and kit.catches[-1].kind==field.power,"isolated driver receives the revealed item")

func late_presses()->void:
	# Just before green, just before the landing and just before a spin
	# ends. Hold time is deliberately much shorter than the action.
	for delay in [.12,.77]:
		var launch:=Race.new(Track.new())
		launch.automatic=false
		launch.reserve=1.
		launch.time=launch.countdown-delay
		for tick in 48:launch.advance(1.,0.,false,tick==0)
		check(launch.items.boosts[0]==(1 if delay<.2 else 0),"only a close start input is buffered")
	var r:=rig(29.)
	r.reserve=1.
	r.items.stagger[0]=r.time+.125
	r.power=Kit.GUST
	r.advance(1.,0.,false,true,true)
	check(r.boost==0. and r.power==Kit.GUST,"no activation during a hit")
	for tick in 20:r.advance(1.)
	check(r.items.boosts[0]==1 and r.items.effects[Kit.GUST]==1,"a late press is honored exactly once")
	r=rig(29.)
	r.advance(1.,.2,true)
	for tick in 7:r.advance(1.)
	r.power=Kit.STONE
	r.advance(1.,0.,false,false,true)
	check(r.air_height[0]>.03 and r.items.rolls.is_empty(),"cannot launch in midair")
	for tick in 15:r.advance(1.)
	check(r.items.effects[Kit.STONE]==1 and r.power==-1,"item pressed during descent launches on the road")
	r=rig(33.)
	r.reserve=3.
	r.power=Kit.SUN
	r.advance(1.,0.,false,false,true)
	check(r.power==Kit.SUN and r.items.effects[Kit.SUN]==0,"full bank never wastes a Sunburst")
	r.advance(1.,0.,false,true,true)
	check(r.power==-1 and r.reserve==3. and r.boost>.0,"spend and refill can share a tick")
	# During a spin an early item press with a full bank must not turn
	# into an automatic refill when the driver later requests boost.
	for together:bool in [false,true]:
		r=rig(32.)
		r.reserve=3.
		r.power=Kit.SUN
		r.items.stagger[0]=r.time+.125
		r.advance(1.,0.,false,together,true)
		r.advance(1.,0.,false,not together)
		for tick in 14:r.advance(1.)
		check(r.items.boosts[0]==1 and r.boost>.0,"one buffered boost after a spin")
		if together:
			check(r.power==-1 and r.reserve==3. and r.items.uses[0]==1,"simultaneous boost and refill wait for the end of a spin")
		else:
			check(r.power==Kit.SUN and r.reserve==2. and r.items.uses[0]==0,"a full-bank item press never consumes the spare on a later boost")
			r.advance(1.,0.,false,false,true)
			check(r.power==-1 and r.reserve==3. and r.items.uses[0]==1,"a fresh item press uses the spare")
	r=rig(32.)
	r.advance(1.,0.,false,true,true)
	r.power=Kit.STONE
	r.reserve=1.
	for tick in 10:r.advance(1.)
	check(r.power==Kit.STONE and is_equal_approx(r.reserve,1.+10.*H/Kit.ROAD_SECONDS[1]) and r.items.boosts[0]==0,"empty inputs never spend newly earned charges or items")

func _init()->void:
	motor()
	profiles()
	pad_grid()
	attacks()
	catch_up()
	road_refill()
	pursuit()
	late_presses()
	print("Race instruments  ",total," checks   ",failed," failures")
	quit(int(failed>0))
