shader_type spatial;
#include "res://lighting/basin.gdshaderinc"
#ifdef OLYM_FOG
render_mode cull_disabled;
#else
render_mode cull_disabled, fog_disabled;
#endif
uniform vec3 soil:source_color;
uniform vec3 grass:source_color;
uniform vec3 cliff:source_color;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D watershed:repeat_disable,filter_linear_mipmap;
uniform sampler2D cuts:repeat_enable,filter_linear_mipmap;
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
#include "res://explore/walk.gdshaderinc"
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
 base=mix(base,granite,bare);
 base*=.69+.49*wash+.16*fissure;
 if(park==7||park==8||park==1)base*=1.26;
 // Read one static field from the DEM, including intervening ridges that
 // lie beyond the dynamic shadow range. Lighting is separate from altitude
 // and position so an overcast afternoon or moonlit night can fade it.
 vec3 stone_air=mist;
 float haze=.000129;
 if(park==3 || park==2 || park==6 || park==9){
    vec3 shade=texture(watershed,p.xz/9600.+.5).rgb;
    float footprint=max(length(dFdy(p)),length(dFdx(p)));
    float range_mask=1.-smoothstep(3900.,4800.,max(abs(p.x),abs(p.z)));
    float m=smoothstep(130.,510.,dist);
    shade=mix(vec3(1.,.87,.5),shade,range_mask);
    float saddle=smoothstep(.2,.72,shade.b);
    float shelter=smoothstep(.44,.95,shade.g);
    float shade_day=(1.-night)*m*(1.-.56*wet);
    float blocked=(1.-shade.r)*shade_day;
    float jets=1.-smoothstep(.09,.81,normal_w.y);
    float shear=clamp((jets*.38+.94)*rock,0.,1.);
    // Steep vertical joints and more nearly horizontal ledges. Each has a
    // different axis and scale; the sample has no painted highlights.
    vec3 q=p+vec3(.089,.0,-.048)*p.y;
    vec2 vs=vec2(.83*q.x+.57*q.z,q.y+.17*q.x);
    vec2 us=vec2(.74*q.z-.58*q.x,q.y-.21*q.z);
    vec2 drift=vec2(wash-.5,fissure-.5);
    vec3 joint=texture(cuts,vs*vec2(.00339,.00043)+drift*vec2(.036,.073)).rgb;
    vec3 seam=texture(cuts,us*vec2(.00139,.00268)+drift*.066).rgb;
    float slit=max(joint.g*(.54+fissure),seam.g*smoothstep(.31,.69,wash)*.51);
    float split=smoothstep(.01,.42,slit);
    float veins=.65*joint.b+.35*seam.b;
    float mass=smoothstep(.17,.81,wash+.13*(veins-.5));
    float dark=smoothstep(.37,.56,fissure+.12*(joint.r-.5));
    vec3 stone=mix(vec3(.42,.51,.67),vec3(1.15,1.02,.85),mass)*cliff;
    stone*=.52+.62*veins+.19*dark+.21*saddle-.34*split;
    stone*=.92+.34*(wash-.42)+.21*(field-.48);
    // Use sample derivatives in metres for chiseled planes without
    // sliding the bump direction when looking around a bend.
    vec3 ax=dFdx(p),ay=dFdy(p);
    vec3 facet=normalize(cross(ax,ay));
    if(dot(facet,normal_w)<0.)facet=-facet;
    vec3 N=normalize(mix(normal_w,facet,.48*shear*m));
    vec3 tx=cross(ay,N),ty=cross(N,ax);
    float area=dot(tx,ax);
    float relief_height=.86*joint.r+.54*seam.r+.4*wash-.28*slit;
    vec3 grad=(tx*dFdx(relief_height)+ty*dFdy(relief_height))*sign(area)/max(.000001,abs(area));
    grad*=inversesqrt(1.+1.2*dot(grad,grad));
    N=normalize(N-grad*(.92+.24*smoothstep(.49,1.2,footprint))*shear*m);
    NORMAL=normalize(mat3(VIEW_MATRIX)*N);
    // Sun-bleached ribs stand out against bands of pines and cool gullies.
    float grove=(1.-smoothstep(.37,.71,rock+.19*(wash-.5)))*(1.-smoothstep(snowline-165.,snowline+15.,altitude+p.y));
    if(park==3)grove*=smoothstep(14.,80.,p.y);
    float patch=smoothstep(.31,.66,fissure*.57+wash*.43+.11*(field-.5)+.064*(1.-saddle));
    vec3 wood=mix(vec3(.023,.079,.061),vec3(.179,.284,.084),patch)*(.53+.77*shade.g);
    wood=mix(wood,stone*.7,smoothstep(.57,.82,veins+.25*mass));
    float amount=m*max(park==3?smoothstep(25.,110.,p.y):.66,rock);
    base=mix(base,mix(stone,wood,grove*.92),amount);
    base*=mix(vec3(1.),vec3(.48,.63,.94),blocked);
    base*=mix(1.,.51+.39*shelter+.22*saddle,m);
    float direct=clamp(dot(N,normalize(vec3(-.87,.75,.20))),0.,1.)*(1.-blocked);
    base*=mix(vec3(1.),mix(vec3(.67,.80,1.12),vec3(1.13,1.04,.9),direct),shade_day);
    // Valley air whitens first around the feet of each granite wall.
    float basin=1.-smoothstep(90.,810.,p.y);
    haze=.000166+.000071*basin;
    stone_air=mix(mist,vec3(.26,.465,.88),.46*(1.-night));
 }
 float ice=max(snow,smoothstep(snowline-78.,snowline+125.,p.y+altitude+185.*(field-.46)));
 base=mix(base,vec3(.79,.87,.99),ice*smoothstep(.3,.83,normal_w.y+.28*(fleck-.46)));
 base*=.64+.49*field+.44*light;
 base*=.87+.18*wisp+.22*(chips-.44);
 base*=mix(.87,1.,COLOR.b);
 base*=1.-.31*wet;
 // New 3DEP wall tiles carry per-vertex horizon and sky visibility.
 // All original terrain has unit alpha. Keep storm and night lighting live.
 float granite_shade=(1.-COLOR.a)*(1.-night)*(.99-.62*wet);
 base*=mix(vec3(1.),vec3(.17,.29,.55),granite_shade);
 haze*=1.-.37*granite_shade;
 if (footway!=0) base=hiking_surface(base,p.xz,grain,wet,snow);
 float h=1.-exp(-dist*haze*haze_scale);
 // Keep the real high skyline beyond the game's near-field atmosphere.
 ALBEDO=base*(1.-h);
 EMISSION=stone_air*h+base*(.017+.043*h)*(1.-h);
 vec4 skyfield=basin_sample(world.xz);
 float soil_light=1.-smoothstep(32.,130.,dist);
 ALBEDO*=1.-.34*soil_light*(1.-skyfield.a);
 EMISSION+=ALBEDO*basin_fill(skyfield,normal_w)*soil_light;
 ROUGHNESS=.88-.23*wet;
 SPECULAR=.17;
}
