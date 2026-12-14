// Water lives in course coordinates. The road, tire spray, rain crowns
// and tire imprints all query this field. A steeply banked surface sheds
// water faster, and elevated crossings have independent catchments.
float standing_water(sampler2D soil_field, vec3 p, vec3 road_up) {
	vec2 bed = p.xz + p.y * vec2(.28, -.39);
	float low = textureLod(soil_field, bed*.0108, 0.).r;
	float runoff = textureLod(soil_field, bed*vec2(.027,.041)+.371, 0.).r;
	float silt = textureLod(soil_field, bed*.124+.24, 0.).r;
	float grade = length(road_up.xz);
	float drain = smoothstep(.035, .22, grade);
	return smoothstep(.429,.562, low*.61+runoff*.29+silt*.10-.089*drain);
}
