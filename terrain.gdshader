shader_type spatial;
#include "res://lighting/basin.gdshaderinc"
render_mode cull_disabled;

// Hidden Valley. Each zone is graded from survey elevations.
#include "res://lighting/valley.gdshaderinc"
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float units_per_meter = 1.62;

#include "res://explore/jotr_stone.gdshaderinc"
#include "res://explore/desert_air.gdshaderinc"

varying vec3 site_m;

#include "res://explore/walk.gdshaderinc"
void vertex() {
	site_m = VERTEX / units_per_meter;
	// Hand-cut chips on the steepest rock faces, kept off the tread.
	float erosion = jotr_explore ? 0. : smoothstep(0.27,0.77,1.-NORMAL.y)*COLOR.a;
	float roughness=textureLod(grain,site_m.xz*0.0077,0.).r-.50;
	float cleft=textureLod(grain,site_m.xz*.026,0.).r-.50;
	VERTEX.xz+=NORMAL.xz*erosion*(1.46*roughness+1.3*cleft);
}

// The three planes keep fissures in scale where the canyon turns vertical.
// Slightly different orientations let the coarse and fine cuts cross.
float stone_noise(vec3 q, vec3 w) {
	vec3 f = vec3(
		texture(grain, q.zy + vec2(0.41, 0.17)).r,
		texture(grain, q.xz + vec2(0.08, 0.93)).r,
		texture(grain, q.xy + vec2(0.73, 0.52)).r
	);
	return dot(f, w) - 0.5;
}

float stratum(float y, float base, float top, float bevel) {
	return smoothstep(base - bevel, base + bevel, y)
	     * (1.0 - smoothstep(top - bevel, top + bevel, y));
}

void fragment() {
	vec3 p = site_m;
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	float footprint = max(length(dx), length(dy));
	float close_up = 1.0 - smoothstep(0.025, 0.22, footprint);

	// Preserve broad planes, breaking their edges into small chisel facets.
	vec3 face = normalize(cross(dx, dy));
	vec3 towards_eye = mat3(INV_VIEW_MATRIX) * VIEW;
	if (dot(face, towards_eye) < 0.0) {
		face = -face;
	}
	vec3 smooth_n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	if (dot(smooth_n, face) < 0.0) {
		smooth_n = -smooth_n;
	}
	vec3 n = normalize(mix(smooth_n, face, 0.41 + 0.19 * close_up));
	vec3 planes = n * n;
	planes *= planes;
	planes /= dot(planes, vec3(1.0));

	// Mapped source channels. Keep the photo as a low-contrast value guide
	// so shadows from the flight never replace the game's moving shadows.
	float sun_bleach = smoothstep(0.17, 0.83, COLOR.r);
	float canopy = clamp(COLOR.g, 0.0, 1.0);
	float pocket = COLOR.b;
	float wild = smoothstep(0.0, 1.0, COLOR.a);
	float cut = 1.0 - wild;

	// Weathering at three scales. Vertical runnels cut across the bedding.
	vec2 map_uv = p.xz + p.y * vec2(0.034, -0.047);
	float wash = texture(grain, map_uv * 0.0024).r - 0.5;
	float rill = texture(grain, map_uv * 0.031 + wash * 0.12).r - 0.5;
	float rock = stone_noise(p * vec3(0.081, 0.042, 0.081) + 0.038 * rill, planes);
	float chip = stone_noise(p * vec3(0.31, 0.49, 0.31) + 0.017 * rock, planes);
	float grit = stone_noise(p * 1.63, planes);
	float face_mask = 1.0 - smoothstep(0.40, 0.86, n.y + rock * 0.29 + wash * 0.14);

	// Dust and patches of weathered stone.
	float oxide = texture(grain,p.xz*.037+.1*wash).r-.5;
	float flakes = texture(grain,p.xy*.139+p.zy*.081).r-.5;
	float lamina = texture(grain,p.zx*.363+.023*rock).r-.5;
	float lip = smoothstep(.1,.18,flakes+.64*oxide);
	float bright = smoothstep(.15,.29,abs(chip)+.44*grit);
	float honey = smoothstep(-.24,.28,oxide+.61*rill+.54*wash);
	vec3 clay = mix(vec3(.61,.45,.358),vec3(.976,.821,.682),.57*honey+.34*sun_bleach);
	clay *= .89+.19*sun_bleach+.27*rill+.18*oxide+.136*flakes+.10*lamina;
	vec3 sand=mix(vec3(.64,.466,.352),vec3(.98,.841,.666),.12+.64*sun_bleach+.53*wash);
	sand=mix(sand,vec3(.94,.743,.558),cut*.46);
	float trees = smoothstep(0.06, 0.71, canopy + 0.22 * rock + 0.13 * chip);
	float cover = trees * (1.0 - cut) * (1.0 - 0.93 * face_mask);
	vec3 duff = mix(vec3(0.264, 0.202, 0.118), vec3(0.498, 0.484, 0.224),
	                smoothstep(-0.13, 0.28, wash + 0.72 * rock + 0.32 * grit));
	vec3 tint = mix(mix(sand, clay, face_mask), duff, cover * 0.89);
	tint *= 0.987 + 0.24 * rock + 0.18 * chip + 0.14 * grit + 0.084 * bright;

	// A shallow height field gives tiny ledges a lit edge and a shaded face.
	// Slope derivatives in meters keep the relief stable at changing speed.
	float relief = 0.11 * rock + 0.025 * chip + 0.004 * grit
	             + face_mask * (0.057 * flakes + 0.007 * lamina + 0.014 * lip);
	if (jotr_explore) {
		jotr_face(p, n, face_mask, rock, chip, grit, flakes, sun_bleach, footprint, tint, relief);
	}
	vec3 tx = cross(dy, n);
	vec3 ty = cross(n, dx);
	float area = dot(dx, tx);
	vec3 grad = (tx * dFdx(relief) + ty * dFdy(relief)) * sign(area) / max(abs(area), 0.0000001);
	grad *= inversesqrt(1.0 + 2.8 * dot(grad, grad));
	vec3 carved = normalize(n - grad * (0.31 + 0.64 * close_up));
	NORMAL = normalize(mat3(VIEW_MATRIX) * carved);

	vec3 base=pow(clamp(tint,vec3(.02),vec3(1.04)),vec3(2.2));
	vec3 violet=vec3(.24,.227,.403);
	if (footway!=0) {
		// Pavement covers the stone relief. Keep the terrain grade, but
		// soften the rock normal and the soil grain under the blacktop.
		vec2 at=(p.xz-field_origin)/field_extent;
		vec2 pavement=texture(field_way,at).rg;
		float seal=smoothstep(.826,.86,pavement.g)*smoothstep(.1,.89,pavement.r);
		if(any(lessThan(at,vec2(.0)))||any(greaterThan(at,vec2(1.)))) seal=0.;
		carved=normalize(mix(carved,smooth_n,.88*seal));
		NORMAL=normalize(mat3(VIEW_MATRIX)*carved);
		base=hiking_surface(base,site_m.xz,grain,0.,0.);
	}
	ALBEDO=base*mix(vec3(1.),violet,pocket*.87)*(.7+.30*sun_bleach);
	vec4 skyfield=basin_sample(site_m.xz*units_per_meter);
	ALBEDO*=.44+.56*skyfield.a;
	vec3 valley_tint=valley_light(p,carved,length(VERTEX),basin_color.a);
	if (jotr_explore) {
		ALBEDO*=wheel_occlusion(site_m.xz);
		// Outside the original lighting bake, clamping to the nearest
		// texel would streak a dark stripe across the whole desert.
		float central=1.-smoothstep(525.,596.,max(abs(p.x),abs(p.z)));
		valley_tint=mix(vec3(.92,.898,.907),valley_tint,central);
#ifdef BASIN_VISIT
		// Writing FOG replaces the engine fog on the entire material.
		// Blend premultiplied air through the seam, preserving the active
		// weather over the local survey and leaving the race shader alone.
		float veil=1.-exp(-basin_air.w*length(VERTEX));
		float border=smoothstep(965.,1186.,field_limit(p.xz));
		vec3 sheet=basin_air.rgb*veil;
		if (border>0.) {
			float moon=1.-smoothstep(.0,.18,basin_color.a);
			sheet=mix(sheet,open_basin(p,length(VERTEX)/units_per_meter,moon,grain),border);
		}
		float alpha=mix(veil,1.,border);
		FOG=vec4(sheet/max(.00001,alpha),alpha);
#endif
	}
	ALBEDO*=valley_tint;
	EMISSION=ALBEDO*basin_fill(skyfield,carved);
	SPECULAR=.13;
	ROUGHNESS=.924+.065*grit;
}
