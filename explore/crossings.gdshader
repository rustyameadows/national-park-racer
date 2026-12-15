shader_type spatial;
uniform sampler2D grain: repeat_enable,filter_linear_mipmap;
varying vec3 place;
varying vec3 normal;
void vertex(){
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 uv=(abs(normal.y)>.76?place.xz:vec2(place.x+place.z,place.y))*.29;
	float stain=texture(grain,uv).r;
	float sand=texture(grain,uv*5.8).g;
	float tooth=texture(grain,uv*14.).b;
	ALBEDO=COLOR.rgb*(.65+.26*stain+.32*sand+.15*tooth);
	ROUGHNESS=.81+.18*sand;
	SPECULAR=.23;
}
