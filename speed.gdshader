shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float pace;
void fragment() {
	vec2 q=SCREEN_UV-vec2(.5,.43);
	float border=smoothstep(.28,.56,abs(q.x));
	float edge=border*(.32+.68*smoothstep(.12,.65,SCREEN_UV.y));
	float strip=smoothstep(.27,.54,q.y)*smoothstep(.105,.26,abs(q.x));
	float blur=pace*(edge*.0078+strip*.014);
	vec3 ink=textureLod(scene,SCREEN_UV,0.).rgb;
	if(blur>.00018){
		vec3 samples=ink;
		for(int i=1;i<=6;i++){
			samples+=textureLod(scene,SCREEN_UV-q*blur*(float(i)/6.),0.).rgb;
		}
		ink=mix(ink,samples/7.,.86);
	}
	float shade=dot(q,q);
	// Cool blue skylight in shaded wood, amber on the sunny faces.
	float l=dot(ink,vec3(.2126,.7152,.0722));
	ink*=mix(vec3(.947,.99,1.068),vec3(1.025,1.008,.978),smoothstep(.16,.71,l));
	COLOR=vec4(ink*(1.036-.69*shade*shade-.078*edge),1.);
}
