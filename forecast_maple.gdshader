shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,skip_vertex_transform;
uniform float sec;
uniform float night;
uniform bool carpet=false;
uniform vec3 driver;
uniform float power;
varying vec4 blade;
vec3 dice(float f){
	vec3 p=fract(f*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.xxy+p.yzz)*p.zyx);
}
mat2 turn(float a){
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}
void vertex(){
	float i=float(INSTANCE_ID)+.541;
	vec3 a=dice(i);
	vec3 b=dice(i+217.);
	float f=sec+4.*b.y;
	float angle=f*(2.4+1.87*a.z);
	float gust=.8*sin(.917*sec);
	vec3 lattice=vec3(43.,22.,43.);
	vec3 world=a*lattice+vec3(-2.56*f+gust,-1.23*f+.67*sin(angle),.63*f+1.2*cos(angle*.67));
	world+=vec3(1.72*sin(angle*.46),.34*sin(f*4.+b.z),.72*cos(angle*.45));
	vec3 delta=mod(world-CAMERA_POSITION_WORLD+lattice*.5,lattice)-lattice*.5;
	vec3 leaf=VERTEX;
	leaf.xy=turn(.73*angle)*leaf.xy;
	leaf.zy=turn(1.41*f+6.27*b.y)*leaf.zy;
	leaf.xz=turn(2.3*f+b.x)*leaf.xz;
	vec3 base=mix(vec3(.58,.032,.005),vec3(1.29,.31,.01),smoothstep(.15,.67,a.z));
	base=mix(base,vec3(1.48,.83,.06),smoothstep(.58,.94,a.z));
	float light=(.78+.29*cos(angle))*COLOR.a;
	float alpha=smoothstep(2.9,5.,length(delta))*(1.-smoothstep(.32,.5,length(delta/lattice)));
	if(carpet){
		// The leading kart kicks up some of the shoulder litter. Use the
		// road normal and local tangent at the landing point on each bank.
		vec3 root=MODEL_MATRIX[3].xyz;
		float gusts=smoothstep(.5,.99,sin(1.88*f+6.24*a.x));
		float wake=(1.-smoothstep(.7,5.2,distance(root,driver)))*power;
		float tip=max(gusts*.34,wake)*(.36+.64*a.z);
		vec3 dry=VERTEX.xzy;
		dry.y*=.63;
		dry.xy=turn(.14+tip*(1.2+sin(angle)))*dry.xy;
		dry.xz=turn(a.x*6.28+gusts*.43+tip*2.8)*dry.xz;
		dry+=vec3(tip*3.2,.11+tip*2.04,tip*cos(angle));
		leaf=mat3(MODEL_MATRIX)*dry;
		delta=root-CAMERA_POSITION_WORLD;
		alpha=1.-smoothstep(19.,36.,length(delta));
		light*=.63+.35*tip;
	}
	blade=vec4(base*light*mix(1.,.38,night),alpha);
	VERTEX=mat3(VIEW_MATRIX)*(delta+leaf*(.089+.145*b.x));
}
void fragment(){
	float vein=1.-smoothstep(.009,.026,abs(UV.x));
	float fork=1.-smoothstep(.008,.023,abs(UV.y-.6*abs(UV.x)+.17));
	ALBEDO=blade.rgb*(1.+.41*vein+.18*fork);
	ALPHA=blade.a;
}
