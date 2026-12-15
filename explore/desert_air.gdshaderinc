// The metre grid and the regional USGS rings meet on slightly
// overlapping hems. Evaluate the same colour on *both* sides of
// the join. The field is continuous in site coordinates and keeps
// its orientation as the visitor moves around the valley.
uniform vec4 basin_air;
float field_limit(vec2 at) {
	vec2 p=abs(at-vec2(48.,-48.));
	return max(p.x,p.y);
}
vec3 open_basin(vec3 site, float meters, float moon, sampler2D grain_map) {
	vec2 uv=site.xz+vec2(.09,-.051)*site.y;
	float slope=texture(grain_map,uv*.0009).r-.5;
	float sand=texture(grain_map,uv*.0077+.052*slope).r-.5;
	float salt=texture(grain_map,uv*.036).r-.5;
	float sun=clamp(.50+.56*slope+.30*sand+.24*salt,.0,1.);
	vec3 warm=mix(vec3(.31,.173,.10),vec3(.85,.61,.387),sun);
	vec3 ground=mix(warm,vec3(.067,.053,.106),moon);
	float haze=1.-exp(-basin_air.w*1.62*meters);
	return mix(ground,basin_air.rgb,haze);
}
