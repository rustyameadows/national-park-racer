shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled,skip_vertex_transform;
uniform vec4 left_patch[12];
uniform vec4 right_patch[12];
uniform vec4 axle_back[12];
uniform float sec;
uniform float night;
uniform float snow;
varying vec4 water;
varying float mist;
vec3 dice(float f){
	vec3 p=fract(f*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.xxy+p.yzz)*p.zyx);
}
void vertex(){
	int wheel=INSTANCE_ID/340;
	float index=float(INSTANCE_ID);
	vec4 axis=axle_back[wheel];
	float right=step(.5,fract(index*.5));
	vec4 patch=mix(left_patch[wheel],right_patch[wheel],right);
	vec3 across=normalize(right_patch[wheel].xyz-left_patch[wheel].xyz);
	vec3 up=normalize(cross(axis.xyz,across));
	vec3 a=dice(index+23.);
	vec3 b=dice(index+117.);
	float speed=axis.w;
	float pump=smoothstep(.67,16.,speed);
	float age=fract(a.y+sec*(2.57+3.43*b.x));
	float t=age*(.073+.188*b.z);
	float fine=step(.832,a.z);
	float throw_y=(1.69+a.x*5.34)*sqrt(pump);
	float height=.025+max(.0,t*(throw_y-12.*t));
	float drag=(1.-exp(-t*3.4))*.294;
	float outward=mix(-1.,1.,right)*(.034+(2.3+5.9*b.y)*drag)+(a.z-.43)*.19;
	// The fine mist follows the racing line while coarser
	// droplets are launched into a fan outside the contact patch.
	float trail=mix(.033+.194*b.x,.26+.46*b.x,fine)*speed*t+.083*a.x;
	vec3 center=patch.xyz+axis.xyz*trail+up*height+across*outward;
	vec3 p=(VIEW_MATRIX*vec4(center,1.)).xyz;
	float blend=smoothstep(.76,2.48,-p.z)*(1.-smoothstep(28.,55.,-p.z));
	float size=mix(.007,.032,b.z*b.z)+snow*.011;
	vec2 shape=VERTEX.xy;
	if(fine>.5){
		size=.14+age*(.71+.69*b.x);
		shape*=vec2(1.12,.79);
	}else{
		vec2 v=normalize(vec2((right*2.-1.)*(2.3+5.9*b.y),throw_y-24.*t));
		shape=v*VERTEX.y*(1.16+2.72*(1.-age))+vec2(-v.y,v.x)*VERTEX.x;
	}
	p.xy+=shape*size;
	float white=pow(b.y,4.)*1.03;
	vec3 lit=mix(vec3(.92,1.17,1.46),vec3(.42,.58,.79),night);
	lit+=white*mix(vec3(1.),vec3(.92,.61,.29),night);
	float alpha=patch.w*pump*(1.-smoothstep(.42,1.,age))*mix(.73,.088,fine);
	mist=fine;
	water=vec4(lit,alpha*blend);
	VERTEX=p;
}
void fragment(){
	float r=length(UV-.5);
	float bead=1.-smoothstep(.095,.48,r);
	float fade=1.-smoothstep(.0,.5,r);
	ALPHA=water.w*mix(bead,fade*fade,mist);
	ALBEDO=water.rgb;
}
