extends SceneTree
## godot --headless --path . --script res://tests/performance.gd
## Test every actor against race state independently of render timing.
## Then exercise the installed rig in both the driver and opponent seats.
const Act:=preload("res://racer_acting.gd")
const Race:=preload("res://race.gd")
const Car:=preload("res://maple.gd")
const Route:=preload("res://route.gd")
const Kit:=preload("res://items.gd")
const COUNT:=24
const PHASES:=[.0,.09,.19,.33,.47,.61,.76,.93,1.01]

class Stage extends Node3D:
	var field:Array=[]

var route:=Route.new()
var failures:=PackedStringArray()
var checks:=0
var frames:=0

func _init()->void:
	call_deferred("_run")

func _check(ok:bool,why:String)->void:
	checks+=1
	if not ok and why not in failures:failures.append(why)

func _run()->void:
	_check(Act.TITLES.size()==COUNT and Car.NAMES.size()==12,"roster and cue count")
	_start_grid()
	for i in Race.DRIVERS:
		for event in range(Act.CHECK,COUNT):_watch(event,i)
	_interruptions()
	_suppression()
	_live_controls()
	_live_verges()
	_roster()
	_check(frames==COUNT*Race.DRIVERS*2*PHASES.size(),"all preview phases sampled")
	for why in failures:printerr("FAIL  ",why)
	print("Acting checks ",checks,"  poses ",frames,"  distinct failures ",failures.size())
	quit(int(not failures.is_empty()))

func _start_grid()->void:
	var r:=Race.new(route)
	var actors:Array[Act]=[]
	for i in Race.DRIVERS:actors.append(Act.new(i))
	while r.time<r.countdown+.04:
		r.advance()
		for i in Race.DRIVERS:actors[i].watch(r,i)
	for actor in actors:
		_check(actor.stamped[Act.GRID]>0. and actor.stamped[Act.GRID]<r.countdown,
			"grid greeting before the start for seat %d"%actor.id)
		_check(actor.serial==2 and actor.active==Act.LAUNCH,"single launch for seat %d"%actor.id)

func _track(i:int)->Race:
	var r:=Race.new(route)
	r.time=12.
	r.automatic=false
	for j in Race.DRIVERS:
		r.meters[j]=8.+j*11.
		r.speed[j]=22.
		r.lane[j]=0.
		r.intention[j]=0.
	r.meters[i]=185.
	return r

# Use the race's own crossing, supply and recovery routines. Seed each
# edge on a separate tick so cue priority can't hide a broken detector.
func _watch(event:int,i:int)->void:
	var r:=_track(i)
	var actor:=Act.new(i)
	var j:=(i+1)%Race.DRIVERS
	r.lane[j]=-2.
	if event in [Act.PASS,Act.LEAD,Act.CHECK]:r.meters[j]=r.meters[i]+2.4
	if event==Act.PASS:r.meters[(j+1)%Race.DRIVERS]=r.meters[i]+10.
	if event==Act.LOSE:r.meters[j]=r.meters[i]-2.4
	if event==Act.RELEASE:
		r.drift=.9
		r.skid[i]=.9
	if event==Act.PICK:
		r.meters[i]=r.items.gates[0].d-.1
		r.lane[i]=r.items.gates[0].x
	if event==Act.REJOIN:
		r._fall(i)
		r.out_time[i]=Race.H
	actor.watch(r,i)
	r.time+=Race.H
	match event:
		Act.CHECK:r.meters[j]=r.meters[i]+1.
		Act.PASS,Act.LEAD:r.meters[j]=r.meters[i]-.2
		Act.LOSE:r.meters[j]=r.meters[i]+.2
		Act.DRIFT,Act.RELEASE:
			r.wheel[i]=-.7
			r.drift=.9 if event==Act.DRIFT else .0
			r.skid[i]=r.drift
		Act.PICK:
			var prev:=r.meters.duplicate()
			r.meters[i]+=.2
			r.items.collect(r,prev)
		Act.USE:
			r.items.held[i]=Kit.CANOPY
			r.items.activate(r,i)
		Act.BLOCK,Act.TAG:
			if event==Act.BLOCK:r.items.canopy[i]=r.time+2.
			r.items._tag(r,i,1.,Kit.STONE)
		Act.BOOST:
			r.items.bank[i]=1.
			r.items.spend(r,i)
		Act.BRAKE:r.brake[i]=.8
		Act.BUMP:
			r.impact_side[i]=-1.
			r.hit[i]=.4
		Act.AIR:r.air_height[i]=.18
		Act.LAND:r._land(i,.8)
		Act.SPLASH:r.water[i]=.28
		Act.LOOSE:r.loose[i]=.8
		Act.REJOIN:r._rescue(i)
		Act.LAP,Act.WIN,Act.FINISH:
			var laps:=1 if event==Act.LAP else Race.LAPS
			r.flags[i]=laps
			r.next_mark[i]=laps*8
			if event==Act.FINISH:r.finish_at[j]=r.time-2.
			r._cross(i,laps*r.total-.2,laps*r.total+.13)
		Act.DRAFT:r.items.drafting[i]=1
	var label:="seat %d %s"%[i,Act.TITLES[event]]
	actor.watch(r,i)
	_check(actor.active==event and actor.serial==1,"%s detected as %d"%[label,actor.active])
	if event in [Act.PASS,Act.LOSE,Act.CHECK,Act.DRIFT,Act.BUMP]:
		_check(actor.side==-1.,label+" follows the event side")
	actor.watch(r,i)
	_check(actor.serial==1,label+" repeated tick")
	if event in [Act.WIN,Act.FINISH]:
		r.time+=Race.H
		r.hit[i]=.7
		actor.watch(r,i)
		_check(actor.serial==1,label+" protected after the line")

func _interruptions()->void:
	var actor:=Act.new(0)
	_check(not actor.cue(-1,10.) and not actor.cue(COUNT,10.),"invalid cues rejected")
	_check(actor.cue(Act.PASS,10.),"begin overtake")
	actor.pose(10.39)
	_check(not actor.cue(Act.CHECK,10.39),"incidental glance cannot interrupt overtake")
	var carry:=actor.neck
	var hand:=actor.hand(1,Vector3.ZERO,Car.GRIP)
	_check(actor.cue(Act.TAG,10.39),"item hit interrupts a wave")
	actor.pose(10.39)
	_check(carry.is_equal_approx(actor.neck) and hand.is_equal_approx(actor.hand(1,Vector3.ZERO,Car.GRIP)),
		"interruption preserves the old pose on the transition frame")
	actor.pose(10.63)
	_check(actor.face.w<-.5 and not actor.neck.is_equal_approx(carry),"transition reaches the new gesture")
	_check(not actor.cue(Act.TAG,11.53),"cooldown outlasts the gesture")
	_check(actor.cue(Act.TAG,12.4),"cooldown ends")
	_check(actor.cue(Act.WIN,12.5),"finish outranks hit")
	_check(not actor.cue(Act.PICK,12.6),"finish protected")
	actor.reset()
	_check(actor.serial==0 and actor.active==-1 and actor.cue(Act.PASS,10.),"reset clears cooldown")

func _suppression()->void:
	var r:=_track(0)
	var actor:=Act.new(0)
	r.meters[1]=r.meters[0]-.5
	r.lane[1]=-2.
	r.branch[1]=1
	actor.watch(r,0)
	r.time+=Race.H
	actor.watch(r,0)
	_check(actor.serial==0,"no greeting across separate roads")
	r.branch[1]=0
	r.out_time[1]=.3
	r.time+=Race.H
	actor.watch(r,0)
	_check(actor.serial==0,"no greeting to a towed neighbour")
	r.out_time[1]=.0
	# Holding one overlap beyond its cooldown must not re-arm it.
	for step in ceili(Act.COOLDOWN[Act.CHECK]/Race.H)+12:
		r.time+=Race.H
		actor.watch(r,0)
	_check(actor.serial==1 and actor.active==Act.CHECK,"one look per encounter")
	r.lane[1]=0.
	r.time+=Race.H
	actor.watch(r,0)
	r.lane[1]=2.
	r.time+=Race.H
	actor.watch(r,0)
	_check(actor.serial==2 and actor.side==1.,"the next encounter tracks its own side")

func _live_controls()->void:
	# Trigger launch-independent actions with production player inputs.
	var r:=_track(0)
	var actor:=Act.new(0)
	actor.watch(r,0)
	for step in 40:
		r.advance(1.,0.,step==0)
		actor.watch(r,0)
	_check(actor.stamped[Act.AIR]>0. and actor.stamped[Act.LAND]>actor.stamped[Act.AIR],
		"player hop produces airtime followed by landing")
	r.time=3.
	actor.watch(r,0)
	_check(actor.serial==0 and actor.active==-1,"rewinding the sim clears stale events")
	for boost in [false,true]:
		r=_track(0)
		actor.reset()
		r.items.held[0]=Kit.CANOPY
		r.items.bank[0]=1.
		actor.watch(r,0)
		r.advance(1.,0.,false,boost,not boost)
		actor.watch(r,0)
		_check(actor.active==(Act.BOOST if boost else Act.USE),"input selects the appropriate item action")

# The clean racing line usually avoids both cases. Start the vehicle at
# the outside tire line, then drive over the ford or the lip of Bear Lake.
func _live_verges()->void:
	var park:=preload("res://atlas/route.gd").new("ROMO")
	var found:=[]
	for site in Race.Verges.SITES["ROMO"]:
		var kind:int=site[3]
		if kind in found or kind not in [Race.Verges.FORD,Race.Verges.WATER]:continue
		found.append(kind)
		var side:float=site[2]
		var r:=Race.new(park)
		r.time=16.
		r.automatic=false
		r.meters[0]=site[0]+7.
		r.speed[0]=17.
		r.lateral[0]=side*4.8
		r.lane[0]=side*4.66
		r.turn_in[0]=side*5.
		var actor:=Act.new(0)
		actor.watch(r,0)
		for step in 110:
			r.advance(1.,side if step<18 else .0)
			actor.watch(r,0)
		if kind==Race.Verges.FORD:
			_check(actor.stamped[Act.SPLASH]>0. and r.rescues[0]==0,"wheels enter the ford")
		else:
			_check(r.rescues[0]==1 and actor.stamped[Act.REJOIN]>0.,"live tow and return")
	_check(found.size()==2,"both water scenarios exercised")

func _roster()->void:
	var stage:=Stage.new()
	root.add_child(stage)
	var world:=Node3D.new()
	stage.add_child(world)
	for detailed in [true,false]:
		if not detailed:stage.field.append(1)
		for seat in Car.NAMES.size():
			var car:=Car.new()
			world.add_child(car)
			car.build(true,seat)
			_check(car._hero==detailed and car.acting.id==seat,"driver and detail tier")
			var label:="%s %s  "%[Car.NAMES[seat],"player" if detailed else "rival"]
			var nodes:=car.find_children("*","Node3D",true,false)
			var signatures:Dictionary={}
			for event in COUNT:
				_preview(car,event,nodes,label+Act.TITLES[event],signatures)
			_check(signatures.size()==COUNT,label+"distinct pose paths")
			car.free()
		print("12 drivers × %d gestures  "%COUNT, "player" if detailed else "rival")
	stage.free()

func _preview(car:Car,event:int,nodes:Array,label:String,signatures:Dictionary)->void:
	var actor:=car.acting
	var t:=20.
	_check(actor.cue(event,t,1. if car._hero else -1.,true),label+" preview")
	var path:=[]
	var hands:=.0
	var bill:=.0
	for phase:float in PHASES:
		var clock:float=t+phase*actor.length
		car.pose(clock,0.,0.)
		frames+=1
		_validate(car,nodes,label)
		if car._artist.beak:bill=maxf(bill,_bill_gap(car._artist.lips))
		hands=maxf(hands,maxf(actor.weight.x,actor.weight.y))
		if phase==.33 or phase==.61:
			path.append_array([actor.neck,actor.spine,actor.face,actor.weight])
		if phase==.33:
			var snapshot:=_snapshot(car,nodes)
			car.pose(clock,0.,0.)
			car.pose(clock,0.,0.)
			_identical(car,nodes,snapshot,label+" same tick")
	signatures[path]=true
	if car._artist.beak and event==Act.WIN:_check(bill>.14,label+" opens the bill")
	if event in Act.BIG:
		_check(hands>.85,label+" reaches for a gesture")
	_check(actor.neck==Vector3.ZERO and actor.spine==Vector3.ZERO and actor.shift==Vector3.ZERO and
			actor.face==Vector4.ZERO and actor.extras==Vector4.ZERO and actor.accent==.0 and
			actor.weight==Vector2.ZERO,label+" returns to rest")
	# Base driving still breathes and blinks. Compare at exactly the same
	# simulation time to isolate any residue left by the finished gesture.
	var released:=_snapshot(car,nodes)
	var end:=t+actor.length*1.01
	actor.reset()
	car.pose(end,0.,0.)
	_identical(car,nodes,released,label+" neutral")

func _snapshot(car:Car,nodes:Array)->Array:
	var result:=[]
	for node:Node3D in nodes:result.append(node.transform)
	for node:Node3D in nodes:
		if node is MeshInstance3D:
			for shape in node.get_blend_shape_count():result.append(node.get_blend_shape_value(shape))
	return result

func _identical(car:Car,nodes:Array,snapshot:Array,label:String)->void:
	var current:=_snapshot(car,nodes)
	for j in current.size():
		if j>=nodes.size():
			if is_equal_approx(current[j],snapshot[j]):continue
			_check(false,label+" changed blend weights")
			return
		if current[j].is_equal_approx(snapshot[j]):continue
		_check(false,label+" changed "+str(car.get_path_to(nodes[j])))
		return
	_check(true,label)

func _bill_gap(mouth:MeshInstance3D)->float:
	# Arc sampled at -1, -1/2, neutral, 1/2, 1.
	var gap:=.0
	for j in 4:
		var angle:float=[-1.,-.5,.5,1.][j]
		gap+=mouth.get_blend_shape_value(j)*angle
	return gap

func _validate(car:Car,nodes:Array,label:String)->void:
	var valid:=true
	for node:Node3D in nodes:
		var p:=node.global_transform
		if not p.is_finite() or p.basis.determinant()<=.0:
			valid=false
			break
	_check(valid,label+" finite, non-inverted transforms")
	var actor:=car.acting
	var face:=actor.face.abs()
	var extra:=actor.extras.abs()
	_check(face[face.max_axis_index()]<=1.0001 and extra[extra.max_axis_index()]<=1.0001 and actor.extras.x>=.0 and
		actor.neck.length()<2.1 and actor.spine.length()<.85 and actor.shift.length()<.26,label+" pose limits")
	for lid in car._artist.eyelids:
		var squint:=lid.get_blend_shape_value(0)
		var blink:=lid.get_blend_shape_value(1)
		_check(squint>=0. and blink>=0. and squint+blink<=1.0001 and
			squint*.5+blink+.0001>=actor.extras.x,label+" lid weights")
	var mouth:=car._artist.lips
	if mouth:
		var total:=.0
		for j in mouth.get_blend_shape_count():
			var part:=mouth.get_blend_shape_value(j)
			if part<0.:total=INF
			total+=part
		var expected:=1.-(1.-absf(actor.face.z))*(1.-absf(actor.face.w))
		if car._artist.beak:
			var gap:=clampf(actor.face.z+.149*actor.face.w,-1.,1.)
			_check(absf(_bill_gap(mouth)-gap)<.0001,label+" follows bill hinge")
			expected=minf(1.,2.*absf(gap))
		_check(absf(expected-total)<.0001,label+" jaw, smile and neutral weights")
	else:_check(false,label+" missing mouth")
	for k in 2:_arm(car,k,label)

func _arm(car:Car,k:int,label:String)->void:
	var actor:=car.acting
	var side:=1. if k else -1.
	var root_point:=car._travel.shoulder(side)
	var tip:=Car.GRIP+Vector3.RIGHT*Car.RIM_RADIUS*side
	var elbow:Vector3=car._travel._hinges[k]
	var shoulder:=car._driver.transform*root_point
	var grip:=car._tiller.transform*tip
	var wrist:=car._reach(k,shoulder,grip)
	var upper:=car._arms[k].transform
	var lower:=upper*car._travel._forearms[k].transform
	_check((upper*root_point).distance_to(shoulder)<.0001 and
			(upper*elbow).distance_to(lower*elbow)<.0001 and
			(lower*tip).distance_to(wrist)<.0001,label+" closed arm chain")
	var w:=actor.weight[k]
	_check(w>=0. and w<=1.0001 and actor.spread[k]>=0. and actor.spread[k]<=1.0001 and
			absf(actor.elbows[k])<=1.0001 and actor.targets[k].length()<=.563,label+" wrist limits")
	if not car._travel._knuckles.is_empty():
		var palm:float=car._travel._knuckles[k].get_blend_shape_value(0)
		var joint:Transform3D=lower*car._travel._knuckles[k].transform
		_check(joint.origin.distance_to(wrist)<.0001,label+" hand centred on wrist")
		_check(absf(palm-actor.spread[k]*w)<.0001,label+" fingers follow the grip")
	if w==.0:_check(wrist.is_equal_approx(grip),label+" wheel contact")
	if w>.9999:
		var desired:=actor.hand(k,shoulder,grip,car._driver.basis)
		_check(desired.distance_to(shoulder+car._driver.basis*actor.targets[k])<.001,label+" target follows shoulder")
		_check(wrist.distance_to(shoulder)<.802 and (wrist-shoulder).dot(car._driver.basis.x)*side>.015,
				label+" gesture clears the face within reach")
