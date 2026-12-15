// Distance to archived footpath vertices in hundredths of a metre.
// 1 Hidden Valley, 2 Hall of Mosses, 3 Cook’s Meadow. 0 in races.
uniform int footway=0;
uniform vec2 field_origin=vec2(0.);
uniform float field_extent=1.;
uniform sampler2D field_way:repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D field_water:repeat_disable,filter_linear_mipmap_anisotropic;
float water_coverage(vec2 xz){
	vec2 at=(xz-field_origin)/field_extent;
	if(any(lessThan(at,vec2(.0)))||any(greaterThan(at,vec2(1.)))) return 0.;
	return texture(field_water,at).r;
}
uniform sampler2D field_lines:repeat_disable,filter_linear;
uniform float trail_width=1.;
uniform sampler2D trail_distance:repeat_disable,filter_linear_mipmap_anisotropic;
vec3 hiking_surface(vec3 earth,vec2 xz,sampler2D grit_map,float damp,float snowpack){
	vec2 uv=xz/trail_width+.5;
	float d=texture(trail_distance,uv).r*2.55;
	if (max(abs(uv.x-.5),abs(uv.y-.5))>.5) d=3.;
	vec2 at=(xz-field_origin)/field_extent;
	vec2 path=texture(field_way,at).rg;
	if(any(lessThan(at,vec2(.0)))||any(greaterThan(at,vec2(1.)))) path=vec2(.0);
	float broad=texture(grit_map,xz*.064).r;
	float fleck=texture(grit_map,xz*.66).r;
	float grit=texture(grit_map,xz*2.41).r;
	float width=footway==1?.415:footway==2?.66:1.085;
	float fringe=footway==3?.043:.122;
	float edge=d+fringe*(2.*broad+fleck+grit-2.);
	float strength=1.-smoothstep(width-fringe,width+fringe,edge);
	vec3 stone=footway==1?vec3(.425,.213,.086):footway==2?vec3(.224,.155,.102):vec3(.118,.121,.127);
	float sand=.49+.38*broad+.40*fleck+.24*grit;
	stone*=sand*(.88+.3*smoothstep(.09,.58,edge));
	stone*=1.-damp*.26;
	stone=mix(stone,vec3(.79,.85,.92),.76*snowpack);
	vec3 lay=footway==1?vec3(.40,.21,.091):vec3(.22,.147,.087);
	if(path.y>.63) lay=vec3(.128,.129,.135);
	else if(path.y>.38) lay=vec3(.31,.18,.093);
	float kind=path.g*255.;
	float coverage=smoothstep(.1,.9,path.x+(grit-.51)*.19)*.91;
	// Physical signed distance to a main road. Fade narrow lines into
	// the road at grazing angles rather than aliasing at driving speed.
	float gap=abs((texture(field_lines,at).r*255.-128.)/16.);
	float aa=max(.013,.54*fwidth(gap));
	if(kind>200.) {
		float aggregate=.77+broad*.15+fleck*.17+(grit-.5)*.26;
		vec3 asphalt=footway==1?vec3(.105,.091,.089):vec3(.086,.091,.099);
		lay=asphalt*aggregate;
		if(kind<216.) lay=mix(vec3(.33,.202,.099),vec3(.48,.32,.19),grit)*(.69+.57*fleck);
		if(kind>242.) {
			float yellow=(1.-smoothstep(.045-aa,.061+aa,abs(gap-.137)))*float(footway!=3);
			float white=1.-smoothstep(.045-aa,.06+aa,abs(gap-3.44));
			float wear=(.27+.61*fleck+.12*grit)*(1.-smoothstep(.04,.44,aa));
			lay=mix(lay,vec3(.83,.476,.075),yellow*wear);
			lay=mix(lay,vec3(.757,.734,.678),white*wear);
		}
		coverage=smoothstep(.08,.96,path.x+(grit-.51)*.23);
	} else lay*=sand;
	lay*=1.-damp*.32;
	lay=mix(lay,vec3(.78,.86,.93),.72*snowpack);
	earth=mix(earth,lay,coverage);
	return mix(earth,stone,strength*(footway==3?.97:footway==1?.90:.78));
}
