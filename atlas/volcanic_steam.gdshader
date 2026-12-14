shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform float seconds;
uniform float density=1.;
uniform bool night;
uniform bool sand;
varying vec4 settings;
varying float depth;
void vertex(){
	vec3 origin=MODEL_MATRIX[3].xyz;
	float width=INSTANCE_CUSTOM.x;
	float height=INSTANCE_CUSTOM.y;
	float seed=INSTANCE_CUSTOM.w;
	float life=1.-UV.y;
	vec3 right=normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up=vec3(0.,1.,0.);
	float dist=length(CAMERA_POSITION_WORLD-origin);
	// One torn, wispy plume per plane. Aerated clouds are built from
	// several plumes with independent paths and rates of condensation.
	vec3 p=origin+right*(VERTEX.x*width)+up*life*height;
	if(sand){
		p+=vec3(6.,.12,-2.)*sin(seconds*.85+seed*139.);
	}else{
		p+=vec3(.42,.0,.14)*height*life*life;
		p+=right*sin(seconds*1.33+seed*75.+life*4.)*.087*width*life;
	}
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
	settings=INSTANCE_CUSTOM;
	depth=dist;
}
void fragment(){
	float seed=settings.w;
	float speed=seconds*(.091+seed*.087);
	float v=1.-UV.y;
	float x=UV.x-.5;
	float cloud;
	vec2 p=UV+vec2(seed*151.,speed);
	float base=texture(grain,p*.19).r;
	float w=texture(grain,p*.42+vec2(.09*base,-.13*base)).r;
	float crisp=texture(grain,p*.89+vec2(.07*w,.15*w)).r;
	float f=.54*base+.31*w+.15*crisp;
	if(sand){
		float band=sin(seconds*1.02+seed*48.);
		float curve=sin(x*10.+seconds*1.6+seed*91.);
		float h=(v-.43+curve*.062-f*.097);
		cloud=max(.0,1.-abs(h)*3.54)*(1.-smoothstep(.09,.49,abs(x)));
		cloud*=smoothstep(.28,.71,f)*(.68+.32*band);
		cloud*=smoothstep(6.,13.,depth)*(1.-smoothstep(81.,138.,depth));
		ALBEDO=night?vec3(.37,.44,.76):vec3(1.,.91,.72);
	}else{
		float core=abs(x+.169*(base-.5)+.087*(w-.5));
		float radius=.065+.42*v+(.17+.21*v)*(f-.5);
		float feather=.06+.10*v;
		cloud=(1.-smoothstep(radius-feather,radius+feather,core))*(1.-smoothstep(.42,.997,v));
		cloud*=smoothstep(.0,.068,v)*smoothstep(.13,.596,f)*(1.-smoothstep(.395,.5,abs(x)));
		cloud*=smoothstep(3.8,10.,depth)*(1.-smoothstep(455.,728.,depth));
		vec3 tint=night?vec3(.39,.5,.877):vec3(1.14,1.09,1.);
		ALBEDO=tint*(.62+.37*w+.39*f);
	}
	ALPHA=settings.z*cloud*density;
}
