shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform float snow=0.;
uniform float wet=0.;
uniform float sec=0.;
uniform bool mossy=false;
uniform float night=0.;
varying vec3 wood;
void vertex() {
	wood = VERTEX;
	if (COLOR.a>.96) {
		float cycle = fract(sec*(.26+wet*.37)+UV.y);
		VERTEX.y -= max(.0,cycle-.38)*max(.0,cycle-.38)*UV.x;
	} else if (COLOR.a>.68) {
		float gust = sin(sec*1.72+VERTEX.z*.31+VERTEX.x*.42) + .42*cos(sec*2.31+VERTEX.y*.6);
		VERTEX.x += (.052+.053*wet)*UV.y*gust;
	}
}
void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(facet,VIEW)<0.) facet = -facet;
	vec3 n = NORMAL;
	if (dot(facet,n)<0.) n = -n;
	NORMAL = normalize(mix(n,facet,.58));
	float up = (mat3(INV_VIEW_MATRIX)*NORMAL).y;
	vec3 tint=COLOR.rgb;
	vec2 p = vec2(wood.x+.37*wood.z,wood.y-.52*wood.z);
	float tooth = texture(grain,p*.55).r-.5;
	float patch = texture(grain,p*.13).r-.5;
	float soft = .0;
	if(COLOR.a>.96) {
		tint=vec3(.57,.76,.79);
	} else if (COLOR.a>.44) {
		tint *= .94 + .29*tooth + .38*patch;
		tint += vec3(.076,.063,.012)*smoothstep(.43,.78,up+patch*.48);
		soft=1.;
	} else if (COLOR.a>.2) {
		tint *= .98+.39*tooth+.22*patch;
	} else {
		vec2 grain_uv=UV*vec2(.86,.07);
		float vein=texture(grain,grain_uv).r-.5;
		float split=texture(grain,grain_uv*vec2(1.93,2.97)+vec2(.052*vein,.0)).r-.5;
		tint *= .97+.32*vein+.21*split+.18*tooth;
		tint *= .73+.32*smoothstep(-.24,-.055,vein*.57+split);
		tint += vec3(.104,.055,.013)*smoothstep(.16,.26,vein+split*.3);
		if (mossy) {
			float cover=smoothstep(.075,.29,patch+.33*tooth+up*.214);
			tint=mix(tint,vec3(.42,.47,.137)*(1.+tooth*.67),cover);
			soft=cover;
		}
	}
	vec3 paint=pow(clamp(tint*(1.-wet*.18),vec3(.022),vec3(1.)),vec3(2.2));
	paint=mix(paint,vec3(.799,.857,.947),snow*smoothstep(.50,.89,up+patch*.74+tooth*.41));
	ALBEDO=paint;
	ROUGHNESS=COLOR.a>.96?.21:(.91-wet*.38);
	SPECULAR=COLOR.a>.96?.87:.15+wet*.14;
	EMISSION=paint*(.132+soft*.092)*(1.-night*.63);
	BACKLIGHT=paint*soft*.31;
}
