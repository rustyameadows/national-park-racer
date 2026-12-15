shader_type spatial;
#include "res://lighting/basin.gdshaderinc"
render_mode cull_disabled;
#include "res://surface_pool.gdshaderinc"
// A scrolling 32 m square. Each stamp stores its birth time plus a tile
// signature, so crossings a block away cannot wake an unrelated puddle.
uniform sampler2D wakes : filter_nearest,repeat_enable;

uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform sampler2D cork : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float length_m;
uniform bool mojave=false;
uniform vec3 earth_tint=vec3(1.0);
uniform float wet=0.;
uniform float snow=0.;
uniform float clock;
uniform float night;
uniform bool has_trees=false;
uniform sampler2D canopy:repeat_disable,filter_linear;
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

float disturbed(vec2 cell) {
	vec2 tile=floor(cell/256.);
	vec2 record=textureLod(wakes,(cell+.5)/256.,0.).rg;
	float age=clock-record.r;
	float strength=record.g-(tile.x+tile.y*256.);
	return age<.0 || age>1.53 || strength<=.0 || strength>=1. ? .0 :
		strength*(1.-smoothstep(.025,1.53,age));
}

float tire_wake(vec2 p){
	vec2 xy=p*8.-.5;
	vec2 it=floor(xy);
	vec2 f=fract(xy);
	return mix(mix(disturbed(it),disturbed(it+vec2(1.,0.)),f.x),
		mix(disturbed(it+vec2(0.,1.)),disturbed(it+1.),f.x),f.y);
}

// One expanding ring per irregularly offset drop. The ring shrinks
// away under minification rather than sparkling in the far road.
vec2 drops(vec2 p,float time){
	vec2 k=floor(p);
	vec3 a=fract(k.xyx*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	a=fract((a.xxy+a.yzz)*a.zyx);
	vec2 from_drop=fract(p)-.5+(a.xy-.5)*.28;
	float radius=length(from_drop);
	float age=fract(time*(.86+.44*a.x)+a.z);
	float offset=(radius-.32*age)*37.;
	float slope=offset*exp(-offset*offset*.46)*(1.-smoothstep(.15,.98,age));
	return from_drop*(slope/max(.023,radius));
}

// Supply the reflected tree line when the canopy is outside the frame.
// Project the ray into the same stand of trees that shades this section.
// A low ray can see between trunks below a crown. SSR adds nearby racers.
vec4 canopy_light(vec3 origin,vec3 ray,float reflectance){
	vec2 uv=(origin.xz-basin_rect.xy)*basin_rect.zw;
	vec2 step_xy=ray.xz*basin_rect.zw;
	float cover=0.;
	float shade=0.;
	for(int i=0;i<19;i++){
		float t=float(i);
		float r=3.+1.29*t+.093*t*t;
		vec2 tree=textureLod(canopy,uv+step_xy*r,0.).rg;
		float y=ray.y*r;
		float roof=tree.g*44.74;
		float crown=smoothstep(roof*.24,roof*.58+.1,y)*(1.-smoothstep(roof-2.,roof+2.,y));
		float trunk=smoothstep(.026,.36,tree.r);
		float hit=max(.58*crown,trunk)*(1.-smoothstep(42.,59.,r));
		float weight=(1.-cover)*hit;
		shade+=weight*(.22+.66*crown+.21*tree.g);
		cover+=weight;
	}
	vec3 grove=mix(vec3(.021,.032,.036),vec3(.137,.234,.159),shade);
	return vec4(grove*(1.-.88*night),reflectance*cover);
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
	// Follow the actual grooves cut by roadside._relief, including the loop seam.
	float lap=q.y*(6.2831853/length_m);
	float wandering=q.x+.21*sin(17.*lap)+.13*sin(33.*lap)+.056*(chips-.5);
	float groove=abs(abs(wandering)-1.84);
	float wheel=abs(groove-.74)+.071*(chips-.5);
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
	if(mojave){
		// The edge runs out into a fan of decomposed granite. Match the
		// bank on the far side of the geometry seam, even through bends.
		vec2 fan=site.xz/1.62;
		float scatter=texture(pattern,fan*.49).r;
		float wash=texture(pattern,fan*.037).r;
		float spill=smoothstep(4.32,6.35,border_d+.48*(scatter-.5)+.78*(coarse-.5));
		vec3 grit_color=mix(vec3(.276,.129,.064),vec3(.704,.51,.31),.64*scatter+.36*wash);
		stone=mix(stone,grit_color*(.83+.31*chips+.33*(grain-.5)),spill);
		stone*=vec3(1.,1.093,1.155);
	}
	stone*=earth_tint;
	stone=mix(stone,stone*vec3(.73,.76,.84),smoothstep(.35,.73,coarse)*.57);
	float frost=clamp(snow*(grain*.34+.48+.45*shoulder+.5*(mass-.46)-.38*rut),0.,1.);
	stone=mix(stone,vec3(.79,.84,.95),frost);
	// Ruts are worn smooth and slightly darker. Fines gather on either lip.
	float near_grit=1.-smoothstep(6.,23.,-VERTEX.z);
	float scour=clamp(rut*.8+.32*(1.-smoothstep(.12,.75,wheel)),0.,1.);
	float lip=smoothstep(.17,.28,wheel)*(1.-smoothstep(.32,.63,wheel));
	float scree=clamp(.22+lip*.47+.24*grain+.59*shoulder-.39*scour,0.,1.);
	float fragments=texture(pattern,site.xz*vec2(1.39,1.83)+.71).r;
	float chip_line=smoothstep(.46,.74,fragments);
	float faces=smoothstep(.56,.64,fragments);
	float grit=near_grit*scree*(.48+.74*chips)*(1.-.86*frost);
	stone*=1.+grit*(.48*faces-.44*chip_line+.54*(fragments-.47));
	stone=mix(stone,stone*vec3(1.14,1.16,1.22),grit*faces);
	stone=mix(stone,stone*vec3(.77,.79,.81),scour*(1.-frost));
	stone*=1.+.14*lip*(1.-frost);
	vec3 bank=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float puddle=0.;
	float wake=0.;
	if(wet>.0){
		float pool=standing_water(pattern,site,bank);
		float rim=clamp(pool+.15*rut+.15*(chips-.5)-.16*grit*faces,0.,1.);
		puddle=wet*smoothstep(.18,.84,rim);
		if(puddle>.005 && near_grit>.001)wake=tire_wake(site.xz)*near_grit;
		stone*=1.-wet*.22-puddle*.32;
	}

	// G holds wash, B indicates an exposed edge, A is built-up ground.
	// This data comes from the same section record as tire contact.
	float shore=(1.-COLOR.g)*step(.99,COLOR.r);
	float hazard=(1.-COLOR.b)*step(.99,COLOR.r);
	float swell=(1.-COLOR.a)*smoothstep(3.54,5.36,border_d);
	stone=mix(stone,stone*(.805+.56*gravel)+vec3(.085,.063,.03),swell);
	stone=mix(stone,vec3(.81,.89,1.)*(.85+.23*chips),swell*snow);
	// Darkened toe where the drifting snow or gravel first catches a tire.
	stone*=1.-.26*(1.-COLOR.a)*(1.-smoothstep(.0,.54,abs(border_d-4.16)));
	if(shore>.001){
		float ebb=.09*sin(q.y*2.51-clock*2.03)+.15*(dust-.5)+.26*(coarse-.49);
		float edge_dist=abs(q.x)-mix(3.19,4.,hazard)+ebb;
		float water=shore*smoothstep(-.21,.28,edge_dist);
		if(water>.005 && near_grit>.001)wake=tire_wake(site.xz)*near_grit;
		float wave=texture(pattern,vec2(q.x*.44-clock*.054,q.y*.083+clock*.047)).r;
		float foam=(1.-smoothstep(.03,.15,abs(edge_dist+.23*wave-.19)))*shore;
		float rainlet=sin(17.8*edge_dist+wave*9.+clock*2.);
		vec3 stream=mix(vec3(.078,.355,.385),vec3(.02,.184,.24),smoothstep(.0,2.,edge_dist));
		stream*=.83+.33*wave+.077*rainlet;
		stream=mix(stream,vec3(.53,.935,.96),smoothstep(.69,.95,wave)*.69);
		stream=mix(stream,vec3(.48,.765,.84),wake*(.26+.52*wave));
		stone=mix(stone,stream,water*(.55+.26*hazard+.16*wave));
		stone=mix(stone,vec3(.71,.953,.98),foam*(.42+.39*wave));
		puddle=max(puddle,water);
	}
	// Flush hazard stripes deliberately remain visible in snow or fog.
	// A wave board without these bars indicates a fully drivable ford.
	if(hazard>.001){
		float margin=abs(q.x)-5.296;
		float band=(1.-smoothstep(.163,.195,abs(margin)))*hazard;
		float marks=smoothstep(-.17,.17,sin((q.y+margin*.84)*3.64));
		vec3 signal=mix(vec3(1.,.391,.038),vec3(.038,.71,.85),shore);
		stone=mix(stone,mix(signal,vec3(.068,.041,.029),marks),band*(.84+.14*lum));
		puddle*=1.-band;
	}
	// Screen-space edge widths keep the chalk and checks readable at speed.
	vec2 width=clamp(fwidth(q)*.5,vec2(.001),vec2(.22));
	float edge=clamp(max(width.x,width.y),.006,.15);
	float gate=q.y>length_m*.5?q.y-length_m:q.y;
	vec2 paint=vec2(q.x,gate)+.032*(vec2(chips,flecks)-.5);
	float opacity=.64+.33*lum+.14*(chips-.5);
	float side=abs(paint.x);
	float abs_m=abs(paint.y);
	// Mineral-white and pine-black checks over an ochre keyline. A pair
	// of vermilion end tabs meets the flags above the line. Rubbed paint
	// in the grooves remains legible even on the pale gypsum course.
	if(abs_m<1.3 && side<5.69){
		float mask=1.-smoothstep(.64-edge,.64+edge,abs_m);
		float trim=1.-smoothstep(.062-edge,.062+edge,abs(abs_m-.755));
		vec2 wave=sin((paint+vec2(.0,.21333))*7.3631078);
		float checker=smoothstep(-edge*7.36,edge*7.36,wave.x*wave.y);
		float border=1.-smoothstep(5.11-edge,5.11+edge,side);
		float ground=(1.-smoothstep(.735-edge,.735+edge,abs_m))*(1.-smoothstep(5.172-edge,5.172+edge,side));
		vec3 ink=mix(vec3(.013,.03,.028),vec3(1.,.903,.746),checker);
		float pigment=clamp(.19+.87*opacity-.056*rut,.67,.983);
		stone=mix(stone,vec3(.026,.043,.037),ground*opacity);
		stone=mix(stone,ink,mask*border*pigment);
		stone=mix(stone,vec3(.945,.435,.038),trim*border*pigment);
		float tab=1.-smoothstep(.129-edge,.129+edge,abs(side-5.255));
		tab*=1.-smoothstep(.819-edge,.819+edge,abs_m);
		float rivet=1.-smoothstep(.079-edge,.079+edge,abs(abs_m-.657));
		stone=mix(stone,mix(vec3(.86,.101,.021),vec3(.985,.757,.356),rivet),tab*pigment);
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
	// Bumps turn with the surface. Avoid view-axis offsets which rotate
	// the apparent grain each time the chase camera swings.
	vec3 tx=normalize(cross(bank,vec3(0.,0.,1.)));
	vec3 tz=cross(tx,bank);
	vec2 cut=vec2(flecks2-.5,flecks-.5)*w*(1.-.65*scour);
	cut+=grit*vec2(fragments-.5,faces-chip_line)*.31;
	vec2 ripple=vec2(.0);
	if(puddle>.005 && near_grit>.001){
		ripple=.044*drops(site.xz*1.81,clock);
		ripple+=wake*vec2(chips-.5,lum-.5)*.27;
		ripple*=near_grit;
	}
	vec2 relief=mix(cut,ripple,puddle);
	NORMAL=normalize(n+mat3(VIEW_MATRIX)*(tx*relief.x+tz*relief.y));
	if(COLOR.r<.5)stone=mix(stone,vec3(.96,.57,.21),.39+.19*grain);
	float contact=ground_shadow();
	stone*=contact;
	vec4 skyfield=basin_sample(site.xz);
	stone*=.57+.43*skyfield.a;
	ALBEDO=stone;
	EMISSION=stone*(vec3(.012,.009,.013)+basin_fill(skyfield,bank));
	ROUGHNESS=clamp(.92-.09*dust-.12*scour-.18*wet+.043*chips,.41,.98);
	SPECULAR=.205;
	ROUGHNESS=mix(ROUGHNESS,.117+.047*chips+.37*wake,puddle);
	SPECULAR+=puddle*(.235-.11*wake);
	RADIANCE=vec4(0.);
	if(has_trees && puddle>.015){
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		RADIANCE=canopy_light(site,ray,smoothstep(.015,.84,puddle));
	}
	float reflected=pow(1.-clamp(dot(VIEW,NORMAL),.0,1.),4.);
	EMISSION+=mix(vec3(.24,.31,.35),vec3(.041,.056,.137),night)*puddle*(.025+.115*reflected)*skyfield.a*contact;
}
