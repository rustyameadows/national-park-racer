shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled,skip_vertex_transform;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform sampler2D scene:hint_depth_texture,filter_nearest,repeat_disable;
uniform vec3 tint:source_color;
uniform float sec;
uniform float strength;
uniform int kind;
varying vec4 fog;
varying vec2 drift;
// Clumps are distributed along the actual contour. They move about fixed
// positions at the shoulders so fog curls into the turns as the kart passes.
void vertex(){
	float i=float(INSTANCE_ID);
	float a=fract(i*.6180339+.21);
	float b=fract(i*.31172+.58);
	float c=fract(i*.52633+.03);
	float wind=kind==3?2.91:.31;
	float f=sec*wind+24.*a;
	float gust=.62+.38*sin(f*.41+.7*sin(f*.3));
	float width=17.+16.*a;
	float height=3.7+b*7.8;
	float y=.73+2.75*c+.44*cos(f);
	float wave=sin(f*.53)*5.;
	if(kind==1){
		height=1.24+b*3.73;
		y=.37+1.87*c;
		width*=1.36;
	}else if(kind==2){
		height=5.27+b*6.6;
		y=2.6+1.93*cos(f);
		width*=.67;
	}else if(kind==3){
		height=1.53+b*3.36;
		y=.09+.73*gust;
		width*=1.21;
		wave*=1.63;
	}
	vec3 center=MODEL_MATRIX[3].xyz+vec3(wave,y,1.41*cos(f*.71));
	vec3 p=(VIEW_MATRIX*vec4(center,1.)).xyz;
	float fade=smoothstep(kind==3?4.:7.,kind==3?10.:19.,-p.z)*(1.-smoothstep(85.,133.,-p.z));
	p.xy+=VERTEX.xy*vec2(width,height);
	drift=vec2(.76*b+.017*f,1.09*c-.008*f);
	fog=vec4(a,b,gust,fade);
	VERTEX=p;
}
void fragment(){
	float depth=textureLod(scene,SCREEN_UV,0.).x;
	vec4 ground=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float clear=smoothstep(.0,kind==3?.47:2.7,VERTEX.z-ground.z/ground.w);
	vec2 p=UV-.5;
	p.y+=.084*sin(11.*p.x+3.*drift.x);
	float cloud=texture(grain,UV*vec2(.21,.135)+drift).r;
	float mid=texture(grain,UV*vec2(.46,.29)+drift*.76+.022*cloud).r;
	float fine=texture(grain,UV+drift*1.6).r;
	float mass=.53*cloud+.32*mid+.15*fine;
	float edge=length(p)+(.5-mass)*.52;
	float soft=1.-smoothstep(.035,.46,edge);
	float a=clamp(clear*soft*strength*fog.w*fog.z*(.13+mass*1.64),0.,.63);
	ALBEDO=tint*(.91+mass*.49-.32*p.y);
	ALPHA=a;
}
