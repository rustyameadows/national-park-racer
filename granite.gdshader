shader_type spatial;
#include "res://lighting/basin.gdshaderinc"
render_mode cull_disabled;
#include "res://lighting/valley.gdshaderinc"
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform sampler2D fleck:repeat_enable,filter_linear_mipmap;
varying vec3 position_m;
varying vec3 local;
void vertex(){
	position_m=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz/1.62;
	local=VERTEX;
}
#include "res://explore/sightline.gdshaderinc"
void fragment(){
	if(roaming) clear_view((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	vec3 flat_n=normalize(cross(dFdx(position_m),dFdy(position_m)));
	vec3 view=mat3(INV_VIEW_MATRIX)*VIEW;
	if(dot(flat_n,view)<0.)flat_n=-flat_n;
	vec3 n=normalize(mix(mat3(INV_VIEW_MATRIX)*NORMAL,flat_n,.34));
	vec2 p=position_m.xz+position_m.y*vec2(.68,.71);
	vec2 q=position_m.xy+position_m.z*vec2(-.75,.34);
	float broad=texture(grain,p*.008+q*.011).r-.5;
	float stain=texture(grain,q*.047+vec2(.03,.17)*broad).r-.5;
	float chip=texture(grain,p*.27+.072*stain).r-.5; chip=.5*chip+.5*(texture(grain,q*.25).r-.5);
	float crystal=texture(fleck,q*.77+chip*.013).r-.5;
	float granule=texture(grain,p*2.83).r-.5;
	vec3 face=mix(vec3(.594,.416,.303),vec3(.995,.873,.711),COLOR.r);
	float crust=smoothstep(.009,.221,broad*.83+stain+.34*chip+.17*crystal);
	vec3 tint=mix(face,face*vec3(.78,.69,.67),crust*.52);
	tint=mix(tint,vec3(.98,.807,.593),.23*smoothstep(.14,.79,n.y+stain));
	// Tension fractures cut across rock, with small lighter worn edges.
	vec3 dir=normalize(vec3(cos(COLOR.g*6.28),COLOR.b>.5?.18:2.85,sin(COLOR.g*6.28)));
	float joint=dot(dir,local)-COLOR.b+.43+.13*broad+.053*stain+.024*chip;
	float crack=(1.-smoothstep(.002,.014,abs(joint)))*smoothstep(.13,.39,COLOR.g)*(1.-smoothstep(.4,.82,local.y+stain));
	float lip=(1.-smoothstep(.008,.045,abs(joint+.021)))*smoothstep(.33,.58,COLOR.g);
	float crevice=smoothstep(-.9,.49,local.y+.28*n.y+.16*broad);
	tint*=.959+.28*broad+.21*stain+.14*chip+.176*crystal+.11*granule-.21*crack+.057*lip;
	// Dark desert varnish in drip marks, pale feldspar on chipped edges.
	vec2 face_uv=vec2(position_m.x*.92+position_m.z*.79,position_m.y);
	float drip=texture(grain,face_uv*vec2(.165,.028)+.042*chip).r-.5;
	float stripe=smoothstep(.02,.37,drip+.72*stain+.43*broad+.21*chip);
	float oxide=(1.-smoothstep(.12,.74,abs(n.y)))*stripe;
	float feldspar=smoothstep(.18,.32,crystal+.58*granule);
	tint*=mix(vec3(1.),vec3(.59,.51,.47),oxide*.38);
	tint*=1.+.084*feldspar;
	float seams=smoothstep(.0,.95,UV.x);
	tint*=1.-.39*seams;
	vec3 base=pow(max(vec3(.01),tint),vec3(2.2));
	vec4 skyfield=basin_sample(position_m.xz*1.62);
	float exposed=clamp(.73*crevice+.27*skyfield.a,0.,1.);
	ALBEDO=base*mix(vec3(.19,.155,.21),vec3(.897,.885,.857),exposed);
	ALBEDO*=valley_light(position_m,n,length(VERTEX),basin_color.a);
	EMISSION=ALBEDO*basin_fill(skyfield,n)*(.69+.59*crevice);
	float z=stain*.068+chip*.018+crystal*.005+granule*.002-crack*.021+.028*drip+.0018*feldspar;
	vec3 a=dFdx(position_m),b=dFdy(position_m);
	vec3 tx=cross(b,n),ty=cross(n,a);
	float area=dot(tx,a);
	vec3 grad=(tx*dFdx(z)+ty*dFdy(z))*sign(area)/max(.000001,abs(area));
	NORMAL=mat3(VIEW_MATRIX)*normalize(n-grad*.67*inversesqrt(1.+1.85*dot(grad,grad)));
	SPECULAR=.197+.081*feldspar;
	ROUGHNESS=.86-.26*feldspar;
}
