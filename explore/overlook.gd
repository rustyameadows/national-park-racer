extends RefCounted
## Detached sightseeing camera in local terrain metres. It has no reference
## to the parked rover, the path or the tour clock.
const Ground=preload("ground.gd")
const Rover=preload("rover.gd")
const Lookout=preload("lookout.gd")
const LOW:=1.42
const HIGH:=126.
const EDGE:=1.2
var g:Ground
var point:=Vector2.ZERO
var level:=.0
var velocity:=Vector2.ZERO
var climb:=.0
var yaw:=.0
var desired:=.0
var pitch:=.0
var elevation:=.0
var zoom:=1.
var scale:=1.
var altitude:=.0
var lift:=.0
var eye:=Vector3.ZERO
var direction:=Vector3.FORWARD
var target:=Vector2.INF
var landing:=Vector2.INF
var radius:=.42
var low_fog:=.0
var mist:=.0

func _init(terrain:Ground,from:Vector3,look:Vector3,driving:bool)->void:
	g=terrain
	point=g.edge(Rover.flat(from),EDGE)
	level=maxf(from.y,g.flight_floor(point,LOW))
	yaw=Rover.angle(Rover.flat(look))
	desired=yaw
	pitch=asin(clampf(look.y,-.999,.999))
	# Ease out of the canopy. Input can interrupt the rise at any time.
	elevation=-.58
	lift=16. if g.code=="JOTR" else 46. if g.code=="OLYM" else 32.
	if not driving:radius=.27
	_frame()

func input(x:float,y:float,z:float)->void:
	var ratio:=maxf(1.,scale)
	desired=wrapf(desired+x/ratio,-PI,PI)
	elevation=clampf(elevation+y/ratio,-1.56,1.44)
	scale=clampf(scale*exp(z),.80,4.6)

func read_light(env:Environment)->void:
	low_fog=env.fog_density
	mist=env.volumetric_fog_density

func atmosphere(env:Environment,restore:=false)->void:
	# The Hoh's ground haze sits among the trunks. Ease it back high
	# above them and restore the precise ground settings after landing.
	if g.code!="OLYM":return
	var t:=.0 if restore else smoothstep(11.,55.,altitude)
	env.fog_density=low_fog*(1.-.55*t)
	env.volumetric_fog_density=mist*(1.-.72*t)

func reset(facing:float)->void:
	desired=facing
	elevation=-.58
	scale=1.

func step(dt:float,stick:Vector2,vertical:float,fast:bool)->void:
	var response:=1.-exp(-dt*23.)
	yaw=lerp_angle(yaw,desired,response)
	pitch=lerpf(pitch,elevation,1.-exp(-dt*(4.1 if lift>.0 else 22.)))
	zoom=lerpf(zoom,scale,1.-exp(-dt*14.))
	var forward:=Rover.forward(yaw)
	var right:=Vector2(-forward.y,forward.x)
	var top:=lerpf(5.8,18.,smoothstep(2.,33.,altitude)) if not fast else 48.
	var aim:=(forward*stick.y+right*stick.x).limit_length()*top/sqrt(maxf(1.,zoom))
	velocity=velocity.lerp(aim,1.-exp(-dt*(11. if aim.is_zero_approx() else 7.4)))
	if velocity.length_squared()<.0004:velocity=Vector2.ZERO
	if absf(vertical)>.001:lift=.0
	var speed:=vertical*(28. if fast else 10.5)
	if lift>.0:
		speed=minf(27.,lift*4.4)
		lift=maxf(.0,lift-dt*speed)
		if lift<.05:lift=.0
	climb=lerpf(climb,speed,1.-exp(-dt*11.))
	if absf(climb)<.01:climb=.0
	point=g.edge(point+velocity*dt,EDGE)
	var floor_y:=g.flight_floor(point,LOW)
	# Keep the horizon steady over undulating ground. Start lifting a
	# little before a rising slope, without hugging every terrain sample.
	var ahead:=floor_y
	for j in 3:
		var at:=g.edge(point+velocity*(.073*(j+1)),EDGE)
		ahead=maxf(ahead,g.flight_floor(at,LOW)-.48*j)
	level+=climb*dt
	level+=maxf(.0,ahead-level)*(1.-exp(-dt*11.))
	level=clampf(level,floor_y,g.height(point)+HIGH)
	_frame()

func _frame()->void:
	eye=Rover.vector(point,level)
	direction=Lookout.ray(yaw,pitch)
	altitude=level-g.height(point)
	target=_ground_point()
	landing=g.landing(target,radius,true) if target.is_finite() else Vector2.INF

func _ground_point()->Vector2:
	# Cast through the centre of the view against the same triangles as
	# the wheels. A distant mountainside outside the map is never a target.
	var start:=.0
	var d:=.65
	while d<=420.:
		var v:=eye+direction*d
		var p:=Rover.flat(v)
		if g.gap(p)<EDGE:return Vector2.INF
		var clearance:=v.y-g.height(p)
		if clearance<=.0:
			for i in 9:
				var mid:=(start+d)*.5
				var q:=eye+direction*mid
				if q.y>g.height(Rover.flat(q)):start=mid
				else:d=mid
			return Rover.flat(eye+direction*d)
		start=d
		d+=clampf(clearance*.31,.32,3.2)
	return Vector2.INF
