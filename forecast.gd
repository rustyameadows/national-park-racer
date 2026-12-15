extends Node3D
## Local weather uses the race clock. The same wind field, rain impacts and
## spray are visible in a single captured frame and during live driving.
const SIGNATURE:={
	"GRSM":"Leaf fall", "YOSE":"Sun shower", "ACAD":"Sea fog",
	"REDW":"Forest mist", "ROMO":"Snow", "YELL":"Steam",
	"MORA":"Snow", "OLYM":"Rain", "WHSA":"Gypsum drift",
	"LAVO":"Lake mist", "SUCR":"Cinder gusts", "JOTR":"Sand gusts", "BRCA":"Snow"
}

static func mode(code:String,weather:int)->String:
	match weather:
		1:return SIGNATURE.get(code,"Fair")
		2:return "Rain"
		3:return "Snow"
	return "Fair"

var _stage:Node3D
var _cover:=ShaderMaterial.new()
var _original:Material
var _flakes:MultiMeshInstance3D
var _banks:MultiMeshInstance3D
var _spray:MultiMeshInstance3D
var _impact:MultiMeshInstance3D
var _leaves:MultiMeshInstance3D
var _litter:MultiMeshInstance3D
var _wet:=false
var _powder:=false

func _layer(title:String,shader:Shader,mesh:Mesh,count:int)->MultiMeshInstance3D:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh
	batch.instance_count=count
	# Shader-generated motion uses world coordinates, including the tops
	# of the steepest ascents. No per-frame instance transform uploads.
	batch.custom_aabb=AABB(Vector3(-4096.,-4096.,-4096.),Vector3(8192.,8192.,8192.))
	var node:=MultiMeshInstance3D.new()
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	node.material_override=mat
	node.multimesh=batch
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.name=title
	add_child(node)
	return node

func build(stage:Node3D,grain:ImageTexture)->void:
	_stage=stage
	_cover.shader=preload("forecast_clouds.gdshader")
	_cover.set_shader_parameter("grain",grain)
	var quad:=QuadMesh.new()
	_flakes=_layer("Drifting grains",preload("forecast_weather.gdshader"),quad,27600)
	_leaves=_layer("Maple leaves",preload("forecast_maple.gdshader"),_maple(),1240)
	_spray=_layer("Wheel spray",preload("forecast_spray.gdshader"),quad,12*340)
	if not stage.get("trail"):stage.ruts.connect_surface(stage.route_props._cork)
	_spray.material_override.set_shader_parameter("soil",grain)
	var length:float=stage.route.length
	_litter=_layer("Leaf litter",preload("forecast_maple.gdshader"),_leaves.multimesh.mesh,ceili(length/.88))
	_litter.material_override.set_shader_parameter("carpet",true)
	_banks=_layer("Banks of mist",preload("forecast_mist.gdshader"),quad,ceili(length/4.8))
	_banks.material_override.set_shader_parameter("grain",grain)
	_banks.material_override.render_priority=-2
	_impact=_layer("Raindrop splashes",preload("forecast_splash.gdshader"),quad,ceili(length/.225))
	_impact.material_override.set_shader_parameter("soil",grain)
	var rng:=RandomNumberGenerator.new()
	rng.seed=22469
	for layer:MultiMeshInstance3D in [_banks,_impact,_litter]:
		var n:=layer.multimesh.instance_count
		for i in n:
			var d:=length*(i+rng.randf())/n
			var axes:Basis=stage.route.frame(d)
			var x:=rng.randf_range(-5.16,5.16)
			if layer==_banks:x=(2.2+11.*rng.randf())*(-1. if i%2 else 1.)
			var p:Vector3=stage.route.point(d,x)
			if layer==_litter:
				x=(1.24+4.05*sqrt(rng.randf()))*(-1. if i%2 else 1.)
				p=stage.route.point(d,x)
			if stage.get("trail") and layer!=_banks:
				p=stage.trail.at(stage.trail.meters(d))+Vector3.UP*.04
			elif layer!=_banks:
				p.y=stage.route_props.tread.surface(p)+.021
			layer.multimesh.set_instance_transform(i,Transform3D(axes,p))

# A folded, pointed maple blade with a narrow stem, paired lobes and
# alternating facets. Each leaf rotates about both its stem and midrib.
func _maple()->ArrayMesh:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline:=[Vector2(0.,1.),Vector2(.163,.599),Vector2(.394,.715),
		Vector2(.31,.185),Vector2(.531,.39),Vector2(.603,.214),
		Vector2(.967,.257),Vector2(.817,.079),Vector2(.96,.009),
		Vector2(.488,-.313),Vector2(.623,-.48),Vector2(.081,-.347),Vector2(.0,-.462)]
	for side:float in [-1.,1.]:
		for j in range(1,outline.size()):
			for point:Vector2 in [Vector2(.0,-.12),outline[j-1],outline[j]]:
				var z:=.19*point.x+.11*point.y*point.y+.047*sin(13.*point.y)
				mesh.set_uv(Vector2(point.x*side,point.y))
				mesh.set_color(Color(1.,1.,1.,.83+.16*cos(2.7*j)))
				mesh.add_vertex(Vector3(point.x*side,point.y,z))
		for point:Vector2 in [Vector2(.0,-.28),Vector2(.06,-.384),Vector2(.0,-.855)]:
			mesh.set_uv(point)
			mesh.set_color(Color.WHITE)
			mesh.add_vertex(Vector3(point.x*side,point.y,0.))
	return mesh.commit()

# Called after the course has set the sun, fill, ambient light and fog.
func refresh()->void:
	var state:=mode(_stage.code,_stage.weather)
	var night:bool=_stage.night
	var env:Environment=_stage.camera.environment
	var key:DirectionalLight3D=_stage.daylight
	var fill:DirectionalLight3D=_stage.fill
	if env.sky and env.sky.sky_material!=_cover:_original=env.sky.sky_material
	var fog:=state in ["Forest mist","Sea fog","Lake mist"]
	var snow:=state=="Snow"
	var sun:=state=="Sun shower"
	var steam:=state=="Steam"
	var autumn:=state=="Leaf fall"
	var chalk:=state=="Gypsum drift"
	var blowing:=state in ["Sand gusts","Cinder gusts","Gypsum drift"]
	_wet=state=="Rain" or sun
	env.ssr_enabled=_wet
	env.ssr_max_steps=44
	env.ssr_depth_tolerance=.44
	_powder=chalk or snow
	_stage.ruts.set_wet(_wet,_powder)
	_stage.dust.visible=not (_wet or _powder)
	_leaves.visible=autumn
	_litter.visible=autumn
	_impact.visible=_wet
	_spray.visible=_wet or _powder
	_banks.visible=fog or steam or blowing or snow or _wet
	var cover:=state=="Rain" or snow or state=="Sea fog"
	if env.sky:
		_cover.set_shader_parameter("sun_vector",key.global_basis.z)
		_cover.set_shader_parameter("night",float(night))
		_cover.set_shader_parameter("snow",float(snow))
		env.sky.sky_material=_cover if cover else _original
	# The first six meters stay clear in every mode, even in the banks
	# that wrap around the headland. The color eases toward the skyline.
	var color:=Color("efe2cb")
	var density:=env.fog_density
	var strength:=.0
	var bank:=0
	match state:
		"Rain":
			color=Color("7896a7")
			density=.0061
			strength=.19
		"Sun shower":
			color=Color("f8dab0")
			density=.0021
			strength=.075
		"Snow":
			color=Color("bfd3e1")
			density=.00483
			strength=.16
		"Sea fog":
			color=Color("aec5c8")
			density=.0086
			strength=.48
		"Forest mist":
			color=Color("a3bfb1")
			density=.0091
			strength=.36
		"Lake mist":
			color=Color("a2b8dc")
			density=.0051
			strength=.31
			bank=1
		"Steam":
			color=Color("ddd9c5")
			density=.0028
			strength=.33
			bank=2
		"Leaf fall":
			color=Color("f0ad73")
			density=.0022
		"Sand gusts","Cinder gusts","Gypsum drift":
			color=Color("efd8ae") if chalk else Color("d59766") if state=="Sand gusts" else Color("aa8770")
			density=.0046
			strength=.63 if chalk else .53
			bank=3
	if state!="Fair":
		env.fog_density=density
		env.fog_light_color=Color("353b69").lerp(color,.067) if night else color
		if not night:
			if cover:
				key.light_color=Color("c4d4e7" if not snow else "ffe7ce")
				key.light_energy*=.32 if not snow else .57
				fill.light_color=Color("b7dcff")
				fill.light_energy=.26
				env.ambient_light_sky_contribution=.48
				env.ambient_light_energy=.52 if not snow else .51
				env.ambient_light_color=Color("b7d3ed")
			elif fog:
				key.light_energy*=.72
				env.ambient_light_color=Color("c9dae6")
				env.ambient_light_energy=.56
			elif autumn:
				key.light_color=Color("ffbb73")
				fill.light_color=Color("ffd4a3")
		elif cover or fog:
			env.ambient_light_color=Color("95b7ed")
			env.ambient_light_energy=.35
	if _banks.visible:
		var mist:ShaderMaterial=_banks.material_override
		mist.set_shader_parameter("tint",env.fog_light_color)
		mist.set_shader_parameter("kind",bank)
		mist.set_shader_parameter("strength",strength)
	var count:=630
	var kind:=0
	if _wet:
		kind=1
		count=15900 if sun else 27600
	elif snow:
		kind=2
		count=14400
	elif blowing:
		kind=3
		count=8400
	elif fog or steam:count=980
	_flakes.multimesh.visible_instance_count=count
	_flakes.material_override.set_shader_parameter("kind",kind)
	_flakes.material_override.set_shader_parameter("tint",color)
	for layer:MultiMeshInstance3D in [_spray,_leaves,_litter,_flakes,_impact]:
		layer.material_override.set_shader_parameter("night",float(night))
	_spray.material_override.set_shader_parameter("snow",float(_powder))
	_spray.material_override.set_shader_parameter("rainfall",(.79 if sun else 1.) if _wet else -1.)
	_impact.material_override.set_shader_parameter("amount",.48 if sun else 1.)

func pose(t:float)->void:
	_spray.visible=not _stage.get("trail") and (_wet or _powder or _stage.ruts.spray_until>t)
	for layer:MultiMeshInstance3D in [_flakes,_banks,_impact,_leaves,_litter,_spray]:
		if layer.visible:layer.material_override.set_shader_parameter("sec",t)
	if _stage.field.is_empty():return
	var lead:Node3D=_stage.field[0]
	var race:RefCounted=_stage.race
	_flakes.material_override.set_shader_parameter("motion",-lead.basis.z*float(race.speed[0]))
	if _litter.visible:
		_litter.material_override.set_shader_parameter("driver",lead.position)
		_litter.material_override.set_shader_parameter("power",smoothstep(2.,27.,float(race.speed[0])))
	if not _spray.visible:return
	var tracks:MultiMeshInstance3D=_stage.ruts
	_spray.multimesh.visible_instance_count=mini(12,_stage.field.size())*340
	_spray.material_override.set_shader_parameter("latest",tracks.latest)
	_spray.material_override.set_shader_parameter("left_patch",tracks.left)
	_spray.material_override.set_shader_parameter("right_patch",tracks.right)
	_spray.material_override.set_shader_parameter("axle_back",tracks.axle)
