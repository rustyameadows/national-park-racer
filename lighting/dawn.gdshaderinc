// Use only the brushwork ABOVE the skyline in sunrise.png. The course DEM
// provides all the land. The light that casts shadows also places the sun.
uniform sampler2D sunrise : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sun_vector=vec3(-.92,.245,.18);

vec3 daybreak(vec3 d,float elevation){
	vec3 solar=normalize(sun_vector);
	float azimuth=mod(atan(d.x,-d.z)-atan(solar.x,-solar.z)+PI,TAU)-PI;
	float angle=distance(d,solar);
	float west=exp(-abs(azimuth)*1.43);
	float y=elevation-.051*west;
	float u=.329+azimuth/1.92;
	u+=.081*smoothstep(.048,.688,-azimuth)-.136*smoothstep(.642,1.492,azimuth);
	float v=.278+(.114-y)/.617;
	float side=(mod(azimuth+TAU-.712,TAU)-.46)/4.39;
	float weight=smoothstep(.002,.087,u)*smoothstep(-.997,-.88,-u);
	vec3 north=textureLod(sunrise,vec2(side,clamp(.38-y*1.53,0.,.222)),.0).rgb;
	vec3 body=textureLod(sunrise,vec2(u,clamp(v,.0,.216)),.0).rgb;
	vec3 paint=mix(north,body,weight);
	vec3 horizon=mix(vec3(.26,.28,.55),vec3(1.025,.55,.315),smoothstep(-.15,.042,elevation));
	vec3 sky=mix(horizon,vec3(.154,.33,.741),smoothstep(.016,.249,elevation)*(.92-.56*west));
	paint=mix(sky,paint,smoothstep(.132,.193,y));
	paint=mix(paint,vec3(.093,.209,.502),smoothstep(.216,.339,y));
	paint=pow(max(paint,vec3(0.)),vec3(.94,.956,.867));
	paint+=vec3(1.49,.72,.233)*exp(-angle*6.84);
	paint+=vec3(3.4,2.5,1.84)*(1.-smoothstep(.017,.0198,angle));
	return paint;
}
