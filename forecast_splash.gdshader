shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,skip_vertex_transform;
#include "res://surface_pool.gdshaderinc"
uniform sampler2D soil:repeat_enable,filter_linear_mipmap;
uniform float sec;
uniform float amount;
uniform float night;
varying vec4 drop;
// Each mapped impact lifts a small crown, then a pair of droplets rebound.
void vertex(){
	float id=float(INSTANCE_ID);
	vec3 seed=fract(vec3(id)*vec3(.3882,.7132,.9751));
	float f=fract(sec*(1.36+seed.y*2.08)+seed.x);
	vec3 p=MODELVIEW_MATRIX[3].xyz;
	float h=f*(1.-f)*4.;
	float alpha=smoothstep(.0,.08,f)*(1.-smoothstep(.3,.93,f));
	float pool=standing_water(soil,MODEL_MATRIX[3].xyz,MODEL_MATRIX[1].xyz);
	float size=(.061+.166*seed.z)*(.58+.74*pool);
	alpha*=.19+.92*pool;
	alpha*=smoothstep(1.1,4.,-p.z)*(1.-smoothstep(13.,33.,-p.z));
	drop=vec4(f,h,seed.y,alpha);
	p.xy+=vec2(VERTEX.x*1.43,VERTEX.y+.48)*size;
	VERTEX=p;
}
void fragment(){
	vec2 p=vec2(UV.x-.5,1.-UV.y);
	float t=drop.x;
	float side=abs(p.x);
	float f=drop.y;
	float y=f*(p.x>0.?.59:.87);
	float left=length(vec2(side-.29*t,p.y-y)*vec2(1.65,1.));
	float bead=1.-smoothstep(.016,.113,left);
	float fan=(1.-smoothstep(.031,.149,abs(side-.56*p.y)));
	fan*=1.-smoothstep(.018,.52*max(.1,f),p.y);
	float smoke=1.-smoothstep(.051,.23,length(vec2(p.x,p.y*1.8)));
	float a=max(bead,max(fan*(1.-t),smoke));
	ALBEDO=mix(vec3(.99,1.22,1.49),vec3(.42,.61,.96),night);
	ALPHA=drop.w*amount*a*.55;
}
