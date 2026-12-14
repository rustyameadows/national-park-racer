shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D cork : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float length_m;
uniform vec3 earth_tint=vec3(1.0);
uniform float wet=0.;
uniform float snow=0.;
uniform float clock;
uniform float night;
uniform int shadow_count;
uniform vec4 positions[12];
uniform vec4 tangents[12];
varying vec3 site;
void vertex() {
	site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
// Occlusion from the floor pan and tires in surface space. The footprint
// stays on the road through a hop even when the chassis pitches.
float ground_shadow(){
	float dim=0.;
	for(int i=0;i<shadow_count;i++){
		vec3 a=site-positions[i].xyz;
		if(dot(a,a)>5.86)continue;
		vec3 f=tangents[i].xyz;
		vec3 side=normalize(vec3(-f.z,0.,f.x));
		float above=positions[i].w;
		float strength=tangents[i].w;
		vec2 pos=vec2(abs(dot(a,side)),dot(a,f));
		float pad=length(max(vec2(0.),abs(pos)-vec2(.294,.47)));
		float weight=(1.-smoothstep(.01,.564+.15*above,pad))*.775;
		vec2 rear=(pos-vec2(.728,-.748))*vec2(1.05,.86);
		vec2 front=(pos-vec2(.663,.78))*vec2(1.13,.93);
		float grip=min(length(rear),length(front));
		float patch=(1.-smoothstep(.108,.414+.217*above,grip))*(.88-.55*above);
		float penumbra=(1.-smoothstep(.0,.835,pad))*.21;
		dim=max(dim,strength*(1.-smoothstep(.0,1.13,above))*min(.936,max(weight,patch)+penumbra));
	}
	return 1.-dim;
}

float press(vec2 q) {
	vec2 xy = 1.0-abs(fract(q*.5)*2.-1.);
	vec3 c=texture(cork,xy).rgb;
	return clamp(dot(c,vec3(1.42,1.03,.38)),0.,1.);
}

void fragment(){
	vec2 q=UV;
	float mass=texture(pattern,q*vec2(.034,.014)).r;
	float chips=texture(pattern,q*vec2(.5,.31)).r;
	float dust=texture(pattern,q*vec2(.142,.03)).r;
	float grain=texture(pattern,q*vec2(.77,.036)).r;
	float d=abs(q.x)+(chips-.5)*.065+(dust-.5)*.13;
	vec2 uv=q*.113+.025*vec2(mass,dust);
	float flecks=press(uv);
	float flecks2=press(mat2(vec2(.69,.721),vec2(-.721,.69))*uv*2.37);
	// Fine ochre dust on the packed tread. The two rotated impressions
	// break up the grain, particularly in the lower corners of the chase view.
	float lum=clamp((.52*flecks+.48*flecks2-.56)*1.17+.45,.0,1.);
	float earth=clamp(.18+.30*mass+.24*grain+.44*lum+.15*(chips-.5),.0,1.);
	vec3 stone=mix(vec3(.256,.131,.085),vec3(.754,.47,.287),earth);
	float wandering=q.x+.19*sin(q.y*.122)+.33*(dust-.5);
	float groove=abs(abs(wandering)-1.88);
	float wheel=abs(groove-.867)+.071*(chips-.5);
	float rut=1.-smoothstep(.08,.38,wheel);
	float wheel_edge=1.-smoothstep(.0,.066,abs(wheel-.204));
	float mottling=smoothstep(.22,.74,.61*mass+.39*chips);
	stone*=.87+.153*dust+.19*(grain-.5)-.112*rut+.038*wheel_edge;
	stone*=.89+.221*mottling+.31*(flecks2-.5)+.19*(chips-.5);
	// A scatter of sand grains picks out the flow of the wheel grooves.
	float pebble=texture(pattern,q*vec2(1.32,1.07)).r;
	stone=mix(stone,stone*vec3(.63,.56,.48),smoothstep(.67,.79,pebble)*(.29+.48*mottling));
	// A pale crushed-stone margin frays into the orange bank.
	float border_d=d+.38*(dust-.5)+.19*(lum-.5);
	float shoulder=smoothstep(4.11,5.71,border_d);
	float gravel=smoothstep(.54,.82,.54*chips+.68*flecks2);
	vec3 sand=mix(vec3(.485,.169,.058),vec3(.918,.479,.183),mass*.29+chips*.24+lum*.47);
	sand=mix(sand,vec3(.939,.693,.418),.47*gravel);
	stone=mix(stone,sand,shoulder);
	float chalk=1.-smoothstep(.0,.131,abs(border_d-5.054));
	stone=mix(stone,vec3(.956,.677,.345),chalk*(.27+.42*lum));
	stone*=1.-.145*smoothstep(5.71,6.53,border_d);
	// Pressed gravel, knifed in broad strokes. Preserve a continuous
	// profile across the loop seam and let the sun catch the raised edges.
	float coarse=texture(pattern,site.xz*vec2(.044,.034)).r;
	float ridge=texture(pattern,q*vec2(.25,.025)+.009*chips).r;
	vec3 verge=vec3(.18,.092,.056)*(.44+1.19*coarse);
	stone=mix(stone,verge,smoothstep(4.56,6.32,border_d)*(.58+.48*grain));
	stone*=.64+.22*mass+.13*coarse+.16*(ridge-.5)-.063*rut;
	stone*=earth_tint;
	stone=mix(stone,stone*vec3(.73,.76,.84),smoothstep(.35,.73,coarse)*.57);
	float frost=clamp(snow*(grain*.34+.48+.45*shoulder+.5*(mass-.46)-.38*rut),0.,1.);
	stone=mix(stone,vec3(.79,.84,.95),frost);
	float puddle=wet*smoothstep(.425,.665,mass*.53+grain*.23+dust*.18+.08*rut);
	stone*=1.-wet*.19;
	// Screen-space edge widths keep the chalk and checks readable at speed.
	vec2 width=clamp(fwidth(q)*.5,vec2(.001),vec2(.22));
	float edge=clamp(max(width.x,width.y),.006,.15);
	float gate=q.y>length_m*.5?q.y-length_m:q.y;
	vec2 paint=vec2(q.x,gate)+.032*(vec2(chips,flecks)-.5);
	float opacity=.64+.33*lum+.14*(chips-.5);
	float side=abs(paint.x);
	float abs_m=abs(paint.y);
	if(abs_m<1.3 && side<5.39){
		float mask=1.-smoothstep(.64-edge,.64+edge,abs_m);
		float trim=1.-smoothstep(.058-edge,.058+edge,abs(abs_m-.73));
		vec2 wave=sin((paint+vec2(.0,.21333))*7.3631078);
		float checker=smoothstep(-edge*7.36,edge*7.36,wave.x*wave.y);
		vec3 ink=mix(vec3(.021,.023,.023),vec3(.98,.835,.64),checker);
		ink=mix(ink,vec3(.95,.438,.05),trim);
		float border=1.-smoothstep(5.11-edge,5.11+edge,side);
		stone=mix(stone,ink,(mask+trim-mask*trim)*border*opacity);
	}
	if(gate< -2.42 && gate> -23.1){
		// Six pairs of open-backed boxes line up with the twelve starting karts.
		vec2 box=vec2(abs(side-1.9),mod(paint.y+4.2+1.7,3.4)-1.7);
		float dx=abs(box.x-1.154);
		float dy=abs(box.y-1.30);
		float line=1.-smoothstep(.048-edge,.048+edge,min(dx,dy));
		float fade=1.-smoothstep(.052-edge,.052+edge,max(box.x-1.154,box.y-1.30));
		float tab=smoothstep(-1.26,-1.22,box.y);
		float corner=step(1.10,box.y)*step(.926,box.x);
		stone=mix(stone,mix(vec3(1.,.895,.645),vec3(.884,.234,.021),corner),fade*line*tab*opacity);
	}
	vec3 n=normalize(NORMAL);
	float w=(.237+.187*shoulder)*(1.0-smoothstep(6.,18.,-VERTEX.z));
	NORMAL=normalize(n+vec3(w*(flecks2-.5),w*(flecks-.5),.0));
	if(COLOR.r<.5)stone=mix(stone,vec3(.96,.57,.21),.39+.19*grain);
	stone*=ground_shadow();
	ALBEDO=stone;
	EMISSION=stone*vec3(.023,.012,.018);
	ROUGHNESS=.884-.1*dust;
	SPECULAR=.2;
	ROUGHNESS=mix(ROUGHNESS,.188,puddle);
	SPECULAR+=puddle*.13;
	float rain=sin(site.x*10.+sin(5.7*site.z+clock*4.))*.31+.46;
	NORMAL=normalize(mix(NORMAL,normalize(n+vec3(.01*(rain-.5),.01*(chips-.5),.0)),puddle));
	float reflected=pow(1.-clamp(dot(VIEW,NORMAL),.0,1.),3.);
	EMISSION+=mix(vec3(.32,.45,.54),vec3(.041,.056,.137),night)*puddle*(.066+.31*reflected)*ground_shadow();
}
