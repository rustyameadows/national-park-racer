shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform float night;
uniform float clock;
void fragment(){
 float speed=sqrt(UV.y+.001)-clock*.087;
 float mist=texture(grain,vec2(UV.x*.32,speed*.89)).r;
 float ribbon=texture(grain,vec2(UV.x*.75,speed*.35)).r;
 float side=abs(UV.x*2.-1.);
 float ragged=side-.33*mist-.31*ribbon;
 float foamy=smoothstep(.45,.9,UV.y);
 ALPHA=(1.-smoothstep(.08,.26+.41*foamy,ragged))*(1.-smoothstep(.84,1.,UV.y))*(.93-.24*foamy);
 ALBEDO=vec3(.93,1.04,1.19)*(.59+.5*mist+.41*ribbon)*mix(vec3(1.),vec3(.22,.31,.63),night);
}
