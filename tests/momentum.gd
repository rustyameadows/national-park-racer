extends SceneTree
## Fixed-tick instrument runs. Flat tests use the straight-line pace and
## speedometer scale of Joshua Tree without a grade or other traffic.
const Race:=preload("res://race.gd")
const Transmission:=preload("res://drivetrain.gd")
const Track:=preload("res://tests/handling.gd").Track
const Desert:=preload("res://route.gd")
const Contact:=preload("res://collisions.gd")
const H:=Race.H
const KPH:=3.6/Desert.scale_m
var passed:=0
var failed:=PackedStringArray()

class Road extends Track:
	var ceiling:=40.5
	func limit(_d:float)->float:return ceiling

func check(condition:bool,title:String)->void:
	if condition:passed+=1
	else:failed.append(title)

func test_car(speed:=.0,driver:=0)->Race:
	var r:=Race.new(Road.new())
	r.automatic=false
	r.pilots.driver=driver
	r.time=6.
	r.speed[0]=speed
	r.lane.fill(.0)
	r.intention.fill(.0)
	for i in Race.DRIVERS:r.meters[i]=150.-i*12.
	return r

func step(r:Race,pedal:=1.,steer:=.0)->void:
	r.time+=H
	r._drive(0,pedal,steer,false)

func motor()->void:
	for who in Race.DRIVERS:
		var r:=test_car(.0,who)
		var changes:=[]
		var shifts:=[]
		var ramp:=[]
		var near:=-1.
		var speed:=.0
		var clean:=true
		var ceiling:=Transmission.TOP*r.tune(0).x
		for tick in 720:
			step(r)
			if tick%60==59:ramp.append(snappedf(r.speed[0]*KPH,.1))
			if changes.is_empty() or r.gears[0].gear!=changes.back():
				changes.append(r.gears[0].gear)
				shifts.append(snappedf((tick+1)*H,.01))
			if near<.0 and r.speed[0]>=.98*ceiling:near=(tick+1)*H
			clean=clean and r.speed[0]>=speed and r.speed[0]-speed<.52
			speed=r.speed[0]
		check(clean and changes==[0,1,2,3,4],"all five gears in order with no step in speed, seat %d"%who)
		check(near>6.50 and near<9.6 and shifts[4]>4.95 and shifts[4]<6.75 and absf(speed-ceiling)<.025,"settles in top gear, seat %d"%who)
		check(ramp[6]-ramp[4]>9. and ramp[4]-ramp[2]>16. and ramp[2]-ramp[1]>12.,"still pulling through fourth and fifth, seat %d"%who)
		print("Seat %2d | shifts %s | km/h each second %s | 98%% at %.2fs"%[who,str(shifts),str(ramp),near])
		var meter:=r.gears[0]
		check(meter.revs(speed,ceiling)>.995 and meter.revs(ceiling-1.,ceiling)<.9 and meter.revs(ceiling+2.,ceiling)==1.,"fifth gear display reaches full at this kart's own speed, seat %d"%who)
		if who!=0:continue
		check(near>=7.5 and near<=8.25 and shifts[4]>=5.5 and shifts[4]<6.1 and absf(speed*KPH-105.)<.5,"Maple dry launch and terminal speed")
		for tick in 60:step(r,.0)
		var coast:=r.speed[0]*KPH
		check(r.gears[0].gear==3,"one-second lift sheds fifth")
		for tick in 60:step(r)
		var recovery:=r.speed[0]*KPH
		for tick in 275:step(r)
		check(coast>70. and coast<76. and recovery>78. and recovery<86. and r.speed[0]*KPH>104.,"lift and reapply builds from retained speed")
		r.reserve=1.
		r.items.spend(r,0)
		var peak:=.0
		var distance:=r.meters[0]
		for tick in 90:
			step(r)
			peak=maxf(peak,r.speed[0])
		var gain:=r.meters[0]-distance-1.5*speed
		check(peak/speed>1.20 and peak/speed<1.23 and gain>11. and gain<15.,"one charge overtakes without replacing normal power")
		for tick in 180:step(r)
		check(absf(r.speed[0]-speed)<.05 and r.items.boosts[0]==1,"no permanent boost speed")
		print("Maple | coast 1s %.1f | back on gas 1s %.1f | boost peak %.1f km/h | gain %.1f units"%[coast,recovery,peak*KPH,gain])

func shift_points()->void:
	var gearbox:=Transmission.new()
	gearbox.engage(40.,H,false)
	for i in 20:gearbox.engage(42.,H,true)
	check(gearbox.gear==3,"no shift while airborne")
	gearbox.engage(42.,H,false)
	check(gearbox.gear==4 and gearbox.upshift and gearbox.shift>.0,"land into fifth")
	for i in 30:gearbox.engage(40. if i%2 else 41.2,H,false)
	check(gearbox.gear==4 and gearbox.shift==.0,"no shift chatter")
	gearbox.engage(2.,H,false)
	check(gearbox.gear==0 and not gearbox.upshift,"hard stops skip intermediate gears")
	gearbox.clear()
	gearbox.engage(32.,H,false)
	check(gearbox.gear==2 and gearbox.shift==.0,"restore from the actual rolling speed")

func corners()->void:
	var exits:=[]
	for x:float in [1.5,.0,-2.7]:
		var r:=test_car(44.)
		r.engine[0]=1.
		r.lane[0]=x
		r.route.ceiling=26.
		r.route.turn=.70
		for j in 48:step(r,1.,.368)
		exits.append(r.speed[0]*KPH)
		check(r.speed[0]<44. and r.speed[0]>26.,"roll through a turn without a hard clamp")
	print("Same corner, inside / center / wide in km/h ",exits)
	check(exits[0]-exits[2]>6. and exits[0]>exits[1] and exits[1]>exits[2],"entry line changes exit speed")
	var slow:=test_car(20.)
	slow.route.turn=.7
	slow.route.ceiling=26.
	slow.lane[0]=1.45
	for j in 75:step(slow,1.,.44)
	check(slow.speed[0]<29.,"a clean line can only carry existing speed")

func passing()->void:
	# Same pair, same gas. Pull out immediately on the first run, then
	# try again with time to build suction first. The second kart drives
	# straight. Both engines and the real collision solver stay live.
	for hold in [0,65]:
		var r:=test_car(46.45)
		r.set_boosts(false)
		r.meters[1]=r.meters[0]+7.
		r.speed[1]=r.speed[0]
		r.engine.fill(1.)
		var gain:=-INF
		var speed:=.0
		for j in 270:
			var x:=.0 if j<hold else 2.42
			step(r,1.,clampf((x-r.lane[0])*.62-r.lateral[0]*.05,-1.,1.))
			r._drive(1,1.,.0,false)
			r.dynamics.resolve(r)
			gain=maxf(gain,r.meters[0]-r.meters[1])
			speed=maxf(speed,r.speed[0])
		print("Draft ticks ",hold," | furthest ahead ",snappedf(gain,.01)," | peak ",snappedf(speed*KPH,.1)," km/h | hits ",r.dynamics.impacts)
		check(r.dynamics.impacts==0 and r.reserve==.0 and r.boost==.0,"clean driving-only pass setup")
		check(gain>2.38 if hold else gain<.0,"an actual tow creates a passing opportunity")
		check(r.gears[0].draft==.0 and r.speed[0]-Transmission.TOP<.2,"draft fades out of line")

func impacts()->void:
	var exits:=[]
	for lateral:float in [1.8,5.5,10.]:
		var r:=test_car(Transmission.TOP)
		r.engine.fill(1.)
		r.meters[1]=r.meters[0]
		# Always start the strike with the same .048 overlap, even if
		# the contact envelope changes to match a wheel upgrade.
		r.lane[0]=-(Contact.HW-.024)
		r.lane[1]=Contact.HW-.024
		r.speed[1]=r.speed[0]
		r.lateral[1]=-lateral
		r.gears[0].engage(r.speed[0],H,false)
		r.dynamics.resolve(r)
		check(r.dynamics.impacts==1,"door contact reaches the chassis")
		for tick in 26:step(r)
		exits.append(snappedf(r.speed[0]*KPH,.1))
		if lateral>9.:
			check(r.gears[0].gear==3 and r.gears[0].scrub_time<=.0,"hard side strike costs fifth without a lingering lock")
			for tick in 260:step(r)
			check(r.gears[0].gear==4 and r.speed[0]>46.9,"gas regains fifth after collision")
	print("Shoulder brush / bump / hard impact after 26 ticks ",exits)
	check(exits[0]>104. and exits[1]<exits[0]-1. and exits[2]<exits[1]-8.,"a graze preserves speed, a heavier hit costs more")
	var brake:=test_car(Transmission.TOP)
	for tick in 36:step(brake,-1.)
	check(brake.speed[0]<25. and brake.gears[0].gear==2,"brake sheds gears faster than lift")

func drift_car(rewards:=true)->Race:
	var r:=test_car(39.)
	r.engine[0]=1.
	r.items.enabled=false
	r.set_boosts(rewards)
	if rewards:r.reserve=3.
	r.route.turn=.78
	return r

func drift_exit()->void:
	var prior:=.0
	for level in range(1,4):
		var r:=drift_car()
		var control:=drift_car(false)
		var ticks:=0
		var cues:=0
		while ticks<130 and r.items.drift_level[0]<level:
			var steer:=.26 if ticks<17 else -.095
			for road in [r,control]:road.advance(1.,steer,true)
			for cue in r.events:
				if cue.begins_with("drift"):cues+=1
			ticks+=1
		check(cues==level and r.items.drift_level[0]==level and r.reserve==3.,"each tire stage sounds once with a full bank")
		check(r.speed[0]==control.speed[0] and r.items.kick_until[0]<r.time,"no free speed while still charging")
		var distance:=r.meters[0]
		var gain:=.0
		var release:=0
		var length:=0
		r.route.turn=.0
		control.route.turn=.0
		for tick in 96:
			for road in [r,control]:road.advance(1.)
			if r.events.has("drift_exit"):release+=1
			if r.items.kick_until[0]>r.time:length+=1
			gain=r.meters[0]-control.meters[0]
		print("Drift ",level," | hold ",snappedf(ticks*H,.01),"s | kick ",length," ticks | gain ",snappedf(gain,.01)," on ",snappedf(r.meters[0]-distance,.1))
		check(release==1 and r.items.kick_level[0]==level and absf(length*H-r.items.KICK_TIME[level-1])<.018,"release is immediate and fires once")
		check(r.reserve==3. and r.items.boosts[0]==0 and r.items.drift_work[0]==.0,"a drift never spends a charge")
		check(control.items.drift_level[0]==0 and control.items.kicked[0]<.0,"driving only has no free surge")
		check(gain>prior+.65,"higher charge delivers greater distance at level %d"%level)
		prior=gain
	for mode in ["tap","straight","wrong side","stale","brake","collision","fall","disabled"]:
		var r:=drift_car()
		if mode=="straight":r.route.turn=.0
		if mode=="wrong side":r.route.turn=-.7
		for tick in (12 if mode=="tap" else 53):r.advance(1.,.22 if tick<17 else -.09,true)
		if mode=="stale":
			r.route.turn=.0
			for tick in 26:r.advance(1.,-.22,true)
		if mode=="fall":r._fall(0)
		if mode=="collision":r.hit[0]=.53
		if mode=="disabled":r.set_boosts(false)
		r.advance(-1. if mode=="brake" else 1.)
		check(r.items.kicked[0]<.0 and r.items.drift_level[0]==0 and r.items.drift_work[0]==0.,"no automatic kick after "+mode)

func difficulty()->void:
	var totals:=[]
	for level in 3:
		var r:=test_car(30.)
		r.difficulty=level
		r.set_boosts(false)
		var lo:=PackedFloat64Array()
		var hi:=PackedFloat64Array()
		lo.resize(12)
		lo.fill(1.)
		hi.resize(12)
		var total:=.0
		for j in 80:
			for i in 12:
				r.meters[i]=475.+j*5.-i*33.
				r.speed[i]=30.
			r.time+=.4
			r.pilots.think(r)
			for i in range(1,12):
				var gas:=r.pilots.throttle[i]
				lo[i]=minf(lo[i],gas)
				hi[i]=maxf(hi[i],gas)
				total+=gas
		for i in range(1,12):
			check(hi[i]-lo[i]>.004 and hi[i]<=1.,"driver varies pace on "+r.pilots.LEVELS[level])
			if level==1:check(hi[i]<.990 and lo[i]<(.92 if i in [3,5] else .84),"every Rally seat has room on the gas")
			if level==2:check(lo[i]>=.956 and lo[i]<.994 and hi[i]>.975,"Expert is aggressive with variation")
		totals.append(snappedf(total/880.,.001))
	print("Clear road mean throttle, Friendly / Rally / Expert ",totals)
	check(totals[0]<totals[1]-.06 and totals[1]<totals[2]-.09,"distinct difficulty on clear road")

func formats()->void:
	var r:=Race.new(Desert.new())
	r.automatic=false
	r.set_boosts(false)
	var launches:={}
	for j in 1000:
		var steering:=clampf(-r.lane[0]*.32,-1.,1.)
		r.advance(1.,steering,j%85<16,true,true)
		for i in range(1,Race.DRIVERS):
			if not launches.has(i) and r.speed[i]>.20:launches[i]=j
	for i in Race.DRIVERS:
		check(r.items.bank[i]==.0 and r.items.pending[i]==.0 and r.items.boosts[i]==0 and r.items.pickups[i]==0 and r.items.uses[i]==0,"no powers in driving only, seat %d"%i)
		check(r.gears[i].gear>0,"ordinary motion in driving only, seat %d"%i)
	check(launches.size()==11 and launches.values().max()-launches.values().min()>=6,"rivals stagger their launches")
	check(r.items.trails.is_empty() and r.items.rolls.is_empty() and r.items.pops.is_empty(),"no stray effects")
	for mode in ["ready","slow","lull","boosts"]:
		r=Race.new(Desert.new())
		r.automatic=false
		r.items.enabled=false
		r.set_boosts(mode=="boosts")
		r.time=20.7 if mode!="lull" else 23.48
		r.meters[0]=r.branches[1]-1.
		r.lane[0]=-2.
		r.speed[0]=r.jump_pace()+(-4. if mode=="slow" else 2.)
		for j in 6:r.advance(1.)
		check(r.jump_count==int(mode=="ready"),"wind jump checks for "+mode)

func _init()->void:
	motor()
	shift_points()
	corners()
	passing()
	impacts()
	drift_exit()
	difficulty()
	formats()
	for issue in failed:printerr("FAIL ",issue)
	print("Momentum checks ",passed," / ",passed+failed.size())
	quit(int(not failed.is_empty()))
