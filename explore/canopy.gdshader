shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D tips:filter_linear_mipmap;
void fragment() {
	if(COLOR.a>.8 && texture(tips,UV).a<.32) discard;
}
