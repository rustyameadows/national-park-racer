shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D tips : filter_linear_mipmap_anisotropic;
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

#include "res://explore/sightline.gdshaderinc"
void fragment() {
	if(roaming) clear_view((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	bool sprays = COLOR.a > .80;
	bool bark = COLOR.a < .2;
	bool foliage = COLOR.a > .20 && COLOR.a < .48;
	vec3 tint = COLOR.rgb;
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 cut = abs(cross(dFdx(wood),dFdy(wood)));
	vec2 local = cut.x > cut.y && cut.x > cut.z ? wood.zy : (cut.y > cut.z ? wood.xz : wood.xy);
	local += season.zw;
	vec3 face = normalize(cross(dx,dy));
	if (dot(face,VIEW) < .0) face = -face;
	vec3 n = NORMAL;
	float detail = 1.-smoothstep(39.,122.,length(VERTEX));
	float branch = 0.;
	float curls = texture(grain,local*.128).r-.5;
	float chip = texture(grain,local*.81 + curls*.046).r - .5;
	float height=.0;
	float moss=.0;
	float edge=.0;
	float reach=smoothstep(.12,16.,wood.y);
	if (sprays) {
		vec4 spray = texture(tips,UV);
		if (spray.a < .20 + detail*.18) discard;
		// The pale half of each carved leaf faces the sky. Preserve its
		// half-tone at a distance when the fine edge is lost to the mip.
		tint *= .52 + spray.g*.81;
		edge=smoothstep(.55,.91,spray.g)*detail;
		branch = 1.;
		n=normalize(n+VIEW*.14);
	} else {
		if (dot(n,face)<0.) n = -n;
		n = normalize(mix(n,face,bark ? .36 : .33));
		if (foliage) {
			vec2 across = vec2(local.x+local.y,local.y-local.x)*.71;
			float fine = texture(grain,across*.56).r-.5;
			float fleck = texture(grain,across*1.91).r-.5;
			curls = curls*.66 + fine*.55;
			chip = chip*.59 + fleck*.69;
			float gaps=curls*.64+chip+.093*UV.y+.067;
			if (gaps < -.28+detail*.363) discard;
			edge=(1.-smoothstep(.085,.15,gaps))*detail;
			height=detail*(.08*fine+.038*fleck);
		}
	}
	float up = (mat3(INV_VIEW_MATRIX)*n).y;
	float leaf = 1.-float(bark);
	if (bark){
		vec2 uv = UV * vec2(.57,.079);
		float plane = texture(grain,uv).r-.5;
		uv.x += .053*plane;
		float grooves = texture(grain,uv*vec2(2.6,2.9)).r-.5;
		float split = smoothstep(-.39,-.048,plane+.48*grooves+.17*chip);
		tint *= mix(.54,1.06,split) + .24*plane + .28*grooves + .24*chip;
		float scale = smoothstep(.062,.151,plane+.36*chip);
		tint += vec3(.134,.069,.028)*scale;
		if (rainforest){
			moss = smoothstep(.034,.226,curls + up*.25 + chip*.27 - max(wood.y,0.)*.019);
			vec3 velvet=mix(vec3(.20,.299,.103),vec3(.715,.731,.185),smoothstep(.09,.42,curls+.33*chip+.13*up));
			tint = mix(tint,velvet*(.97+chip*.64),moss*.94);
		}
		// A separate grain undercut changes the direction and hardness
		// of the glint. Up-facing, moss-covered lips remain velvety.
		height=detail*(.055*plane+.027*grooves+.022*split+.009*chip+.051*moss);
		tint*=mix(vec3(.68,.74,.79),vec3(1.08,1.03,.99),smoothstep(-.08,1.61,wood.y));
	} else {
		tint *= 1. + .31*curls + .27*chip;
		tint *= mix(vec3(.80,.92,1.12),vec3(1.23,1.07,.72),season.x);
		if (!sprays) {
			float fracture = curls*.48 + chip*.34;
			tint *= .87 + .25*smoothstep(-.001,.078,fracture);
			tint += vec3(.072,.058,.009)*smoothstep(.58,.79,up+fracture);
		}
		// Fresh tips grow towards light and face warm sky, while layers
		// below the crown share a cooler tint from the occluded ground.
		float exposed=clamp(.48*reach+.18*up+.29*branch+.36*edge+.19,.0,1.);
		tint*=mix(vec3(.673,.788,.864),vec3(1.19,1.116,.926),exposed);
	}
	vec3 gu=cross(dy,n), gv=cross(n,dx);
	float det=dot(gu,dx);
	vec3 slope=(gu*dFdx(height)+gv*dFdy(height))*sign(det)/max(abs(det),0.000001);
	n=normalize(n-slope*inversesqrt(1.+dot(slope,slope)*2.5));
	tint *= (.846+.294*season.y)*mix(1.,.855+.065*leaf,wet);
	vec3 paint = pow(clamp(tint,vec3(.02),vec3(1.)),vec3(2.2));
	float powder = smoothstep(.63,.96,up + .63*curls + .36*chip + snow*.46) * snow;
	paint = mix(paint,vec3(.81,.907,.99)*(1.+curls*.22+chip*.15),powder);
	NORMAL = n;
	ALBEDO = paint;
	BACKLIGHT = paint*vec3(1.13,1.,.72)*(leaf*(.23+.31*branch+.23*edge)+.18*moss)*(1.-powder);
	EMISSION = paint*(vec3(.073,.078,.084)+leaf*vec3(.073,.081,.062)+edge*vec3(.09,.069,.024))*(1.-powder*.8);
	float rain=wet*(1.-powder)*(.49+.51*detail)*(1.-.73*moss);
	ROUGHNESS = .924-.08*leaf-rain*(.395+.11*leaf+.12*chip);
	SPECULAR = .139+.172*rain;
}
