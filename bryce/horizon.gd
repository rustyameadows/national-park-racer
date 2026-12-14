extends Node3D
## USGS 3DEP 1 arc-second survey around Bryce. Six concentric grids extend
## the high-resolution lidar to 32.256 km on all sides. The first grid has a
## cutout matching the active 96 m terrain tiles and shares their elevations.
## UV.x carries modeled sunlight, UV.y carries ridge / valley relief.
const PAINT := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float units_per_meter = 1.9;
uniform float night : hint_range(0.,1.) = 0.;
varying vec3 site_m;
void vertex() {
	site_m=VERTEX/units_per_meter;
}
void fragment() {
	float dist=length(VERTEX);
	float meters=dist/units_per_meter;
	float shadow=1.-UV.x;
	float crest=UV.y;
	float mid=smoothstep(880.,4300.,meters);
	float remote=smoothstep(3500.,32500.,meters);
	vec2 uv=site_m.xz + vec2(.07,.35)*site_m.y;
	float mottling=texture(grain,uv*.00066).r-.5;
	float scree=texture(grain,uv*.0053).r-.5;
	float h=site_m.y+4.2*mottling;
	float bench=smoothstep(109.,140.,h);
	float dry=1.-smoothstep(-240.,-40.,h);

	// The local ring starts in the same lavender air as the lit geometry.
	// Exposed ledges keep their red light while ravines hold cooler color.
	vec3 lit=mix(vec3(.735,.262,.106),vec3(.882,.592,.358),bench);
	lit=mix(lit,vec3(.501,.289,.184),dry);
	vec3 rock=mix(vec3(.146,.052,.062),lit,UV.x);
	rock*=.66+.56*crest+.164*mottling+.13*scree;
	float haze=min(.776,1.-exp(-.00057*dist));
	vec3 local=mix(rock,vec3(.485,.279,.521),haze);

	// Aerial perspective for the plateaus. Avoid applying local ground fog
	// again to the remote country, which would flatten the whole east view.
	float east=smoothstep(.25,.98,normalize(site_m.xz).x);
	float high=smoothstep(-410.,300.,h);
	float shade=clamp(.19+.47*UV.x+.55*(crest-.5)+.105*mottling,.0,1.);
	vec3 cool=mix(vec3(.17,.107,.231),vec3(.266,.192,.348),remote);
	vec3 warm=mix(vec3(.818,.329,.199),vec3(.669,.354,.36),remote);
	vec3 mesas=mix(cool,warm,shade);
	mesas*=.927+.095*high+.04*mottling+.028*scree;
	vec3 air=mix(vec3(.429,.273,.468),vec3(.595,.333,.351),east);
	float veil=.26+.36*remote+.115*(1.-high);
	mesas=mix(mesas,air,veil);
	mesas+=vec3(.078,.025,.009)*east*crest*(1.-shadow);
	vec3 dawn=mix(local,mesas,mid);

	// Cool local rock toward the night fog, keeping the mesa profile
	// distinct under the stars. The moon lights the eastern escarpment.
	vec3 shade_night=mix(vec3(.006,.007,.027),vec3(.043,.048,.118),shade);
	vec3 moon_fog=vec3(.02956,.02732,.12744);
	vec3 near_night=mix(shade_night,moon_fog,min(.79,1.-exp(-.00119*dist)));
	vec3 moon_air=mix(vec3(.052,.033,.096),vec3(.019,.032,.101),east);
	vec3 far_night=mix(shade_night,moon_air,.28+.42*remote+.11*(1.-high));
	ALBEDO=mix(dawn,mix(near_night,far_night,mid),night);
}
"""

var material:=ShaderMaterial.new()

func set_night(t:float)->void:
	material.set_shader_parameter("night",clampf(t,0.,1.))

func build(route:RefCounted,grain:ImageTexture) -> void:
	var shader:=Shader.new()
	shader.code=PAINT
	material.shader=shader
	material.set_shader_parameter("grain",grain)
	material.set_shader_parameter("units_per_meter",route.scale_m)
	var file:=FileAccess.open("res://bryce/horizon.dat",FileAccess.READ)
	while file.get_position()<file.get_length():
		var vertices:=file.get_32()
		var indices:=file.get_32()
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=file.get_buffer(vertices*12).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV]=file.get_buffer(vertices*8).to_vector2_array()
		arrays[Mesh.ARRAY_INDEX]=file.get_buffer(indices*4).to_int32_array()
		var surface:=ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var landscape:=MeshInstance3D.new()
		landscape.mesh=surface
		landscape.material_override=material
		landscape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(landscape)
	file.close()
