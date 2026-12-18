extends RefCounted
## Ground cues in Explore use rear hubs on the actual contact plane.
## There is no simulated lap, race clock, or array of imaginary rivals.
const Rover=preload("rover.gd")
const STEP:=1./60.
var host:Node3D
var r:Rover
var last:=PackedVector3Array()
var rng:=RandomNumberGenerator.new()
var kicks:=Vector2.ZERO
var grit:=Vector2.ZERO
var elapsed:=.0
var earlier:=.0
var weather_cell:=Vector2i(-9999,-9999)
var weather_kind:=-1
var squares:={}
var splash:=false
var _touch:=-10.
var _soak:=-10.
var _arrival:=-10.
var _pressure:=.0

func _init(stage:Node3D,player:Rover)->void:
	host=stage
	r=player
	rng.seed=12048
	last.resize(2)
	host.ruts.multimesh.custom_aabb=AABB(Vector3(-2080.,-360.,-2080.),Vector3(4160.,2720.,4160.))
	host.head.spot_range=38.
	host.head.spot_angle=32.
	host.head.spot_angle_attenuation=1.6
	host.head.light_color=Color("ffdfa8")
	host.head.light_specular=.39
	host.amber.spot_range=9.8
	host.amber.spot_angle=48.
	host.amber.light_color=Color("ffe3ab")
	clear()

func clear()->void:
	last.fill(Vector3.INF)
	host.dust.reset()
	host.ruts.reset()
	earlier=-1.
	elapsed=.0
	kicks=Vector2.ZERO
	grit=Vector2.ZERO
	splash=false
	_arrival=-10.
	_pressure=.0

func _beam(eye:Camera3D)->void:
	host.head.light_energy=.0
	host.amber.light_energy=.0
	if not host.night:return
	var light:SpotLight3D=host.head
	if r.kart:
		light.light_energy=7.8
		light.position=Rover.vector(r.pos,r.floor_y+.38)*r.ground.scale_m-r.stance.z*.67
		light.look_at(light.position-r.stance.z*10.-r.stance.y*1.17)
		host.amber.light_energy=1.68
		host.amber.position=eye.position+Vector3.UP*1.25
		host.amber.look_at(Rover.vector(r.pos,r.floor_y+.29)*r.ground.scale_m,eye.basis.y)
	else:
		light.light_energy=5.6
		light.position=eye.position-eye.basis.y*.23
		light.basis=eye.basis

# Anchor rain and ground-level weather to stable world cells around the
# visitor. Replace only the strips that scroll into range.
func _ground_weather(pivot:Vector2,active:bool)->void:
	var weather:Node3D=host.forecast
	weather._flakes.material_override.set_shader_parameter("motion",Rover.vector(r.velocity,0.)*r.ground.scale_m if active else Vector3.ZERO)
	if weather._litter.visible:
		weather._litter.material_override.set_shader_parameter("driver",Rover.vector(r.pos,r.floor_y)*r.ground.scale_m)
		weather._litter.material_override.set_shader_parameter("power",smoothstep(1.,12.,absf(r.speed)) if active else .0)
	if not (weather._impact.visible or weather._banks.visible or weather._litter.visible):return
	var cell:=Vector2i((pivot/3.).floor())
	if cell==weather_cell and weather_kind==host.weather:return
	weather_cell=cell
	weather_kind=host.weather
	for layer:MultiMeshInstance3D in [weather._impact,weather._banks,weather._litter]:
		if not layer.visible:continue
		var mm:=layer.multimesh
		var ring:=41 if layer==weather._impact else 14 if layer==weather._banks else 26
		ring=mini(ring,floori(sqrt(mm.instance_count)))
		mm.visible_instance_count=ring*ring
		var pitch:=1.32 if layer==weather._impact else 11. if layer==weather._banks else 1.66
		var center:=Vector2i((pivot/pitch).floor())
		var old:Rect2i=squares.get(layer,Rect2i())
		var square:=Rect2i(center-Vector2i.ONE*(ring/2),Vector2i.ONE*ring)
		if square==old:continue
		squares[layer]=square
		var scatter:=RandomNumberGenerator.new()
		for j in ring:
			for i in ring:
				var k:=square.position+Vector2i(i,j)
				if old.has_point(k):continue
				var idx:=posmod(k.x,ring)+posmod(k.y,ring)*ring
				scatter.seed=hash(k)
				var p:=(Vector2(k)+Vector2(scatter.randf(),scatter.randf()))*pitch
				p=r.ground.edge(p,.1)
				var y:=r.ground.height(p)
				var axes:=Basis(Vector3.UP,scatter.randf()*TAU)
				var point:=Rover.vector(p,y+.02)*r.ground.scale_m
				mm.set_instance_transform(idx,Transform3D(axes,point))

func _strip(index:int,point:Vector3,t:float,loose:float)->void:
	var tracks:Node3D=host.ruts
	var p:=point+r.stance.y*.012
	var prev:Vector3=tracks.last[index]
	if not prev.is_finite() or p.distance_squared_to(prev)>1.9:
		tracks.last[index]=p
		return
	var delta:=p-prev
	if delta.length_squared()<.0064:return
	if r.surface!=4 and (loose>.0 or r.skid>.32 or r.brake>.25):
		var rub:=clampf(.72*r.skid+.32*loose+.34*r.brake,.0,1.)
		var across:=r.stance.y.cross(delta).normalized()*(.142+.091*rub)
		tracks.stripe((p+prev)*.5,across,delta,t,.074+.31*rub,rub,host.night)
	tracks.last[index]=p

func _kick(index:int,p:Vector3,t:float,loose:float)->void:
	var pace:=smoothstep(.45,9.,absf(r.speed))
	if loose<.01 or pace<.05:return
	var force:=minf(1.,pace*.65+.6*r.skid+.35*r.brake)*loose
	var x:=-1. if index==0 else 1.
	var clouds=host.dust.powder
	var stones=host.dust.stones
	kicks[index]+=STEP*(12.+force*21.)*pace
	grit[index]+=STEP*(3.+force*31.)*pace
	var gain:=.98 if host.code=="JOTR" else .44
	while kicks[index]>=1.:
		kicks[index]-=1.
		var v:=Vector3(x*rng.randf_range(.35,1.24)+r.skid*r.steer*.76,1.1+force*rng.randf_range(.59,1.23),rng.randf_range(-.4,1.8))
		var weight:float=(.073+.26*force)*gain
		var fine:=rng.randf()<.23
		clouds.launch(t,p,r.stance,v,force,weight*(.5 if fine else 1.),float(fine),rng.randf())
	while grit[index]>=1.:
		grit[index]-=1.
		var v:=Vector3(x*rng.randf_range(.27,1.51),(.78+force*2.8)*rng.randf_range(.33,1.22),rng.randf_range(.17,2.72))
		stones.launch(t,p,r.stance,v,rng.randf_range(.007,.018)*(.75+force*.52),1.,0.,rng.randf())

func _contact_burst(t:float,loose:float)->void:
	# Split a single touchdown across all four tires. Keep the dirt low
	# beneath the kart and throw loose grit outwards, clear of the driver.
	var force:=r.air.force
	if r.last_splash>_soak:
		_soak=r.last_splash
		force=1.
	_touch=r.air.last_landing
	_arrival=t
	_pressure=force
	if r.surface==4 or r.returns.waiting>.0 or host.ruts.wet or host.ruts.blizzard:return
	if loose<=.0 or force<.16:return
	var gain:=loose*(1. if host.code=="JOTR" else .72)
	for j in 4:
		var p:=r.contacts[j]*r.ground.scale_m
		var x:=-1. if j%2==0 else 1.
		for k in ceili(2.+force*6.):
			var v:=Vector3(x*rng.randf_range(.6,2.65),rng.randf_range(.78,2.7),rng.randf_range(-.9,1.98))
			v*=.56+.74*force
			if k%2==0:
				host.dust.powder.launch(t,p,r.stance,v,.46+.54*force,(.14+.20*force)*gain,float(k>3),rng.randf())
			host.dust.stones.launch(t,p,r.stance,v*1.42,rng.randf_range(.008,.023),1.,.0,rng.randf())

func _record(t:float,a:Vector3,b:Vector3,loose:float)->void:
	var tracks:Node3D=host.ruts
	var shallow:=r.surface==4 or r.last_splash>r.time-.43
	if shallow:tracks.spray_until=t+.42
	if not shallow and not tracks.wet and not tracks.blizzard:
		if absf(r.speed)>.45:
			_kick(0,a,t,loose)
			_kick(1,b,t,loose)
	if not tracks.wet and not tracks.blizzard and tracks.spray_until<t:return
	tracks.latest=(tracks.latest+1)%tracks.HISTORY
	var id:int=tracks.latest*12
	var impact:=_pressure*(1.-smoothstep(.025,.145,t-_arrival))
	var pump:=.55+.4*r.skid+.25*r.brake+impact*1.16
	var active:bool=(shallow or tracks.wet or tracks.blizzard) and not r.air.active
	var axis:=r.stance.z*(-1. if r.speed<-.1 else 1.)
	var pressure:=maxf(impact*18.,absf(r.speed)*r.ground.scale_m)
	tracks.axle[id]=Vector4(axis.x,axis.y,axis.z,pressure if active else 0.)
	tracks.left[id]=Vector4(a.x,a.y,a.z,pump)
	tracks.right[id]=Vector4(b.x,b.y,b.z,pump)

func _spray(t:float)->void:
	var tracks:Node3D=host.ruts
	var weather:Node3D=host.forecast
	var mist:MultiMeshInstance3D=weather._spray
	mist.visible=tracks.wet or tracks.blizzard or tracks.spray_until>t
	splash=mist.visible
	if not splash:return
	mist.multimesh.visible_instance_count=340
	var mat:ShaderMaterial=mist.material_override
	mat.set_shader_parameter("sec",t)
	mat.set_shader_parameter("latest",tracks.latest)
	mat.set_shader_parameter("left_patch",tracks.left)
	mat.set_shader_parameter("right_patch",tracks.right)
	mat.set_shader_parameter("axle_back",tracks.axle)

func present(t:float,active:bool,eye:Camera3D)->void:
	_ground_weather(r.pos if active else Rover.flat(eye.position)/r.ground.scale_m,active)
	if not active:
		host.head.light_energy=.0
		host.amber.light_energy=.0
		return
	_beam(eye)
	if not r.kart:return
	if r.air.active or (r.returns.waiting>.0 and r.returns.reason!="Water"):
		# Already airborne debris keeps moving. Neither rear tire can
		# emit particles or bridge the gap with a stripe until touchdown.
		host.ruts.last[0]=Vector3.INF
		host.ruts.last[1]=Vector3.INF
		# Age the spray history with empty contacts while aloft. Otherwise
		# the last wet tire patch continues to spray for the whole flight.
		if earlier>=.0:
			elapsed+=clampf(t-earlier,.0,.125)
			while elapsed>=STEP-1.e-8:
				elapsed-=STEP
				host.ruts.latest=(host.ruts.latest+1)%host.ruts.HISTORY
				host.ruts.axle[host.ruts.latest*12]=Vector4.ZERO
		earlier=t
		last.fill(Vector3.INF)
		host.ruts.pose(t)
		host.dust.pose(t,host.field,eye)
		_spray(t)
		return
	var a:=r.contacts[0]*r.ground.scale_m
	var b:=r.contacts[1]*r.ground.scale_m
	if earlier<0. or not last[0].is_finite():
		last[0]=a
		last[1]=b
		earlier=t
	var dt:=clampf(t-earlier,.0,.125)
	earlier=t
	var loose:=.0
	if r.surface==0:loose=1. if host.code=="JOTR" else .67
	elif r.surface==6:loose=.66
	elif r.surface==1 and host.code!="YOSE":loose=.81
	if r.air.last_landing>_touch or r.last_splash>_soak:
		_contact_burst(t,loose)
	elapsed+=dt
	while elapsed>=STEP-1.e-8:
		elapsed-=STEP
		var u:=clampf(1.-elapsed/maxf(.00001,dt),.0,1.)
		_record(t-elapsed,last[0].lerp(a,u),last[1].lerp(b,u),loose)
	last[0]=a
	last[1]=b
	_strip(0,a,t,loose)
	_strip(1,b,t,loose)
	host.ruts.pose(t)
	host.dust.pose(t,host.field,eye)
	_spray(t)
