extends SceneTree
## Godot 4.5 --headless --script res://tests/explore_air.gd
## Known metre-high obstacles isolate the integrator. The second half uses
## the actual loaded parks, miniature, camera, shore masks and controls.
const Ground=preload("res://explore/ground.gd")
const Rover=preload("res://explore/rover.gd")
const Rig=preload("res://explore/lookout.gd")
const Visit=preload("res://explore/visit.gd")
const H:=1./120.
const GAS:=Vector2.DOWN
var passed:=0
var failed:=0
var code:=""
var v:Visit

class Bank extends Ground:
	var drop:=.0
	var incline:=.0
	var rise:=.0
	var crest:=.0

	func _init(t:RefCounted)->void:
		super(t)
		# Separate field, private to the test. Never modify park data.
		paths.clear()
		field.routes.fill(0)
		field.shoreline.fill(0)

	func clear()->void:
		solids.clear()
		caps.clear()
		chips.clear()
		num_solids=0
		drop=.0
		incline=.0
		rise=.0
		crest=.0

	func bare(p:Vector2)->float:
		return (-drop if p.y<.0 else .0)-p.y*incline-minf(.0,p.y)*rise-absf(p.y)*crest

	func height(p:Vector2)->float:return bare(p)

func _init()->void:call_deferred("run")

func check(ok:bool,reason:String)->void:
	if ok:passed+=1
	else:
		if failed<23:print("FAIL ",code," ",reason)
		failed+=1

func start(g:Ground,p:Vector2,pace:=.0,h:=.0)->Rover:
	var r:=Rover.new(g)
	r.place(p,h,true)
	r.velocity=Rover.forward(h)*pace
	r.speed=pace
	return r

func arc(g:Bank,boost:bool,rate:int,turn:=.0)->Vector3:
	var r:=start(g,Vector2.ZERO,10.)
	var peak:=.0
	var side:=.0
	var land:=Vector2.ZERO
	var jumped:=0
	for j in rate*2:
		var active:=r.air.active
		r.advance(1./rate,Vector2(turn,1.),boost,true,.0)
		if not active and r.air.active:jumped+=1
		if active and not r.air.active:
			land=r.pos
			side=r.skid
		check(absf(r.air.lift-r.floor_y)<.0002,"vertical position is the tire plane")
		peak=maxf(peak,r.floor_y)
	var elapsed:=r.air.last_landing-r.air.last_push
	check(jumped==1 and not r.air.active and absf(r.floor_y)<.001,"one launch per hold at %d Hz"%rate)
	check(elapsed>.60 and elapsed<.81,"flat flight %.3f"%elapsed)
	check(peak>(1.05 if boost else .821) and peak<(1.11 if boost else .87),"apex %.3f"%peak)
	if turn!=.0:
		check(side>.4 and land.x>.3 and land.x<2.5,"partial air steering and sideways tire catch")
		check(r.skid>.1 and r.speed>4.,"hold continues into a drift")
	return Vector3(peak,elapsed,land.length())

func jump_controls(g:Bank)->void:
	g.clear()
	var c:=preload("res://kart_controls.gd").new()
	var normal:=.0
	var best:=.0
	var actors:=[]
	for rate:int in [30,60,120,240]:
		var dt:=1./rate
		for key:int in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			var lower:=.0
			for hold:float in [.1,.5,1.]:
				var r:=start(g,Vector2.ZERO)
				var peak:=.0
				var stuck:=false
				for j in roundi(hold*rate):
					c.mix(dt,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,1<<key)
					r.jump_input(dt,c.take(c.JUMP),c.jump_held)
					r.advance(dt,Vector2.ZERO,false,false,.0)
					stuck=stuck or r.air.active
				check(not stuck and r.charging,"wait for the release")
				c.mix(dt,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0)
				r.jump_input(dt,c.take(c.JUMP),c.jump_held)
				var trial:=key==JOY_BUTTON_LEFT_SHOULDER and hold==1. and rate==60
				if trial:
					for i in 12:actors.append(preload("res://explore/rider.gd").new(i,r))
				for j in rate*2:
					r.advance(dt,Vector2.ZERO,false,false,.0)
					peak=maxf(peak,r.floor_y)
					if j==int(.2*rate):
						var prior:=r.air.vy
						r.jump_input(dt,true,true)
						check(r.air.gesture>=.0 and r.air.vy==prior,"an airborne pose cannot add thrust")
					if trial:
						for act in actors:
							act.pose(r.time)
							check(act.spine.is_finite() and act.targets[0].length()<.563 and act.targets[1].length()<.563,"safe pose")
				check(r.air.launch_no==1 and not r.air.active and not r.charging,"one jump without repeats")
				check(r.pos==Vector2.ZERO and peak>lower,"rising height, no creep at rest")
				if hold==.1:
					normal=peak
					check(absf(peak-.846)<.012,"original tap")
				if hold==1.:
					best=peak
					check(absf(peak-3.59)<.018,"charged apex")
				lower=peak
	print("SPRING • tap %.3f m • full %.3f m"%[normal,best])
	var r:=start(g,Vector2.ZERO)
	for j in 60:r.jump_input(H,j==0,true)
	r.cancel_jump()
	r.jump_input(H,false,false)
	r.advance(H,GAS,false,false,.0)
	check(not r.air.active and not r.launch_pending(),"cancel the hold before closing a menu")
	r.jump_input(H*.35,true,false)
	r.advance(H*.35,GAS,false,false,.0)
	r.advance(H*.65,GAS,false,false,.0)
	check(r.air.active and r.air.launch_no==1,"a tap entirely between two 120 Hz steps")
	for height:float in [2.65,5.6]:
		g.clear()
		g.block(Vector2.ZERO,3.1,height,true)
		r=start(g,Vector2(.0,4.5),6.)
		var perched:=false
		for j in 180:
			r.jump_input(H,j==70,j>=70)
			r.advance(H,GAS,false,false,.0)
		check(not r.air.active and r.speed<.12,"stopped by the boulder")
		r.jump_input(H,false,false)
		for j in 252:
			r.advance(H,GAS,false,false,.0)
			if not r.air.active and r.floor_y>1.7:perched=true
		print("LEDGE • ",height," m • perched ",perched," • z ",r.pos.y)
		check(perched==(height<3.),"climb a reasonable boulder, never a wall")
	g.clear()

func takeoffs(g:Bank)->void:
	var normal:=arc(g,false,120)
	var boost:=arc(g,true,120)
	print("FLIGHT • height / time / travel • normal ",normal," • boosted ",boost)
	check(boost.z>normal.z+1.4,"boost buys actual distance")
	for rate:int in [24,30,60,72,90,144,240]:
		var measured:=arc(g,false,rate)
		check(absf(measured.x-normal.x)<.009 and absf(measured.y-normal.y)<.001 and absf(measured.z-normal.z)<.41,"same trajectory at %d fps"%rate)
	arc(g,false,120,1.)
	var r:=start(g,Vector2.ZERO,7.)
	# A tap shorter than one physics tick still gets through exactly once.
	r.advance(H*.4,GAS,false,true,.0)
	r.advance(H*.6,GAS,false,false,.0)
	check(r.air.active,"short tap launches")
	for j in 69:r.advance(H,GAS,false,j%3==0,.0)
	check(r.air.last_push<.01 and r.air.vy<.0,"no double jump")
	r.halt()
	for j in 95:r.advance(H,Vector2.ZERO,false,false,.0)
	check(not r.air.active and r.floor_y==.0,"focus change cannot suspend kart")
	r.place(Vector2.ZERO,.0,true)
	for j in 125:r.advance(H,Vector2.ZERO,false,true,.0)
	check(not r.air.active and r.pos==Vector2.ZERO,"held shoulder in park")
	r.place(Vector2.ZERO,.0,false)
	for j in 95:r.advance(H,GAS,true,true,.0)
	check(not r.air.active and r.pos==Vector2.ZERO,"walking has no kart impulses")

func stones(g:Bank)->void:
	g.clear()
	g.block(Vector2.ZERO,.25,.12,true,true)
	check(g.contact(Vector2.ZERO,.4,.04)==Vector2.ZERO,"tiny chips do not block a walking route")
	var r:=start(g,Vector2(.0,1.),4.)
	var bump:=.0
	var y:=.0
	for j in 44:
		r.advance(H,GAS,false,false,.0)
		bump=maxf(bump,r.jolt)
		y=maxf(y,r.floor_y)
	check(bump>.05 and y>.10 and not r.air.active and r.pos.y<-.65,"a chip rolls under the wheel with feedback")
	g.clear()
	g.block(Vector2.ZERO,.3,.46,true)
	r=start(g,Vector2(.0,2.),8.)
	for j in 47:r.advance(H,GAS,false,false,.0)
	check(r.pos.y>=.67 and r.speed<.1 and r.hop_over,"medium stone physically stops a tire")
	var before:=r.pos
	var across:=.0
	for j in 134:
		r.advance(H,GAS,false,j==0,.0)
		if absf(r.pos.y)<.1:across=maxf(across,r.floor_y)
	check(across>.46 and r.pos.y<-.78 and r.returns.serial==0,"hop frees a bumper already against rock %s → %s, %.3f"%[before,r.pos,across])
	r=start(g,Vector2(.0,2.75),8.)
	for j in 110:r.advance(H,GAS,false,j==0,.0)
	check(r.pos.y< -3. and r.hit<.1,"timed jump preserves forward momentum")
	r=start(g,Vector2(.0,5.),8.)
	for j in 132:r.advance(H,GAS,false,j==0,.0)
	check(r.pos.y<-.78,"late contact rolls off the crown")
	g.clear()
	g.block(Vector2.ZERO,1.15,.61,true)
	r=start(g,Vector2(.0,2.66),4.5)
	var perched:=false
	var exit:=false
	for j in 182:
		r.advance(H,GAS,false,j==0,.0)
		if not r.air.active and r.floor_y>.47:perched=true
		if perched and r.air.rolled_off:exit=true
	check(perched and exit and r.floor_y==.0 and r.pos.y< -3.,"land on a boulder and run off its far lip")
	for stone:bool in [true,false]:
		g.clear()
		g.block(Vector2.ZERO,.46,2.6,stone)
		r=start(g,Vector2(.0,3.),15.)
		for j in 155:
			r.advance(H,GAS,true,j%65==0,.0)
			check(r.pos.y>.831,"high wall remains solid")
		check(not r.hop_over,"never recommend a hop through a wall")
	g.clear()
	g.block(Vector2.ZERO,.47,3.)
	r=start(g,Vector2(.0,4.),5.)
	for j in 360:r.advance(H,GAS,false,false,.0)
	check(r.returns.serial==1 and r.returns.reason=="Wedged","wedged returns once")
	r=start(g,Vector2(.0,.85),.0)
	for j in 293:r.advance(H,GAS,false,false,.0)
	check(r.returns.serial==1 and r.pos.y>2.,"short history still has an exit")
	var park:=r.pos
	for j in 600:r.advance(H,Vector2.ZERO,false,false,.0)
	check(r.returns.serial==1 and r.pos.distance_to(park)<.48,"parking never requests rescue")
	g.clear()

func hills(g:Bank)->void:
	g.clear()
	g.drop=5.
	var r:=start(g,Vector2(.0,.32),8.)
	var rig:=Rig.new()
	rig.reset(.0,true)
	var rebounds:=0
	var air_time:=.0
	var longest:=.0
	var compression:=.0
	var drift:=.0
	var angle:=.0
	var check_camera:=false
	for i in 286:
		var bounced:=r.air.rebounding
		r.advance(H,GAS,false,false,.0)
		rig.turn(H,r)
		rig.frame(r,H)
		if r.air.rebounding and not bounced:rebounds+=1
		if r.air.rolled_off:
			air_time+=H
			longest=maxf(longest,r.air.lift)
			drift=maxf(drift,-r.pos.y)
			angle=minf(angle,rig.direction.y)
			check(absf(rig.floor_eye-r.floor_y)<.43,"camera follows physical drop")
			if i==8:
				check_camera=true
				check(r.floor_y>-.08 and r.pos.y<.0,"driving off the lip does not snap downward")
		compression=maxf(r.landing,compression)
		check(rig.eye.is_finite() and rig.direction.is_finite(),"ledge orbit is finite")
	print("DROP • time %.3f • travel %.2f • angle %.2f • rebounds %d"%[air_time,drift,angle,rebounds])
	check(check_camera and longest>4.9 and air_time>.8 and drift>5.9,"roll off edge retains momentum")
	check(angle<-.49 and rig.landing_tilt<.002,"chase shows runout then resets tilt")
	check(rebounds==1 and compression>.92 and not r.air.active and r.floor_y== -5.,"one rebound after a hard landing")
	for delay:int in [7,18]:
		r=start(g,Vector2(.0,.01),6.)
		for j in delay:r.advance(H,GAS,false,false,.0)
		r.advance(H,GAS,false,true,.0)
		check((r.air.vy>2.)==(delay<10),"brief takeoff grace at %d ticks"%delay)
	g.drop=26.
	r=start(g,Vector2(.0,.01),9.)
	rig.reset(.0,true)
	rig.input(1.58,-.24,.05)
	var wanted:=rig.desired
	var elevation:=rig.elevation
	for j in 335:
		r.advance(H,GAS,false,false,.0)
		rig.turn(H,r)
		rig.frame(r,H)
		check(r.air.vy>= -14.001,"bounded descent")
	check(absf(angle_difference(rig.desired,wanted))<.001 and absf(elevation-rig.elevation)<.001 and rig.manual and rig.landing_tilt==.0,"manual orbit persists across a fall")
	g.clear()
	g.crest=.55
	r=start(g,Vector2(.0,2.),10.)
	for j in 48:r.advance(H,GAS,false,false,.0)
	check(r.air.rolled_off and r.air.lift>.8,"real crest releases the tires")
	g.clear()
	g.incline=1.32
	r=start(g,Vector2.ZERO,3.)
	for j in 130:r.advance(H,GAS,false,false,.0)
	check(r.speed< -1. and r.pos.y>.65,"oversteep climb loses purchase and slides back")
	g.incline=-1.55
	r=start(g,Vector2.ZERO,5.)
	for j in 151:r.advance(H,GAS,false,false,.0)
	check(r.pos.y< -5. and r.returns.serial==0,"same grade is an open descent")
	g.clear()
	var edge:=Vector2(.0,g.bounds.position.y+2.)
	r=start(g,edge,12.)
	for j in 112:r.advance(H,GAS,false,j==0,.0)
	check(r.returns.serial==1 and r.returns.reason=="Map edge" and g.gap(r.pos)>.8,"invalid flight returns within survey")
	g.clear()

func key(node:Node,k:Key)->void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=k
	node._input(event)


func cruise(spot:Vector2,h:float,speed:float)->void:
	v._free(spot,h)
	v.rover.velocity=Rover.forward(h)*speed
	v.rover.speed=speed
	v.view(.0)

func frame(gas:=1.,boost:=false,hop:=false,turn:=.0)->void:
	v.advance(1./60.,gas,boost,turn,hop)
	v.clock+=1./60.
	v.sound.update(1./60.,.0,false,v.rover)
	v.view(1./60.)

# A player can find this pair from Hidden Valley without using the map.
# Full left on the gas for one second, then straighten and tap the
# shoulder twice. Vary the steering release by a few frames either way.
func from_the_start()->void:
	var origin:=v.rover.pos
	for turn in [58,60,62]:
		var r:=start(v.trail.ground,origin,.0,v.rover.heading)
		var jumps:=0
		var landings:=0
		for i in 274:
			var before:=r.air.last_push
			var down:=r.air.last_landing
			var tap:=i>=119 and i<127 or i>=195 and i<203
			r.advance(1./60.,Vector2(-1. if i<turn else .0,1.),false,tap,r.heading)
			if r.air.last_push!=before:jumps+=1
			if r.air.last_landing!=down:landings+=1
			if i==118:check(r.hop_over and absf(r.speed)<.36,"reachable hop prompt at the first stone")
			# Both near stones are at south 172.76 m. Clear the larger
			# 42 cm footprint plus the 37 cm kart radius on the far side.
			if i==175:check(r.pos.y<172.76-.42-.374,"first hop clears the obstacle from rest")
		check(jumps==2 and landings>=2 and not r.air.active,"two distinct hops after the left turn")
		check(r.returns.serial==0 and r.pos.distance_to(origin)>12. and r.speed>5.,"drive out of the stone pair unaided")

func actual_granite()->void:
	# The first two actual granite placements across the wash from the
	# start. Do not add a test collider or flatten the upper surface.
	var g:=v.trail.ground
	for marker:Vector3 in [Vector3(223.4518,175.999,.0),Vector3(223.6417,170.5028,2.61799388)]:
		var p:=Vector2(marker.x,marker.y)
		var d:=Rover.forward(marker.z)
		var rock:=p+d*2.61
		var cap:=.0
		for b:Vector4 in g.solids.get(Vector2i((rock/Ground.CELL).floor()),[]):
			if g.caps.has(b) and rock.distance_to(Vector2(b.x,b.y))<.01:cap=b.w
		check(cap-g.height(rock)>.35,"retained real rock over 35 cm")
		cruise(p,marker.z,7.8)
		for i in 52:frame()
		check(v.rover.hop_over and absf(v.rover.speed)<.1,"bumper stops at the actual stone")
		for i in 60:frame(1.,false,i==0)
		check((v.here()-rock).dot(d)>1.1 and v.rover.returns.serial==0,"jump from a standstill over granite")
		cruise(p,marker.z,7.8)
		var margin:=-1.
		var land:=false
		var stopped_trails:=false
		for i in 67:
			var cursor:int=v.host.dust.powder.cursor
			var last:=v.rover.air.last_landing
			frame(1.,false,i==0)
			if v.here().distance_to(rock)<.14:margin=maxf(margin,v.rover.floor_y-cap)
			if v.rover.air.active:
				check(absf(v.miniature.position.y/g.scale_m-v.rover.floor_y)<.012,"render follows tire altitude")
				check(cursor==v.host.dust.powder.cursor and not v.host.ruts.last[0].is_finite(),"no dirt or bridged stripes in air")
				if i==11:
					stopped_trails=true
					v.toggle_vehicle()
					v.toggle_survey()
					check(v.has_kart and not v.survey and v.rover.air.active,"cannot step out or start survey over a void")
					v._remember()
					check(g.safe(v.previous.at,.402),"bookmark stays grounded")
			if v.rover.air.last_landing>last:
				land=true
				check(v.host.dust.powder.cursor!=cursor,"single dry landing burst")
				check(v.sound._last_down==v.rover.air.last_landing,"landing sound latched")
		print("GRANITE • ",p," • %.2f m rock • %.2f m clearance"%[cap-g.height(rock),margin])
		check(stopped_trails and land and margin>.15 and v.rover.speed>5.,"trajectory and crossing speed at real rock")

func actual_drop()->void:
	var at:Vector3={
		"JOTR":Vector3(431.2316,494.9888,PI),
		"OLYM":Vector3(-188.9194,136.9046,PI/2.),
		"YOSE":Vector3(-831.9137,-12.95667,PI/2.)
	}[code]
	var g:=v.trail.ground
	var start_at:=Vector2(at.x,at.y)
	check(g.safe(start_at,.6),"stable launch approach on surveyed terrain")
	v.host.weather=3 if code=="YOSE" else 2 if code=="OLYM" else 0
	v.host._time_of_day()
	cruise(start_at,at.z,11.)
	var r:=v.rover
	var max_height:=.0
	var longest:=.0
	var drop:=.0
	var slam:=.0
	var tilt:=.0
	var landed:=false
	var float_pose:=false
	var rings:=0
	var active:=false
	var banked:=.0
	for j in 132:
		var landing:=r.air.last_landing
		frame(1.,true)
		if not active and r.air.rebounding:rings+=1
		active=r.air.rebounding
		check(v.rig.eye.is_finite() and v.rig.eye.y>g.height(Rover.flat(v.rig.eye))+.17,"actual chase clears ledge")
		check(absf(v.miniature.basis.orthonormalized().determinant()-1.)<.002,"stable pose on a real fall")
		if r.air.rolled_off:
			max_height=maxf(max_height,r.hop_height)
			longest=maxf(longest,r.air.age)
			tilt=maxf(tilt,v.rig.landing_tilt)
			if r.air.age>.28 and v.miniature.acting.extras.y>.21:float_pose=true
		if r.air.last_landing!=landing:
			drop=maxf(drop,r.air.last_drop)
			slam=maxf(slam,r.air.force)
			if r.air.last_drop>2.:
				landed=true
				check(v.tracks._touch==r.air.last_landing,"actual touchdown drives effects")
				check(v.sound._last_down==r.air.last_landing,"actual touchdown drives audio")
				if code!="JOTR":
					check(v.tracks.splash,"rain and snow have active tire spray")
					check(v.sound._scatter.stream==(v.sound.SNOW if code=="YOSE" else v.sound.WASH),"weather specific material audio")
		if landed:banked=maxf(banked,absf(r.stance.x.y))
	print("LEDGE • ",code," • %.2f m clearance • %.2f s • %.2f m fall • %.2f impact • %d bounces"%[max_height,longest,drop,slam,rings])
	check(landed and longest>.48 and max_height>1.4 and drop>3. and slam>.65,"off a mapped ledge with no hop")
	check(tilt>.09 and float_pose,"camera and rider anticipate a drop")
	check(r.pos.distance_to(start_at)>10. and r.returns.serial==0,"full descent stays in free drive")
	check(rings>0 and banked>.015,"compression, rebound and weight transfer")
	v.host.weather=0
	v.host._time_of_day()

func actual_water()->void:
	var at:=Vector2(-321.0892,218.2615) if code=="OLYM" else Vector2(-282.1906,-51.7251)
	cruise(at,.0,6.)
	var r:=v.rover
	var f:=v.finds
	f.book.stow(1)
	var bag:=f.book.bag
	var desk:=f.book.returned
	var start_step:=f.travel
	var home:=r.returns.serial
	var shallow:=false
	var splash:=false
	var trail:=-1.
	for j in 108:
		frame()
		if r.surface==4 and r.returns.waiting<=.0:shallow=true
		if r.returns.waiting>.0:
			splash=v.tracks.splash and v.sound._last_splash==r.last_splash
			trail=f.travel
		if r.returns.serial!=home:break
	check(shallow and splash,"splash before deep-water return")
	check(r.returns.serial==home+1 and r.returns.reason=="Water","return from real deep water")
	check(f.book.bag==bag and f.book.returned==desk and trail==f.travel and trail>start_step,"rescue preserves finds, no travel or collection credit")
	check(r.ground.safe(r.pos) and r.pos.distance_to(at)<1. and r.velocity.length()<.18,"safe local return, no projection to guided route")
	check(r.returns.fade(r.time)>.92,"transition masks discontinuity")

# Optional longer run. Its first sixty starts per park concentrate on the
# entrance. The remaining starts exercise the full survey, including the
# low logs in the Hoh and the downhill rim of a Hidden Valley boulder.
func soak()->void:
	var g:=v.trail.ground
	var rng:=RandomNumberGenerator.new()
	rng.seed=999871
	var runs:=0
	var metres:=.0
	var launches:=0
	var ledges:=0
	var rescues:=0
	for scene in 200:
		var p:=Vector2.ZERO
		for i in 256:
			p=g.bounds.position+Vector2(rng.randf(),rng.randf())*g.bounds.size
			if scene<60:p=v.rover.pos+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(12.,96.)
			if g.safe(p,.69) and g.gap(p)>8.:break
		if not g.safe(p,.69):continue
		runs+=1
		var h:=rng.randf_range(-PI,PI)
		var r:=start(g,p,rng.randf_range(3.,16.),h)
		var slow:=0
		var overlap:=0
		var turn:=.0
		for i in 320:
			if i%82==0:turn=rng.randf_range(-.48,.48)
			var before:=r.pos
			var y:=r.floor_y
			var serial:=r.returns.serial
			var prev:=r.air.last_push
			var up:=r.air.last_takeoff
			r.advance(1./60.,Vector2(turn,1.),scene%4!=0,(i+scene*8)%83==0 and scene%5!=0,h,float(scene%3==0))
			if r.returns.serial!=serial:
				slow=0
				overlap=0
				check(g.safe(r.pos,.4),"rescue grounded in sample %d"%scene)
				continue
			if r.air.last_push!=prev:launches+=1
			elif r.air.last_takeoff!=up:ledges+=1
			slow=slow+1 if absf(r.speed)<.28 and r.velocity.length()<.4 else 0
			var invalid:=g.gap(r.pos)<.411 or r.floor_y<g.height(r.pos)-.004 or not r.pos.is_finite()
			var warp:=before.distance_to(r.pos)>.365 or absf(y-r.floor_y)>.47
			var sunk:=g.field.deep(r.pos) and not r.air.active and r.returns.waiting<=.0
			var inside:=g.contact(r.pos,.351,r.floor_y+.163,.097).distance_to(r.pos)>.042
			overlap=overlap+1 if inside and r.returns.waiting<=.0 else 0
			if invalid or warp or sunk or slow>150 or overlap>=6:
				check(false,"sample %d tick %d at %s, dy %.3f, submerged %s, stalled %d, overlap %d"%[scene,i,r.pos,r.floor_y-y,str(sunk),slow,overlap])
				break
		rescues+=r.returns.serial
		metres+=r.distance
	check(runs==200 and launches>350 and metres>9000.,"broad terrain coverage")
	print("SOAK • ",code," • %d drives • %.0f m • %d jumps • %d ledges • %d returns"%[runs,metres,launches,ledges,rescues])

func run()->void:
	set_meta("selecting",true)
	change_scene_to_file("res://menu.tscn")
	await scene_changed
	for id:String in ["JOTR","OLYM","YOSE"]:
		code=id
		var desk=current_scene.get_child(0)
		key(desk,KEY_E)
		for j in desk.COVER.size():
			if desk.COVER[desk._focus]==id:break
			key(desk,KEY_RIGHT)
		key(desk,KEY_ENTER)
		await scene_changed
		v=current_scene.visit
		v.set_process(false)
		if "soak" in OS.get_cmdline_user_args():soak()
		if code=="JOTR":
			var g:=Bank.new(v.trail)
			jump_controls(g)
			takeoffs(g)
			stones(g)
			hills(g)
			from_the_start()
			actual_granite()
		actual_drop()
		if code!="JOTR":actual_water()
		check(v.trail.ground.missing==0,"loaded all requested terrain cells")
		key(v,KEY_BACKSPACE)
		await scene_changed
	print("Explore air • %d passed • %d failures"%[passed,failed])
	quit(1 if failed else 0)
