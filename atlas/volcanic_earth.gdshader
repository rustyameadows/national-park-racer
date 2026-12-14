shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D crags : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float snow;
uniform float wet;
uniform int region;
varying vec3 site;
varying vec3 terrain;
float grit(vec2 p){return texture(grain,p).r;}
void vertex(){
 site=VERTEX/1.65;
 terrain=NORMAL;
 POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
 POSITION.z+=.000039;
}
void fragment(){
	float distance_to_eye=length(VERTEX);
	vec2 xz=site.xz;
	float broad=grit(xz*.004);
	float speck=grit(xz*.044+.018*broad);
	float fine=grit(xz*.447);
	float dotty=texture(crags,xz*.29).r;
	float cut=1.-smoothstep(.46,.93,terrain.y);
	float opacity=1.;
	float green=smoothstep(.45,.795,COLOR.r+.16*(broad-.5));
	float lum=COLOR.g;
	vec3 albedo;
	vec3 normal=terrain;
	if(region==1){
		// Cross-bedded snow white gypsum. The ripples align with the
		// prevailing wind. Break up the crests before they grow subpixel.
		float wave=dot(xz,vec2(3.,8.4))+1.04*sin(.99*xz.x+.57*xz.y)+17.*speck+32.*broad;
		float edge=1.-smoothstep(1.26,2.75,fwidth(wave));
		float broad_wave=dot(xz,vec2(1.73,3.86))+9.7*broad+6.4*speck+1.36*sin(xz.x*.72+.25*xz.y);
		float coarse=1.-smoothstep(1.8,3.4,fwidth(broad_wave));
		float intensity=edge*(.17+.83*smoothstep(.27,.68,speck));
		float band=sin(wave)+.32*cos(wave*2.);
		float gypsum=cos(wave)-.58*sin(wave*2.);
		normal=normalize(terrain-intensity*gypsum*vec3(.21,.0,.41)-vec3(.137,.0,.215)*coarse*cos(broad_wave));
		float lit=smoothstep(.18,.95,normal.y);
		vec3 low=vec3(.30,.295,.452);
		vec3 high=vec3(.816,.724,.666);
		float ridge=.19+.44*broad+.24*speck+.17*lit+.184*intensity*band+.16*coarse*sin(broad_wave);
		albedo=mix(low,high,ridge)*(.875+.10*fine+.117*dotty);
		// Tawny hollows in the vegetated, lower interdune basin.
		float sand=smoothstep(.0,.173,.87-lum+.018*(broad-.5));
		albedo=mix(albedo,vec3(.61,.433,.229)*(.75+.44*fine),sand*.422);
		opacity=.958;
	}else if(region==2){
		// The center of the flow is charcoal. Warmer, oxidized cinder
		// flecks increase along the cone-facing southeast slope.
		float oxide=smoothstep(.544,.74,broad*.75+speck*.43+site.y*.001);
		float crumbs=smoothstep(.37,.63,dotty*.58+.32*fine+.23*speck);
		float band=smoothstep(.165,.89,site.x*.003+site.z*.001+.29);
		vec3 clinker=mix(vec3(.035,.031,.05),vec3(.155,.102,.088),crumbs*.85);
		albedo=mix(clinker,vec3(.29,.076,.036),oxide*(.47+.44*band));
		albedo*=.62+.44*fine+.35*speck;
		albedo*=.80+lum*.61;
		normal=normalize(terrain+vec3((fine-.5)*.31,.0,(dotty-.5)*.33));
		opacity=.785;
	}else{
		float bare=smoothstep(.37,.73,lum+.23*(speck-.48));
		vec3 dry=mix(vec3(.41,.26,.101),vec3(.27,.37,.048),green);
		vec3 soil=mix(vec3(.49,.253,.113),vec3(.89,.786,.563),smoothstep(.23,.73,speck));
		albedo=mix(dry,soil,bare)*(.76+.34*fine+.21*dotty);
		opacity=.59;
	}
	float fade=1.-smoothstep(193.,414.,distance_to_eye);
	ALBEDO=albedo*(1.-.32*wet);
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
	SPECULAR=.115;
	ROUGHNESS=.928;
	ALPHA=opacity*fade*(1.-snow);
}
