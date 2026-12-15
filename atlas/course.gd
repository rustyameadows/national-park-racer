extends Node3D
var route:RefCounted
var land:=preload("land.gd").new()
var grove:=preload("grove.gd").new()
var meadow:=preload("meadow.gd").new()
var route_props:=preload("roadside.gd").new()
var horizon:Node3D
var shore:=preload("shore.gd").new()
var special:Node3D

func build(r:RefCounted,grain:ImageTexture,crafted:bool,trail:RefCounted=null)->void:
	route=r
	add_child(land)
	land.build(r,grain,trail)
	add_child(shore)
	shore.build(r,grain)
	add_child(route_props)
	if not trail:route_props.build(r,grain,crafted)
	add_child(grove)
	grove.build(r,grain,trail)
	if route.code not in ["WHSA","SUCR"]:
		add_child(meadow)
		meadow.build(r,grain,trail)
	else:meadow.free()
	if route.code in ["YELL","SUCR","WHSA"]:special=preload("volcanic.gd").new()
	if route.code in ["REDW","OLYM","GRSM"]:special=preload("woodland.gd").new()
	if special:
		add_child(special)
		if trail and route.code=="OLYM":special.build(r,grain,trail)
		else:special.build(r,grain)

func lighting(e:Environment,daylight:DirectionalLight3D,fill:DirectionalLight3D,night:bool)->void:
	e.fog_density=.00042 if night else .00018
	var forest:bool=route.code in ["REDW","OLYM","GRSM"]
	var morning:bool=route.code in ["YELL","SUCR","GRSM","REDW"]
	if forest:e.fog_density=.00088
	e.volumetric_fog_enabled=forest and not night
	if e.volumetric_fog_enabled:
		e.volumetric_fog_density=.0052
		e.volumetric_fog_length=94.
		e.volumetric_fog_albedo=Color("dae6d4")
		e.volumetric_fog_anisotropy=.54
		e.volumetric_fog_ambient_inject=.14
		e.volumetric_fog_sky_affect=.063
		e.volumetric_fog_temporal_reprojection_enabled=false
		daylight.light_volumetric_fog_energy=1.87
		fill.light_volumetric_fog_energy=.08
	if night:return
	if not morning:
		daylight.look_at(Vector3(.87,-.54 if forest else -.75,-.20))
		daylight.light_color=Color("ffdfa9")
		get_parent().get_parent().skyart.set_shader_parameter("clear_day",1.)
	daylight.light_energy=2.36 if route.code!="WHSA" else 1.51
	fill.light_energy=.19 if forest else .25
	fill.light_color=Color("adc9ec")
	e.ambient_light_color=Color("c5e1ff" if not forest else "aacbd1")
	e.ambient_light_energy=.35 if not forest else .39
	e.tonemap_exposure=.91
	e.fog_light_color=Color("a6c4f2" if not forest else "bad7d7")

func climate(snow:float,wet:float,night:bool,mode:String)->void:
	land.climate(snow,wet,night,8. if mode in ["Sea fog","Lake mist","Forest mist"] else .39 if route.code in ["MORA","ROMO","YOSE","LAVO"] else 1.)
	grove.cover(snow,wet)
	shore.climate(snow,wet,night,mode)
	if is_instance_valid(meadow):meadow.cover(snow,wet)
	if special:special.climate(snow,wet,night,mode)

func animate(t:float)->void:
	shore.animate(t)
	if special:special.animate(t)

# Each off-car shot is timed in unwrapped road distance. Fixed bearings
# keep the sightline on a landmark as the road winds across the shot.
const OVERLOOKS={
	"YOSE":[1070.,1277.,Vector3(-.51,0.,-.86),23.,2.93,7.4,58.],
	"MORA":[432.,600.,Vector3(-.167,0.,-.986),116.,49.,48.,56.],
	"ROMO":[665.,794.,Vector3(-.69,0.,.72),34.,14.,4.,48.],
	"LAVO":[959.,1127.,Vector3(.54,0.,.84),41.,17.,4.,49.],
	"ACAD":[842.,991.,Vector3(.59,0.,.81),54.,22.,5.,51.],
	"WHSA":[550.,746.,Vector3(-.77,0.,.64),49.,17.,3.,50.],
	"YELL":[378.,552.,Vector3(-.55,0.,.83),44.,22.,1.,52.],
	"SUCR":[385.,525.,Vector3(.77,0.,-.64),35.,12.,3.,46.]}
func scenic(camera:Camera3D,d:float,anchor:Vector3)->void:
	if OVERLOOKS.has(route.code):
		var shot:Array=OVERLOOKS[route.code]
		if d>shot[0] and d<shot[1]:
			var f:=smoothstep(shot[0],shot[1],d)
			var look:Vector3=shot[2]
			var side:=look.cross(Vector3.UP)
			camera.position=anchor-look*shot[3]+Vector3.UP*(shot[4]+(1.-f)*4.5)+side*(5.-f*10.)
			camera.fov=shot[6]
			camera.look_at(anchor+Vector3.UP*shot[5])
			return
	var start:float=route.length*.68
	if route.code=="GRSM":start=767.
	if route.code=="REDW":start=442.
	if route.code=="OLYM":start=606.
	if d>start and d<start+108.:
		var face:Basis=route.frame(d)
		var eye:Vector3=route.point(d-7.6,-.5,1.68)
		camera.position=eye
		camera.fov=55.
		camera.look_at(anchor+Vector3.UP*2.08-face.z*1.7)
	elif d>route.length*.845 and d<route.length*.845+80.:
		camera.position=route.point(d+7.1,2.87,1.49)
		camera.fov=39.5
		camera.look_at(anchor+Vector3.UP*.96)
