shader_type spatial;
render_mode cull_disabled;
#include "res://lighting/basin.gdshaderinc"
// Texture distances are in miniature metres. The long axis of each board
// follows the cut, regardless of the building's heading on the map.
uniform sampler2D noise_tile : repeat_enable, filter_linear_mipmap;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
uniform sampler2D loom : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float after_dark;
uniform float damp;
uniform float snow;
uniform vec3 window_world;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment(){
	float code=COLOR.a;
	vec2 uv=UV;
	float cloud=texture(noise_tile,uv*vec2(.38,.15)).r-.5;
	float pores=texture(grit,uv*1.67).r-.5;
	vec4 threads=texture(loom,uv*vec2(1.43,1.11))-.5;
	vec3 tint=clamp(COLOR.rgb,vec3(.002),vec3(1.));
	float rough=.64;
	float metal=0.;
	float h=0.;
	float glow=0.;
	float fres=pow(max(0.,1.-abs(dot(normalize(NORMAL),VIEW))),3.);
	if (code<.26){
		// Cream lettering, warm enamel and little painted emblems.
		rough=.57;
		glow=.19+.58*after_dark;
		h=.0003*pores;
	} else if(code<.38){
		tint*=1.+.12*threads.g+.06*pores;
		h=.00063*threads.g;
		rough=.9;
	} else if(code<.47){
		// Sky in the upper panes and the soft inside glow at dusk.
		float sky=clamp(.43+.45*reflect(-VIEW,NORMAL).y+.14*cloud,0.,1.);
		tint=mix(tint,vec3(.72,.89,.94),.34*sky+.31*fres);
		tint=mix(tint,vec3(.98,.62,.28),.71*after_dark);
		glow=.14+.71*after_dark;
		metal=.46;
		rough=.195+.07*pores;
	} else if(code<.59){
		float pit=texture(grit,uv*.45).r-.5;
		tint*=1.+.22*pit+.38*pores+.34*cloud+.15*threads.b;
		h=.013*pit+.007*pores+.014*cloud+.001*threads.b;
		rough=.88;
	} else if(code<.63){
		glow=1.62+1.81*after_dark;
		rough=.26;
	} else if(code<.69){
		float worn=1.-smoothstep(-.42,-.325,threads.a);
		tint=mix(tint,vec3(.78,.6,.39),worn*.68);
		h=threads.b*.0004-worn*.001;
		rough=.33+.19*worn;
		metal=.15;
	} else if(code<.775 || (code>.84 && code<.91)){
		tint*=1.+.16*pores+.16*cloud;
		metal=.72;
		rough=.27+threads.b*.21+cloud*.11;
		h=.00066*threads.b;
	} else if(code<.84){
		// Twill for the rucksack, cotton hat and the binocular strap.
		tint*=1.+.21*threads.g+.24*threads.r+.08*pores;
		h=.0029*threads.g+.001*threads.r;
		tint+=fres*vec3(.12,.08,.037);
		rough=.81;
	} else{
		bool painted=code<.962;
		float drift=texture(noise_tile,uv*vec2(2.1,.32)).r-.5;
		float fiber=texture(noise_tile,uv*vec2(8.7,.66)+cloud*.075).r-.5;
		float bend=uv.x+.058*cloud+.021*drift+.004*fiber;
		float phase=bend*261.;
		float tooth=1.-smoothstep(1.,5.,fwidth(phase));
		float grain=(sin(phase)*.096+.052*sin(phase*2.14))*tooth;
		float flake=painted?(1.-smoothstep(-.43,-.35,threads.a))*.55:0.;
		tint=mix(tint,vec3(.84,.55,.32),flake);
		tint*=1.+(.36*drift+.29*fiber+.24*cloud+grain+.13*pores)*(painted?.51:1.);
		h=.0027*fiber+.004*drift+.003*grain+.0013*threads.b-.001*flake;
		rough=(painted?.56:.74)+.13*threads.b;
	}
	// Bump in the supplied face UV space, including the thin bevels.
	vec3 x=dFdx(VERTEX), y=dFdy(VERTEX);
	vec3 n=normalize(NORMAL);
	vec3 u=cross(y,n),v=cross(n,x);
	float area=dot(x,u);
	vec3 slope=(dFdx(h)*u+dFdy(h)*v)*sign(area)/max(abs(area),.0000001);
	NORMAL=normalize(n-slope*inversesqrt(1.+4.8*dot(slope,slope)));
	vec3 wn=normalize(world_n);
	float wet=damp*(.25+.65*max(0.,wn.y));
	vec3 albedo=pow(clamp(tint,vec3(.0),vec3(1.)),vec3(2.2))*(1.-.17*wet);
	float powder=smoothstep(.46,.89,wn.y+.17*pores+.13*cloud)*smoothstep(1.6,3.,world_p.y-window_world.y);
	albedo=mix(albedo,vec3(.81,.88,.94),snow*powder*.91);
	vec3 bounce=basin_fill(basin_sample(world_p.xz),wn);
	float lamp=1.-smoothstep(.35,3.26,distance(world_p,window_world));
	ALBEDO=albedo;
	EMISSION=albedo*(vec3(glow+.044+.045*after_dark)+bounce*.58+
		vec3(1.,.61,.29)*lamp*(.17+1.28*after_dark));
	ROUGHNESS=clamp(rough-.19*wet,.12,.96);
	METALLIC=metal;
}
