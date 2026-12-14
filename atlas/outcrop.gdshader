shader_type spatial;
uniform sampler2D grain: repeat_enable,filter_linear_mipmap;
uniform sampler2D cork: repeat_enable,filter_linear_mipmap;
uniform vec3 cliff:source_color;
uniform float wet;
uniform float snow;
varying vec3 p;
varying float up;
varying float h;
void vertex(){
 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 up=(MODEL_NORMAL_MATRIX*NORMAL).y;
 h=VERTEX.y;
}
void fragment(){
 vec2 q=p.xz+vec2(.42,.73)*p.y;
 float l=texture(grain,q*.026).r;
 float b=texture(grain,q*.115).r;
 float grainy=texture(cork,q*.57).r;
 float veins=1.-.29*(1.-smoothstep(.02,.053,abs(.49-b)));
 vec3 rock=cliff*(.13+.84*l+.31*b+.38*grainy)*veins;
 rock*=mix(vec3(.56,.68,.87),vec3(1.2,1.12,1.),smoothstep(.24,.71,l));
 float moss=smoothstep(.62,.73,b*.74+l*.34)*smoothstep(.3,.68,up);
 rock=mix(rock,vec3(.155,.206,.044),moss);
 ALBEDO=mix(rock*(1.-wet*.29),vec3(.95,.95,1.),snow*smoothstep(.25,.67,up+.29*b))*(.57+.48*smoothstep(.0,.76,h));
 ROUGHNESS=.87-wet*.52;
}
