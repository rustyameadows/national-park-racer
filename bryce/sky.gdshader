shader_type sky;
// Fixed celestial directions. The cloud canopy extends across the distant elevation mesh.
uniform sampler2D sunrise : source_color, filter_linear_mipmap, repeat_disable;

void sky() {
	vec3 d = EYEDIR;
	float azimuth = mod(atan(d.x,-d.z)-1.821+3.141593,6.283185)-3.141593;
	float elevation = asin(d.y);
	float u = .329+(azimuth+.492)/1.92;
	u+=.081*smoothstep(.54,1.18,-azimuth)-.136*smoothstep(.15,1.,azimuth);
	float v = .278+(.114-elevation)/.617;
	// The rear panorama spans the seam in atan(). Fade it only in the
	// overlap at each edge of the sunrise painting, away from its sun.
	float side=(mod(azimuth+6.283185-.22,6.283185)-.46)/4.39;
	
	vec3 north = textureLod(sunrise,vec2(side,clamp(.38-elevation*1.53,.0,.231)),.0).rgb;
	vec3 body = textureLod(sunrise,vec2(u,min(v,.302)),.0).rgb;
	float weight=smoothstep(.002,.087,u)*smoothstep(-.997,-.88,-u);
	vec3 painting=mix(north,body,weight);
	painting=mix(painting,vec3(.137,.237,.53),smoothstep(.189,.285,elevation));
	// Below the clouds, the actual Bryce terrain supplies the horizon.
	float daylight=exp(-abs(azimuth+.492)*1.6);
	vec3 low=mix(vec3(.333,.308,.547),vec3(.978,.518,.312),smoothstep(-.133,.051,elevation));
	low=mix(low,vec3(.361,.532,.946),smoothstep(.042,.18,elevation)*(.91-daylight*.61));
	float sun_distance=length(vec2(azimuth+.492,elevation-.114));
	low+=vec3(1.05,.615,.153)*exp(-sun_distance*5.9);
	float bands=sin(232.*elevation+1.13*cos(azimuth*4.))*.013+sin(346.*elevation-.32*sin(azimuth*9.))*.017;
	low+=vec3(1.,.81,.34)*daylight*bands;
	painting=mix(low,painting,smoothstep(.079,.147,elevation));
	float r=length(vec2((u-.329)*2.0,(v-.278)*.596));
	// Restore a circular solar disc at the wide chase lens.
	vec3 rays=.5*(textureLod(sunrise,vec2(.317,v),0.).rgb+textureLod(sunrise,vec2(.342,v),0.).rgb);
	painting=mix(painting,rays,1.-smoothstep(.0235,.028,r));
	// Compensate for the filmic curve, keep the lavender shadows and apricot rim.
	painting=pow(painting,vec3(.94,.956,.867))*1.012;
	painting+=vec3(2.33,1.88,1.14)*smoothstep(-.0194,-.018,-r);
	COLOR=painting;
}
