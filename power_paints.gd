extends RefCounted
## Surface treatments used by powers.gd. All time comes from the race clock,
## including wingbeats and exhaust. Pausing or skipping captures is harmless.

const SOLID := """
shader_type spatial;
render_mode cull_disabled;
uniform float seconds;
varying vec3 model;
varying float kind;
void vertex() {
	model = VERTEX;
	kind = INSTANCE_CUSTOM.x;
	if (kind > 2.5 && COLOR.a > .78 && COLOR.a < .9) {
		// Small wooden wings rotating about the thorax.
		float a = .41+.68*sin(seconds*53.8+INSTANCE_CUSTOM.y);
		VERTEX.y += abs(VERTEX.x)*sin(a);
		VERTEX.x *= cos(a);
		NORMAL.xy = vec2(-sign(model.x)*sin(a),cos(a));
	}
}
void fragment() {
	vec3 color = COLOR.rgb;
	float light = COLOR.a;
	float metal = 0.;
	if (kind < .5 && abs(model.x) < .71) {
		// Red enamel band, arrow inlays and two scored copper edges.
		float theta = atan(model.y,model.z+.00001);
		float x = abs(model.x);
		float q = abs(fract(theta*1.27324+.81*x)-.5);
		float band = 1.-smoothstep(.335,.365,x);
		float marks = (1.-smoothstep(.074,.115,q))*(1.-smoothstep(.22,.26,x));
		float trim = 1.-smoothstep(.025,.04,abs(x-.435));
		float seam = 1.-smoothstep(.039,.076,abs(x-.415));
		float grain = sin(45.*model.y+53.*model.x+21.*model.z);
		color *= 1.-.57*seam+.044*grain;
		color = mix(color,vec3(.95,.058,.016),band);
		color = mix(color,vec3(1.,.62,.22),max(marks,trim));
		light = band*.55+marks*.39+trim*.57;
		metal = trim*.6;
	}
	if (kind>2.1 && kind<2.5) {
		color = kind<2.3 ? mix(vec3(.24,.13,.14),vec3(1.,.16,.04),light) :
			mix(vec3(.71,.24,.03),vec3(1.,.77,.27),light);
	}
	float rim = pow(1.-abs(clamp(dot(NORMAL,VIEW),-1.,1.)),3.);
	vec3 border = kind<.5 ? vec3(.94,.11,.025) : vec3(.88,.41,.054);
	if (kind>1.5) border=color;
	ALBEDO = color;
	EMISSION = color*light*(kind>2.5 ? 2.24 : 1.15)+rim*.51*border;
	ROUGHNESS = .8-metal*.43;
	METALLIC = metal;
}
"""

const SHADE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment(){
	float r = 2.*length(UV-.5);
	ALBEDO = vec3(.022,.008,.023);
	ALPHA = COLOR.a*(1.-smoothstep(.13,.99,r));
}
"""

# One card batch holds small highlights, vapor, hazard rings, and short
# lengths of the firefly track. Cards sit in world space, not screen space.
const LIGHT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seconds;
varying vec4 mode;
varying vec2 coord;
void vertex() {
	mode = INSTANCE_CUSTOM;
	coord = VERTEX.xy*2.;
}
void fragment() {
	vec2 p = coord;
	float r = length(p);
	float val = 0.;
	vec3 ink = COLOR.rgb;
	if (mode.x<.5) {
		// A four-point fleck with a pearly centre and a soft halo.
		vec2 v = sqrt(abs(p));
		float shape = 1.-smoothstep(.53,.88,v.x+v.y);
		val = 2.15*shape+.39*pow(max(0.,1.-r),3.);
		ink += vec3(.82,.68,.44)*(1.-smoothstep(.0,.19,r));
	} else if (mode.x<1.5) {
		val = pow(max(0.,1.-r*r),3.);
	} else if (mode.x<2.5) {
		// Rotating brackets sit just outside the rolling object.
		float a = atan(p.y,p.x+.00001);
		float d = abs(r-.755);
		float ray = fract(1.27324*a+mode.y);
		float dash = 1.-smoothstep(.63,.68,ray);
		val = (1.-smoothstep(.015,.047,d))*(.21+dash);
		val += .23*(1.-smoothstep(.015,.23,d));
		val += .32*(1.-smoothstep(.0,.033,abs(r-.855)))*dash;
	} else if (mode.x<3.5) {
		// The road stripe carries repeated forward-pointing notches.
		float x = abs(p.x);
		float d = abs(x-.684);
		float rail = 1.-smoothstep(.006,.05,d);
		float halo = 1.-smoothstep(.016,.26,d);
		float center = 1.-smoothstep(.12,.77,x);
		float stripe = 1.-smoothstep(.031,.073,abs(fract(mode.y+mode.z*p.y+x*.43)-.5));
		val = .065*center+.13*halo+.45*rail+.49*stripe*center;
		ink = mix(ink,vec3(.55,1.,.095),rail*.59);
	} else {
		float core = 1.-smoothstep(.02,.16,abs(p.x));
		float falloff = 1.-smoothstep(.09,1.,abs(p.y));
		val = (core+.26*(1.-smoothstep(.04,.94,abs(p.x))))*falloff;
	}
	ALBEDO = ink*val;
	ALPHA = COLOR.a*smoothstep(1.52,3.46,-VERTEX.z);
}
"""

# Each strip describes a section of a curled line on its own oriented plane.
# A spiral undercuts the end of a Gust arc like the curl of a brush stroke.
const STROKE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
varying float carry;
varying float firefly;
void vertex() {
	float t = UV.y;
	float angle = INSTANCE_CUSTOM.x+t*INSTANCE_CUSTOM.y;
	float arch = sin(3.14159*t);
	float curl = INSTANCE_CUSTOM.w;
	float radius = 1.-max(0.,curl)*t;
	float width = INSTANCE_CUSTOM.z*pow(max(.0,arch),.38);
	vec2 radial = vec2(cos(angle),sin(angle))*(radius+width*(UV.x-.5));
	VERTEX = vec3(radial,min(0.,curl)*t);
	carry=1.;
	firefly = 0.;
	if (curl < -1.5) {
		// Deposit the Firefly strand along its oscillating flight path.
		float s = INSTANCE_CUSTOM.x;
		vec2 d = vec2(cos(angle)-cos(s),sin(angle)-sin(s));
		VERTEX = vec3(d*.087+vec2(.24,1.)*INSTANCE_CUSTOM.z*(UV.x-.5),t);
		carry=1.-t*t;
		firefly = 1.;
	}
}
void fragment(){
	float k = abs(UV.x*2.-1.);
	float edge = pow(max(0.,1.-k),2.);
	float taper = smoothstep(.0,.18,UV.y)*(1.-smoothstep(.82,1.,UV.y));
	ALBEDO = COLOR.rgb*(.13*edge+.91*(1.-smoothstep(.075,.38,k)));
	if (firefly>.5) {
		taper = (1.-UV.y)*(1.-UV.y);
		ALBEDO = COLOR.rgb*(.68*edge*edge+4.5*pow(edge,11.));
	}
	ALPHA = COLOR.a*taper*carry*smoothstep(1.45,3.4,-VERTEX.z);
}
"""

const CANOPY := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec4 tone;
void vertex(){
	float sector=VERTEX.z;
	float age=INSTANCE_CUSTOM.x;
	float fall=INSTANCE_CUSTOM.y;
	float phase=age-.056*(1.+sin(sector*1.78));
	float leaf=smoothstep(.0,.347,phase);
	float angle=sector*6.283185/12.+age*.625;
	float t=UV.y;
	float u=UV.x*2.-1.;
	float arc=mix(.76,-1.54,t*leaf);
	float wide=pow(max(0.,sin(t*3.14159)),.69);
	float edge=.95+.05*cos(t*41.)+.031*sin(t*60.);
	float theta=angle+u*.325*wide*edge+t*.56+.046*sin(t*6.+sector)+fall*.29*sin(sector*9.2);
	float r=1.58*cos(arc)+.018*cos(sector*3.14159)+.094*wide*(1.-abs(u));
	float y=1.02-1.41*sin(arc);
	r+=.58*(1.-leaf)*t+fall*(.42+.39*t);
	y-=.114*(1.-leaf)+fall*(.48+.46*sin(sector*4.3))+fall*fall*.33;
	VERTEX=vec3(sin(theta)*r,y,cos(theta)*r+fall*.69);
	// Thin the panels in front of the lens, regardless of camera bearing.
	vec3 radial = normalize(mat3(MODELVIEW_MATRIX)*vec3(sin(theta),0.,cos(theta)));
	vec3 cam = normalize(-MODELVIEW_MATRIX[3].xyz);
	float face = dot(radial,cam);
	tone=vec4(face,sector,age,leaf*(1.-fall));
}
void fragment(){
	float x=min(1.,abs(UV.x-.5)*2.);
	float t=UV.y;
	float age=tone.z;
	float pane=1.-smoothstep(-.33,.38,tone.x);
	float outer=1.-smoothstep(.39,.86,tone.x);
	float a=max(pane,outer*.57);
	float spine=1.-smoothstep(.018,.063,x);
	float rim=smoothstep(.917,.982,x);
	float rib=1.-smoothstep(.021,.067,abs(fract(t*7.-x*.47+.21*x*x)-.5));
	rib*=1.-smoothstep(.66,.99,x);
	float echo=pow(max(0.,sin(t*9.-age*7.)),8.);
	float bevel=(1.-smoothstep(.026,.14,abs(.94-x)));
	float gold=max(max(spine*.89,rim),rib*.54);
	vec3 c=mix(vec3(.008,.34,.18),vec3(.19,1.13,.27),t);
	c+=vec3(.085,.34,.24)*echo+.15*bevel;
	c=mix(c,vec3(1.92,1.61,.26),gold);
	ALBEDO=c;
	ALPHA=COLOR.a*tone.a*(.22+.32*gold+.087*echo+.143*bevel)*a*smoothstep(1.68,3.3,-VERTEX.z);
}
"""

const AURORA := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
varying vec3 tone;
void vertex() {
	float k=VERTEX.z;
	float side=mod(k,2.)<.5?1.:-1.;
	float strip=floor(k*.5);
	float travel=UV.y;
	float age=INSTANCE_CUSTOM.x;
	float u=travel*6.8-age*5.+strip*1.87;
	float loft=.34+.16*strip+.28*cos(u+1.4)+.17*sin(travel*5.+age*6.);
	float x=side*(.59+.45*sin(travel*3.16)+.43*travel+.08*strip+.14*sin(u));
	float y=.24+loft+.39*UV.x+.21*strip+.21*sin(u+2.);
	float z=-1.46+(3.68+strip*.5)*travel;
	VERTEX=vec3(x,y,z);
	tone=vec3(u,age,strip);
}
void fragment(){
	float v=UV.y;
	float w=UV.x;
	float fold=.49+.51*sin(61.*v-tone.y*5.12+sin(v*18.6-tone.y*3.));
	float stripe=pow(max(0.,1.-w),2.)*(.64+fold*.48);
	float seam=1.-smoothstep(.013,.09,abs(w-.061));
	float ends=smoothstep(.0,.245,v)*(1.-smoothstep(.53,1.,v));
	vec3 hue=mix(vec3(.48,.12,1.62),vec3(.049,1.19,1.35),.51+.46*sin(tone.x*.52+tone.z+v));
	ALBEDO=hue*(stripe*.85+seam*.74)+vec3(.21,.12,.4)*seam;
	ALPHA=ends*COLOR.a*smoothstep(1.56,3.51,-VERTEX.z);
}
"""

const JETS := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
varying float hue;
varying float wave;
void vertex() {
	// Two concentric cut-glass jets at each actual exhaust on the moving shell.
	float k=VERTEX.z;
	float side=mod(k,2.)<.5?-1.:1.;
	float shell=floor(k*.5);
	float age=INSTANCE_CUSTOM.x;
	float phase=age*38.+k*4.32;
	float attitude=INSTANCE_CUSTOM.y;
	float power=INSTANCE_CUSTOM.z;
	float a=UV.x*6.283185;
	float u=UV.y;
	float wavelet=sin(u*16.-phase+sin(a*3.+u*9.));
	float r=(.049+u*(.132+.02*wavelet))*pow(max(0.,1.-u),.66)*(.62+shell*.55);
	float length_jet=power*(.754+.045*sin(phase)+.09*cos(a*2.))*(1.+.55*shell);
	float s=length_jet*u;
	float flare=.012*sin(u*8.-age*19.+k)*u;
	VERTEX=vec3(-.233+.069*side+r*cos(a)+.077*s*s*side+attitude*s*s,
		.268+r*sin(a)+.074*s*s+flare,1.218+s);
	wave=wavelet;
	hue=shell;
}
void fragment(){
	float t=UV.y;
	float tip=1.-smoothstep(.21,.99,t);
	vec3 core=mix(vec3(.21,1.32,2.49),vec3(2.41,1.38,.18),smoothstep(.0,.61,t));
	vec3 mantle=mix(vec3(.047,.24,1.36),vec3(2.33,.29,.012),smoothstep(.0,.36,t));
	ALBEDO=mix(core,mantle,hue)*(.84+.16*wave);
	ALPHA=COLOR.a*mix(.69,.33,hue)*tip*smoothstep(1.08,2.47,-VERTEX.z);
}
"""
