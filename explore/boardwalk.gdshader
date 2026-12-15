shader_type spatial;
uniform sampler2D fiber : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec2 local_uv;
varying float slat;
varying float top_side;
void vertex(){
	local_uv=VERTEX.xz;
	top_side=NORMAL.y;
	slat=float(INSTANCE_ID);
}
void fragment(){
	vec2 p=local_uv;
	vec2 uv=vec2(p.x*1.72,p.y*1.1)+vec2(.039,.31)*slat;
	float rings=texture(fiber,uv).r;
	float score=texture(fiber,uv*vec2(1.4,5.)).r;
	float wear=texture(fiber,uv*.279).r;
	vec3 brown=mix(vec3(.167,.098,.064),vec3(.495,.406,.302),clamp(wear+.43*(score-.5)+.21*sin(slat*1.77),0.,1.));
	brown*=.65+.68*rings;
	vec2 cap=(abs(p)-vec2(.455,.28))*vec2(2.22,.2);
	float pin=1.-smoothstep(.005,.011,length(cap));
	float edge=smoothstep(.435,.51,abs(p.y));
	ALBEDO=mix(brown,vec3(.095,.086,.071),pin)*(.56+.44*top_side)*(1.-.37*edge);
	ROUGHNESS=.79-.47*pin;
	NORMAL_MAP=vec3(.5,.5+.18*(score-.5),1.);
}
