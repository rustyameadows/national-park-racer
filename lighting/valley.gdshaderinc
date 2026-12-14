// Sun visibility, sky visibility and convexity of the one-metre survey.
// Fade in beyond the kart. Keep the grade and rock contact shadows dynamic.
uniform sampler2D valley : filter_linear_mipmap, repeat_disable;
vec3 valley_light(vec3 p,vec3 n,float dist,float day){
	vec3 h=texture(valley,.5+p.xz/1200.).rgb;
	float ridge=smoothstep(.39,.71,h.b);
	float visible=mix(.6,h.r,day);
	float reach=smoothstep(64.,218.,dist);
	float wall=max(0.,dot(n,normalize(vec3(-.92,.245,.18))));
	float skylight=mix(.59,1.,h.g);
	vec3 fill=mix(vec3(.43,.51,.72),vec3(1.04,.997,.938),visible);
	fill*=skylight*(.81+.27*ridge+.061*wall);
	return mix(vec3(1.),fill,reach*mix(.32,1.,day));
}
