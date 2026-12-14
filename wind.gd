extends Node3D
## A streamer of sand curls across the shortcut while the gust is active.
var cloud:=MultiMesh.new()
var slip:=MultiMesh.new()
var follower:RefCounted
var host:Node3D
var pad:=0.
var origin:Vector3
var across:Basis
var intensity:=0.

func build(route:RefCounted)->void:
	follower=route
	host=get_parent().get_parent()
	pad=route.chain(924.)
	origin=route.axis(pad,2)
	across=route.facing(pad,2)
	for m:MultiMesh in [cloud,slip]:
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.mesh=SphereMesh.new()
		m.mesh.radial_segments=6
		m.mesh.rings=3
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color("ffcd77" if m==cloud else "a4f5ea")
		mat.emission_enabled=true
		mat.emission=mat.albedo_color
		mat.emission_energy_multiplier=.62
		m.mesh.material=mat
		m.instance_count=165 if m==cloud else 36
		var item:=MultiMeshInstance3D.new()
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.multimesh=m
		add_child(item)

func animate(sec:float)->void:
	var d:float=fposmod(host.race.meters[0],follower.length)
	visible=d>pad-200. and d<pad+138.
	if not visible:return
	intensity=clampf((3.1-host.race.window)*4.5,0.,1.)*smoothstep(.0,.14,host.race.window)
	for m:MultiMesh in [cloud,slip]:
		for i in m.instance_count:
			var a:=float(i)*.6157
			var u:=fposmod(sec*(.77+.15*sin(a))+a,1.)
			var side:=sin(a*17.41)
			var v:=.5+.5*cos(i*51.7)
			var sideway:=-5.1+u*10.2
			var lift:=u*u*(4.+2.1*v)+.6*sin(TAU*u+side)
			var p:=origin+across*Vector3(sideway,.46+v+lift,-1.55+8.*side-u*6.)
			var k:=.005+sin(PI*u)*(.014+v*.017)*intensity
			var scale:=Vector3(k*1.81,k,k)
			if m==slip:
				p=origin+across*Vector3(3.63*signf(side)+.52*sin(6.*u+a),u*u*7.9,4.*v-u*10.)
				scale=Vector3(.01,.013,.39+.14*v)*sin(PI*u)*intensity+Vector3.ONE*.0001
			var rot:=Basis(Vector3.RIGHT,u*.99) if m==slip else Basis(Vector3.BACK,u*.91)
			m.set_instance_transform(i,Transform3D(across*rot*Basis.from_scale(scale),p))
