// Distance to archived footpath vertices in hundredths of a metre.
// 1 Hidden Valley, 2 Hall of Mosses, 3 Cook’s Meadow. 0 in races.
uniform int footway=0;
uniform float trail_width=1.;
uniform sampler2D trail_distance:repeat_disable,filter_linear_mipmap_anisotropic;
vec3 hiking_surface(vec3 earth,vec2 xz,sampler2D grit_map,float damp,float snowpack){
	vec2 uv=xz/trail_width+.5;
	float d=texture(trail_distance,uv).r*2.55;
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
	return mix(earth,stone,strength*(footway==3?.97:footway==1?.90:.78));
}
