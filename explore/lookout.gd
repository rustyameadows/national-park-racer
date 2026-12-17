extends RefCounted
## Free-look yaw is independent of steering. Angles increase clockwise
## about the vertical axis, so a positive mouse X always looks right.
const Rover=preload("rover.gd")
const Ground=preload("ground.gd")
var yaw:=.0
var pitch:=.0
var zoom:=1.
var desired:=.0
var elevation:=.0
var scale:=1.
var hold:=.0
var arm:=0.
var floor_eye:=0.
var settled:=false
var bank_up:=.0
var eye:=Vector3.ZERO
var direction:=Vector3.FORWARD
var lens:=67.
var show_kart:=false
var neutral:=.0
var manual:=false
var orbit:=false
var driver_view:=false
var drag_lock:=false
var recentering:=false
var previous_heading:=.0
var rise:=.0

func reset(h:float,kart:bool,snap:=true)->void:
	orbit=kart
	drag_lock=false
	previous_heading=h
	neutral=-.235 if kart and not driver_view else -.055
	desired=h
	elevation=neutral
	scale=1.
	manual=false
	recentering=not snap
	hold=0.
	if snap:
		yaw=h
		pitch=neutral
		zoom=1.
		arm=0.
		settled=false
		bank_up=.0
		rise=0.

func switch_view()->void:
	# Keep the compass bearing, including a deliberate look over a shoulder.
	driver_view=not driver_view
	neutral=-.055 if driver_view else -.235
	elevation=clampf(elevation,-1.19,.23) if manual else neutral
	pitch=elevation
	arm=.0
	settled=false
	zoom=1.
	scale=1.
	bank_up=.0
	rise=.0

func input(x:float,y:float,z:float)->void:
	var chase:=orbit and not driver_view
	if absf(x)+absf(y)>.000001:
		desired=wrapf(desired+x/clampf(scale,1.,2.5),-PI,PI)
		elevation=clampf(elevation+y/clampf(scale,1.,2.5),-1.19 if chase else -1.47,.24 if chase else 1.47)
		hold=.62
		manual=true
		recentering=false
	scale=clampf(scale*exp(z),.57 if chase else .81,1.74 if chase else 3.45)

func turn(dt:float,rover:Rover)->void:
	follow(dt,rover.heading,absf(rover.speed))

# Race feeds a heading of zero because its normal chase rig already
# follows the track. Explore feeds an absolute heading in park space.
func follow(dt:float,heading:float,pace:float)->void:
	hold=maxf(0.,hold-dt)
	# Keep a deliberate shoulder view relative to the turning vehicle.
	# In a bend a world-space bearing makes the camera fight the steering.
	var turn_delta:=angle_difference(previous_heading,heading)
	previous_heading=heading
	if orbit and (manual or drag_lock) and not recentering:
		desired=wrapf(desired+turn_delta,-PI,PI)
	if orbit and not drag_lock:
		# A deliberate orbit stays put while parked. Once rolling,
		# give the driver a moment before easing behind the kart.
		if hold<=0. and pace>.95 and manual:manual=false
		if not manual:
			desired=heading
			if hold<=0. and pace>.95:
				elevation=lerpf(elevation,neutral,1.-exp(-dt*2.8))
	var rate:=10.5 if recentering else (31. if manual or not orbit else 7.3+pace*.29)
	# Avoid the snap from a parked portrait back into chase. Match normal
	# turns without a hard shoulder cut when the kart is facing away.
	var across:=angle_difference(yaw,desired)*(1.-exp(-dt*rate))
	if recentering or (orbit and not manual):
		var cap:=dt*(4.75 if recentering else 3.48)
		across=clampf(across,-cap,cap)
	yaw=wrapf(yaw+across,-PI,PI)
	var rise_to:=(elevation-pitch)*(1.-exp(-dt*(11. if recentering else 29.)))
	if recentering:rise_to=clampf(rise_to,-dt*2.86,dt*2.86)
	pitch+=rise_to
	zoom=lerpf(zoom,scale,1.-exp(-dt*15.))
	if recentering and absf(angle_difference(yaw,desired))<.009:recentering=false

static func ray(h:float,v:float)->Vector3:
	return Vector3(sin(h)*cos(v),sin(v),-cos(h)*cos(v))

func frame(r:Rover,dt:float,rear:=false)->void:
	# A rear glance is a rendering choice. Never turn the player, update
	# the saved orbit or redirect movement while looking behind.
	var angle_h:=wrapf(r.heading+PI,-PI,PI) if rear else yaw
	var angle_v:=neutral if rear else pitch
	var g:=r.ground
	var h:=g.height(r.pos)
	var k:=1.-exp(-dt*13.) if settled else 1.
	floor_eye=clampf(lerpf(floor_eye,h,k),h-.13,h+.16)
	show_kart=r.kart
	if r.kart and driver_view:
		# An unobstructed view at the racer's seated eye level. Retain
		# real steering, tire contacts and sounds. Filter out wheel chatter.
		show_kart=false
		var aim:=Rover.forward(angle_h)
		var incline:=g.height(r.pos+aim*1.47)-g.height(r.pos-aim*.93)
		var lean:=clampf(atan(incline/2.4)*.76,-.39,.42)
		bank_up=lerpf(bank_up,lean*(.18 if manual else 1.),1.-exp(-dt*5.))
		eye=Rover.vector(r.pos,floor_eye+.93)
		direction=ray(angle_h,clampf(angle_v+bank_up,-1.47,1.47))
		lens=clampf((68.+smoothstep(3.,14.,absf(r.speed))*4.)/zoom,20.,85.)
		arm=.0
	elif not r.kart:
		lens=clampf(68./zoom,18.,84.)
		eye=Rover.vector(r.pos,floor_eye+1.61)
		direction=ray(angle_h,angle_v)
	else:
		var fast:=smoothstep(1.,14.,absf(r.speed))
		lens=lerpf(57.,63.,fast)+clampf((1.-zoom)*11.,-7.,6.)
		var center:=Rover.vector(r.pos,floor_eye+.525)
		var chase:=clampf((2.53+.34*fast)/zoom,1.06,4.82)
		var move:=Rover.forward(angle_h)
		# Dampen terrain tilt separately from the mouse. A single rock
		# under one tire should never jerk the horizon.
		var target:=clampf((g.height(r.pos+move*1.65)-g.height(r.pos-move*1.1))*.205,-.19,.19)
		bank_up=lerpf(bank_up,target*(.25 if manual else 1.),1.-exp(-dt*4.7))
		var angle:=clampf(angle_v+bank_up,-1.24,.27)
		# Raise the boom on an uphill bank before retracting it. Recheck
		# the entire ray, including the near plane, after any adjustment.
		var end:=center-ray(angle_h,angle)*chase
		var lift:float=(g.height(Rover.flat(end))+.38-center.y)/chase
		var limit:=-asin(clampf(lift,-.84,.84))
		angle=minf(angle,limit)
		# Discard upward input beyond the ground stop. The next downward
		# motion must move the view immediately, even on a slope.
		if manual and not rear and elevation>limit-bank_up:
			elevation=maxf(limit-bank_up,-1.19)
			pitch=minf(pitch,elevation+.008)
		var front:=g.clear_arm(center,-ray(angle_h,angle),chase)
		var extra:=maxf(.0,angle+.56)*(1.-smoothstep(.83,1.95,front))
		# A narrow tree skimming the camera must not cause a sudden
		# cut to an overhead shot. Soft occluders can pass through the
		# sightline cutaway during the short inward travel of the lens.
		rise=move_toward(rise,extra,dt*(1.6 if extra>rise else .91)) if settled else extra
		angle=clampf(angle-rise,-1.43,.28)
		var look:=ray(angle_h,angle)
		var hard:=g.clear_arm(center,-look,chase,false)
		if hard<1.29:
			# Terrain and solid structures can demand an immediate lift.
			for theta:float in [-.65,-.9,-1.14,-1.36]:
				if theta>=angle:continue
				var trial:=g.clear_arm(center,-ray(angle_h,theta),chase,false)
				if trial>hard+.09:
					hard=trial
					rise+=angle-theta
					angle=theta
					look=ray(angle_h,angle)
					if trial>=1.43:break
		var available:=clampf(g.clear_arm(center,-look,chase),minf(1.71,chase),chase)
		if not settled:arm=available
		else:
			var speed:=4.4 if available<arm else 2.46
			var eased:=lerpf(arm,available,1.-exp(-dt*7.5))
			arm=move_toward(arm,eased,dt*speed)
		arm=minf(arm,hard)
		if arm<.73:
			show_kart=false
			center.y=floor_eye+.93
			look=ray(angle_h,angle_v)
			angle=pitch
			arm=0.
		eye=center-look*arm
		eye.y=maxf(eye.y,g.height(Rover.flat(eye))+.20)
		var ahead:=r.steer*fast*.069 if not manual and not rear else .0
		direction=ray(angle_h+ahead,clampf(angle+.013,-1.465,.53))
	settled=true
