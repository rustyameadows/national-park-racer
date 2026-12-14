shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform float seconds;
uniform bool night;
varying vec3 world;
varying vec2 radius;
varying float cool;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	radius=UV;
	cool=COLOR.r;
	float dist=length(UV);
	float flow=sin(seconds*1.96-world.x*.61+sin(world.z*1.74))+.65*cos(seconds*2.3-world.z*1.24);
	VERTEX.y+=flow*.037*(1.-smoothstep(.72,.97,dist));
}
float h(vec2 p){return texture(grain,p).r;}
void fragment(){
	vec2 p=world.xz;
	float radial=length(radius);
	float a=h(p*.024+vec2(seconds*.005,-seconds*.002));
	vec2 drift=vec2(a-.45,h(p*.047+vec2(.0,seconds*.01))-.53);
	float s=h(p*.075+drift*.11+vec2(-seconds*.015,seconds*.004));
	float b=h(p*.081+drift*.043+vec2(seconds*.019,-seconds*.02));
	float m=h(p*.25+drift*.038);
	float ripple=sin(length(radius)*69.-seconds*5.+s*4.2);
	vec3 wave=normalize(vec3((b-.43)*.48,1.,(s-.47)*.52+(.47-m)*.16+ripple*.022));
	float shallow=smoothstep(.31,1.04,radial+.186*(a-.5));
	float shore=smoothstep(.81,.93,radial+.13*(s-.41));
	float sinter=smoothstep(.96,1.03,radial+.16*(m-.46));
	vec3 sediment=mix(vec3(.122,.091,.104),vec3(.048,.244,.17),cool);
	vec3 gray=mix(sediment,vec3(.361,.293,.235),shallow*.82);
	vec3 film=mix(gray,vec3(.41,.126,.035),shore);
	film=mix(film,vec3(.79,.637,.42),sinter);
	float foam=smoothstep(.69,.755,.69*s+.23*b+.11*a+.12*ripple);
	film=mix(film,vec3(.83,.78,.63),foam*.63*(1.-shore));
	NORMAL=normalize((VIEW_MATRIX*vec4(wave,.0)).xyz);
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.8)*(1.-sinter);
	vec3 sky=night ? vec3(.024,.05,.134) : vec3(.38,.62,.83);
	ALBEDO=film*(.72+.28*s+.23*b);
	EMISSION=sky*rim*(.75+.41*a);
	ROUGHNESS=.21+.64*shore;
	SPECULAR=.57-.35*shore;
}
