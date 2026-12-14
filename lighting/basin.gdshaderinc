// RG = first horizontal moment of light from surrounding slopes, B =
// irradiance, A = fraction of the sky dome visible from just above grade.
uniform sampler2D basin_map : filter_linear_mipmap, repeat_disable;
uniform vec4 basin_rect;
uniform vec4 basin_color;
vec4 basin_sample(vec2 xz){
	vec2 uv=(xz-basin_rect.xy)*basin_rect.zw;
	vec2 margin=min(uv,1.-uv);
	float inside=smoothstep(.013,.096,min(margin.x,margin.y))*step(.000001,basin_rect.z);
	vec4 field=texture(basin_map,uv);
	return mix(vec4(.5,.5,0.,1.),field,inside);
}
vec3 basin_fill(vec4 field,vec3 normal_w){
	float wall=max(0.,dot(normal_w.xz,field.rg-.5));
	float sand=.15+.57*(1.-normal_w.y);
	float daylight=sand*(.048+.49*field.b)+wall*.79;
	// Lose directional information under cloud and moonlight.
	float diffuse=mix(sand*(.067+.233*field.a),daylight,basin_color.a);
	return basin_color.rgb*diffuse;
}
