extends Node3D
## Keep the simulated distance frozen during a spill. Only the rendered
## carrier goes over the lip. A short mint halo marks contact-free karts.
const V:=preload("verges.gd")
var halos:Array[MeshInstance3D]=[]
var sprays:Array[GPUParticles3D]=[]
var splashed:=PackedByteArray()
var shown_until:=PackedFloat64Array()

func build()->void:
	var ring:=TorusMesh.new()
	ring.inner_radius=1.21
	ring.outer_radius=1.275
	ring.rings=48
	ring.ring_segments=6
	var mint:=StandardMaterial3D.new()
	mint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mint.albedo_color=Color("74fbd9")
	mint.emission_enabled=true
	mint.emission=Color("3cbdc3")
	ring.material=mint
	var droplet:=SphereMesh.new()
	droplet.radius=.052
	droplet.height=.173
	droplet.radial_segments=5
	droplet.rings=3
	var foam:=StandardMaterial3D.new()
	foam.albedo_color=Color("bdf3ff")
	foam.roughness=.18
	foam.emission_enabled=true
	foam.emission=Color("4596b1")
	droplet.material=foam
	var fan:=ParticleProcessMaterial.new()
	fan.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_RING
	fan.emission_ring_axis=Vector3.UP
	fan.emission_ring_radius=1.12
	fan.emission_ring_inner_radius=.58
	fan.emission_ring_height=.11
	fan.direction=Vector3.UP
	fan.spread=39.
	fan.initial_velocity_min=4.
	fan.initial_velocity_max=10.
	fan.particle_flag_align_y=true
	fan.gravity=Vector3.DOWN*24.
	fan.scale_min=.32
	fan.scale_max=1.64
	for i in 12:
		var halo:=MeshInstance3D.new()
		halo.mesh=ring
		halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(halo)
		halos.append(halo)
		var jets:=GPUParticles3D.new()
		jets.emitting=false
		jets.one_shot=true
		jets.explosiveness=.82
		jets.lifetime=.68
		jets.amount=184
		jets.local_coords=false
		jets.visibility_aabb=AABB(Vector3(-5,-2,-5),Vector3(10,7,10))
		jets.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jets.process_material=fan
		jets.draw_pass_1=droplet
		add_child(jets)
		sprays.append(jets)
	splashed.resize(12)
	shown_until.resize(12)
	reset()

func reset()->void:
	splashed.fill(0)
	for jets in sprays:
		jets.emitting=false
		jets.visible=false
	for halo in halos:halo.visible=false

func tick(t:float)->void:
	for i in halos.size():
		if halos[i].visible and shown_until[i]<t:halos[i].visible=false

func pose(r:RefCounted,car:Node3D,rig:RefCounted,i:int)->void:
	var remaining:float=r.out_time[i]
	var halo:=halos[i]
	if remaining<.0:
		splashed[i]=0
		halo.visible=true
		shown_until[i]=r.time+r.H*.9
		halo.position=rig.ground+car.basis.y*(.086+.069*(1.+sin(17.*r.time)))
		halo.basis=car.basis.scaled_local(Vector3(1.,1.,1.26))
		var lift:=1.-smoothstep(.0,.33,r.REJOIN+remaining)
		car.position.y+=lift*.96
		if lift>.0:
			rig.air=lift
			car.support_mask=0
		return
	halo.visible=false
	var age:float=r.TOW_TIME-remaining
	if age<r.H:splashed[i]=0
	var side:=signf(r.lane[i])
	var axes:Basis=r.route.facing(r.meters[i],0)
	var water:bool=r.edge[i]==V.WATER
	var over:=side*minf(3.3,5.95*age)
	var position_at_lip:Vector3=r.route.point(r.meters[i],r.lane[i])-Vector3.UP*.08
	car.position=position_at_lip+axes.x*over-axes.z*minf(3.5,5.5*age)
	car.position.y-=12.75*age*age
	car.basis=axes*Basis(Vector3.BACK,-side*age*1.32)*Basis(Vector3.RIGHT,-age*.45)
	rig.air=1.
	rig.at_rest=true
	car.support_mask=0
	if water:
		var level:float=r.route.water
		if car.position.y<=level+.12 and not splashed[i]:
			splashed[i]=1
			sprays[i].position=Vector3(car.position.x,level+.08,car.position.z)
			sprays[i].visible=true
			sprays[i].restart()
		car.visible=car.position.y>level-2.35
	else:car.visible=age<.72
