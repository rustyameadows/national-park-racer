shader_type spatial;
uniform float seconds;
varying float value;
void vertex(){
	float k=INSTANCE_CUSTOM.a;
	float p=fract(seconds*(.51+k*.57)+INSTANCE_CUSTOM.r);
	float spray=INSTANCE_CUSTOM.b;
	float radius=INSTANCE_CUSTOM.g;
	float bubble=smoothstep(.0,.41,p)*(1.-smoothstep(.41,.47,p));
	float arc=clamp((p-.41)/.43,.0,1.);
	float phi=32.*k+spray*14.7;
	vec2 direction=vec2(cos(phi),sin(phi));
	float leap=4.*arc*(1.-arc);
	vec3 offset=vec3(0.);
	if(spray>.0){
		offset.xz=direction*(.42+arc*1.74)*radius;
		offset.y=(leap*spray*2.1-.18)*radius;
		VERTEX*=radius*vec3(.21,.3,.21)*smoothstep(.0,.07,leap);
	}else{
		VERTEX*=vec3(.93+.16*sin(p*16.),.72+p*.37,1.)*bubble*radius;
		offset.y-=radius*.103;
	}
	VERTEX+=offset;
	value=.75+.43*k;
}
void fragment(){
	ALBEDO=vec3(.284,.22,.201)*value;
	ROUGHNESS=.244; SPECULAR=.58;
}
