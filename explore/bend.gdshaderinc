// The camera and the visitor share a corridor through soft stems.
// Project in world space, so shadows and all passes use the same bend.
uniform vec4 visitor = vec4(0.);
uniform vec3 lens_eye = vec3(0.);
float bend_foliage(vec3 point) {
	vec3 arm = lens_eye - visitor.xyz;
	float t = clamp(dot(arm, point-visitor.xyz)/max(.04, dot(arm,arm)), 0., 1.);
	vec3 nearest = visitor.xyz + t*arm;
	vec3 d = point-nearest;
	d.y *= .45;
	return (1. - smoothstep(.63, 1.83, length(d))) * visitor.w;
}
