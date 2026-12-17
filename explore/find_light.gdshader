shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float beat;
uniform float radius;
uniform bool burst;
uniform bool bonus;
varying float fade;
varying float line;
void vertex() {
	float angle=UV.x;
	float kind=COLOR.r;
	line=0.;
	if(kind<.4){
		// A fine outer ring over a feathered pool of light.
		line=1.;
		VERTEX.xz*=radius*(1.+.034*sin(beat*3.2));
		fade=1.;
	}else{
		float t=burst?beat/.86:fract(.68*beat+UV.y);
		float d=burst?(1.-pow(1.-t,2.))*(.61+UV.y*.66):radius*(.56+.17*t);
		vec3 at=vec3(cos(angle)*d,burst?(sin(t*2.82)*(1.1+.63*UV.y)-.32*t):t*1.08+.05,sin(angle)*d);
		vec3 centre=(MODEL_MATRIX*vec4(at,1.)).xyz;
		// Face the pupil even in the walking and reverse cameras.
		float pixel=length(MODEL_MATRIX[0].xyz);
		fade=sin(t*3.14159265);
		vec3 glyph=(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y);
		VERTEX=(inverse(MODEL_MATRIX)*vec4(centre+glyph*pixel*fade,1.)).xyz;
	}
}
void fragment(){
	vec3 honey=bonus?vec3(.02,.85,.68):vec3(1.,.43,.032);
	vec3 white=bonus?vec3(.72,1.,.93):vec3(1.,.92,.51);
	float glow=1.;
	if(line>.5){
		float r=UV.y;
		float core=smoothstep(.883,.927,r)*(1.-smoothstep(.947,.983,r));
		float dots=step(.24,fract(UV.x*9.55))*smoothstep(.767,.807,r)*(1.-smoothstep(.815,.854,r));
		glow=.08+.42*pow(r,3.)+.24*dots+.63*core;
		ALBEDO=mix(honey,white,core)*1.52;
	}else{
		ALBEDO=mix(honey,white,COLOR.g)*2.15;
	}
	ALPHA=clamp(glow*fade,0.,1.);
}
