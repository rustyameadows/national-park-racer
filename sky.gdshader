shader_type sky;
#include "res://lighting/dawn.gdshaderinc"
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform float clear_day=0.;
uniform float night=0.;
vec3 rand3(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1933,.1099,.0973));
	q+=dot(q,q.yzx+19.19);
	return fract((q.xxy+q.yzz)*q.zyx);
}
vec3 stars(vec2 uv,float size,float count) {
	vec2 grid=uv*size;
	vec3 r=rand3(floor(grid));
	vec2 delta=fract(grid)-.11-r.xy*.78;
	float radius=length(delta);
	float star=exp(-radius*radius*270.)+.052*exp(-radius*radius*35.);
	float color=step(1.-count,r.z)*pow(r.z,9.);
	return mix(vec3(.69,.8,1.),vec3(1.,.821,.58),r.x)*star*color;
}
void sky() {
	vec3 d = EYEDIR;
	float elevation=asin(clamp(d.y,-1.,1.));
	float angle_sun=distance(d,normalize(sun_vector));
	float west=exp(-angle_sun*2.);
	vec3 painting=daybreak(d,elevation);
	if(clear_day>.5){
		float level=clamp(elevation,.0,1.);
		vec3 noon=mix(vec3(.53,.732,.96),vec3(.029,.248,.69),smoothstep(-.064,.49,level));
		noon=mix(noon,vec3(.014,.149,.48),smoothstep(.33,1.16,level));
		vec2 bank=d.xz*(.072/(level+.17));
		float cotton=textureLod(grain,bank,0.).r;
		float shadow=textureLod(grain,bank*2.47+vec2(.76,.31),0.).r;
		float fringe=textureLod(grain,bank*5.62,0.).r;
		float lace=textureLod(grain,bank*13.7+.026*fringe,0.).r;
		float cover=.61*cotton+.27*shadow+.14*fringe+.096*lace-.061*level;
		float cloud=smoothstep(.575,.633,cover);
		float silver=1.-smoothstep(.615,.73,cover);
		float angle=angle_sun;
		vec3 puff=mix(vec3(.68,.78,.97),vec3(1.43,1.34,1.24),smoothstep(.36,.68,.59*shadow+.41*cotton));
		puff*=.83+.35*silver+.32*(lace-.43);
		noon=mix(noon,puff,cloud*smoothstep(.019,.12,level));
		noon+=vec3(1.62,1.16,.65)*exp(-7.1*angle)+vec3(3.1,2.47,2.)*(1.-smoothstep(.031,.033,angle));
		painting=noon;
	}
	if(night>.01){
		vec2 uv=vec2(atan(d.x,-d.z),elevation);
		vec2 field=vec2(sin(uv.x),cos(uv.x))*.17+uv.y*vec2(.193,.27);
		float dust=textureLod(grain,field,0.).r-.5;
		float dust2=textureLod(grain,field*2.71,0.).r-.5;
		float cloud=textureLod(grain,field*5.38,0.).r-.5;
		float gal=dot(d,normalize(vec3(.37,-.72,.56)));
		float band=exp(-abs(gal+.074*dust)*6.6);
		float streak=pow(max(.01,.46+dust+.67*dust2+.4*cloud),2.6);
		vec3 milky=band*(.21+streak*1.1)*mix(vec3(.088,.207,.52),vec3(.453,.214,.391),.55+dust);
		vec3 cosmos=mix(vec3(.025,.062,.174),vec3(.003,.007,.046),smoothstep(.01,.45,elevation));
		cosmos+=mix(vec3(.077,.037,.148),vec3(.383,.071,.064),west)*exp(-max(elevation,0.)*7.5);
		vec2 st=vec2(uv.x*.15915494+.5,uv.y*.15915494);
		vec3 starlight=stars(st,294.,.224)*2.7+stars(st+vec2(0.,.37),613.,.34)*1.32+stars(st,1048.,.46)*(.6+band*1.82);
		cosmos+=(starlight+milky)*smoothstep(-.01,.14,elevation);
		float moon=angle_sun;
		cosmos+=vec3(.64,.75,1.)*(.71*exp(-moon*15.)+.23*exp(-moon*5.));
		cosmos+=vec3(2.1,2.,1.65)*(1.-smoothstep(.021,.023,moon))*(.79+cloud*.31);
		painting=mix(painting,cosmos,night);
	}
	COLOR=max(vec3(.0),painting);
}
