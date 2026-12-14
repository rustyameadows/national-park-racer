shader_type sky;
// Fixed celestial directions. The cloud canopy extends across the distant elevation mesh.
uniform sampler2D sunrise : source_color, filter_linear_mipmap, repeat_disable;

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
	float azimuth = mod(atan(d.x,-d.z)+1.287+3.141593,6.283185)-3.141593;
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
	// Below the clouds, the actual Hidden Valley terrain supplies the horizon.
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
	float west=exp(-sun_distance*2.);
	vec3 dusk=mix(vec3(.131,.123,.341),vec3(1.18,.395,.179),west);
	painting=mix(painting*vec3(1.13,.836,.99),dusk,.16+.18*smoothstep(.065,.44,elevation));
	painting+=vec3(1.,.31,.056)*.28*exp(-sun_distance*7.);
	if(clear_day>.5){
		float level=clamp(elevation,.0,1.);
		vec3 noon=mix(vec3(.53,.732,.96),vec3(.029,.248,.69),smoothstep(-.064,.49,level));
		noon=mix(noon,vec3(.014,.149,.48),smoothstep(.33,1.16,level));
		vec2 bank=d.xz*(.072/(level+.17));
		float cotton=textureLod(grain,bank,0.).r;
		float shadow=textureLod(grain,bank*2.47+vec2(.76,.31),0.).r;
		float fringe=textureLod(grain,bank*5.62,0.).r;
		float cloud=smoothstep(.542,.644,.66*cotton+.26*shadow+.14*fringe-.083*level);
		float angle=distance(d,normalize(vec3(-.87,.87,.20)));
		vec3 puff=mix(vec3(.68,.78,.97),vec3(1.43,1.34,1.24),smoothstep(.36,.68,.59*shadow+.41*cotton));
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
		float moon=distance(d,normalize(vec3(.87,.274,-.43)));
		cosmos+=vec3(.64,.75,1.)*(.71*exp(-moon*15.)+.23*exp(-moon*5.));
		cosmos+=vec3(2.1,2.,1.65)*(1.-smoothstep(.021,.023,moon))*(.79+cloud*.31);
		painting=mix(painting,cosmos,night);
	}
	COLOR=painting;
}
