shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Two interleaved volumes. Particles wrap beyond the visible radius in
// world space so driving through the rain does not carry the rain along.
uniform float sec;
uniform int kind;
uniform vec3 motion;
uniform vec3 tint : source_color;
uniform float night;
varying vec4 pigment;
varying float shape;
vec3 dice(float f){
	vec3 p=fract(f*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.xxy+p.yzz)*p.zyx);
}
void vertex(){
	float id=float(INSTANCE_ID)+.17;
	vec3 a=dice(id);
	vec3 b=dice(id+129.2);
	vec3 c=dice(id+2397.55);
	// Separate wind phase from the position seed to prevent streaks clumping.
	float f=sec+6.28*c.y;
	float outer=step(.5,fract(id*.5));
	float width=mix(18.,49.,outer);
	vec3 size=vec3(width,width*.69,width);
	vec3 particle=(a-.5)*size;
	float wind=sin(.71*f+3.*b.z);
	float seed=c.z*6.28;
	vec3 velocity=vec3(.25,1.,-.1);
	if(kind==1){
		velocity=vec3(-2.3-.66*wind,-15.-9.*b.y,1.13+.38*b.x);
		particle+=vec3(-2.3*f+.930*cos(.71*f+3.*b.z),velocity.yz*f);
	}else if(kind==2){
		particle+=vec3(-1.19*f+.74*sin(f*1.82+seed),-f*(1.1+1.56*c.y),.34*f+.8*wind);
		particle.xz+=vec2(sin(f*1.99+seed),cos(2.2*f+seed))*.22;
	}else if(kind==3){
		velocity=vec3(-9.-5.*b.x,1.8*cos(f*2.5+seed),2.);
		particle+=vec3(velocity.x*f,1.1*sin(f*2.5+seed),1.93*f);
	}else{
		particle+=vec3(.45*f+.37*sin(f+seed),f*(.12+.33*c.x)+wind,.46*wind);
	}
	vec3 delta=mod(particle-CAMERA_POSITION_WORLD+size*.5,size)-size*.5;
	vec3 center=mat3(VIEW_MATRIX)*delta;
	float dist=-center.z;
	float fade=smoothstep(1.6,4.8,dist)*(1.-smoothstep(.33,.5,length(delta/size)));
	float alpha=.0;
	vec3 light=vec3(1.);
	vec2 corner=VERTEX.xy;
	shape=c.y;
	if(kind==1 || kind==3){
		vec3 view_v=mat3(VIEW_MATRIX)*(velocity-.32*motion);
		vec2 axis=normalize(view_v.xy+vec2(.0001));
		vec2 side=vec2(-axis.y,axis.x);
		float len=clamp(length(view_v.xy),4.,27.)*(.016+.019*b.z);
		float breadth=max(.005+.014*b.x,dist*.00335);
		if(kind==1){
			light=mix(vec3(.60,.8,1.08),vec3(1.52,1.52,1.43),c.x);
			light*=mix(1.,.43,night);
			alpha=(.16+.27*c.y)*(1.-.43*outer);
		}else{
			breadth*=1.85;
			len*=.68;
			light=tint*mix(2.4,.48,night);
			alpha=(.17+.39*c.x)*(1.-smoothstep(-1.45,1.8,delta.y));
		}
		// Keep near streaks translucent. Let gusts comb through the
		// middle ground while preserving the outline of the leading kart.
		if(kind==1){
			alpha*=mix(.49,1.,smoothstep(3.,9.,dist));
			len=.76*min(len,.082*dist);
		}
		center.xy+=corner.x*side*breadth+corner.y*axis*len;
	}else{
		float radius=.024+.087*c.x*c.x;
		float spin=1.8*sec+seed;
		mat2 rot=mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)));
		if(kind==2){
			light=mix(vec3(.73,.886,1.),vec3(1.8,1.74,1.54),b.x)*mix(1.,.66,night);
			alpha=(.59+.42*b.z)*(.69+.23*wind);
		}else{
			light=mix(vec3(2.3,1.08,.16),vec3(1.31,1.31,.85),c.z);
			radius*=.65;
			alpha=.15+.54*pow(.5+.5*wind,3.);
		}
		center.xy+=rot*corner*max(radius,dist*.00355);
	}
	pigment=vec4(light,alpha*fade);
	VERTEX=center;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float aa=length(fwidth(p))*.35;
	float mask;
	if(kind==1 || kind==3){
		mask=(1.-smoothstep(.06,1.,abs(p.x)))*(1.-p.y*p.y);
		mask*=.87+.13*p.y;
	}else{
		float r=length(p);
		float star=cos(6.*atan(p.y,p.x+.0001));
		float edge=.53+.25*star*star*star;
		float petal=1.-smoothstep(edge-.14-aa,edge+.13+aa,r);
		float body=1.-smoothstep(.07,.9,r);
		mask=mix(body,petal,float(kind==2)*smoothstep(.23,.87,shape));
	}
	ALBEDO=pigment.rgb;
	ALPHA=pigment.a*mask;
}
