shader_type spatial;
render_mode cull_disabled, fog_disabled;
uniform vec3 soil:source_color;
uniform vec3 grass:source_color;
uniform vec3 cliff:source_color;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief:repeat_enable,filter_linear_mipmap_anisotropic;
uniform float wet=0.;
uniform float snow=0.;
uniform float altitude;
uniform float snowline;
uniform float haze_scale=1.;
uniform vec3 mist:source_color;
uniform float night;
uniform int park;
varying vec3 world;
varying vec3 normal_w;
void vertex(){
 world=VERTEX;
 normal_w=NORMAL;
}
float fiber(vec2 p){return texture(grain,p).r;}
void fragment(){
 float dist=length(VERTEX);
 vec3 p=world/1.65;
 vec2 xz=p.xz;
 float rock=1.-smoothstep(.47,.91,normal_w.y);
 vec2 cut=vec2(.73*p.x-.55*p.z,p.y*.62);
 vec2 coord=mix(xz,cut,rock*.85);
 float broad=fiber(coord*.007);
 float fleck=fiber(coord*.086+vec2(.12,broad*.037));
 float wisp=fiber(coord*.49);
 float chips=texture(relief,coord*.24).r;
 float field=clamp(.38*broad+.49*fleck+.20*wisp,0.,1.);
 float green=smoothstep(.46,.79,COLOR.r+.16*(field-.46));
 float light=COLOR.g;
 vec3 turf=grass*vec3(.78,.84,.93);
 vec3 base=mix(soil,turf,green);
 if (park==7||park==8||park==1){
    base=mix(base*.66,soil*.85,1.-smoothstep(.19,.51,light));
    base*=.68+.45*field;
 }
 if (park==0||park==2||park==6||park==9){
    base=mix(base,cliff*.82, .4*smoothstep(.41,.76,light)*smoothstep(.18,.46,field));
 }

 if(park==10) base=mix(soil,cliff,.4+field*.44);
 if(park==3) base=mix(soil*.87,turf,clamp(smoothstep(.20,.79,field)*.66+.63*green,0.,1.));
 if(park==6) base=mix(soil,turf,clamp(.21+.98*green,0.,1.));
 if(park==5) {
  float waves=sin(dot(p.xz,vec2(4.1,12.1))+.93*sin(xz.y*1.96)+12.*fleck);
  base=soil*(.96+.062*waves*(1.-smoothstep(20.,81.,dist)));
 }
 // Triplanar variations avoid stretching the surface at a granite lip.
 vec3 weights=pow(abs(normal_w),vec3(3.));
 weights/=max(.01,weights.x+weights.y+weights.z);
 vec3 uv=p*vec3(.00122,.00057,.00124);
 float wash=dot(weights,vec3(fiber(uv.zy),fiber(uv.xz),fiber(uv.xy)));
 vec3 j=p*vec3(.0037,.0011,.0033)+.017*wash;
 float fissure=dot(weights,vec3(fiber(j.zy),fiber(j.xz),fiber(j.xy)));
 float moss=smoothstep(.34,.80,wash*.72+.48*fissure);
 vec3 granite=cliff*(.18+.64*wash+.54*field+.36*fissure);
 granite*=mix(vec3(.76,.86,1.1),vec3(1.12,1.04,.92),smoothstep(.29,.67,wash));
 granite*=.70+.36*smoothstep(.28,.61,fissure);
 granite*=mix(vec3(.62,.78,.97),vec3(.93,.94,1.),smoothstep(.12,.61,wash));
 if(park==3)granite*=.73+.33*smoothstep(.19,.61,wash);
 float bare=clamp(rock+.42*(field-.47),0.,1.);
 if(park==0)bare=max(bare,smoothstep(.4,.59,light));
 if(park==3||park==6||park==2||park==9){
   float upland=smoothstep(145.,460.,dist);
   float wood=smoothstep(.45,.80,normal_w.y+.37*(wash-.52));
   vec3 fir=mix(vec3(.016,.053,.068),vec3(.11,.225,.105),moss)*(.62+1.03*field);
   base=mix(base,fir,upland*wood);
   bare=max(bare,(1.-wood)*upland);
 }
 base=mix(base,granite,bare);
 base*=.69+.49*wash+.16*fissure;
 if(park==7||park==8||park==1)base*=1.26;
 if(park==3||park==2||park==6||park==9)base=mix(base,base*vec3(.56,.78,.91),.76*smoothstep(180.,1200.,dist));
 float ice=max(snow,smoothstep(snowline-78.,snowline+125.,p.y+altitude+185.*(field-.46)));
 base=mix(base,vec3(.79,.87,.99),ice*smoothstep(.3,.83,normal_w.y+.28*(fleck-.46)));
 base*=.64+.49*field+.44*light;
 base*=.87+.18*wisp+.22*(chips-.44);
 base*=mix(.87,1.,COLOR.b);
 base*=1.-.31*wet;
 float h=1.-exp(-dist*.000129*haze_scale);
 // Keep the real high skyline beyond the game's near-field atmosphere.
 ALBEDO=base*(1.-h);
 EMISSION=mist*h+base*(.017+.043*h)*(1.-h);
 ROUGHNESS=.88-.23*wet;
 SPECULAR=.17;
}
