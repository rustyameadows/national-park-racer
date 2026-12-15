shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform sampler2D hanging : filter_linear_mipmap_anisotropic;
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
		float flex = COLOR.a>.88 ? (1.-UV.y)*2. : UV.y;
		VERTEX.x += (.039+.034*wet)*flex*gust;
	}
}
#include "res://explore/sightline.gdshaderinc"
void fragment() {
	if(roaming) clear_view((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 facet = normalize(cross(dx,dy));
	if (dot(facet,VIEW)<0.) facet = -facet;
	vec3 n = NORMAL;
	if (dot(facet,n)<0.) n = -n;
	n = normalize(mix(n,facet,.42));
	float up = (mat3(INV_VIEW_MATRIX)*n).y;
	vec3 tint=COLOR.rgb;
	vec2 p = vec2(wood.x+.37*wood.z,wood.y-.52*wood.z);
	float tooth = texture(grain,p*.55).r-.5;
	float lichen = texture(grain,p*.13).r-.5;
	float fleck = texture(grain,p*1.57+tooth*.089).r-.5;
	float soft = .0;
	float gloss = .0;
	float height=.016*fleck+.028*tooth;
	if(COLOR.a>.96) {
		if(wet<.1)discard;
		tint=vec3(.57,.76,.79);
		gloss=1.;
	} else if(COLOR.a>.88){
		vec4 tuft=texture(hanging,UV);
		if(tuft.a<.37) discard;
		tint*=.72+.48*tuft.r+.23*tooth;
		soft=1.;
	} else if(COLOR.a>.595 && COLOR.a<.674){
		tint*=1.11+.18*lichen+.23*tooth;
		tint=mix(tint,vec3(1.,.865,.613),.47*(1.-smoothstep(.36,.59,up+.26*fleck)));
		gloss=.51;
		height*=.29;
	} else if (COLOR.a>.44) {
		tint *= .98 + .36*tooth + .38*lichen+.39*fleck;
		tint += vec3(.203,.13,.026)*smoothstep(.36,.76,up+lichen*.48);
		soft=1.;
		height+=.043*lichen;
	} else if (COLOR.a>.2) {
		tint *= .98+.39*tooth+.22*lichen;
	} else {
		vec2 grain_uv=UV*vec2(.86,.07);
		float vein=texture(grain,grain_uv).r-.5;
		float split=texture(grain,grain_uv*vec2(1.93,2.97)+vec2(.052*vein,.0)).r-.5;
		tint *= .99+.35*vein+.21*split+.18*tooth;
		float plate=smoothstep(-.24,-.045,vein*.57+split);
		tint *= .64+.43*plate;
		tint += vec3(.169,.089,.032)*smoothstep(.13,.27,vein+split*.3);
		gloss=.49*plate;
		height+=.073*vein+.033*plate+.026*split;
		if (mossy) {
			float cover=smoothstep(.061,.29,lichen+.33*tooth+up*.214);
			tint=mix(tint,mix(vec3(.30,.376,.131),vec3(.727,.742,.26),smoothstep(-.07,.4,tooth+.29*up))*(1.+fleck*.65),cover);
			soft=cover;
			height+=.095*cover;
		}
	}
	// Surface-space gradients work for cylinders, flakes and the more
	// twisted lichen tufts without baking any direction of light.
	vec3 gu=cross(dy,n), gv=cross(n,dx);
	float det=dot(gu,dx);
	vec3 slope=(gu*dFdx(height)+gv*dFdy(height))*sign(det)/max(abs(det),0.000001);
	slope*=1.-smoothstep(19.,61.,length(VERTEX));
	NORMAL=normalize(n-slope*inversesqrt(1.+dot(slope,slope)*2.1));
	vec3 paint=pow(clamp(tint*(1.-wet*(.11-.052*soft)),vec3(.022),vec3(1.)),vec3(2.2));
	paint=mix(paint,vec3(.799,.857,.947),snow*smoothstep(.50,.89,up+lichen*.74+tooth*.41));
	ALBEDO=paint;
	float damp=wet*(1.-.61*soft);
	ROUGHNESS=COLOR.a>.96?.21:(.916-.21*gloss-damp*(.38+.17*tooth));
	SPECULAR=COLOR.a>.96?.71:.134+damp*(.153+.204*gloss);
	EMISSION=paint*(vec3(.192,.126,.071)+soft*vec3(.157,.183,.067))*(1.-night*.84);
	BACKLIGHT=paint*vec3(.62,.46,.24)*soft;
}
