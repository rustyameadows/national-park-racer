shader_type sky;
// Static overcast and an opening in the cloud deck. Avoid recomputing
// the ambient radiance cubemap each time a shower passes the camera.
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform float night;
uniform vec3 sun_vector;
uniform float snow;
void sky(){
	vec3 d=EYEDIR;
	float y=max(.0,d.y);
	vec2 uv=d.xz/(.09+y)*.069;
	float low=textureLod(grain,uv+vec2(.72,.06),1.).r;
	float high=textureLod(grain,uv*3.3+.035*low,1.2).r;
	float base=textureLod(grain,uv*7.4,2.1).r;
	float light=clamp(.66*low+.33*high+.18*base-.085,.0,1.);
	vec3 rim=mix(vec3(.38,.54,.63),vec3(.71,.81,.94),snow);
	vec3 cloud=mix(vec3(.063,.126,.201),vec3(.67,.81,.88),light);
	vec3 day=mix(rim,cloud,smoothstep(.008,.33,y));
	float disc=distance(d,normalize(sun_vector));
	day+=vec3(1.,.91,.778)*exp(-disc*4.)*light*(.56+.8*snow);
	vec3 dark=mix(vec3(.013,.025,.069),vec3(.082,.096,.164),light*(1.-.44*y));
	dark+=vec3(.125,.178,.313)*exp(-disc*4.)*light;
	COLOR=mix(day,dark,night);
}
