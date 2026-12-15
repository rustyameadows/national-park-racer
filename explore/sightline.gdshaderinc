// A leaning branch can cross the view even when its root is far away.
// Only trim the near side of the sightline, never the ground beyond the
// visitor. World coordinates keep the cut common to both eyes and shadows.
uniform vec3 focus;
uniform vec3 viewer;
uniform bool roaming=false;
void clear_view(vec3 point) {
	vec3 arm = focus-viewer;
	float extent=length(arm);
	vec3 view=arm/max(.01,extent);
	float along=dot(point-viewer,view);
	vec3 delta=point-viewer-clamp(along,0.,extent)*view;
	float reach=1.-smoothstep(.0,max(extent,.1),along);
	float threshold=.64+reach*1.07;
	if (length(point-viewer)<.68 || (along>-.12 && along<extent-.14 && length(delta)<threshold)) discard;
}
