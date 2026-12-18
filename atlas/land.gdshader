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
uniform sampler2D field_vegetation:repeat_disable, filter_linear_mipmap;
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
// Keep every texture projection fixed in geographic space. Interpolating
// UVs with a changing slope streaks the grain hundreds of metres down a
// slope. Blend the three texture *samples* where a steep bank is reachable.
float seep(sampler2D sheet, vec3 q, vec3 w) {
 return dot(w,vec3(texture(sheet,q.zy).r,texture(sheet,q.xz).r,texture(sheet,q.xy).r));
}
// Height in R, individual stone value in G. The larger stones sit over
// a fine silt layer. The height and colour samples share a world frame.
uniform sampler2D river_bed:repeat_enable,filter_linear_mipmap_anisotropic;

void fragment(){
 float dist=length(VERTEX);
 vec3 p=world/1.65;
 vec2 xz=p.xz;
 float rock=1.-smoothstep(.47,.91,normal_w.y);
 vec3 weights=pow(abs(normal_w),vec3(3.));
 weights/=max(.01,weights.x+weights.y+weights.z);
 vec2 cut=vec2(.73*p.x-.55*p.z,p.y*.62);
 float broad, fleck, wisp, chips;
 if(footway!=0 && normal_w.y<.985) {
    broad=seep(grain,p*.007,weights);
    fleck=seep(grain,p*.086+vec3(.12,broad*.037,broad*.037),weights);
    wisp=seep(grain,p*.49,weights);
    chips=seep(relief,p*.24,weights);
 }else {
    vec2 coord=mix(xz,cut,rock*.85);
    broad=fiber(coord*.007);
    fleck=fiber(coord*.086+vec2(.12,broad*.037));
    wisp=fiber(coord*.49);
    chips=texture(relief,coord*.24).r;
 }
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
 if (footway!=0) {
   // A foot-level layer of small fragments shares the projections above.
   float close=1.-smoothstep(9.,44.,dist);
   float bank=smoothstep(.065,.42,1.-normal_w.y);
   float speckle=seep(grain,1.43*p,weights);
   float crag=smoothstep(.36,.7,.62*fleck+.54*wisp+.21*(speckle-.5));
   float soilPatch=1.-smoothstep(.34,.63,fleck+.23*(broad-.5)+.078*speckle);
   float rubble=clamp((.14+(.36+.3*bank)*crag)*soilPatch,.0,.7)*(1.-ice);
   base=mix(base,soil*vec3(1.,.91,.81),rubble*.58);
   base=mix(base,granite,.42*bank*(1.-ice));
   base*=1.+close*(.35*(speckle-.49)+.32*(chips-.52)+.31*(wisp-.48));
   // The same 4-bit cover field controls both the planted understory
   // and the moss, needles and sediment beneath it. Data stops at the
   // map edge. Blend back to the mountain material outside the survey.
   vec2 map_uv=(xz-field_origin)/field_extent;
   float margin=.5-max(abs(map_uv.x-.5),abs(map_uv.y-.5));
   float surveyed=smoothstep(.0,.021,margin)*(1.-ice)*smoothstep(.52,.87,normal_w.y);
   float foliage=clamp(texture(field_vegetation,map_uv).r*17.,0.,1.);
   float tufts=smoothstep(.18,.72,foliage+.34*(fleck-.52)+.24*(wisp-.46));
   float footprint=max(length(dFdx(p)),length(dFdy(p)));
   float dust=fiber(xz*2.15+.37);
   float veins=.52*wisp+.26*chips+.35*dust;
   float bed_height=.0;
   if(footway==2){
      vec3 loam=mix(vec3(.072,.037,.014),vec3(.235,.136,.049),smoothstep(.21,.83,veins));
      float growth=smoothstep(.26,.68,tufts*.59+.46*(wisp-.51)+.31*(fleck-.45)+.36*(dust-.48));
      vec3 velvet=mix(vec3(.032,.061,.013),vec3(.171,.227,.039),smoothstep(.26,.76,veins));
      vec3 understory=mix(loam,velvet,growth);
      float shore=(1.-smoothstep(.03,.42,foliage+.15*(wisp-.5)))*surveyed;
      // A second scale and bearing break up repetition around the kart.
      vec2 fine_uv=mat2(vec2(.644,.765),vec2(-.765,.644))*xz;
      vec2 st=texture(river_bed,xz/5.12).rg;
      vec2 tiny=texture(river_bed,fine_uv*.492).rg;
      float scatter=smoothstep(.25,.67,.44*fleck+.42*wisp+.19*broad);
      float stones=st.r*st.r*scatter;
      float silt=tiny.r*tiny.r*.37;
      float rock_mix=smoothstep(-.065,.081,stones-silt);
      bed_height=max(stones,silt)*.042*shore;
      float value=mix(tiny.g,st.g,rock_mix);
      vec3 slate=mix(vec3(.061,.071,.073),vec3(.356,.306,.249),value);
      vec3 bar=mix(vec3(.163,.136,.098),slate,.93);
      bar*=.51+clamp(bed_height*24.,.0,.47)+.62*veins;
      base=mix(base,understory*(.76+.48*field),.68*surveyed);
      base=mix(base,bar,shore*.93);
   }else if(footway==3){
      vec3 meadow=mix(vec3(.312,.197,.087),vec3(.102,.179,.032),tufts);
      base=mix(base,meadow*(.66+.72*veins),surveyed*.42);
   }
   // Surface relief from the fine grain, fading by projected footprint.
   vec3 n2=normalize(normal_w);
   vec3 ax=dFdx(p),ay=dFdy(p),sx=cross(ay,n2),sy=cross(n2,ax);
   float area=dot(sx,ax);
   float ground=.0021*speckle+.0033*dust+.012*wisp+bed_height;
   vec3 delta=(sx*dFdx(ground)+sy*dFdy(ground))*sign(area)/max(abs(area),.000001);
   float detail=(1.-smoothstep(.028,.19,footprint))*surveyed;
   delta=delta*inversesqrt(1.+dot(delta,delta)*4.);
   NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*normalize(n2-delta),detail));
   base=hiking_surface(base,p.xz,grain,wet,snow);
 }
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
 if(footway!=0) {
    float depth=water_coverage(p.xz);
    if(depth>.018){
      // The metre-wide water mask includes parts of the bank. On a
      // steep face show a damp edge instead of reflective water uphill.
      float r=fiber(p.xz*vec2(.42,1.01)+TIME*vec2(.032,.11));
      float r2=fiber(p.zx*vec2(.71,.22)-TIME*vec2(.08,.052));
      float flatness=smoothstep(.926,.999,normal_w.y);
      float bank=smoothstep(.035,.53,depth+.12*(r-.5));
      float band=bank*flatness;
      float glint=pow(max(.0,r*r2*1.38),5.);
      float wave=.5+.5*sin(r*12.+r2*7.+p.z*3.);
      vec3 river=mix(vec3(.065,.183,.134),vec3(.016,.075,.086),depth);
      river*=.82+.39*wave;
      ALBEDO*=1.-.31*bank*(1.-flatness);
      ALBEDO=mix(ALBEDO,river*(1.-h),band);
      EMISSION+=((.024+.069*wave)*vec3(.29,.58,.69)+min(.52,glint)*.51)*band*(1.-h)*(1.-night);
      vec3 ripples=normalize(vec3((r-.5)*.15,1.,(r2-.5)*.19));
      NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*ripples,.83*band));
      ROUGHNESS=mix(ROUGHNESS,.21+.17*r,band);
      SPECULAR=mix(SPECULAR,.61,band);
    }
    float occlusion=wheel_occlusion(p.xz);
    ALBEDO*=occlusion;
    EMISSION*=occlusion;
 }
}
