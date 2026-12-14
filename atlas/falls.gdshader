shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform float night;
uniform float clock;
void fragment(){
 // Track the acceleration down each plunge. Smooth vapor separates from
 // the faster streamers as the water descends through the canyon.
 float fall=sqrt(UV.y+.001);
 float speed=fall-clock*.087;
 float mist=texture(grain,vec2(UV.x*.32,fall*.92-clock*.041)).r;
 float spread=smoothstep(.14,.79,UV.y);
 float x=UV.x+spread*(.21*(mist-.5)+.045*sin(fall*17.-1.52*clock));
 float ribbon=texture(grain,vec2(x*.74,speed*.41)).r;
 float thread=texture(grain,vec2(x*1.83+mist*.05,speed*.49)).r;
 float side=abs(x*2.-1.);
 float ragged=side-.28*mist-.33*ribbon-.13*thread;
 float foam=smoothstep(.43,.95,UV.y);
 float cloud=(1.-smoothstep(.19,.92,side-.13*mist))*spread*(.41+.39*mist);
 float opacity=(1.-smoothstep(.045,.23+.39*foam,ragged))*(.96-.27*foam);
 ALPHA=max(cloud,opacity)*(1.-smoothstep(.87,1.,UV.y))*(1.-smoothstep(.88,1.,abs(UV.x*2.-1.)));
 vec3 water=mix(vec3(.53,.78,1.12),vec3(1.39,1.29,1.22),smoothstep(.22,.73,x+.41*(mist-.5)));
 ALBEDO=water*(.48+.34*mist+.36*ribbon+.23*thread)*mix(vec3(1.),vec3(.22,.31,.63),night);
}
