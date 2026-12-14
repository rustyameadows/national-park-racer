shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float snow = 0.;
uniform float wet = 0.;
varying vec3 anchor;
varying vec3 local;

void vertex() {
	// Very slight movement at the petiole, greatest travel at flower heads.
	vec3 root = MODEL_MATRIX[3].xyz;
	float span = distance(CAMERA_POSITION_WORLD,root);
	float fade = 1.-smoothstep(68.,108.,span);
	float gust = dot(root.xz,vec2(.23,.34)) + TIME*1.657;
	float wind = .52*sin(gust)+.24*cos(gust*1.716+TIME*.7)+.16;
	wind += .27*sin(TIME*3.43+VERTEX.z*3.81+VERTEX.x*2.61+INSTANCE_CUSTOM.a*6.28);
	float flex = max(.0,VERTEX.y);
	float strength = COLOR.a < .78 ? .078 : .014;
	anchor = INSTANCE_CUSTOM.rgb;
	local = VERTEX;
	VERTEX.xz += vec2(-1.,.42)*flex*wind*strength*(1.+.74*wet);
	VERTEX *= fade;
	VERTEX.y -= .23*(1.-fade);
}
void fragment() {
	vec3 plane = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(plane,VIEW)<.0) plane=-plane;
	bool bloom = COLOR.a>.55 && COLOR.a<.78;
	bool wood = COLOR.a>=.78;
	vec3 n = NORMAL;
	if (wood && dot(plane,n)<.0) n=-n;
	NORMAL = normalize(mix(n,plane,wood?.54:.25));
	float up = (mat3(INV_VIEW_MATRIX)*NORMAL).y;
	float mottling = texture(grain,vec2(local.x+local.z*.7,local.y-local.z*.83)*.92).r-.5;
	float rib = 1.-smoothstep(.01,.25,abs(UV.x));
	float glint = smoothstep(.64,1.,abs(UV.x));
	vec3 paint = COLOR.rgb*anchor*(1.+.18*mottling);
	if (!bloom && !wood) {
		paint *= .87 + .229*UV.y + .087*glint + .085*rib;
		paint += vec3(.061,.054,.017)*rib;
	}
	paint *= 1.-wet*.135;
	float dusting = snow*smoothstep(.63,1.,up+.62*mottling+snow*.36);
	paint = pow(clamp(paint,vec3(.011),vec3(1.)),vec3(2.2));
	paint = mix(paint,vec3(.79,.907,.971)*(1.+.27*mottling),dusting);
	ALBEDO = paint;
	BACKLIGHT = paint*(wood?.08:(bloom?.51:.38))*(1.-dusting);
	EMISSION = paint*(bloom?.30:.147)*(1.-dusting);
	ROUGHNESS = .88 - wet*.31;
	SPECULAR = .13 + wet*.17;
}
