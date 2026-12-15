extends Node3D
## USGS 3DEP, Hidden Valley. Six grids cover a 64.512 km square, with
## the 25 by 25 local terrain tiles cut out. The inner ring shares the
## same 1 m survey heights before fading to the 1 arc-second elevation grid.
## UV.x carries terrain shadowing, UV.y carries peak and valley relief.
const PAINT := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float units_per_meter = 1.62;
uniform float night : hint_range(0.,1.) = 0.;
uniform vec3 low_air : source_color = vec3(.6431,.5059,.6784);
uniform float density = .00057;
uniform bool visitor=false;
#include "res://explore/desert_air.gdshaderinc"
varying vec3 site_m;
void vertex() {
	site_m=VERTEX/units_per_meter;
}
void fragment() {
	float dist=length(VERTEX);
	float meters=dist/units_per_meter;
	float lift=UV.y;
	float light=UV.x;
	float ridge=smoothstep(.36,.72,lift);
	float mid=smoothstep(960.,3550.,meters);
	float remote=smoothstep(2900.,31500.,meters);
	vec2 map_uv=site_m.xz+vec2(.043,.23)*site_m.y;
	float mass=texture(grain,map_uv*.00045).r-.5;
	float grit=texture(grain,map_uv*.0039).r-.5;
	float west=smoothstep(.22,.99,dot(normalize(site_m.xz),normalize(vec2(-1.,.24))));
	float upland=smoothstep(-220.,310.,site_m.y+12.*mass);

	// Granitic outcrops over warm sand. Low haze matches the local pass.
	vec3 granite=mix(vec3(.197,.110,.124),vec3(.79,.466,.268),light);
	granite*=.73+.46*lift+.143*mass+.142*grit;
	granite+=vec3(.109,.046,.012)*light*ridge;
	float fog=min(.776,1.-exp(-density*dist));
	vec3 local=mix(granite,low_air,fog);

	// Layers of indigo and dusty amethyst, with a faint peach wash
	// over the western skyline. Distant ridges keep a cool silhouette.
	vec3 shade=mix(vec3(.087,.065,.172),vec3(.134,.123,.256),remote);
	vec3 glow=mix(vec3(.601,.297,.278),vec3(.401,.265,.383),remote);
	float tone=clamp(.094+.51*light+.283*ridge+.087*mass,.0,1.);
	vec3 peaks=mix(shade,glow,tone);
	peaks*=.878+.179*upland+.074*mass+.041*grit;
	vec3 air=mix(vec3(.255,.229,.487),vec3(.477,.218,.372),west);
	float veil=.19+.34*remote+.136*(1.-upland);
	peaks=mix(peaks,air,veil);
	peaks+=vec3(.139,.046,.016)*west*ridge*light;
	vec3 sunset=mix(local,peaks,mid);

	// After sunset the granite picks up blue skylight. Let the last
	// copper light leave the slopes before the skyline fades.
	vec3 dark=mix(vec3(.006,.009,.033),vec3(.039,.043,.103),.57*ridge+.28*upland);
	vec3 moon_air=mix(vec3(.024,.028,.092),vec3(.054,.036,.114),west);
	dark=mix(dark,moon_air,.18+.49*remote+.134*(1.-upland));
	float twilight=smoothstep(0.,1.,night);
	vec3 dusk=pow(max(sunset,vec3(.001)),vec3(1.18,1.17,.93))*vec3(.39,.43,.72);
	ALBEDO=mix(mix(sunset,dusk,smoothstep(.0,.68,night)),dark,twilight);
	if (visitor && field_limit(site_m.xz)<2060.) {
		float ridge_line=smoothstep(1216.,2060.,field_limit(site_m.xz));
		ALBEDO=mix(open_basin(site_m,meters,twilight,grain),ALBEDO,ridge_line);
	}
}
"""

var material:ShaderMaterial

func set_night(t:float) -> void:
	material.set_shader_parameter("night",clampf(t,0.,1.))


func build(route:RefCounted,grain:ImageTexture,trail:RefCounted=null) -> void:
	var shader:=Shader.new()
	shader.code=PAINT
	material=ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter("grain",grain)
	material.set_shader_parameter("visitor",trail!=null)
	material.set_shader_parameter("units_per_meter",route.scale_m)
	var file:=FileAccess.open("res://horizon.dat",FileAccess.READ)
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
