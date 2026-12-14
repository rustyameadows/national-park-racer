shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D tips : filter_linear_mipmap;
uniform float snow = 0.0;
uniform float wet = 0.0;
uniform bool rainforest = false;
varying vec4 season;
varying vec3 wood;

void vertex() {
	wood = VERTEX;
	// Sunlit upper limbs reach over the race ribbon, lower forks turn
	// back. A per-anchor envelope includes hillside trees below the road.
	float room = INSTANCE_CUSTOM.z;
	if (room > 0.) {
		float fraction = length(VERTEX.xz) / room;
		if (fraction > .68) {
			float pressure = fraction - .68;
			float limit = .68 + .32 * pressure/(pressure+.32);
			float crown = smoothstep(.0,4.0,VERTEX.y-INSTANCE_CUSTOM.w);
			VERTEX.xz *= mix(limit / fraction,1.,crown);
		}
	}
	season = vec4(INSTANCE_CUSTOM.xy,fract(INSTANCE_CUSTOM.yx*vec2(4.3,7.5)));
}

void fragment() {
	bool sprays = COLOR.a > .80;
	bool bark = COLOR.a < .2;
	bool foliage = COLOR.a > .20 && COLOR.a < .48;
	vec3 tint = COLOR.rgb;
	// Project on the strongest facet so no cut stretches the wood texture.
	vec3 cut = abs(cross(dFdx(wood),dFdy(wood)));
	vec2 local = cut.x > cut.y && cut.x > cut.z ? wood.zy : (cut.y > cut.z ? wood.xz : wood.xy);
	local += season.zw;
	vec3 face = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(face,VIEW) < .0) face = -face;
	vec3 n = NORMAL;
	float detail = 1.-smoothstep(48.,132.,length(VERTEX));
	float branch = 0.;
	float curls = texture(grain,local*.128).r-.5;
	float chip = texture(grain,local*.81 + curls*.046).r - .5;
	if (sprays) {
		vec4 leaf = texture(tips,UV);
		if (leaf.a < .21 + detail*.17) discard;
		tint *= .59 + leaf.g*.73;
		branch = 1.;
	} else {
		if (dot(n,face)<0.) n = -n;
		n = normalize(mix(n,face,bark ? .43 : .44));
		if (foliage) {
			vec2 across = vec2(local.x+local.y,local.y-local.x)*.71;
			float fine = texture(grain,across*.56).r-.5;
			float fleck = texture(grain,across*1.91).r-.5;
			curls = curls*.66 + fine*.55;
			chip = chip*.59 + fleck*.69;
			if (curls*.62+chip+.16*UV.y+.14 < -.67+detail*.67) discard;
		}
	}
	float up = (mat3(INV_VIEW_MATRIX)*n).y;
	float leaf = 1.-float(bark);
	if (bark){
		vec2 uv = UV * vec2(.57,.079);
		float plane = texture(grain,uv).r-.5;
		uv.x += .053*plane;
		float grooves = texture(grain,uv*vec2(2.6,2.9)).r-.5;
		float split = smoothstep(-.44,-.085,plane+.48*grooves+.17*chip);
		tint *= mix(.54,1.05,split) + .24*plane + .28*grooves + .24*chip;
		float scale = smoothstep(.063,.135,plane+.36*chip);
		tint += vec3(.093,.058,.033)*scale;
		if (rainforest){
			float film = smoothstep(.087,.31,curls + up*.26 + chip*.27 - wood.y*.024);
			tint = mix(tint,vec3(.398,.469,.14)*(.96+chip*.56+curls*.4),film*.91);
		}
	} else {
		tint *= 1. + .28*curls + .27*chip;
		tint *= mix(vec3(.80,.92,1.12),vec3(1.23,1.07,.72),season.x);
		if (!sprays) {
			float fracture = curls*.48 + chip*.34;
			tint *= .87 + .25*smoothstep(-.001,.078,fracture);
			tint += vec3(.072,.058,.009)*smoothstep(.58,.79,up+fracture);
		}
	}
	tint *= (.835+.305*season.y)*mix(1.,.80+.069*leaf,wet);
	vec3 paint = pow(clamp(tint,vec3(.02),vec3(1.)),vec3(2.2));
	float powder = smoothstep(.63,.96,up + .63*curls + .36*chip + snow*.46) * snow;
	paint = mix(paint,vec3(.81,.907,.99)*(1.+curls*.22+chip*.15),powder);
	NORMAL = n;
	ALBEDO = paint;
	BACKLIGHT = paint*leaf*(.20+.34*branch)*(1.-powder);
	EMISSION = paint*(vec3(.076,.080,.085)+leaf*vec3(.069,.077,.061))*(1.-powder*.8);
	ROUGHNESS = .931-wet*(.23+.16*leaf);
	SPECULAR = .138+.094*wet;
}
