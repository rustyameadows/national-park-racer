extends RefCounted
## Chase spring, orbit, lens and input live together for one driver.
## Neither chase view can steer, move or measure the other view.
const Race:=preload("race.gd")
const Controls:=preload("kart_controls.gd")
var controls:=Controls.new()
var orbit:=preload("explore/lookout.gd").new()
var camera:=Camera3D.new()
var lens:=ShaderMaterial.new()
var slot:=0
var auto_gas:=false
var orbit_blend:=.0
var cam_lane:=.0
var cam_dir:=Vector3.ZERO
var cam_tilt:=.0
var cam_dive:=.0
var cam_low:=false
var crowd:=.0
var boom:=.0
var lowpass:=.0
var surge:=.0

var grip_pulse:=.0
var impact_pulse:=.0
var last_trigger:=-1.

func silence()->void:
	grip_pulse=.0
	impact_pulse=.0
	last_trigger=-1.
	if controls.pad>=0:Input.stop_joy_vibration(controls.pad)

func rumble(race:Race,gear:Array[RefCounted])->void:
	var seat:=race.player(slot)
	var pad:=controls.pad
	if pad<0 or seat.automatic:return
	if seat.finish_rank:
		if last_trigger>=.0:silence()
		return
	grip_pulse*=.80
	impact_pulse*=.82
	for cue in seat.cues:
		match cue:
			"boost","clean_pass":grip_pulse=.42
			"drop","splash","land","bump","tag":impact_pulse=maxf(.35,(race.hit[slot] if slot else race.shock)*.88)
			"gravel","powder","ford":impact_pulse=.22
			"charge1","charge2","charge3":grip_pulse=maxf(grip_pulse,.21)
			"drift1","drift2","drift3":grip_pulse=.10+.075*race.items.drift_level[slot]
			"drift_exit":grip_pulse=.22+.085*race.items.kick_level[slot]
	if race.time-last_trigger<.048:return
	var contact:float=smoothstep(2.,18.,race.speed[slot])*(1.-gear[slot].air)
	var patter:=.5+.5*sin(race.time*43.)
	var weak:=grip_pulse+contact*(.13*race.skid[slot]+.12*race.loose[slot]*patter+.18*race.water[slot])
	var strong:=impact_pulse+contact*(.1*race.bank_depth[slot]+.04*race.brake[slot])
	if weak+strong>.074:
		Input.start_joy_vibration(pad,minf(weak,.72),minf(strong,.85),.064)
		last_trigger=race.time

func reset(race:Race)->void:
	orbit.reset(.0,true)
	orbit_blend=.0
	surge=.0
	camera.h_offset=.0
	cam_lane=race.lane[slot]
	cam_dir=-race.route.frame(race.meters[slot]).z
	cam_tilt=.0
	cam_dive=.0
	crowd=.0
	boom=.0

func sample(race:Race,seat:Race.Seat)->void:
	controls.sample(race.H)
	if not controls.look.is_zero_approx():
		orbit.input(controls.look.x*race.H,controls.look.y*race.H*.82,.0)
	orbit.follow(race.H,.0,absf(race.speed[slot]))
	# Blend into the orbit once. Passing behind the driver again should
	# never pull out to the wide starting-grid or chase view mid-turn.
	var keep_orbit:=orbit.manual or (orbit.recentering and absf(orbit.yaw)>1.25)
	orbit_blend=move_toward(orbit_blend,1. if keep_orbit else .0,race.H*3.25)
	var hop:=controls.take(Controls.SLIDE) or controls.drift
	var reverse:=controls.reversing(race.H,race.speed[slot])
	var pedal:=1. if auto_gas and controls.drive==.0 else controls.drive
	seat.input(pedal,controls.steer,hop,controls.take(Controls.FAST),controls.take(Controls.ACTION),reverse)

func accelerate(race:Race)->void:
	var kit:=race.items
	var bursting:=kit.boost_until[slot]>race.time
	var kicking:=kit.kick_until[slot]>race.time
	var goal:=.0
	if bursting:goal=1.
	elif kicking:goal=.30+.14*kit.kick_level[slot]
	elif maxf(kit.firefly[slot],maxf(kit.wake_until[slot],kit.aurora[slot]))>race.time:goal=.53
	surge=move_toward(surge,goal,.085 if bursting or kicking else .045)

func track(race:Race,field:Array[Node3D])->void:
	var route:=race.route
	var d:=race.meters[slot]
	var path:=race.branch[slot]
	var tangent:Vector3=-route.facing(d+3.,path).z
	var aim:Vector3=(-route.facing(d+.64,path).z).lerp(tangent,.63)
	# Look a little farther into the next corner as the kart gathers speed.
	var preview:=smoothstep(7.,44.,race.speed[slot])
	if preview>.0:aim=aim.lerp(-route.facing(d+6.+4.2*preview,path).z,.22*preview).normalized()
	cam_dir=cam_dir.lerp(aim,.234).normalized()
	cam_tilt=lerpf(cam_tilt,race.corner_g[slot],.071)
	cam_dive=lerpf(cam_dive,race.long_g[slot],.085)
	cam_lane=lerpf(cam_lane,race.lane[slot],.16)
	lowpass=move_toward(lowpass,1. if cam_low else .0,.045)
	var pressure:=.0
	for i in race.DRIVERS:
		if i==slot or not field[i].visible or race.absent(i):continue
		var car:=field[i]
		var rel:=car.position-field[slot].position
		var behind:=-cam_dir.dot(rel)
		var across:=absf(rel.dot(cam_dir.cross(Vector3.UP)))
		# Lift and shorten the boom where an opponent could hide the player.
		var zone:=smoothstep(.48,2.24,behind)*(1.-smoothstep(3.8,6.1,behind))
		pressure=maxf(pressure,zone*(1.-smoothstep(.46,2.08,across)))
	# A critically damped camera stays on the same side of a close pass.
	boom+=(pressure-crowd)*.071-boom*.45
	crowd=clampf(crowd+boom,0.,1.)

func _race_look(race:Race,gear:Array[RefCounted],eye:Vector3,target:Vector3,forward:Vector3)->Vector3:
	# Rotate the chase boom about the kart, never the route or the racer.
	var rear:=controls.rear
	var angle:=PI if rear else orbit.yaw
	var tilt:=.0 if rear else orbit.pitch-orbit.neutral
	var weight:=1. if rear else smoothstep(.0,1.,orbit_blend)
	if weight<.00001:return target
	var pivot:=target.lerp(eye+Vector3.UP*(1.18+race.hop_height[slot]*.45),weight)
	var offset:=camera.position-target
	var road:=Vector3(forward.x,.0,forward.z).normalized()
	# The normal chase camera anticipates a bend. A manual orbit follows
	# the actual kart, including the direction it points during a slide.
	var axis:Vector3=gear[slot].forward.slide(Vector3.UP).normalized()
	if race.items.stagger[slot]>race.time:axis=road
	var radius:=lerpf(offset.length(),5.54-.96*lowpass,weight)
	var bearing:=offset.slide(Vector3.UP).normalized().slerp(-axis,weight).rotated(Vector3.UP,-angle)
	var base:=lerpf(atan2(offset.y,offset.slide(Vector3.UP).length()),.365-.18*lowpass,weight)
	var incline:=clampf(base-tilt,-.085,1.28)
	var position_3d:=pivot+(bearing*cos(incline)+Vector3.UP*sin(incline))*radius
	# Shorten the sideways arm before it enters a fence on the inside
	# of a corner. Let the driver see over the rail at the road edge.
	var outside:=absf(race.lane[slot]+(position_3d-eye).dot(road.cross(Vector3.UP)))
	var clearance:=smoothstep(3.9,6.3,outside)*weight
	position_3d=position_3d.lerp(pivot+(position_3d-pivot)*.85,clearance)
	position_3d.y=maxf(position_3d.y,eye.y+1.04+clearance*1.34)
	camera.position=position_3d
	camera.fov=lerpf(camera.fov,57.,weight)
	return pivot

func render(race:Race,gear:Array[RefCounted],capturing:bool,head:SpotLight3D,amber:SpotLight3D)->void:
	var route:=race.route
	var d:=race.meters[slot]
	var t:=race.time
	var path:=race.branch[slot]
	var bend:float=route.bend(d+2.,path)
	var opening:=1.-smoothstep(.03,3.65,t)
	var aim:=cam_dir
	var right:=aim.cross(Vector3.UP).normalized()
	var up:=Vector3.UP
	var flight:=.0
	if path==2:
		var g:float=route.sample(d,2,4)
		flight=smoothstep(907.,925.,g)*(1.-smoothstep(967.,983.,g))
	var eye:Vector3=route.track(d,path,race.lane[slot])
	var driftback:=clampf(cam_lane-race.lane[slot],-.61,.61)
	var load:Vector3=gear[slot].spring
	var kick:=(race.shock if slot==0 else race.hit[slot])*sin(64.*t)
	var tight:=smoothstep(.49,.93,absf(bend))
	# The high chase view sees over heads, including on straights and in
	# the valleys. Keep a lower cinematic view on Z / D-pad up.
	var high:=1.-lowpass
	var speed_view:=smoothstep(12.,49.,race.speed[slot])
	var radius:=lerpf(5.08,6.12+.16*speed_view,high)-.44*crowd+.66*flight+1.87*opening+.22*surge
	var height:=lerpf(1.78,3.53+.16*speed_view,high)+.64*crowd+.71*opening+.34*tight+.32*flight+.045*cam_dive+.021*kick
	if race.partner:
		# The next row sits only 3.4 m behind the driver. Start between
		# those rows so the following character cannot fill the frame.
		radius-=2.56*opening
		height+=.28*opening
	var trail:=-aim
	trail.y*=lerpf(.87,.73,high)*(1.-.8*flight)
	var wall:=eye+trail.normalized()*radius+right*(driftback-.37*cam_tilt+.37*opening+.033*kick)
	var earlier:Vector3=route.track(d-radius,path,cam_lane)
	var around:=eye+(earlier-eye).normalized()*radius
	camera.position=wall.lerp(around,.36*tight*(1.-flight))+up*height
	camera.fov=49.85+1.12*high+3.1*crowd+2.85*tight+3.5*surge+2.46*opening+1.35*lowpass+2.1*flight
	var target:=eye+up*(lerpf(1.46,2.16,high)+.16*tight-.32*flight+lerpf(-.16,.21,high)*crowd-load.x*.26+.31*race.hop_height[slot])
	target+=aim*(.44*tight+.35*speed_view*high)+right*(.32*bend+.15*driftback)
	# Keep the horizon visible while the camera pulls back towards the road.
	# Smooth the speed cue so tapping either pedal cannot flick the lens.
	var tow:=race.out_time[slot]
	if tow>.0:
		var home:Vector3=route.track(d,0,.0)
		var swing:=smoothstep(.0,.37,race.TOW_TIME-tow)
		var center:=1.-smoothstep(.0,.64,tow)
		var side:=signf(race.lane[slot])
		var overlook:=home+trail*6.8+up*5.5+right*side*3.3
		camera.position=camera.position.lerp(overlook,swing).lerp(home+trail*radius+up*height,center)
		target=target.lerp(eye+right*side*1.27-up*.87,swing).lerp(home+up*lerpf(1.46,2.16,high),center)
	if tow<.0:
		var drop:=1.-smoothstep(.0,.37,tow+race.REJOIN)
		target.y+=drop*.12
		camera.position.y+=drop*.12
	camera.fov+=3.8*smoothstep(12.,49.,race.speed[slot])-.81*cam_dive
	if is_zero_approx(tow) and not capturing:target=_race_look(race,gear,eye,target,aim)
	# A narrower frame needs room on both sides of the kart to see
	# a competitor or the inside of the next bend.
	if race.partner:camera.fov+=8.5
	camera.look_at(target,up)
	camera.basis=camera.basis*Basis(Vector3.BACK,-.035*cam_tilt+.016*opening+.005*kick)
	head.position=eye+up*1.27+aim*.86
	head.look_at(eye+aim*10.-up*1.35)
	amber.position=eye+up*4.-aim*3.55+right*1.65
	amber.look_at(eye+up*.58)
	if lens.shader:lens.set_shader_parameter("pace",smoothstep(3.,48.,race.speed[slot])+.73*surge)

func portrait(race:Race,car:Node3D,elapsed:float)->void:
	var s:float=-1. if race.lane[slot]>.0 else 1.
	var road:Basis=race.route.facing(race.meters[slot],race.branch[slot])
	var dolly:=smoothstep(.0,3.,elapsed)
	var angle:=s*(.61-.19*dolly)
	var axis:Vector3=road*Vector3(sin(angle),0.,-cos(angle))
	var eye:=car.global_position+Vector3.UP*1.13
	camera.position=eye+axis*(5.8-.47*dolly)+Vector3.UP*(.64+.4*dolly)
	camera.look_at(eye)
	camera.fov=55.
	if lens.shader:lens.set_shader_parameter("pace",.0)
