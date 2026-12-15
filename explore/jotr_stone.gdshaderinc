uniform bool jotr_explore = false;

// Mineral-scale weathering on the surveyed walls. Approximate the local
// strike by the fourth angular moment of steep 3DEP gradients. Do not
// displace the survey surface or place any additional mass on the skyline.
void jotr_face(vec3 p, vec3 n, float wall, float rock, float chip, float grit,
		float flakes, float bleach, float footprint, inout vec3 tint, inout float relief) {
	vec2 strike = vec2(.731, -.683);
	vec2 axes = vec2(dot(p.xz, strike), dot(p.xz, vec2(-strike.y, strike.x)));
	vec3 q = vec3(axes.x - .11*p.y, axes.y + .085*p.y, p.y + .17*axes.y);
	// Primary and secondary fracture sets with different spacing, length and dip.
	vec3 phase = vec3(.018, .015, .022) * q;
	vec3 stain = vec3(texture(grain, phase.yz).r, texture(grain, phase.xz).r,
			texture(grain, phase.xy + .031 * q.z).r) - .5;
	vec3 planes = q + 2.5 * sin(q*.29 + q.yzx*.092) + .52 * stain;
	planes += .38*sin(q*.5 + q.yzx*.144 + q.zxy*.099);
	planes += (.32*rock + .071*chip + .036*flakes + .012*grit);
	vec3 spacing = vec3(8.7, 6.5, 9.1);
	vec3 distance_m = abs(fract(planes/spacing)-.5)*spacing;
	vec3 influence = smoothstep(vec3(-.041), vec3(.20), stain + .1*rock);
	vec2 cross_slope = abs(vec2(dot(n.xz,strike), dot(n.xz,vec2(-strike.y,strike.x))));
	influence *= 1.-smoothstep(vec3(.69), vec3(.95), vec3(cross_slope,n.y));
	float fade = wall*(1.-smoothstep(.4,1.65,footprint));
	float joint = min(1., dot(influence, exp(-distance_m*vec3(11.,16.,14.))));
	float edge = min(1., dot(influence, exp(-distance_m*vec3(1.6,1.85,2.8))));
	vec3 face = mix(vec3(.67,.496,.359),vec3(.894,.793,.677),
		clamp(.28 + .26*bleach + .67*flakes + .43*stain.x + .35*stain.y, 0., 1.));
	face *= 1. + .19*rock + .22*chip + .15*grit - .16*edge - .26*joint;
	tint = mix(tint, face, fade*.86);
	relief += fade * (.07*rock + .014*chip - .25*edge - .065*joint);
}
