// The camera and the visitor share a corridor through soft stems.
// Project in world space, so shadows and all passes use the same bend.
uniform vec4 visitor = vec4(0.);
uniform vec3 lens_eye = vec3(0.);
uniform vec4 window_clearance=vec4(0.);
float bend_foliage(vec3 point) {
	vec3 arm = lens_eye - visitor.xyz;
	float t = clamp(dot(arm, point-visitor.xyz)/max(.04, dot(arm,arm)), 0., 1.);
	vec3 nearest = visitor.xyz + t*arm;
	vec3 d = point-nearest;
	d.y *= .45;
	float fold=1. - smoothstep(.63, 1.83, length(d));
	// Trim soft cover in front of the Explore counter. Rock, tree and
	// vehicle collisions, river crossings and the survey stay unchanged.
	if(window_clearance.w>0.){
		vec2 q=point.xz-window_clearance.xz;
		float r=window_clearance.w;
		fold=max(fold,1.-smoothstep(r*r,(r+1.)*(r+1.),dot(q,q)));
	}
	return fold * visitor.w;
}
