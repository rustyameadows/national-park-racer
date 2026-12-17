shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float snow = 0.;
uniform bool surround=false;
uniform bool river_stone=false;
uniform float wet = 0.;
#include "res://explore/bend.gdshaderinc"
varying vec3 anchor;
varying vec3 local;

void vertex() {
	// Very slight movement at the petiole, greatest travel at flower heads.
	vec3 root = MODEL_MATRIX[3].xyz;
	float span = distance(CAMERA_POSITION_WORLD,root);
	float fade = surround ? 1.-smoothstep(37.,65.,span) : 1.-smoothstep(68.,108.,span);
	float gust = dot(root.xz,vec2(.23,.34)) + TIME*1.657;
	float wind = .52*sin(gust)+.24*cos(gust*1.716+TIME*.7)+.16;
	wind += .27*sin(TIME*3.43+VERTEX.z*3.81+VERTEX.x*2.61+INSTANCE_CUSTOM.a*6.28);
	// New fronds are in different stages of growth at each root.
	if(COLOR.a<.18) VERTEX*=.32+.70*smoothstep(.37,.93,INSTANCE_CUSTOM.a);
	float flex = max(.0,VERTEX.y);
	float strength = river_stone ? .0 : (COLOR.a < .78 ? .078 : .014);
	anchor = INSTANCE_CUSTOM.rgb;
	local = VERTEX;
	VERTEX.xz += vec2(-1.,.42)*flex*wind*strength*(1.+.74*wet);
	if (!river_stone && visitor.w>.0) {
		vec3 point = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
		float fold = max(bend_foliage(point),.85*bend_foliage(root));
		VERTEX.y *= 1.-.965*fold;
		VERTEX.xz *= 1.+.13*fold;
	}
	VERTEX *= fade;
	VERTEX.y -= .23*(1.-fade);
}
#include "res://explore/sightline.gdshaderinc"
void fragment() {
	if(roaming) clear_view((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	vec3 plane = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(plane,VIEW)<.0) plane=-plane;
	bool bloom = COLOR.a>.55 && COLOR.a<.78;
	bool wood = river_stone || COLOR.a>=.78;
	vec3 n = NORMAL;
	if (wood && dot(plane,n)<.0) n=-n;
	NORMAL = normalize(mix(n,plane,wood?.54:.25));
	float up = (mat3(INV_VIEW_MATRIX)*NORMAL).y;
	float mottling = texture(grain,vec2(local.x+local.z*.7,local.y-local.z*.83)*1.17).r-.5;
	float u=abs(UV.x);
	float rib=1.-smoothstep(.019,.14,u);
	float rim=smoothstep(.62,.98,u);
	float tip=smoothstep(.5,1.,UV.y);
	// The fold of each leaf receives two washes of colour. Keep the
	// engraved veins only where the pixel footprint can resolve them.
	float engrave=(UV.y-.236*u+.09*u*u)*6.5;
	float veins=(1.-smoothstep(.01,.14,abs(fract(engrave)-.5)))*(1.-smoothstep(.11,.62,fwidth(engrave)));
	vec3 paint=COLOR.rgb*anchor;
	float lifted=smoothstep(-.056,.64,local.y);
	float edge=.0;
	if(!bloom && !wood){
		if (COLOR.a>.33) edge=(.35*veins+.83*rib+.38*rim+.49*tip);
		else edge=.52*rib+.65*rim+.68*tip;
		paint *= mix(vec3(.48,.66,.76),vec3(1.07,1.04,.86),lifted*.73+.27*UV.y);
		paint *= 1.+.295*mottling+.066*edge;
		paint += vec3(.079,.075,.026)*edge;
	} else if (bloom) {
		paint *= mix(vec3(1.04,.82,.67),vec3(1.13,1.13,.998),.64*UV.y+.36*rim);
		paint += vec3(.077,.066,.031)*rib;
	} else {
		paint *= .894+.26*lifted+.219*mottling;
	}
	paint *= 1.-wet*(.103-.061*edge);
	float dusting = snow*smoothstep(.63,1.,up+.62*mottling+snow*.36);
	paint = pow(clamp(paint,vec3(.011),vec3(1.)),vec3(2.2));
	paint = mix(paint,vec3(.79,.907,.971)*(1.+.27*mottling),dusting);
	ALBEDO = paint;
	BACKLIGHT=paint*vec3(1.18,.99,.64)*(wood?.084:(bloom?.54:.28+.32*edge))*(1.-dusting);
	EMISSION=paint*(bloom?.29:(.146+.063*edge))*(1.-dusting);
	float rain=wet*(1.-dusting);
	ROUGHNESS=.868-rain*(.38+.086*edge+.12*mottling);
	SPECULAR=.137+rain*(.171+.091*lifted);
}
