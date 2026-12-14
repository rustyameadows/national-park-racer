shader_type spatial;
render_mode cull_back;
uniform sampler2D fibre: repeat_enable, filter_linear_mipmap;
uniform float bounce_strength = 1.0;
varying vec3 stone;
void vertex(){stone=VERTEX;}
void fragment(){
	vec3 N=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	N=dot(VIEW,N)<.0?-N:N;
	NORMAL=normalize(mix(NORMAL,N,.68));
	vec3 tint=COLOR.rgb;
	vec3 norm=mat3(INV_VIEW_MATRIX)*NORMAL;
	vec2 st=vec2(dot(stone.xz,vec2(1.,.67)),stone.y);
	float frost=texture(fibre,st*.41).r-.5;
	float wear=texture(fibre,st*.083).r-.5;
	float rib=texture(fibre,st*vec2(.335,.053)).r-.5;
	float y=stone.y+.052*stone.z+.014*stone.x+.17*wear+.027*frost;
	float grain=.054*sin(y*10.8+3.9*wear+frost*1.2)+.053*sin(y*3.8);
	float lv=dot(norm,normalize(vec3(-.74,.36,-.82)));
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.)*smoothstep(-.19,.46,lv);
	float rim=smoothstep(-.33,.28,lv);
	if (COLOR.a<.32){
		tint*=.89+.29*wear+.27*frost+.31*rib+grain;
		EMISSION=vec3(.098,.046,.025)*tint*(.76+.43*rim);
	} else if (COLOR.a>.68){
		tint*=.836+frost*.37+rib*.4+grain+wear*.13+.054*smoothstep(.8,.99,sin(y*28.+frost));
		tint=mix(tint,vec3(1.,.67,.33),.155*smoothstep(.01,.82,norm.y));
		tint*=vec3(.907,.795,.775);
		vec3 bounce=tint*vec3(.163,.055,.048)*(.48+.5*rim+.59*norm.y);
		float gold=pow(max(.0,dot(norm,normalize(vec3(-.72,.28,.52)))),2.);
		EMISSION=vec3(.14,.05,.015)*gold*tint.r+bounce+vec3(.218,.115,.026)*tint.r*(.31*rim+1.31*edge);
	} else {
		tint*=.95+.33*wear+.37*frost;
		EMISSION=vec3(.012,.021,.013)+vec3(.27,.139,.016)*edge;
	}
	EMISSION*=bounce_strength;
	ALBEDO=pow(clamp(tint,vec3(.01),vec3(.996)),vec3(2.2));
	SPECULAR=.17;
	ROUGHNESS=.914;
}
