extends RefCounted
## One independent four-patch solve per kart. The lower frame follows the
## road. The body and driver above it have their own inertia.
const H:=1./60.
const X:=[-.728,.728,-.663,.663]
const Z:=[.748,.748,-.78,-.78]
const R:=[.334,.334,.297,.297]
var spins:=PackedFloat32Array([0.,0.,0.,0.])
var stroke:=PackedFloat32Array([0.,0.,0.,0.])
var patches:=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var last:=PackedVector3Array()
var last_pos:=Vector3.ZERO
var at_rest:=true
var angle:=Vector2.ZERO
var last_y:=.0
var velocity:=Vector3.ZERO
var spring:=Vector3.ZERO
var odo:=.0
var air:=.0
var grime:=.0
var tire_error:=.0
var compress_peak:=.0
var last_hit:=.0
var last_land:=.0
var ground:=Vector3.ZERO
var forward:=Vector3.FORWARD

func update(car:Node3D,i:int,route:RefCounted,r:RefCounted,tread:RefCounted)->void:
	var d:float=r.meters[i]
	var lane:float=r.lane[i]
	var path:int=r.branch[i]
	var basis:Basis=route.facing(d,path)*Basis(Vector3.UP,-r.slip[i])
	var pos:Vector3=route.track(d,path,lane)
	var in_jump:bool=path==2 and fposmod(d,r.total)>r.flyout and fposmod(d,r.total)<r.touchdown
	var height:float=r.hop_height[i]
	air=clampf(r.air_height[i]/.27,.0,1.)
	var dy:=.0
	for k in 4:
		var p:Vector3=pos+basis.x*X[k]+basis.z*Z[k]
		if not in_jump:p.y=tread.surface(p)
		patches[k]=p
		dy+=p.y*.25
	# Fit the carrier to the average contact plane first. Any remaining
	# diagonal twist is taken up by the four individual wishbones.
	var across:=((patches[1]-patches[0])+(patches[3]-patches[2])).normalized()
	var back:=(patches[0]+patches[1]-patches[2]-patches[3]).normalized()
	var up:=back.cross(across).normalized()
	var local:=basis.inverse()*up
	var desired:=Vector2(atan2(local.z,local.y),atan2(-local.x,local.y))
	var filtered:=desired if at_rest else angle.lerp(desired,.44)
	angle=filtered.limit_length(.126)
	basis=basis*Basis(Vector3.RIGHT,angle.x)*Basis(Vector3.BACK,angle.y)
	var change:=dy+.016*basis.z.y-pos.y
	ground=pos+Vector3.UP*change
	var roll:float=.069*r.corner_g[i]-.049*r.hit[i]*r.impact_side[i]
	var pitch:float=.059*r.long_g[i]
	var heave:float=.003*r.speed[i]/38.-.025*air
	var travel:=.0
	if not at_rest:
		travel=pos.distance_to(last_pos)
		# Let the road move beneath the body instead of gluing the cabin
		# to every ripple sampled by the wheel probes.
		heave+=clampf((change-last_y)*2.28,-.061,.061)
	if r.landing[i]>last_land+.22:velocity.x+=r.landing[i]*2.22
	if r.hit[i]>last_hit+.06:
		velocity.x+=r.hit[i]*.84
		velocity.y-=.83*r.hit[i]*r.impact_side[i]
		velocity.z-=.37*r.hit[i]
	if r.time<r.countdown:
		heave=.016*smoothstep(r.countdown-.72,r.countdown,r.time)+.002*sin(i+r.time*46.)
	velocity+=H*((Vector3(heave,roll,pitch)-spring)*Vector3(429.,195.,228.)-velocity*Vector3(19.2,14.9,15.12))
	spring+=H*velocity
	spring.x=clampf(spring.x,-.042,.084)
	compress_peak=maxf(compress_peak,spring.x)
	odo+=travel
	grime=clampf(grime+travel*(.00039+.0011*r.loose[i]),.0,.83)
	forward=-basis.z
	var normal:=basis.y
	var supported:=0
	for k in 4:
		var plane:Vector3=ground+basis.x*X[k]+basis.z*Z[k]
		# The wheel moves in its upright's local Y. An extra probe at
		# the updated horizontal coordinate keeps a banked tire seated.
		var off:float=(patches[k].y-plane.y)/maxf(.6,normal.y)
		if not in_jump:
			var y:float=tread.support_height(plane+normal*off)
			if is_finite(y):
				off=(y-plane.y)/maxf(.6,normal.y)
				if height<=0.:supported|=1<<k
		else:off=.0
		patches[k]=plane+normal*off
		stroke[k]=off-.003-.038*air
		if not at_rest and travel>0.:
			var motion:=patches[k]-last[k]
			var drive:=forward
			if k>=2:drive=forward.rotated(normal,-r.wheel[i]*.26)
			var distance:=motion.dot(drive)
			if r.air_height[i]>.02:distance=r.speed[i]*H
			if k<2:distance*=1.+.115*r.skid[i]+.051*r.loose[i]
			distance*=1.-.22*r.brake[i]
			spins[k]=fposmod(spins[k]-distance/R[k],TAU)
	car.contacts=patches
	car.support_mask=supported
	car.position=ground+Vector3.UP*height
	car.basis=basis
	car.ride(r.time,odo,r.wheel[i],spring.x,spring.y,spring.z,air,r.hit[i]*r.impact_side[i],r.brake[i],r.speed[i],grime,stroke,spins)
	last_pos=pos
	last_y=change
	last_land=r.landing[i]
	last_hit=r.hit[i]
	last=patches.duplicate()
	at_rest=false
