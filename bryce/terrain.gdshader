shader_type spatial;
render_mode cull_disabled;

// Bryce Amphitheater. The game mesh has 1.9 units per ground meter and
// elevation zero at NAVD88 2300 m. The original survey surface stays intact.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D watershed : repeat_disable, filter_linear_mipmap;
uniform sampler2D cuts : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float units_per_meter = 1.9;
uniform float bounce_strength = 1.0;
varying vec3 site_m;

void vertex() {
	site_m = VERTEX / units_per_meter;
	// Hand-cut chips on the steepest rock faces, kept off the tread.
	float erosion = smoothstep(0.27,0.77,1.-NORMAL.y)*COLOR.a;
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

	// Relative heights are shared across every tile. The light upper member
	// grows prominent at about 2425 m. Broad pale beds interrupt the red fins.
	float bed = p.y + dot(p.xz, vec2(0.007, -0.005)) + wash * 1.65;
	float crest = smoothstep(116.0, 131.0, bed + 5.0 * rill);
	float iron = stratum(bed, 33.0, 117.0, 12.0);
	float marl = 0.17 * stratum(bed, 19.0, 24.0, 1.9)
	           + 0.31 * stratum(bed, 54.0, 58.0, 1.2)
	           + 0.28 * stratum(bed, 73.0, 81.0, 2.8)
	           + 0.30 * stratum(bed, 101.5, 106.0, 1.2)
	           + 0.34 * stratum(bed, 114.0, 115.9, 0.68);
	float ledge = bed + 0.16 * rill + 0.13 * rock;
	vec2 bedding = vec2(0.023 * dot(p.xz, vec2(0.73, -0.61)), 0.037 * ledge);
	float oxide = texture(grain, bedding).r - 0.5;
	float flakes = texture(grain, bedding * vec2(4.31, 7.62)).r - 0.5;
	float lamina = texture(grain, bedding * vec2(21.0, 29.5) + 0.031 * rock).r - 0.5;
	float lip = smoothstep(0.036, 0.11, flakes + 0.36 * oxide);
	float bright = smoothstep(0.15, 0.29, abs(chip) + 0.51 * grit);

	// Iron oxides, chalk caps and shards of pale limestone in the russet beds.
	vec3 clay = mix(vec3(0.885, 0.496, 0.311), vec3(0.814, 0.287, 0.136), iron);
	float honey = smoothstep(-0.24, 0.28, oxide + 0.61 * rill + 0.54 * wash);
	clay = mix(clay, vec3(1.0, 0.624, 0.272), 0.51 * honey + 0.12 * lip);
	float chalk = clamp(0.86 * crest + marl + 0.17 * bright + 0.09 * sun_bleach, 0.0, 1.0);
	clay = mix(clay, vec3(1.0, 0.824, 0.634), chalk);
	float dark_seam = 1.0 - smoothstep(-0.255, -0.108, flakes + 0.24 * chip);
	clay *= 0.93 + 0.12 * sun_bleach + 0.28 * rill + 0.21 * oxide
	      + 0.142 * flakes + 0.12 * lamina - 0.096 * dark_seam;
	clay = mix(clay, vec3(0.978, 0.531, 0.251), cut * 0.22);

	// Exposed trail shoulders give way to pale talus, then shaded duff and
	// sage where the near-infrared data indicates living vegetation.
	float valley = 1.0 - smoothstep(4.0, 56.0, bed);
	vec3 sand = mix(vec3(0.863, 0.494, 0.264), vec3(0.986, 0.749, 0.514),
	                clamp(0.18 + 0.47 * valley + 0.41 * crest + wash, 0.0, 1.0));
	sand = mix(sand, clay, 0.36 * (1.0 - valley) * wild);
	sand *= 0.91 + 0.13 * sun_bleach + 0.14 * rill;
	sand = mix(sand, vec3(0.935, 0.61, 0.31), cut * 0.49);
	float trees = smoothstep(0.06, 0.71, canopy + 0.22 * rock + 0.13 * chip);
	float cover = trees * (1.0 - cut) * (1.0 - 0.93 * face_mask);
	vec3 duff = mix(vec3(0.264, 0.202, 0.118), vec3(0.498, 0.484, 0.224),
	                smoothstep(-0.13, 0.28, wash + 0.72 * rock + 0.32 * grit));
	vec3 tint = mix(mix(sand, clay, face_mask), duff, cover * 0.89);
	tint *= 0.987 + 0.24 * rock + 0.18 * chip + 0.14 * grit + 0.084 * bright;

	// Fissures in the cap rock run across beds of softer sediment. Reveal
	// the pale faces where the bedding has split and deepen lee edges.
	vec2 ledges=vec2(dot(p.xz,vec2(.157,-.127)),ledge*.313);
	vec2 cracks=vec2(dot(p.xz,vec2(.048,.039)),p.y*.017);
	vec3 flint=texture(cuts,ledges+vec2(rock,rill)*.067).rgb;
	vec3 joint=texture(cuts,cracks+vec2(rill,rock)*.036).rgb;
	// Some strata weather away, exposing a darker vertical cut beneath.
	float worn=smoothstep(-.13,.21,.51*wash+.72*rill+.36*oxide);
	float split=smoothstep(.024,.54,max(flint.g*(1.-.82*worn),joint.g*(.22+.84*worn)));
	float erosion=smoothstep(.0,.24,wash+.34*rill+.34*oxide);
	float layer=smoothstep(.02,.22,oxide+.19*(joint.r-.41)-.14*split);
	float ribs=face_mask*(.4+.60*wild);
	tint*=1.+ribs*(.44*(joint.b-.5)+.28*(flint.b-.5)-.25*split+.17*(erosion-.5));
	tint=mix(tint,vec3(1.,.766,.454),.17*ribs*layer);
	// A shallow height field gives tiny ledges a lit edge and a shaded face.
	// Slope derivatives in meters keep the relief stable at changing speed.
	float relief = 0.11 * rock + 0.025 * chip + 0.004 * grit
	             + face_mask * (0.057 * flakes + 0.007 * lamina + 0.014 * lip);
	relief+=ribs*(.13*joint.r+.038*flint.r-.065*split);
	vec3 tx = cross(dy, n);
	vec3 ty = cross(n, dx);
	float area = dot(dx, tx);
	vec3 grad = (tx * dFdx(relief) + ty * dFdy(relief)) * sign(area) / max(abs(area), 0.0000001);
	grad *= inversesqrt(1.0 + 2.8 * dot(grad, grad));
	vec3 carved = normalize(n - grad * (0.31 + 0.64 * close_up));
	NORMAL = normalize(mat3(VIEW_MATRIX) * carved);

	// Warm light reflected between the fins and a softer violet skylight.
	// Preserve red in deep clefts even when the direct light is occluded.
	vec3 base = pow(clamp(tint, vec3(0.02), vec3(1.04)), vec3(2.2));
	float horizon = 1.0 - clamp(carved.y, 0.0, 1.0);
	float bounce = mix(0.56, 1.0, sun_bleach) * (1.0 - 0.71 * cover);
	vec3 reflected = base * vec3(0.238, 0.095, 0.066)
	               + base.r * vec3(0.058, 0.030, 0.043);
	EMISSION = reflected * (0.44 + 0.71 * horizon) * bounce * bounce_strength;
	vec3 violet=vec3(.24,.227,.403);
	ALBEDO=base*vec3(.73,.59,.59)*mix(vec3(1.),violet,pocket*.81)*(.8+.2*sun_bleach);
	// Exterior light and occlusion between fins from the 1 m lidar grid.
	// Retain moving shadows close to the kart, where the tread is carved.
	vec2 survey=(p.xz+vec2(500.,600.))/vec2(1300.,1500.);
	vec3 basin=texture(watershed,survey).rgb;
	float arch=smoothstep(.21,.89,basin.g);
	float baked=smoothstep(43.,137.,length(VERTEX))*wild;
	float umbra=baked*(1.-basin.r)*bounce_strength;
	float ridge=smoothstep(.22,.78,basin.b);
	ALBEDO*=mix(vec3(1.),vec3(.46,.53,.87),umbra);
	ALBEDO*=mix(1.,.52+.32*arch+.32*ridge,wild);
	EMISSION*=.42+.23*arch+.32*ridge;
	EMISSION+=bounce_strength*(vec3(.036,.015,.059)*umbra+vec3(.172,.058,.014)*ridge*basin.r*wild*base.r);

	SPECULAR = 0.153;
	ROUGHNESS = 0.914 + 0.089 * grit;
}
