extends RefCounted
## A free walker and a miniature kart share a contact point, in metres.
## No course frame or nearest-point projection is used to move them.
const Ground=preload("ground.gd")
const Act=preload("res://racer_acting.gd")
const H:=1./120.
const Flight=preload("airtime.gd")
const Recovery=preload("return_path.gd")
const CAR_SCALE:=.62
const UP:=Vector3.UP
var ground:Ground
var pos:=Vector2.ZERO
var velocity:=Vector2.ZERO
var heading:=.0
var kart:=false
var speed:=.0
var steer:=.0
var skid:=.0
var brake:=.0
var boosting:=false
var _boost_left:=.0
var odometer:=.0
var distance:=.0
var surface:=0
var street:=""
var grade:=.0
var hit:=.0
var bump_side:=.0
var blocking:=""
var blocked_for:=.0
var hop_over:=false
var time:=.0
var next_sample:=.0
var residual:=.0
var pitch:=.0
var bank:=.0
var suspension:=.0
var air:=Flight.new()
var returns:=Recovery.new()
var hop_height:float:
	get:return air.lift
var _launch_speed:=.0
var _spin_rate:=.0
var _spin_distance:=.0
var _edge_time:=-10.
var _tap:=false
var jolt:=.0
var landing_side:=.0
var edge_roll:=.0
var shoulder_held:=false
const TAP_TIME:=.16
const FULL_TIME:=.82
var charging:=false
var charge_time:=.0
var charge:float:
	get:return smoothstep(TAP_TIME,FULL_TIME,charge_time)
var _launch_request:=-1.
var big_step:=false
var landing:=.0
var wheels:=PackedFloat32Array([0.,0.,0.,0.])
var contacts:=PackedVector3Array()
var stance:=Basis.IDENTITY
var floor_y:=.0
var last_hit:=-2.
var last_splash:=-10.
var emote:=-1
var last_wake:=-10.
var next_wave:=0.
var previous_speed:=.0
var last_turn:=-10.
var last_slow:=-10.
var dusty:=.0

func _init(terrain:Ground)->void:
	ground=terrain
	contacts.resize(4)

static func forward(h:float)->Vector2:return Vector2(sin(h),-cos(h))
static func angle(dir:Vector2)->float:return atan2(dir.x,-dir.y)
static func vector(p:Vector2,h:float)->Vector3:return Vector3(p.x,h,p.y)
static func flat(p:Vector3)->Vector2:return Vector2(p.x,p.z)

func cancel_boost()->void:
	boosting=false
	_boost_left=.0

# A tap gives the same burst length as a race. Sustain with a hold for
# as long as you like. Explore maps a held boost to throttle before this call.
func update_boost(dt:float,throttle:float,pressed:bool,held:bool)->bool:
	# A slope or a collision can briefly push the kart backwards while
	# A is held. Cancel on the brake input, not on that velocity.
	if not kart or throttle<.0:
		cancel_boost()
		return false
	_boost_left=maxf(.0,_boost_left-dt)
	# Someone reaching for Y can briefly lift off A, then get back on it.
	if pressed and (throttle>.0 or speed>.5):_boost_left=preload("res://items.gd").BOOST_TIME
	if throttle<=.0 and speed<=.5:_boost_left=.0
	var live:=throttle>.0 and (held or _boost_left>.0)
	if live and not boosting:emote=Act.BOOST
	boosting=live
	return live

func launch_pending()->bool:
	return _launch_request>=.0

func cancel_jump()->void:
	charging=false
	charge_time=.0
	_launch_request=-1.

func jump_input(dt:float,pressed:bool,held:bool)->void:
	# A physical press starts one gesture. Holding a second shoulder
	# extends it until the last release. Never rearm on a held button.
	if not kart or returns.waiting>.0:
		cancel_jump()
		return
	if pressed and not charging:
		if air.active and not air.can_jump(time):
			air.salute()
			return
		if not air.active or air.can_jump(time):charging=true
	if not charging:return
	if air.active and not air.can_jump(time):
		cancel_jump()
	elif held:charge_time=minf(FULL_TIME,charge_time+clampf(dt,.0,.1))
	else:
		# The physics step may run less often than the input sample.
		_launch_request=charge
		charge_time=.0
		charging=false

func halt()->void:
	cancel_jump()
	cancel_boost()
	velocity=Vector2.ZERO
	speed=.0
	brake=.0
	skid=.0
	steer=.0
	grade=.0
	previous_speed=.0
	hit=.0
	residual=.0
	next_sample=.0
	pitch=.0
	bank=.0
	suspension=.0
	# Losing focus cancels propulsion, never gravity. Placement below
	# explicitly resets height to the new ground after a move.
	if not air.active:air.reset(floor_y)
	shoulder_held=false
	_tap=false
	_launch_speed=.0
	_spin_rate=.0
	_edge_time=-10.
	landing_side=.0
	edge_roll=.0
	jolt=.0
	landing=.0
	last_splash=-10.
	blocking=""
	blocked_for=.0
	hop_over=false
	big_step=false
	emote=-1

func place(at:Vector2,facing:float,drive:bool)->void:
	halt()
	pos=ground.edge(at,.414 if drive else .266)
	kart=drive
	heading=facing
	floor_y=ground.height(pos)
	air.reset(floor_y)
	returns.reset(pos,heading)
	stance=Basis(UP,-heading)
	previous_speed=.0
	last_wake=time
	next_wave=distance+64.
	_refresh_surface()

func on_footing()->bool:
	return not kart or (not air.active and returns.waiting<=.0 and floor_y-ground.height(pos)<=.12)

func _refresh_surface()->void:
	# 0 native soil, 1 trail, 2 wood, 3 additional paved surface, 4 shallows, 5 road, 6 gravel.
	var st:=ground.nearest(pos,false)
	surface=0
	if st.z<1.11 and ground.deck(st.w)>0.:surface=2
	elif st.z<(.47 if ground.code=="JOTR" else .72 if ground.code=="OLYM" else 1.12):surface=1
	if surface==0:surface=ground.field.material(pos)
	street=""
	if surface>=5:
		var stretch:=ground.field.street_at(pos)
		if stretch!=null:street=stretch.title
	if surface>=2:
		var span:=ground.field.crossings.over(pos)
		if span:street=span.title

func advance(dt:float,stick:Vector2,fast:bool,handbrake:bool,view_heading:float,wet:=.0)->void:
	residual+=clampf(dt,.0,.125)
	var input:=stick.limit_length() if not kart else stick.clamp(Vector2(-1.,-1.),Vector2.ONE)
	if handbrake and kart and not shoulder_held:_tap=true
	while residual>=H-1.e-9:
		residual-=H
		time+=H
		next_sample-=H
		if next_sample<=.0:
			_refresh_surface()
			next_sample=.062
		_tick(input,fast,handbrake or _tap,view_heading,wet)
		_tap=false

func _begin_air(fast:bool,move:float,power:=.0)->void:
	if not air.jump(time,fast,power):return
	emote=Act.AIR
	# A short shove lets a driver bound forward even after the bumper
	# caught a stone. A jump never puts a parked kart in gear on its own.
	if move>.05:
		var dir:=forward(heading)
		var pace:=velocity.dot(dir)
		var leap:=maxf(pace,(5.6 if fast else 3.52)+2.65*power)
		if fast:leap=minf(19.5,leap+1.5)
		velocity+=dir*(leap-pace)
		_launch_speed=leap

func _restore(held:bool)->void:
	var spot:=returns.finish(ground,pos,time)
	var carry:=residual
	halt()
	residual=carry
	shoulder_held=held
	pos=Vector2(spot.x,spot.y)
	heading=spot.z
	floor_y=ground.height(pos)
	air.reset(floor_y)
	stance=Basis(UP,-heading)
	emote=Act.REJOIN
	_refresh_surface()

func _tick(input:Vector2,fast:bool,handbrake:bool,view_heading:float,wet:float)->void:
	if kart and returns.waiting>.0:
		returns.waiting=maxf(.0,returns.waiting-H)
		if returns.waiting<=.0:_restore(handbrake)
		return
	hit=move_toward(hit,.0,H*3.)
	blocked_for=maxf(.0,blocked_for-H)
	if blocked_for<=.0:blocking=""
	var direction:=forward(heading if kart else view_heading)
	var right:=Vector2(-direction.y,direction.x)
	var move:=input.y
	var pace:=velocity.dot(direction)
	var slip:=.0
	if kart:
		steer=move_toward(steer,input.x,H*(6.4 if absf(input.x)<absf(steer) else 4.6))
		var reverse:=move*pace<-.13
		var sliding:=handbrake and move>.05
		if _launch_request>=.0:
			_begin_air(fast and move>.05,move,_launch_request)
			_launch_request=-1.
		elif handbrake and not shoulder_held and (move>.05 or pace>1.6) and move>=.0:
			_begin_air(fast and move>.05,move)
		shoulder_held=handbrake
		air.integrate(H,time)
		landing=move_toward(landing,.0,H*4.6)
		jolt=move_toward(jolt,.0,H*5.8)
		if air.active:
			# Partial yaw and less change of course than of heading. The
			# difference becomes sideways speed for the tires to catch.
			var turn:=steer*H*(.75+.44*smoothstep(1.,9.,absf(pace)))
			heading=wrapf(heading+turn,-PI,PI)
			direction=forward(heading)
			right=Vector2(-direction.y,direction.x)
			var slowing:=move<-.05 or (handbrake and move<=.0 and air.age>.15)
			velocity=velocity.rotated(turn*.47)*exp(-H*(.98 if slowing else .068))
			# A nose resting against a low obstacle can rise before the
			# back wheels push past it. This assist ends on the ascent.
			if time-air.last_push<.215+.48*air.power and move>.05 and blocked_for>.0:
				velocity+=direction*maxf(.0,minf(_launch_speed,4.15+2.05*air.power)-velocity.dot(direction))
			brake=move_toward(brake,1. if slowing else .0,H*8.)
			skid=move_toward(skid,.0,H*2.)
		else:
			# A deliberate carve while charging still lets the rear tires slide.
			# Straight runs keep their full speed and steering response.
			var carve:=charging and charge_time>.16 and move>.05 and absf(steer)>.57 and pace>4.
			_drive(H,move,sliding or carve,handbrake or carve,reverse,fast,wet,input.x)
			direction=forward(heading)
			right=Vector2(-direction.y,direction.x)
			slip=clampf(absf(velocity.dot(right))*.43,.0,1.)
			skid=lerpf(skid,slip,1.-exp(-H*12.))
			if time-last_wake>.53 and absf(speed)<.45 and move>.6:
				emote=Act.LAUNCH
				last_wake=time+2.
			elif landing<.4 and slip>.49 and time-last_turn>5. and absf(pace)>5.:
				emote=Act.DRIFT
				last_turn=time
			elif (reverse or (handbrake and not sliding)) and absf(pace)>6. and time-last_slow>2.2:
				emote=Act.BRAKE
				last_slow=time
	else:
		heading=view_heading
		var aim:=(direction*move+right*input.x)*(5.95 if fast else 2.43)
		var accel:=24. if aim.is_zero_approx() else 17.
		velocity=velocity.move_toward(aim,H*accel)
		if handbrake:velocity=Vector2.ZERO
	var wanted:=velocity*H
	var before:=pos
	var old_floor:=air.floor_y
	var moving:=velocity.length_squared()>=.000001
	if kart and (moving or air.active):_roll(wanted)
	elif moving:_walk(wanted)
	var moved:=pos-before
	var along:=moved.dot(direction)
	var impact:=maxf(.0,(wanted-moved).length()/H-.8)
	if impact>1.45 and kart and time-last_hit>.55 and returns.waiting<=.0:
		last_hit=time
		hit=clampf(impact*.158,.24,1.)
		bump_side=signf(right.dot(wanted-moved))
		if not air.active:emote=Act.BUMP
	if moving and not air.active:
		var rise:=air.floor_y-old_floor if kart else ground.height(pos)-ground.height(before)
		grade=lerpf(grade,clampf(rise/maxf(.0001,moved.length())*signf(along),-1.,1.),.08)
	else:grade=.0
	# Preserve sub-millimetre input on an unimpeded step. Measuring it
	# back from large world coordinates loses speed on the map outskirts.
	if (wanted-moved).length_squared()>1.e-8:velocity=moved/H
	if not moving or returns.waiting>.0:velocity=Vector2.ZERO
	if kart and air.last_landing==time:
		var sideways:=velocity.dot(right)
		skid=maxf(skid,clampf(absf(sideways)*.38,.0,1.))
		velocity*=1.-.13*air.force*air.force
	if kart:
		if air.active:
			# A wheel keeps turning even when a bumper brushes a rock.
			_spin_rate=lerpf(_spin_rate,move*maxf(absf(_spin_rate),7.),1.-exp(-H*1.6))
			_spin_distance+=_spin_rate*H
		else:
			_spin_rate=along/H
			_spin_distance+=along
	distance+=moved.length()
	odometer+=along
	speed=velocity.dot(direction) if kart else velocity.length()*(-1. if move<-.05 else 1.)
	if kart:
		if distance>=next_wave and absf(steer)<.18 and not air.active and landing<=.0:
			emote=Act.CHECK
			next_wave=distance+73.
		returns.watch(ground,pos,heading,time,H,not air.active,absf(move)>.45,
				blocked_for>.0 or absf(speed)<.27 and absf(grade)>.45)
	var acceleration:=clampf((speed-previous_speed)/H,-17.,12.)
	previous_speed=speed
	pitch=lerpf(pitch,acceleration*.0033,1.-exp(-H*9.))
	bank=lerpf(bank,steer*speed*.006,1.-exp(-H*9.))
	dusty=move_toward(dusty,.62 if not air.active and (surface==0 or surface==6) and absf(speed)>.65 and wet<.4 else .0,H*.24)

func _drive(dt:float,move:float,sliding:bool,handbrake:bool,reverse:bool,fast:bool,wet:float,rack_input:float)->void:
	var direction:=forward(heading)
	var right:=Vector2(-direction.y,direction.x)
	var pace:=velocity.dot(direction)
	var side_motion:=velocity.dot(right)
	var n:=ground.normal(pos,.47)
	var down:=Vector2(n.x,n.z)
	var slope:=down.length()/maxf(.12,n.y)
	var loose:=smoothstep(.72,1.16,slope)
	var stop:=(handbrake and not sliding) or reverse
	brake=move_toward(brake,1. if stop else .0,dt*7.)
	var grip:float=1.-wet*.18
	if surface==0:grip*=.85
	if surface==4:grip*=.64
	var maxspeed:=15.6 if fast else 9.4
	if surface==0:maxspeed*=.84
	if surface==2:maxspeed*=.88
	if surface==4:maxspeed*=.50
	if surface==5:maxspeed*=1.20
	if surface==6:
		maxspeed*=1.05
		grip*=.91
	var desire:=move*(maxspeed if move>0. else 4.9)
	var gap:=ground.gap(pos)
	var future:=ground.gap(pos+velocity*.5)
	if future<gap and gap<14.:
		desire*=lerpf(.16,1.,smoothstep(.45,12.,gap))
	# Keep the normal turning radius on a tight exit. Feed in the
	# extra acceleration as the stick straightens.
	var k:=7.5
	if fast and move>.0:k=lerpf(21.,9.6,smoothstep(.10,.48,absf(rack_input)))
	if sliding:
		desire*=.84
		k=6.
	elif handbrake:
		k=28.
		desire=0.
	elif reverse:k=13.5
	elif absf(move)<.015:k=5.3
	elif absf(pace)>absf(desire):k=5.8
	var climb:=clampf(grade*signf(move),-.45,.72)
	desire*=1.-climb*.45
	# As wheels lose purchase, motor torque and lateral grip both
	# yield to the downhill component of gravity. A parked brake holds
	# on ordinary inclines. Steep banks can carry the kart backwards.
	var climbing:=maxf(.0,-direction.dot(down.normalized())*signf(move))
	if not stop or reverse:k*=1.-loose*(.53+.42*climbing)
	pace=move_toward(pace,desire,dt*k*(.7+grip*.3))
	# Reverse applies the opposite yaw. Give the tiny kart a very
	# small turning circle at walking speeds without spinning at rest.
	var rack:=lerpf(.71,.152,smoothstep(.2,11.,absf(pace)))
	var yaw_rate:=steer*clampf(rack*pace,-2.10,2.10)
	# With a wheel against a trunk, feeding in steering and throttle
	# turns the nose away. Releasing the throttle still parks the kart.
	if blocked_for>.0 and absf(pace)<1.5 and absf(move)>.18 and not handbrake:
		yaw_rate=steer*signf(move)*maxf(absf(pace)*rack,absf(move)*1.26)
	if handbrake:yaw_rate*=1.23
	heading=wrapf(heading+yaw_rate*dt,-PI,PI)
	direction=forward(heading)
	right=Vector2(-direction.y,direction.x)
	side_motion-=yaw_rate*dt*pace
	# Lateral grip comes back as a slide slows. Holding the brake
	# with no gas should settle the kart even on a cambered bend.
	var lateral_grip:=13.8
	if handbrake:
		lateral_grip=lerpf(16.,8.,smoothstep(.0,2.4,absf(pace))) if stop else 3.6
	if not stop and time-air.last_landing<.34 and absf(side_motion)>1.05:lateral_grip=minf(lateral_grip,4.65)
	side_motion*=exp(-dt*grip*lateral_grip*(1.-loose*.88))
	# Let a slide run at speed, then park on uneven ground. In the
	# Hoh a small sideways skid can otherwise persist at a dead stop.
	if handbrake and absf(pace)<.035 and absf(side_motion)<.23:side_motion=.0
	velocity=direction*pace+right*side_motion
	if loose>.0:
		velocity+=down*dt*loose*(13.6+wet*2.7)
		velocity=velocity.limit_length(20.)

# Collide in 3D even though the horizontal footprint remains a disk. The
# longest possible fixed step is shorter than the kart radius. Check the
# tire plane at each step rather than skipping contact on a jump.
func _roll(step:Vector2)->void:
	const R:=.374
	var target:=ground.edge(pos+step,R+.04)
	if target.distance_squared_to(pos+step)>.0000001:
		_obstacle("Map edge")
		if air.active or velocity.length()>4.4:returns.request("Map edge",.24)
	var h:=ground.height(pos)
	var to:=ground.height(target)
	# Only rising terrain can be a wall. Never reject the downhill side
	# of a crest because of the absolute grade or cross-slope.
	var floor_limit:=air.y
	if to>floor_limit+.008 and (to-h)>step.length()*1.35:
		var normal:=ground.normal(pos+step*.5,.19)
		var downhill:=Vector2(normal.x,normal.z).normalized()
		if downhill.is_zero_approx() or (to-h)>.31:
			target=pos
		elif step.dot(downhill)<.0:
			target=pos+step.slide(downhill)
		_obstacle("Rock face")
		to=ground.height(target)
	var curb:=.144 if not air.active else .046
	var chip:=.101*smoothstep(.45,7.,velocity.length()) if not air.active else .0
	var ceiling:=maxf(air.y,minf(to,h))+curb
	# A kart already above a crown can settle vertically onto it. Never
	# pull a grounded kart up a wall because of the ground on its far side.
	if air.active and air.vy<.0:
		ceiling=maxf(ceiling,air.y-air.vy*H+.046)
		# The rounded lip is lower than the peak. Once over it, keep the
		# same stone eligible for support throughout the downward sweep.
		if air.floor_y>h+.001:chip=maxf(chip,air.floor_y+.125-ceiling)
	for j in 3:
		var next:=ground.contact(target,R,ceiling,chip)
		if next.distance_squared_to(target)<1.e-8:break
		if j==0 and not air.active:
			hop_over=ground.contact(target,R,air.y+.78).distance_squared_to(target)<1.e-8
			big_step=not hop_over and ground.contact(target,R,air.y+3.29).distance_squared_to(target)<1.e-8
		target=next
		_obstacle("Obstacle")
	target=ground.edge(pos+(target-pos).limit_length(step.length()),R+.04)
	to=ground.height(target)
	if to>floor_limit+.29 and to-h>.29:
		target=pos
		to=h
		_obstacle("Rock face")
	var overlap:=ground.contact(target,R,ceiling,chip).distance_squared_to(target)
	if overlap>.0001 and overlap>=ground.contact(pos,R,ceiling,chip).distance_squared_to(pos):
		target=pos
		to=h
		_obstacle("Obstacle")
	# A penetration correction cannot launch the kart backwards.
	if (target-pos).dot(step)<-.000001:
		target=pos
		to=h
	var delta:=target-pos
	var surface_y:=ground.tire_floor(target,to,ceiling+chip)
	var atop:=surface_y-to>.006
	var change:=surface_y-air.floor_y
	if not air.active and atop and change>.007:
		jolt=maxf(jolt,clampf(change*5.4,.09,.69))
	air.meet(surface_y,delta.length(),H,time,atop)
	pos=target
	floor_y=air.y
	if air.rolled_off and air.age>.15 and _edge_time!=air.last_takeoff:
		emote=Act.AIR
		_edge_time=air.last_takeoff
	if air.last_landing==time:
		_refresh_surface()
		landing=air.force
		var normal:=ground.normal(pos,.41)
		var side:=Vector2(cos(heading),sin(heading))
		landing_side=clampf(side.dot(Vector2(normal.x,normal.z))*1.65+steer*.53,-1.,1.)
		if air.force>.21:emote=Act.SPLASH if surface==4 else Act.LAND
	if ground.field.deep(pos) and not air.active:
		_obstacle("Water’s edge")
		returns.request("Water",.43)
		last_splash=time
		emote=Act.SPLASH
		landing=1.

func _walk(step:Vector2)->Vector2:
	var r:=.226
	var prev:=pos
	var target:=ground.edge(pos+step,r+.04)
	if target.distance_squared_to(pos+step)>.0000001:
		_obstacle("Map edge")
	var h:=ground.height(pos)
	# A short look-ahead prevents going over a cliff nose first. Use a
	# longer gradient baseline than the plank height so a curb is passable.
	var span:=.39
	var limit:=1.14
	var ray:=step.normalized()
	var dy:=ground.height(pos+ray*span)-h
	var dangerous:=absf(dy)>limit*span
	if dangerous and absf(dy)<(limit+.24)*span:
		# A rise can exceed the nose limit in both directions at a lip.
		# Allow a retreat over ground that can support the axle. The slope,
		# water, step and footprint tests below still apply at each tick.
		var before:=ground.support(pos)
		if before<.866 and ground.support(pos+ray*span)>=minf(.729,before-.003):
			dangerous=false
	if dangerous:
		var n:=ground.normal(pos+ray*span*.48,span*.42)
		var outward:=Vector2(n.x,n.z).normalized()
		if not outward.is_zero_approx():
			target=pos+step.slide(outward)
			if absf(step.normalized().dot(outward))>.976:target=pos
		else:target=pos
		_obstacle("Steep ground")
	# A nearly level contour can run across the face of a cliff. Test
	# the support *across* the kart, too. Let a visitor leave a bank
	# toward easier footing. The numerical gradient points away from
	# the lip and does not assume which side is uphill.
	var support:=.59
	var up:=ground.support(target)
	if up<support and up<ground.support(pos):
		var x:=Vector2(.23,.0)
		var z:=Vector2(.0,.23)
		var escape:=Vector2(ground.support(pos+x)-ground.support(pos-x),
			ground.support(pos+z)-ground.support(pos-z)).normalized()
		var shift:=(target-pos).slide(escape)
		target=pos+shift if ground.support(pos+shift)>=minf(support,ground.support(pos))-.0002 else pos
		_obstacle("Steep ground")
	if ground.field.deep(target):
		target=ground.field.slide(pos,target)
		_obstacle("Water’s edge")
	for j in 3:
		var next:=ground.contact(target,r,minf(h,ground.height(target))+.144)
		if next.distance_squared_to(target)<1.e-8:break
		target=next
		_obstacle("Obstacle")
	# Repeated contacts at a concave corner should stop the kart instead
	# of accelerating it or injecting energy into the next frame.
	target=ground.edge(pos+(target-pos).limit_length(step.length()),r+.04)
	var actual:=target-pos
	if actual.length_squared()>.0000001:
		var near_h:=ground.height(target)
		if absf(near_h-h)>.33:
			_obstacle("Steep ground")
			return Vector2.ZERO
		# Use the same clearance here and in the sweep. A boulder flush
		# with the uphill surface can reach above a wheel on the downhill
		# side. Never enter it, but allow an existing overlap to unwind.
		var overlap:=ground.contact(target,r,near_h+.144).distance_squared_to(target)
		if overlap>.0001 and overlap>=ground.contact(pos,r,h+.144).distance_squared_to(pos):
			_obstacle("Obstacle")
			return Vector2.ZERO
		if ground.field.deep(target):return Vector2.ZERO
		pos=target
	return pos-prev

func _obstacle(label:String)->void:
	blocking=label
	blocked_for=.58

func ride(car:Node3D,dt:float,clock:float)->void:
	# Fit two wheel axes to the actual triangles and leave the diagonal
	# twist to the four suspension mounts. The kart is a scale miniature.
	var base:=Basis(UP,-heading)
	var u:=CAR_SCALE/ground.scale_m
	var elapsed:=time-air.last_landing
	var slam:=smoothstep(.58,.99,air.force)
	var rock:=landing_side*slam*exp(-elapsed*6.6)*sin(elapsed*20.)
	var avg:=.0
	for j in 4:
		var hub:Vector3=car._rest[j]
		var p:=pos+flat(base*hub)*u
		var h:=ground.height(p)
		if not air.active and floor_y>h+.018:h=ground.tire_floor(p,h,floor_y+.151)
		contacts[j]=vector(p,h)
		avg+=h*.25
	# A pair of tires hanging over a lip loads the opposite springs.
	# Blend the lean out when both sides have support again, or take off.
	var left_gap:=floor_y-maxf(contacts[0].y,contacts[2].y)
	var right_gap:=floor_y-maxf(contacts[1].y,contacts[3].y)
	var edge:=.0 if air.active else smoothstep(.125,.39,left_gap)-smoothstep(.125,.39,right_gap)
	edge_roll=lerpf(edge_roll,edge,1.-exp(-dt*(14. if air.active else 8.4))) if dt>.0 else edge
	var right:=(contacts[1]-contacts[0]+contacts[3]-contacts[2]).normalized()
	var back:=(contacts[0]+contacts[1]-contacts[2]-contacts[3]).normalized()
	var n:=back.cross(right).normalized()
	if n.y<.55:n=n.lerp(UP,.55).normalized()
	var wanted:=Basis.looking_at((-base.z).slide(n).normalized(),n)
	var floating:=smoothstep(.0,.075,air.age) if air.active else .0
	var balance:=edge_roll*(.102+.031*sin(time*18.))
	if air.active:
		var nose:=clampf(atan2(air.vy,maxf(6.,absf(speed)))*.41,-.41,.29)
		var tip:=-steer*.129*minf(1.,absf(speed)*.17)
		wanted=base*Basis(Vector3.RIGHT,nose)*Basis(Vector3.BACK,tip)
	else:wanted=wanted*Basis(Vector3.BACK,rock*.37+balance)
	var blend:=1.-exp(-dt*(10. if air.active else 22.)) if dt>.0 else 1.
	stance=stance.slerp(wanted,blend).orthonormalized()
	# The visual body follows the tire plane, never the valley floor
	# underneath an airborne vehicle. Restrict surface smoothing to a
	# few cm so a hanging wheel cannot pull the kart through a ledge.
	var body_y:=floor_y if air.active else clampf(avg,floor_y-.035,floor_y+.07)
	body_y+=absf(rock)*.095+absf(balance)*.16
	for j in 4:
		var hub:Vector3=car._rest[j]
		var local:=stance*Vector3(hub.x,.0,hub.z)*u
		var p:=pos+flat(local)
		var h:=ground.height(p)
		if not air.active and floor_y>h+.018:h=ground.tire_floor(p,h,floor_y+.151)
		contacts[j]=vector(p,h)
		wheels[j]=-.078*floating if air.active else clampf((h-body_y-local.y)/(u*maxf(.48,stance.y.y)),-.188,.188)
	# Keep the wheels partly immersed when fording the mapped shallows.
	# The water material lies on the DEM, so offset only the visible body.
	if not air.active and (surface==4 or returns.waiting>.0 and returns.reason=="Water"):
		body_y-=.078*smoothstep(.08,.7,ground.field.water_level(pos))
		if returns.waiting>.0:body_y-=.134*smoothstep(.0,.32,time-last_splash)
	car.transform=Transform3D(stance.scaled(Vector3.ONE*CAR_SCALE),vector(pos,body_y+.004)*ground.scale_m)
	if emote>=0:
		car.acting.cue(emote,clock,bump_side if emote==Act.BUMP else -signf(steer))
		emote=-1
	var bob:=clampf((wheels[0]+wheels[3]-wheels[1]-wheels[2])*.056,-.034,.034)
	suspension=lerpf(suspension,bob,blend)
	var spring:=air.force*exp(-elapsed*10.)*sin(31.*elapsed)*.136
	car.ride(clock,_spin_distance/u,steer,suspension+spring+.038*jolt-.086*charge,bank+rock*.18+balance*.34,pitch-jolt*.045,floating,hit,brake,speed/u,dusty,wheels,PackedFloat32Array())
