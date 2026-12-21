#pragma once
// Native adaptation of web/gpu/runtime/cedar.wgsl. World positions use metres.
// Cedar Mesa and the Valley of the Gods. The relief, loose blocks and
// buttresses all use a common world-space bedding datum. The top of the
// mesa is pale sandstone. The valley has its own red rock and road dust.
static float3 mesaPigment(float3 c) { return pow(max(c,0.f),float3(2.18)); }
static float mesaSun(float3 p,float3 n,constant Frame& f,depth2d<float> shadow,depth2d<float> contact) {
    float slope=1.-saturate(dot(n,f.sun.xyz));
    float sun=shade(shadow,f.sunView*float4(p+n*(.011+.017*slope),1),.000067+.00008*slope);
    float kart=f.kart.w>0. ? kartVisibility(contact,f.closeView*float4(p+n*.0014,1),.000014+.000022*slope,f.temporal.y*2.39996f) : 1.;
    return min(sun,kart)*(1.-saturate(f.weather.w*1.05+.15*f.weather.x));
}

static float3 mesaSky(float3 d,constant Frame& frame,texture2d<float> field,texture2d<float> mineral) {
    const auto height=max(.0,d.y);
    const auto toward=saturate(dot(d,frame.sun.xyz));
    const auto rim=mix(float3(.552,.685,.833),float3(1.14,.863,.698),toward*toward*toward);
    const auto cobalt=mix(float3(.049,.313,.716),float3(.011,.093,.349),smoothstep(.071,.74,height));
    auto sky=mix(rim,cobalt,1.-exp(-height*(frame.race.x==-3.f ? 10.7f:7.39f)));
    const auto proj=d.xz/(.081+height);
    const auto high=proj*float2(.204,.37);
    const auto streaks=mineral.sample(repeatLinear,high*.44,level(2.)).g;
    // Bend high cirrus gently. Large offsets from the stone texture
    // fold the projected sky into dark curls above the horizon.
    const auto sweep=mineral.sample(repeatLinear,high*float2(.95,1.75)+.042*streaks,level(2.)).r;
    sky+=.026*float3(.66,.74,.93)*smoothstep(.45,.62,.58*sweep+.42*streaks)*smoothstep(.06,.34,height);
    // The cloud bank is the optical integral of a volume, not a sky
    // colour. Direct and diffuse light are separate so the pale blue at
    // the base and the white crest can respond to the lighting independently.
    if(field.get_width()>4096u){
        const auto horizon=atan2(d.x,-d.z)/6.283185307;
        const auto elev=asin(clamp(d.y,-1.,1.))*.636619772;
        const auto cl=field.sample(repeatLinear,float2(horizon,clamp(elev,.001,.999)),level(0.)).rgb;
        const auto op=cl.r*smoothstep(.018,.133,height);
        const auto day=float3(.216,.258,.373)*cl.r+float3(.351,.463,.575)*cl.b;
        const auto sun=float3(2.417,2.143,1.87)*cl.g*(.789+.766*toward*toward);
        const auto veil=(1.-smoothstep(.0,.191,height))*.63;
        const auto cloud=mix(day+sun,rim*cl.r,veil)*smoothstep(.018,.133,height);
        sky=sky*(1.-op)+cloud;
    }
    const auto angle=length(d-frame.sun.xyz);
    const auto glare=exp(-angle*4.32);
    sky+=float3(1.64,1.13,.592)*glare+float3(1.,.764,.352)*(4.57*exp(-angle*21.3)+14.*(1.-smoothstep(.019,.024,angle)));
    return mix(sky,float3(.34,.465,.561)+.217*height+.443*glare,frame.weather.w*.77);
}
static float3 mesaAir(constant Frame& frame,float3 p,float3 lit) {
    const auto ray=p-frame.eye.xyz;
    const auto depth=length(ray);
    const auto d=normalize(ray);
    const auto sun=pow(saturate(dot(d,frame.sun.xyz)),6.);
    const auto rose=float3(.393,.273,.265);
    const auto blue=mix(float3(.159,.246,.418),rose,.55*sun);
    const auto rim=mix(float3(.552,.685,.833),float3(1.14,.863,.698),pow(saturate(dot(d,frame.sun.xyz)),3.));
    const auto layer=mix(blue,rim,smoothstep(5840.,73500.,depth));
    const auto haze=mix(layer,float3(.37,.51,.58),frame.weather.w);
    const auto d0=max(.0,depth-40.);
    // Separate a low dust layer from clean high-altitude air. Distant ridges
    // stay quite legible from the rim on the north side of the basin.
    const auto f=1.-exp(-(d0*(.000036+.000106*frame.weather.w+.000027*sun)+.102*(1.-exp(-d0*.00104))));
    return mix(lit,haze,f);
}
static float2 mesaLight(constant SurveySpace& s,texture2d<float> regionalWay,float3 p,float2 eyeOffset) {
    const auto delta=p.xz-s.panorama.xy;
    // Fade between the two light grids in camera space. The texture
    // origin still moves in half-kilometre steps behind that transition.
    const auto reach=max(abs(eyeOffset.x),abs(eyeOffset.y));
    const auto uv=float2(256.5);
    const auto local=clamp(uv+delta*.125,float2(.5),float2(511.5));
    const auto far=clamp(uv+delta*.03125,float2(.5),float2(511.5))+float2(0.,512.);
    const auto a=regionalWay.sample(clampLinear,local/s.panorama.z,level(0.)).ba;
    const auto b=regionalWay.sample(clampLinear,far/s.panorama.z,level(0.)).ba;
    return mix(mix(a,b,smoothstep(1250.,1650.,reach)),float2(.5,1.),smoothstep(6180.,7780.,reach));
}
struct Sandstone { float3 base, n; float hollow, dust; };
static Sandstone mesaRock(texture2d<float> mineral,texture2d<float> fibers,texture2d<float> slopeMap,
                          float3 p,float3 normal,float depth,float hard,float habitat) {
    const auto axis=landAxes(normal);
    const auto close=1.-smoothstep(43.,255.,depth);
    // Keep the small crystalline fractures in rock space. Let a much
    // slower displacement disturb the broad wash, so no repeated square
    // of iron stain is visible looking down from the switchbacks.
    const auto turn=float2(.862*p.x+.507*p.z,.862*p.z-.507*p.x);
    const auto washline=mineral.sample(repeatLinear,turn*.00139);
    const auto stain=mineral.sample(repeatLinear,p.xz*.00351+.213*washline.gr);
    const auto warp=(washline.rgb-.48)*85.+(stain.brg-.46)*17.;
    const auto broad=landTri(mineral,(p+.32*warp)*float3(.016,.0077,.016),axis);
    const auto blot=landTri(mineral,p*.049+.037*broad.b,axis);
    const auto middle=landTri(mineral,p*float3(.157,.11,.157)+.013*blot.g,axis);
    // Details in the same three-dimensional frame at both scales. The
    // narrow dimension crosses the horizontal course. A second, coarser
    // set of cracks runs down the cliff, transversely to those courses.
    const auto chink=landTri(fibers,(p+1.17*blot.grb+.233*middle.bgr)*float3(.018,.074,.021),axis);
    const auto splinter=landTri(fibers,(p+.102*middle.ggb)*float3(.117,.185,.107)+.54,axis);
    const auto warpSlope=fibers.sample(repeatLinear,p.xz*float2(.027,.032)+.027*blot.rg);
    const auto impact=fibers.sample(repeatLinear,turn*.134+.077*middle.bb);
    const auto rough=landTri(mineral,p*.568,axis);
    const auto grain=landTri(mineral,p*1.977,axis);
    const auto wall=smoothstep(.05,.48,1.-normal.y+.124*(blot.g-.5)+.041*(middle.g-.5));
    const auto bluff=saturate(hard*.55+wall*.9);
    const auto cracks=landTri(mineral,p*float3(.044,.0076,.044)+.007*middle.r,axis).r;
    const auto layer=p.y+1500.+.0132*p.x-.0067*p.z;
    const auto bedding=layer+2.75*(broad.g-.491)+.56*(blot.b-.46)+.11*(middle.b-.47)+.025*(rough.g-.5);
    const auto course=floor(bedding/6.4);
    const auto seam=fract(bedding/6.4);
    const auto bench=airHash(float2(course,131.31));
    const auto thin=fract(bedding*1.16);
    const auto crossBand=fract((bedding+.32*blot.g+.019*p.x-.015*p.z)*4.719);
    const auto line=pow(saturate(1.-abs(seam-.16)*13.),1.43)*(1.-smoothstep(.42,2.,fwidth(bedding)));
    const auto trace=exp(-75.*thin*thin)*(1.-smoothstep(.11,.83,fwidth(bedding)));
    const auto lamina=exp(-90.*crossBand*crossBand)*(1.-smoothstep(.031,.244,fwidth(bedding)));
    const auto wash=saturate(.442+1.22*(broad.r-.486)+.72*(blot.g-.48)+.7*(middle.r-.5)+.831*(stain.g-.478));
    // The layer varies between hematite red and light oxide at a fractured
    // edge. Dark vertical stains cross it. Glints on the floor stay sparse.
    const auto bleach=smoothstep(1750.,1980.,layer-77.*(blot.r-.46));
    const auto iron=mix(float3(.163,.028,.015),float3(.399,.088,.037),wash);
    const auto pale=mix(float3(.294,.147,.082),float3(.533,.311,.178),wash);
    auto stone=mix(iron,pale,bleach);
    const auto patina=smoothstep(.51,.713,cracks+.23*(broad.r-.43)+.17*(middle.b-.5));
    const auto ledge=1.-smoothstep(.0,.12,abs(seam-.245));
    const auto layers=.854+bench*.256+.196*ledge;
    const auto chips=.427*(chink.r-.46)+.166*(splinter.r-.48)+.48*(chink.g-.508);
    const auto hollows=max(-chips,0.);
    const auto chasm=wall*(.428*line+.216*trace+.175*lamina+.198*patina+.627*hollows);
    stone*=mix(float3(1.),float3(.53,.472,.521),patina*.781);
    stone*=max(.168,layers-chasm+.617*(blot.r-.468)+.294*(rough.r-.481)+.589*(middle.g-.494)+1.1*chips+.546*(splinter.g-.512));
    auto sand=mix(float3(.189,.042,.019),float3(.456,.114,.055),wash);
    sand=mix(sand,pale,.883*bleach);
    const auto flecks=smoothstep(.608,.727,grain.r+.265*(rough.g-.482));
    const auto fine=max(.341,1.+.846*(middle.r-.471)+.532*(rough.g-.51)+close*(.871*(grain.g-.488)+.23*flecks));
    const auto colonies=airNoise(p.xz*.192+.69*middle.r);
    const auto scrub=smoothstep(.37,.749,colonies*.572+habitat*.571+.346*(rough.r-.48))*
    (1.-wall)*smoothstep(74.,237.,depth);
    sand=mix(sand,mix(float3(.131,.09,.036),float3(.107,.122,.062),bleach),scrub*.687);
    // Sloping fans catch falling pieces. The old flat washes between them
    // collect fine windblown silt and only occasional river pebbles.
    const auto washFloor=smoothstep(.012,.174,1.-normal.y);
    const auto debris=saturate(.262+washFloor*.877+.874*(blot.r-.491)+.833*(middle.g-.51));
    const auto grit=.639*(impact.b-.454)+.714*(warpSlope.b-.465);
    const auto toe=debris*1.26*grit;
    const auto color=mix(sand*fine*max(.53,1.+toe),stone,bluff);
    // Shade each point on a rock face from filtered, world-aligned
    // gradients. A height difference within one screen quad otherwise
    // shades alternating rows alike on the broad sandstone slopes.
    const auto cleavage=landMineralSlope(slopeMap,p*float3(.041,.093,.041),axis);
    const auto gritSlope=landMineralSlope(slopeMap,p*float3(.157,.11,.157)+.013*blot.g,axis);
    const auto fineSlope=landMineralSlope(slopeMap,p*.568,axis);
    const auto scar=clamp((seam-.245)*17.,-1.,1.)*ledge;
    const auto beddingSlope=float3(.0132,1.,-.0067)*scar*.36*wall;
    const auto n=landIncline(normal,(.84+.76*wall)*cleavage+1.24*gritSlope+
                            (1.13+.56*debris)*fineSlope+beddingSlope);
    return {color,n,chasm,bleach};
}
static float3 redIrradiance(constant Frame& frame,float3 n,float3 face,float3 base,float ao,float visibility) {
    const auto up=.52+.48*saturate(n.y);
    const auto sun=saturate(dot(frame.sun.xyz,n));
    const auto warm=float3(2.308,1.934,1.567);
    const auto key=mix(warm,float3(.44,.523,.56),frame.weather.w);
    const auto side=saturate(.074+1.08*dot(face,frame.sun.xyz));
    const auto beam=key*mix(sun,side,.1)*visibility;
    const auto skylight=frame.race.x==-3.f ? float3(.188,.251,.386):float3(.235,.325,.512);
    const auto sky=mix(skylight,float3(.532,.63,.681),frame.weather.w)*up;
    float3 ground=float3(.219,.077,.035);
    if(frame.race.x==-2.f) ground=float3(.157,.116,.091);
    if(frame.race.x==-3.f) ground=float3(.294,.233,.156);
    if(frame.race.x==-4.f) ground=float3(.212,.151,.114);
    const auto bounce=ground*(1.-.78*n.y);
    return (beam+(sky+bounce)*ao)*base;
}
// An 8 m atlas extends past the playable district. A second panel
// continues the same exposure past the San Juan River to the south.
static float3 panoramaWeights(texture2d<float> badge,float2 p) {
    const auto uv=(p+10240.)*.125+.5;
    const auto ext=(p+float2(32768.,49152.))*(1./64.)+.5;
    const auto size=float2(4096.,3072.);
    const auto inset=smoothstep(1392.,1529.,max(abs(uv.x-1536.),abs(uv.y-1536.)));
    const auto outboard=max(abs(ext.x-512.)/512.,abs(ext.y-1024.)/1024.);
    const auto near=badge.sample(clampLinear,clamp(uv,float2(1.),float2(3071.))/size).rgb;
    const auto far=badge.sample(clampLinear,(float2(3072.,0.)+clamp(ext,float2(1.),float2(1023.,2047.)))/size).rgb;
    return mix(mix(near,far,inset),float3(.508,.198,.471),smoothstep(.868,.996,outboard));
}
// A road texel covers half a metre. Decode a centred one-metre span in
// survey space. Differentiating the packed distance or the displaced grain
// in screen space repeated pairs of pixels on shallow, sunlit gravel.
static float2 rutGradient(texture2d<float> road,float2 uv,float amount) {
    if (amount==0.) return float2(0.);
    constexpr float2 x=float2(1./1024.,0.),z=float2(0.,1./1024.);
    constexpr float2 unit=float2(32.,.125)*(255./384.);
    const auto dx=road.sample(clampLinear,uv+x,level(0.)).rg-road.sample(clampLinear,uv-x,level(0.)).rg;
    const auto dz=road.sample(clampLinear,uv+z,level(0.)).rg-road.sample(clampLinear,uv-z,level(0.)).rg;
    const auto slope=float2(dot(dx,unit),dot(dz,unit));
    // Reject discontinuities where the nearest road changes at a junction.
    return slope*(amount*(1.-smoothstep(1.04,1.42,length(slope))));
}

static float trackRampSlope(float low,float high,float u) {
    const auto t=saturate((u-low)/(high-low));
    return 6.*t*(1.-t)/(high-low);
}
fragment float4 mesaFragment(Out i [[stage_in]],constant Frame& frame [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
        depth2d<float> farShadow [[texture(0)]],depth2d<float> contact [[texture(1)]],
        texture2d<float> mineral [[texture(2)]],texture2d<float> slopeMap [[texture(9)]],
        texture2d<float> regionalWay [[texture(17)]],texture2d<float> fractures [[texture(20)]],
        texture2d<float> wheelPrint [[texture(10)]],texture2d<float> fieldWay [[texture(15)]],
        texture2d<float> footway [[texture(18)]],texture2d<float> badge [[texture(19)]]) {
    const auto p=i.p+s.origin.xyz;
    const auto normal=normalize(i.n);
    const auto depth=length(frame.eye.xyz-i.p);
    const auto stone=mesaRock(mineral,fractures,slopeMap,p,normal,depth,i.feather.x,i.uv.y);
    if(i.road>.9){
        const auto solarField=mesaLight(s,regionalWay,p,i.p.xz-frame.eye.xz);
        const auto cavity=1.159*i.tint.r;
        const auto n=stone.n;
        const auto shadow=mesaSun(i.p,normal,frame,farShadow,contact)*mix(1.,i.tint.g,smoothstep(23.,106.,depth));
        const auto under=mix(1.,.74+.28*solarField.y,smoothstep(260.,750.,depth));
        const auto dry=mix(stone.base,stone.base*float3(.71,.69,.68),frame.weather.x);
        const auto lit=redIrradiance(frame,n,normal,dry,cavity,shadow)*cavity*under;
        return float4(mesaAir(frame,i.p,lit*(frame.kart.w>0. ? landContact(i.p,frame):1.)),1.);
    }
    // The chase camera sees the ground at a very shallow angle. Keep
    // transverse gravel detail without sharpening the sky or rock edges.
    constexpr sampler roadSurface(coord::normalized,address::repeat,filter::linear,
                                  mip_filter::linear,max_anisotropy(4));
    const auto grit=mineral.sample(roadSurface,p.xz*1.873);
    const auto gravel=mineral.sample(roadSurface,p.xz*.441);
    const auto dust=mineral.sample(roadSurface,p.xz*.096);
    const auto stoneWear=.82*(gravel.g-.511)+.44*(dust.r-.44);
    const auto chips=(grit.r-.459)+.79*(gravel.r-.47);
    const auto dry=saturate(.31+.638*stone.dust+.42*stoneWear);
    const auto color=mix(float3(.292,.091,.046),float3(.513,.306,.173),dry);
    const auto uv=(p.xz-s.center.xy)/512.+.50048828125;
    // Keep the edge of the decal atlas clear of the frustum while it pages.
    // Road and local vegetation imprints have different generation radii.
    const auto relative=abs(i.p.xz-frame.eye.xz);
    const auto here=1.-smoothstep(144.,202.,max(relative.x,relative.y));
    const auto a=fieldWay.sample(clampLinear,uv,level(0.))*255.;
    const auto center=round(255.*fieldWay.read(uint2(clamp(uv*1024.,0.,1023.))).rg);
    const auto kind=float(uint(center.g)&7u);
    const auto raw=(32.*(a.r-128.)+(a.g-kind)*.125)/384.;
    const auto closest=(32.*(center.r-128.)+(center.g-kind)*.125)/384.;
    const auto lateral=abs(raw-closest)>.46 ? closest:raw;
    const auto width=kind>5.5 ? 3.64:2.35+a.b/24.;
    const auto gap=abs(lateral);
    const auto verge=width-gap+chips*.19;
    const auto pixel=clamp(.69*(abs(dfdx(gap))+abs(dfdy(gap))),.003,.581);
    const auto road=here*step(3.5,kind)*smoothstep(-.36-pixel,.158+pixel,verge);
    const auto apron=1.-smoothstep(.08,.79,verge);
    const auto tread=gap-.928+.177*(dust.g-.48)+.057*(gravel.r-.47);
    const auto lane=abs(tread);
    const auto rut=(1.-smoothstep(.1,.424,lane))*.83+.17*(1.-smoothstep(.0,.841,lane));
    const auto lip=exp(-roadSquare(7.5*(lane-.36)));
    const auto pit=smoothstep(.576,.698,grit.r+.27*(gravel.g-.5));
    const auto pebbles=1.-smoothstep(39.,128.,depth);
    const auto heap=saturate(apron+.81*(1.-rut));
    const auto scatter=heap*(pit*.27+chips*.36)*pebbles;
    const auto gritLight=max(.464,1.+.793*stoneWear+scatter+.621*(grit.g-.51));
    const auto gravelRoad=color*gritLight*(.854+.247*rut+.037*lip-.196*apron);
    const auto paved=saturate(kind-5.);
    const auto centerStripe=thinLine(abs(gap-.127),.061,pixel);
    const auto curb=thinLine(gap-3.29,.075,pixel);
    const auto paint=float3(.843,.556,.087)*centerStripe+float3(.687,.671,.619)*curb;
    const auto asphalt=float3(.081,.083,.091)*gritLight+paint*saturate(.727+.871*stoneWear);
    const auto outer=(p.xz-s.panorama.xy)/(s.panorama.z*2.)+.5;
    const auto roadMask=regionalWay.sample(clampLinear,outer+.5/s.panorama.z,level(0.)).rg;
    const auto roadDelta=abs(i.p.xz-frame.eye.xz);
    const auto reach=(1.-here)*(1.-smoothstep(920.,1210.,max(roadDelta.x,roadDelta.y)));
    const auto distant=max(roadMask.x,roadMask.y)*reach;
    const auto habitat=panoramaWeights(badge,p.xz);
    const auto land=smoothstep(35.,230.,depth);
    const auto valley=smoothstep(290.,2401.,depth);
    const auto cloudEdge=mineral.sample(repeatLinear,p.xz*.000274).gr;
    const auto bank=smoothstep(.519,.621,cloudEdge.x+.287*(cloudEdge.y-.502));
    const auto weatherShade=1.-.215*bank*(.32+.68*valley);
    const auto distantLight=1.+(habitat.r-.508)*1.354*land;
    const auto cover=saturate(habitat.g*1.083)*land;
    const auto strat=mix(float3(.33,.138,.075),float3(.31,.051,.023),saturate(habitat.b*1.238));
    const auto climate=mix(strat,float3(.397,.23,.139),stone.dust*.89);
    const auto ridges=smoothstep(.007,.22,1.-normal.y);
    const auto varnish=mix(stone.base,climate,(.487-.321*ridges)*smoothstep(176.,1596.,depth));
    const auto brush=mix(float3(.148,.099,.047),float3(.06,.089,.043),saturate(cover+stone.dust));
    auto mat=mix(mix(varnish,brush,cover),mix(gravelRoad,asphalt,paved),road);
    mat=mix(mat,mix(color*.956,float3(.115,.114,.126),roadMask.r),distant);
    const auto camUV=(i.p.xz-floor(frame.kart.xz*32.)/32.)/32.+.5;
    const auto prints=wheelPrint.sample(clampLinear,camUV,level(0.)).rgb*(1.-smoothstep(.389,.495,max(abs(camUV.x-.5),abs(camUV.y-.5))));
    mat*=1.-.365*prints.r-.23*prints.b+.166*prints.g;
    const auto grainSlope=slopeMap.sample(roadSurface,p.xz*1.873).ba-.501961f;
    const auto gritSlope=slopeMap.sample(roadSurface,p.xz*.441).rg-.501961f;
    const auto roadSlope=(1.57-.98*paved)*gritSlope+.59*grainSlope;
    const auto grade=.016*(.83*trackRampSlope(.1,.424,lane)+.17*trackRampSlope(0.,.841,lane))
                    -.9*(lane-.36)*lip;
    const auto wheel=rutGradient(fieldWay,uv,road>0. ? .55*grade*sign(tread*lateral):0.);
    const auto banked=roadSlope+wheel;
    const auto fine=landIncline(normal,float3(banked.x,0.,banked.y));
    const auto n=normalize(mix(mix(stone.n,normal,smoothstep(189.,2260.,depth)),fine,road));
    const auto shade=footway.sample(clampLinear,uv+float2(.000489),level(0.))*(1.-smoothstep(91.,127.,depth));
    const auto shadow=mesaLight(s,regionalWay,p,i.p.xz-frame.eye.xz);
    const auto eclipse=(1.-shadow.y)*smoothstep(35.,151.,depth);
    const auto slope=mix(1.,.827+.31*shadow.x,smoothstep(51.,290.,depth))*max(.284,distantLight);
    const auto reliefWeight=step(.47,i.road);
    const auto carved=mix(1.,i.tint.r*1.159,reliefWeight);
    const auto occlusion=carved*(1.-.56*shade.r)*(1.-.51*shade.b)*(1.-.36*stone.hollow);
    const auto key=mesaSun(i.p,normal,frame,farShadow,contact)*mix(1.-.847*eclipse,i.tint.g,reliefWeight*smoothstep(52.,167.,depth))*(1.-.6*shade.g*smoothstep(17.,78.,depth));
    const auto wet=frame.weather.x;
    const auto view=normalize(frame.eye.xyz-i.p);
    const auto surface=mix(mat,mat*float3(.61,.572,.561),wet);
    auto light=redIrradiance(frame,n,normal,surface,occlusion,key)*slope*(1.-.51*shade.r)*carved*weatherShade;
    light+=wet*kartSpec(n,view,frame.sun.xyz,.267,float3(.034))*key*.48;
    light+=wet*pow(1.-saturate(dot(view,n)),3.)*float3(.124,.279,.41)*(.35+.626*road);
    if(frame.kart.w>0.) light*=landContact(i.p,frame);
    return float4(mesaAir(frame,i.p,exposureSurface(light,i.p,n,view,frame,mineral,road)),1.);
}

static float4 desertPlant(Out i,constant Frame& frame,texture2d<float> mineral,texture2d<float> needles,
                          float3 p,float3 normal,float near,float visibility,float4 m,float faded) {
    auto dye=i.tint*(.864+.291*m.g);
    if(i.kind==41u){
        dye=mix(dye,dye*float3(.93,1.21,1.25),faded);
        const auto albedo=mesaPigment(dye)*(1.-.44*frame.weather.x);
        const auto lit=redIrradiance(frame,normal,normal,albedo,.893,visibility);
        return float4(mesaAir(frame,i.p,lit),1.);
    }
    auto n=normal;
    auto through=.058;
    auto coverage=1.;
    if(surveyLeaf(uint(i.kind),i.road)){
        const auto spray=needles.sample(clampLinear,i.uv);
        coverage=smoothstep(.042+.123*near,.386+.484*near,spray.a);
        if (frame.clock.w > .5f) {
            // Preserve the existing cutout edge while allowing a leaf to
            // cover only part of a pixel against the sky.
            coverage=saturate(.5f+(coverage-.348f)/max(.0001f,fwidth(coverage)));
        }
        if(coverage < (frame.clock.w > .5f ? .001f:.348f)){discard_fragment();}
        dye*=.587+.821*spray.g;
        n=normalize(n+float3(.0,.37,.0));
        through=.51;
    }else if(i.road<.16){
        const auto fibers=mineral.sample(repeatLinear,float2(.832*i.local.x-.317*i.local.z,.146*i.local.y)*3.1);
        dye*=.714+.56*fibers.g+.11*m.r;
        n=landRelief(p,n,.02*fibers.g+.007*m.r,.37*near);
        through=.011;
    }else{
        through=.263;
    }
    const auto shelter=saturate(.491+.58*i.local.y);
    const auto base=mesaPigment(dye)*(1.-.166*frame.weather.x);
    const auto softness=through*(.246+.754*saturate(dot(-n,frame.sun.xyz)));
    const auto light=redIrradiance(frame,n,normal,base,shelter,visibility);
    const auto scatter=float3(1.726,1.48,.708)*softness*visibility;
    const auto leaves=light+base*(scatter+float3(.051,.079,.018));
    return float4(mesaAir(frame,i.p,leaves*(.56+.44*shelter)),coverage);
}

static float4 fadeStand(float4 result,float opacity) {
    result.a*=opacity;
    return result;
}
fragment float4 mesaStandFragment(Out i [[stage_in]],constant Frame& frame [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
        depth2d<float> farShadow [[texture(0)]],depth2d<float> contact [[texture(1)]],
        texture2d<float> mineral [[texture(2)]],texture2d<float> slopeMap [[texture(9)]],
        texture2d<float> regionalWay [[texture(17)]],texture2d<float> fractures [[texture(20)]],
        texture2d<float> needles [[texture(4)]],texture2d<float> badge [[texture(5)]]) {
    const float opacity=saturate(i.feather.y-i.feather.x);
    if(opacity<.001f) discard_fragment();
    const auto p=i.p+s.origin.xyz;
    const auto depth=length(frame.eye.xyz-i.p);
    const auto normal=landFacing(i.p,normalize(i.n),normalize(frame.eye.xyz-i.p),.225);
    const auto near=1.-smoothstep(26.,127.,depth);
    const auto faded=smoothstep(253.,471.,p.y);
    const auto sun=mesaSun(i.p,normal,frame,farShadow,contact);
    const auto shade=mesaLight(s,regionalWay,p,i.p.xz-frame.eye.xz);
    const auto visibility=sun*(1.-(1.-shade.y)*smoothstep(48.,159.,depth));
    const auto m=mineral.sample(repeatLinear,(i.local.xz+float2(.281,.487)*i.local.y)*.931);
    if(i.kind==59u){
        // Lettering on the shallow folded return is an opaque pigment layer.
        // The perforated channel below it and wood posts age differently.
        const auto label=badge.sample(clampLinear,i.uv,bias(-.42)).rgb;
        const auto vein=mineral.sample(repeatLinear,float2(i.uv.x*6.77,i.uv.y*.493)).b;
        const auto ink=i.road>.78&&i.road<.87;
        const auto wood=i.road<.32;
        const auto gnarl=.745+.411*vein+.182*m.r;
        const auto corrosion=.787+.293*m.b+.117*m.r;
        const auto sunburn=.942+.107*m.g-.089*smoothstep(.561,.72,m.r);
        const auto coat=ink ? label*sunburn:i.tint*(wood ? gnarl:corrosion);
        const auto n=landRelief(p,normal,wood ? .017*vein:.0011*m.r,.33*near);
        const auto dust=1.-smoothstep(.024,.37,i.local.y);
        const auto enamel=mix(mesaPigment(coat),float3(.253,.129,.077),.69*dust);
        const auto base=redIrradiance(frame,n,normal,enamel,.96,visibility);
        const auto halfway=normalize(frame.sun.xyz+normalize(frame.eye.xyz-i.p));
        const auto shine=pow(saturate(dot(n,halfway)),54.)*visibility*((wood||ink) ? .018:.166);
        const auto retrolight=ink ? .279:0.;
        const auto fill=enamel*retrolight+float3(shine);
        return fadeStand(float4(mesaAir(frame,i.p,base+fill),1.),opacity);
    }
    if(i.kind==58u){
        const auto stone=mesaRock(mineral,fractures,slopeMap,p,normal,depth,1.,0.);
        const auto c=mesaPigment(i.tint);
        const auto base=mix(stone.base*(.893+.656*c.r),c,.33-.273*faded);
        const auto dry=mix(base,base*float3(.614,.577,.562),frame.weather.x);
        const auto hollow=saturate(.853+.206*i.local.y-.225*stone.hollow);
        const auto lit=redIrradiance(frame,stone.n,normal,dry,hollow,visibility);
        return fadeStand(float4(mesaAir(frame,i.p,lit*hollow),1.),opacity);
    }
    return fadeStand(desertPlant(i,frame,mineral,needles,p,normal,near,visibility,m,faded),opacity);
}
