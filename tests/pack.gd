extends SceneTree
## Headless contact, recovery and close-pass regressions. Isolate the contact
## solver first, then exercise the real shoulder catalog and supply controller.
const Race:=preload("res://race.gd")
const Kit:=preload("res://items.gd")
const Contact:=preload("res://collisions.gd")
const Width:=2.*Contact.HW

class Straight:
	extends RefCounted
	var length:=2000.
	var paths:=[[],[540.],[900.]]
	func chain(station:float)->float:return station
	func axis(d:float,_path:int)->Vector3:return Vector3(0,0,-d)
	func facing(_d:float,_path:int)->Basis:return Basis.IDENTITY

var failed:=PackedStringArray()
var checks:=0

func _check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failed.append(message)

func _race(course:RefCounted=null)->Race:
	var r:=Race.new(course if course else Straight.new())
	r.time=12.
	r.automatic=false
	for i in Race.DRIVERS:
		r.meters[i]=200.+i*15.
		r.lane[i]=.0
		r.speed[i]=20.
	return r

func _coast(r:Race)->void:
	r.time+=Race.H
	for i in Race.DRIVERS:
		r.meters[i]+=Race.H*r.speed[i]
		r.lane[i]=clampf(r.lane[i]+Race.H*r.lateral[i],-r.bound[i],r.bound[i])
	r.dynamics.resolve(r)

func _pass(r:Race,a:int,b:int,gap:float)->void:
	r.meters[a]=40.
	r.meters[b]=44.
	r.speed[a]=31.
	r.speed[b]=15.
	r.lane[b]=gap
	for step in 33:_coast(r)

func _precision()->void:
	for side in [-1,1]:
		var r:=_race()
		r.items.enabled=false
		_pass(r,0,1,side*(Width+.06))
		_check(is_equal_approx(r.reserve,.2) and r.dynamics.pass_side==side,"clean pass on either side without items")
		_check(r.events==["clean_pass"] and r.dynamics.impacts==0,"one cue only for a near pass")
		_pass(r,0,1,side*(Width+.13))
		_check(is_equal_approx(r.reserve,.2),"no immediate farming against the same opponent")
	var cpu:=_race()
	_pass(cpu,4,9,Width+.02)
	_check(is_equal_approx(cpu.items.bank[4],.2) and cpu.events.is_empty(),"CPU can earn the same charge without a player cue")
	for mode in ["air","touch","boost","guided","passed_guided","spin","passed_spin","wide","fork","tow","ghost"]:
		var r:=_race()
		var gap:=Width+.07
		match mode:
			"air":r.air_height[1]=1.
			"touch":gap=Width-.02
			"boost":r.items.boost_until[0]=r.time+1.
			"guided":r.items.aurora[0]=r.time+1.
			"passed_guided":r.items.aurora[1]=r.time+1.
			"spin":r.items.stagger[0]=r.time+1.
			"passed_spin":r.items.stagger[1]=r.time+1.
			"wide":gap=Width+.69
			"fork":r.branch[1]=1
			"tow":r.out_time[1]=.33
			"ghost":r.out_time[1]=-.33
		_pass(r,0,1,gap)
		_check(r.reserve==.0 and not r.events.has("clean_pass"),mode+" invalidates clean pass")
	var r:=_race()
	r.meters[1]=r.meters[0]-4.
	r.meters[3]=r.meters[2]+5.
	r.dynamics.resolve(r)
	_check(r.items.drafting[1]==1 and r.items.drafting[2]==1,"drafting is symmetric and independent of player distance")
	r.speed[0]=.0
	r.air_height[3]=.3
	r.dynamics.resolve(r)
	_check(r.items.drafting[1]==0 and r.items.drafting[2]==0,"parked and airborne karts offer no tow")

func _queues()->void:
	for split in [false,true]:
		var r:=_race()
		var before:=.0
		for i in Race.DRIVERS:
			var row:=i/2 if split else i
			r.meters[i]=row*2.23
			r.speed[i]=44.-row*(6. if split else 3.2)
			r.lane[i]=(-1.15 if i%2 else 1.15) if split else 0.
			before+=r.speed[i]*r.speed[i]
		var worst:=.0
		for tick in 30:
			_coast(r)
			worst=maxf(worst,r.dynamics.worst_overlap())
		var after:=.0
		var ordered:=true
		var step:=2 if split else 1
		for i in Race.DRIVERS:
			after+=r.speed[i]*r.speed[i]+r.lateral[i]*r.lateral[i]
			if i>=step and r.meters[i]-r.meters[i-step]<2.35:ordered=false
		_check(ordered and worst<.12 and r.dynamics.worst_overlap()<.01,"twelve racers decompress in order")
		_check(after<=before and r.speed[-1]>11. and r.speed[0]<42.,"compression transfers speed without manufacturing energy")
		_check(r.dynamics.pack_time>12. and r.dynamics.pack_size==Race.DRIVERS/step,"only the connected pileup counts")
		_check(r.events.count("bump")==1 and r.shock<=1.,"a shock wave produces a single local impact")
	var pinch:=_race()
	# Force six abreast into a straight with room for five. There is no
	# lateral solution. One driver must concede longitudinal space.
	for i in 6:
		pinch.meters[i]=20.+.027*i
		pinch.lane[i]=-4.25+1.7*i
	var bounded:=true
	for tick in 22:
		_coast(pinch)
		for i in 6:
			if absf(pinch.lane[i])>pinch.bound[i] or pinch.speed[i]>20.001:bounded=false
	_check(bounded and pinch.dynamics.worst_overlap()<.012,"boxed pack frees itself without crossing rails or gaining speed")
	var r:=_race()
	for i in 3:
		r.meters[i+1]=20.+2.18*i
		r.speed[i+1]=36.-7.*i
	_coast(r)
	_check(r.dynamics.pack_time<0. and r.dynamics.impacts>=2 and r.events.is_empty(),"distant pileup leaves player feedback alone")

func _recovery()->void:
	var course:=preload("res://route.gd").new()
	for timer in [1.,-.5]:
		var r:=_race(course)
		r.meters[0]=r.meters[1]
		r.out_time[0]=timer
		r.dynamics.resolve(r)
		_check(r.dynamics.worst_overlap()==.0 and r.meters[0]==r.meters[1] and r.dynamics.impacts==0,"ghost has no physical contact")
		_check(not r.draft and r.near_right==.0 and r.near_left==.0,"ghost is silent and cannot draft")
		r.power=Kit.STONE
		r.reserve=2.
		r.items.pending[0]=.8
		r.items.boost_until[0]=r.time+2.
		r.items.firefly[0]=r.time+1.
		r.items.on_fall(0,r.time)
		r.items.spend(r,0)
		r.items.activate(r,0)
		r.items.charge(r,0,.4)
		r.items.earn(r,0,true,1.)
		_check(r.reserve==2. and r.pending==0. and r.power==Kit.STONE,"tow keeps the earned bank and held power, freezes spending")
		_check(r.boost==0. and r.items.firefly[0]<=r.time and r.items.rolls.is_empty(),"no active effects carry through recovery")
		r.power=-1
		var gate:=r.items.gates[0]
		r.meters[0]=gate.d-.1
		r.lane[0]=gate.x
		var prev:=r.meters.duplicate()
		r.meters[0]+=.3
		r.items.collect(r,prev)
		_check(r.items.held[0]==-1 and gate.owner!=0 and r.items.row[0]==1,"ghost cannot steal a badge")
		r.meters[1]=0.
		r.meters[0]=8.5
		r.lane[0]=0.
		r.items.held[1]=Kit.STONE
		r.items.activate(r,1)
		for t in 12:
			r.time+=Race.H
			r.items.tick(r)
		_check(r.items.total_tags==0 and r.items.rolls.size()==1,"stone passes through a ghost")

func _powers()->void:
	var r:=_race(preload("res://route.gd").new())
	r.meters[0]=6.
	for i in [1,2]:
		r.meters[i]=0.
		r.items.held[i]=Kit.GUST
		r.items.activate(r,i)
	r.time+=.29
	r.items.tick(r)
	_check(r.items.total_gusts==1 and absf(r.lateral[0])<6.,"overlapping gusts deliver only one shove")
	r.items.held[0]=Kit.CANOPY
	r.items.activate(r,0)
	r.items._tag(r,0,1.,Kit.STONE)
	_check(r.items.total_tags==0 and r.items.total_blocks==0,"free grace does not burn a Canopy")
	r.time+=1.15
	r.items._tag(r,0,1.,Kit.STONE)
	_check(r.items.total_tags==0 and r.items.total_blocks==1,"after grace, the shield absorbs one hit")
	for open in [false,true]:
		var lake:=_race(preload("res://atlas/route.gd").new("ROMO"))
		lake.meters[0]=147. if open else 4.
		lake.lane[0]=-4.77
		lake.slip[0]=-.59
		lake.power=Kit.STONE
		lake.items.activate(lake,0)
		lake.time+=Race.H
		lake.items.tick(lake)
		_check(lake.items.total_bounces==int(not open) and lake.items.rolls.size()==int(not open),"stones can only rebound from a physical edge")

func _init()->void:
	_precision()
	_queues()
	_recovery()
	_powers()
	for message in failed:printerr("FAIL ",message)
	print("Pack checks passed %d / %d" % [checks-failed.size(),checks])
	quit(int(not failed.is_empty()))
