shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pumice : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wet = 0.;
uniform float snow = 0.;
uniform bool shrubs=false;
uniform bool fumaroles=false;
uniform float seconds;
varying vec4 paint;
varying vec3 site;
varying vec3 local;
void vertex(){
	local=VERTEX;
	site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	paint=INSTANCE_CUSTOM;
	if(shrubs){
		float sway=sin(seconds*2.14+dot(site.xz,vec2(.37,.16)))*.048+.033*cos(3.8*seconds+paint.w*6.1);
		// The root remains fixed as the stalk flexes.
		VERTEX.xz+=vec2(1.,.33)*sway*max(0.,VERTEX.y)*COLOR.a;
	}
}
void fragment(){
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(n,VIEW)<.0)n=-n;
	vec3 col=COLOR.rgb*paint.rgb;
	float speck=texture(grain,site.xz*.11).r;
	vec3 world_normal=normalize((INV_VIEW_MATRIX*vec4(n,.0)).xyz);
	float sky=world_normal.y;
	if(shrubs){
		float chip=texture(grain,local.xz*.29+local.y*.26).r;
		col*=.78+.19*speck+.30*chip;
		col*=mix(.59,1.,smoothstep(-.11,.55,local.y));
		NORMAL=normalize(n+(VIEW_MATRIX*vec4(.0,.61,.0,.0)).xyz);
		ROUGHNESS=.75;
		SPECULAR=.14;
		EMISSION=col*.094;
	}else{
		vec3 cut=abs(world_normal);
		vec2 uv=cut.y>max(cut.x,cut.z) ? site.xz : (cut.x>cut.z?site.zy:site.xy);
		float broad=texture(grain,uv*.051).r;
		vec2 warp=uv+vec2(broad*.27,-broad*.17);
		float carve=texture(grain,warp*.27).r;
		float grit=texture(pumice,warp*.17).r;
		float ash=texture(grain,warp*1.16).r;
		float crack=1.-smoothstep(.018,.070,abs(carve-.486));
		float fleck=smoothstep(.63,.761,carve*.63+grit*.37);
		float strata=(.958+.07*sin(dot(site,vec3(1.6,9.5,-.34))+broad*9.));
		col*=strata*(.39+.47*broad+.38*grit+.47*ash-.24*crack);
		vec3 amber=fumaroles?vec3(.71,.42,.106):vec3(.36,.123,.028);
		col=mix(col,amber,(.41+.19*paint.w)*fleck);
		col*=mix(.52,1.,smoothstep(-.15,.54,local.y));
		NORMAL=normalize(n+.12*vec3(ash-.5,carve-.5,grit-.5));
		ROUGHNESS=.77-.39*wet;
		SPECULAR=.21+.13*wet;
	}
	col*=1.-.24*wet;
	ALBEDO=mix(col,vec3(.92,.94,1.),snow*smoothstep(.3,.84,sky+.21*(speck-.42)));
}
