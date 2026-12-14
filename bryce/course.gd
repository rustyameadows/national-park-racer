extends Node3D
## Hoodoo Hop. All scenery is in the same local UTM frame as the route.
## Karts, cameras, effects, controls and scoring belong to the shared game.
var route:RefCounted
var route_props:=preload("roadside.gd").new()
var horizon:=preload("horizon.gd").new()
var terrain:=preload("terrain.gd").new()
var landmarks:=preload("landmarks.gd").new()
var pines:=preload("pines.gd").new()
var _dawn:=ShaderMaterial.new()
var _stars:Material

func build(course_route:RefCounted,grain:ImageTexture,crafted:bool)->void:
	route=course_route
	_dawn.shader=preload("sky.gdshader")
	_dawn.set_shader_parameter("sunrise",preload("res://sunrise.png"))
	for part:Node3D in [horizon,terrain,landmarks,pines]:
		add_child(part)
		part.build(route,grain)
	add_child(route_props)
	route_props.build(route,grain,crafted)
	var plants:=preload("flora.gd").new()
	add_child(plants)
	plants.build(route)

# The shared night shader supplies the Milky Way and the moon. The original
# Bryce dawn lights the eastern fins and matches the painted cloud azimuth.
func lighting(env:Environment,daylight:DirectionalLight3D,fill:DirectionalLight3D,night:bool)->void:
	if not _stars:_stars=env.sky.sky_material
	env.sky.sky_material=_stars if night else _dawn
	terrain.set_night(night)
	landmarks.set_night(night)
	pines.set_night(night)
	if night:return
	env.ambient_light_color=Color("ffefea")
	env.ambient_light_sky_contribution=.34
	env.ambient_light_energy=.56
	env.fog_density=.00057
	env.fog_light_color=Color("a481ad")
	env.tonemap_exposure=.912
	env.glow_intensity=.041
	env.glow_hdr_threshold=1.46
	daylight.look_at(Vector3(-1.,-.49,.24))
	daylight.light_color=Color("ffdfb3")
	daylight.light_energy=2.04
	fill.look_at(Vector3(.52,-.55,-.82))
	fill.light_color=Color("ffd3b7")
	fill.light_energy=.38

# Survey stations for Thor's Hammer, the east folds, Two Bridges, the
# lower canyon, the Wall Street firs and the switchbacks back to the rim.
func scenic(camera:Camera3D,station:float,anchor:Vector3)->void:
	if station>218. and station<287.:
		var portion:=smoothstep(218.,287.,station)
		camera.position=route.geo(397132.+9.*portion,4164649.-27.*portion,2416.-9.*portion)
		camera.fov=47.
		var cap:Vector3=route.geo(397198.5,4164598.5,2393.2)
		camera.look_at(cap.lerp(anchor,.395),Vector3.UP)
	elif station>386. and station<457.:
		var portion:=smoothstep(386.,457.,station)
		camera.position=route.geo(397181.+14.*portion,4164533.-6.*portion,2418.-5.*portion)
		camera.fov=39.
		camera.look_at(route.geo(397198.,4164506.,2376.).lerp(anchor,.26),Vector3.UP)
	elif station>651. and station<700.:
		var f:=smoothstep(635.,702.,station)
		camera.position=route.geo(397299.+2.9*f,4164371.-1.9*f,2322.3+f*1.9)
		camera.fov=60.
		camera.look_at(route.geo(397299.,4164391.,2327.4-f*2.),Vector3.UP)
	elif station>1195. and station<1312.:
		var f:=smoothstep(1195.,1312.,station)
		camera.position=route.geo(397306.-54.*f,4163998.+65.*f,2349.-16.*f)
		camera.fov=55.
		camera.look_at(anchor+Vector3.UP*22.,Vector3.UP)
	elif station>1600. and station<1667.:
		var f:=smoothstep(1600.,1667.,station)
		camera.position=route.point(route.chain(1616.+f*23.),.3,4.)
		camera.fov=70.
		camera.look_at(route.point(route.chain(1653.),-3.,11.+17.*f),Vector3.UP)
	elif station>1772. and station<1970.:
		var f:=smoothstep(1772.,1970.,station)
		camera.position=route.geo(397109.+2.*f,4164538.-20.*f,2426.+4.*f)
		camera.fov=41.
		camera.look_at(route.geo(397107.,4164504.,2376.).lerp(anchor,.42),Vector3.UP)
