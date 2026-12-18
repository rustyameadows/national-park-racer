extends RefCounted
## A free walker and a miniature kart share a contact point, in metres.
## No course frame or nearest-point projection is used to move them.
const Ground=preload("ground.gd")
const Act=preload("res://racer_acting.gd")
const H:=1./120.
const Race=preload("res://race.gd")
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
var time:=.0
var next_sample:=.0
var residual:=.0
var pitch:=.0
var bank:=.0
var suspension:=.0
var hop_height:=.0
var rise_speed:=.0
var last_jump:=-3.
var shoulder_held:=false
var landing:=.0
var wheels:=PackedFloat32Array([0.,0.,0.,0.])
var contacts:=PackedVector3Array()
var stance:=Basis.IDENTITY
var floor_y:=.0
var last_hit:=-2.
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
# as long as you like. Only the gas pedal can put a parked kart in gear.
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

func halt()->void:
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
	hop_height=.0
	rise_speed=.0
	shoulder_held=false
	last_jump=-3.
	landing=.0
	blocking=""
	blocked_for=.0
	emote=-1

func place(at:Vector2,facing:float,drive:bool)->void:
	halt()
	pos=ground.edge(at,.414 if drive else .266)
	kart=drive
	heading=facing
	floor_y=ground.height(pos)
	stance=Basis(UP,-heading)
	previous_speed=.0
	last_wake=time
	next_wave=distance+64.
	_refresh_surface()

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
	while residual>=H-1.e-9:
		residual-=H
		time+=H
		next_sample-=H
		if next_sample<=.0:
			_refresh_surface()
			next_sample=.062
		_tick(input,fast,handbrake,view_heading,wet)

func _tick(input:Vector2,fast:bool,handbrake:bool,view_heading:float,wet:float)->void:
	hit=move_toward(hit,.0,H*3.)
	blocked_for=maxf(.0,blocked_for-H)
	if blocked_for<=.0:blocking=""
	var direction:=forward(heading if kart else view_heading)
	var right:=Vector2(-direction.y,direction.x)
	var move:=input.y
	var pace:=velocity.dot(direction)
	var side_motion:=velocity.dot(right)
	var slip:=.0
	if kart:
		# Digital inputs have a short progressive rack, analog inputs
		# keep their full range. Steering unwinds faster than it winds up.
		steer=move_toward(steer,input.x,H*(6.4 if absf(input.x)<absf(steer) else 4.6))
		var reverse:=move*pace<-.13
		# Keep driving through a powered drift. Releasing the gas with
		# the shoulder held plants the brake for a precise stop.
		var sliding:=handbrake and move>.05
		# Same tap and hold timing as a race. The vertical arc is in
		# miniature units. Terrain, water and obstacle checks stay live.
		if handbrake and not shoulder_held and pace>Race.HOP_SPEED and time-last_jump>Race.HOP_COOLDOWN and surface!=4:
			rise_speed=Race.HOP_IMPULSE
			last_jump=time
			emote=Act.AIR
		shoulder_held=handbrake
		landing=move_toward(landing,.0,H*6.)
		if rise_speed!=.0 or hop_height>.0:
			hop_height+=H*(rise_speed-Race.GRAVITY*H*.5)
			rise_speed-=H*Race.GRAVITY
			if hop_height<=.0:
				hop_height=.0
				rise_speed=.0
				landing=1.
				emote=Act.LAND
		var stop:=(handbrake and not sliding) or reverse
		brake=move_toward(brake,1. if stop else .0,H*7.)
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
		if fast and move>.0:k=lerpf(21.,9.6,smoothstep(.10,.48,absf(input.x)))
		if hop_height>.0:
			k=.0
		elif sliding:
			desire*=.84
			k=6.
		elif handbrake:
			k=18.8
			desire=0.
		elif reverse:k=13.5
		elif absf(move)<.015:k=5.3
		elif absf(pace)>absf(desire):k=5.8
		var climb:=clampf(grade*signf(move),-.45,.72)
		desire*=1.-climb*.45
		pace=move_toward(pace,desire,H*k*(.7+grip*.3))
		# Reverse applies the opposite yaw. Give the tiny kart a very
		# small turning circle at walking speeds without spinning at rest.
		var rack:=lerpf(.71,.152,smoothstep(.2,11.,absf(pace)))
		var yaw_rate:=steer*clampf(rack*pace,-2.10,2.10)
		# With a wheel against a trunk, feeding in steering and throttle
		# turns the nose away. Releasing the throttle still parks the kart.
		if blocked_for>.0 and absf(pace)<1.5 and absf(move)>.18 and not handbrake:
			yaw_rate=steer*signf(move)*maxf(absf(pace)*rack,absf(move)*1.26)
		if hop_height>.0:yaw_rate*=.33
		elif handbrake:yaw_rate*=1.23
		heading=wrapf(heading+yaw_rate*H,-PI,PI)
		direction=forward(heading)
		right=Vector2(-direction.y,direction.x)
		side_motion-=yaw_rate*H*pace
		if hop_height<=.0:
			# Lateral grip comes back as a slide slows. Holding the brake
			# with no gas should settle the kart even on a cambered bend.
			var lateral_grip:=13.8
			if handbrake:
				lateral_grip=lerpf(10.5,3.6,smoothstep(.0,2.4,absf(pace))) if stop else 3.6
			side_motion*=exp(-H*grip*lateral_grip)
		# Let a slide run at speed, then park on uneven ground. In the
		# Hoh a small sideways skid can otherwise persist at a dead stop.
		if handbrake and absf(pace)<.035 and absf(side_motion)<.23:side_motion=.0
		velocity=direction*pace+right*side_motion
		slip=clampf(absf(side_motion)*.43,.0,1.)
		skid=lerpf(skid,slip,1.-exp(-H*12.))
		if time-last_wake>.53 and absf(speed)<.45 and move>.6:
			emote=Act.LAUNCH
			last_wake=time+2.
		elif hop_height==.0 and landing<.4 and slip>.49 and time-last_turn>5. and absf(pace)>5.:
			emote=Act.DRIFT
			last_turn=time
		elif stop and absf(pace)>6. and time-last_slow>2.2:
			emote=Act.BRAKE
			last_slow=time
	else:
		heading=view_heading
		var aim:=(direction*move+right*input.x)*(5.95 if fast else 2.43)
		var accel:=24. if aim.is_zero_approx() else 17.
		velocity=velocity.move_toward(aim,H*accel)
		if handbrake:velocity=Vector2.ZERO
	if velocity.length_squared()<.000001:
		speed=.0
		grade=.0
		velocity=Vector2.ZERO
	else:
		var before:=pos
		var wanted:=velocity*H
		var moved:=_move(wanted)
		var along:=moved.dot(direction)
		var impact:=maxf(.0,(wanted-moved).length()/H-.8)
		if impact>1.45 and kart and time-last_hit>.55:
			last_hit=time
			hit=clampf(impact*.158,.24,1.)
			bump_side=signf(right.dot(wanted-moved))
			emote=Act.BUMP
		if moved.length_squared()>.00000001:
			var rise:=ground.height(pos)-ground.height(before)
			grade=lerpf(grade,clampf(rise/maxf(.0001,moved.length())*signf(along),-1.,1.),.08)
		velocity=moved/H
		distance+=moved.length()
		odometer+=along
		speed=velocity.dot(direction) if kart else velocity.length()*(-1. if move<-.05 else 1.)
		if kart and distance>=next_wave and absf(steer)<.18:
			emote=Act.CHECK
			next_wave=distance+73.
	var acceleration:=clampf((speed-previous_speed)/H,-17.,12.)
	previous_speed=speed
	pitch=lerpf(pitch,acceleration*.0033,1.-exp(-H*9.))
	bank=lerpf(bank,steer*speed*.006,1.-exp(-H*9.))
	dusty=move_toward(dusty,.62 if (surface==0 or surface==6) and absf(speed)>.65 and wet<.4 else .0,H*.24)

func _move(step:Vector2)->Vector2:
	var r:=.374 if kart else .226
	var prev:=pos
	var target:=ground.edge(pos+step,r+.04)
	if target.distance_squared_to(pos+step)>.0000001:
		_obstacle("Map edge")
	var h:=ground.height(pos)
	# A short look-ahead prevents going over a cliff nose first. Use a
	# longer gradient baseline than the plank height so a curb is passable.
	var span:=.56 if kart else .39
	var limit:=.82 if kart else 1.14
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
	var support:=.724 if kart else .59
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
	var avg:=.0
	for j in 4:
		var hub:Vector3=car._rest[j]
		var p:=pos+flat(base*hub)*u
		var h:=ground.height(p)
		contacts[j]=vector(p,h)
		avg+=h*.25
	var right:=(contacts[1]-contacts[0]+contacts[3]-contacts[2]).normalized()
	var back:=(contacts[0]+contacts[1]-contacts[2]-contacts[3]).normalized()
	var n:=back.cross(right).normalized()
	if n.y<.55:n=n.lerp(UP,.55).normalized()
	var wanted:=Basis.looking_at((-base.z).slide(n).normalized(),n)
	var blend:=1.-exp(-dt*22.) if dt>.0 else 1.
	stance=stance.slerp(wanted,blend).orthonormalized()
	floor_y=avg
	var air:=clampf(hop_height/.27,.0,1.)
	for j in 4:
		var hub:Vector3=car._rest[j]
		var local:=stance*Vector3(hub.x,.0,hub.z)*u
		var p:=pos+flat(local)
		var h:=ground.height(p)
		contacts[j]=vector(p,h)
		wheels[j]=clampf((h-floor_y-local.y)/(u*maxf(.48,stance.y.y)),-.188,.188)-.038*air
	car.transform=Transform3D(stance.scaled(Vector3.ONE*CAR_SCALE),vector(pos,floor_y+.004+hop_height*u)*ground.scale_m)
	if emote>=0:
		car.acting.cue(emote,clock,bump_side if emote==Act.BUMP else -signf(steer))
		emote=-1
	var bob:=clampf((wheels[0]+wheels[3]-wheels[1]-wheels[2])*.056,-.034,.034)
	suspension=lerpf(suspension,bob,blend)
	car.ride(clock,odometer/u,steer,suspension+.048*landing,bank,pitch,air,hit,brake,speed/u,dusty,wheels,PackedFloat32Array())
