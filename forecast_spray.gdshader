shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled,skip_vertex_transform;
#include "res://surface_pool.gdshaderinc"
uniform sampler2D soil:repeat_enable,filter_linear_mipmap;
uniform vec4 left_patch[288];
uniform vec4 right_patch[288];
uniform vec4 axle_back[288];
uniform int latest;
uniform float sec;
uniform float night;
uniform float snow;
uniform float rainfall;
varying vec4 water;
varying float mist;
vec3 dice(float f){
	vec3 p=fract(f*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.xxy+p.yzz)*p.zyx);
}

void vertex(){
	int kart=INSTANCE_ID/340;
	float index=float(INSTANCE_ID);
	vec3 a=dice(index+23.);
	vec3 b=dice(index+117.);
	float fine=step(.832,a.z);
	float right=step(.5,fract(index*.5));
	float life=mix(.115+.136*b.z,.24+.121*b.z,fine);
	float age=fract(a.y+sec/life);
	float t=age*life;
	float ticks=t*60.;
	int past=(latest+24-int(floor(ticks)))%24;
	int slot=past*12+kart;
	int before=((past+23)%24)*12+kart;
	vec4 axis=axle_back[slot];
	vec4 patch=mix(left_patch[slot],right_patch[slot],right);
	vec4 last_patch=mix(left_patch[before],right_patch[before],right);
	if(patch.w<=.0 || axis.w<=.0 || distance(patch.xyz,CAMERA_POSITION_WORLD)>59.){
		VERTEX=vec3(.0,.0,1.);
		water=vec4(.0);
		mist=.0;
	}else{
		vec3 across=normalize(right_patch[slot].xyz-left_patch[slot].xyz);
		vec3 up=normalize(cross(axis.xyz,across));
		vec3 delta=last_patch.xyz-patch.xyz;
		if(dot(delta,delta)>2.4 || last_patch.w<=.0 || axle_back[before].w<=.0)delta=axis.xyz*axis.w/60.;
		vec3 origin=patch.xyz+delta*fract(ticks);
		float immersion=rainfall<0. ? .94 : mix(standing_water(soil,origin,up)*rainfall,.89,snow);
		float speed=axis.w;
		float pump=smoothstep(.67,16.,speed);
		float load=clamp(patch.w*.87,.5,1.61);
		float throw_y=(1.53+a.x*5.33)*sqrt(pump)*(.41+.66*immersion)*load;
		float height=.029+max(.0,t*(throw_y-10.*t));
		float drag=(1.-exp(-t*3.4))*.294;
		float launch=(2.5+5.1*b.y)*(.49+.62*immersion)*load;
		float outward=mix(-1.,1.,right)*(.044+launch*drag)+(a.z-.43)*.19;
		// Ballistic water retains some of the wheel's forward speed.
		// Fine mist hangs in the wake after a turn, leap or hard stop.
		float carry=mix(.71+.21*b.x,.12+.39*b.x,fine)*drag;
		vec3 center=origin-delta*60.*carry+up*height+across*outward;
		vec3 p=(VIEW_MATRIX*vec4(center,1.)).xyz;
		float blend=smoothstep(.76,2.48,-p.z)*(1.-smoothstep(28.,55.,-p.z));
		float size=(mix(.006,.033,b.z*b.z)+snow*.011)*(.72+.42*immersion);
		vec2 shape=VERTEX.xy;
		if(fine>.5){
			size=.14+age*(.57+.46*b.x);
			shape*=vec2(1.12,.79);
		}else{
			vec3 trajectory=up*(throw_y-20.*t)+across*((right*2.-1.)*launch);
			vec2 v=normalize((mat3(VIEW_MATRIX)*trajectory).xy+vec2(.0001));
			shape=v*VERTEX.y*(1.16+2.72*(1.-age))+vec2(-v.y,v.x)*VERTEX.x;
		}
		p.xy+=shape*size;
		float white=pow(b.y,4.)*1.03;
		vec3 lit=mix(vec3(.92,1.17,1.46),vec3(.42,.58,.79),night);
		lit+=white*mix(vec3(1.),vec3(.92,.61,.29),night);
		float alpha=load*pump*(1.-smoothstep(.36,1.,age))*mix(.78,.085,fine)*(.26+.93*immersion);
		mist=fine;
		water=vec4(lit,alpha*blend);
		VERTEX=p;
	}
}
void fragment(){
	float r=length(UV-.5);
	float bead=1.-smoothstep(.095,.48,r);
	float fade=1.-smoothstep(.0,.5,r);
	ALPHA=water.w*mix(bead,fade*fade,mist);
	ALBEDO=water.rgb;
}
