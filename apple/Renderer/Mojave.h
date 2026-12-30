#pragma once
// Metal adaptation of runtime/mojave.wgsl. All material coordinates are
// metres in the survey frame. A stage scales the camera matrices instead
// of changing any of the paving, geology, inscription or shade origins.
// Three material studies on the same survey as the driving surface.
// R is distant light and relief, GB have an independent interpretation
// at each location. Keep the registration in sync with desert_dye.py.
// Specialize each pipeline once. A Kelso fragment never needs the
// rock and paint programs for Death Valley and Amboy.
constant float mojaveMaterial [[function_constant(0)]];

static float4 surveyMix(texture2d<float> badge,float2 x,float2 size,float2 origin) {
    const auto t=clamp(x,float2(1.),size-2.);
    const auto border=min(x,size-x);
    const auto coverage=smoothstep(4.,89.,min(border.x,border.y));
    const auto m=badge.sample(clampLinear,(origin+t+.5)/4096.);
    return float4(m.rgb,coverage);
}
static float3 desertSurvey(texture2d<float> badge,float2 p) {
    auto region=float3(-420.,-2256.,1.);
    auto close=float4(-292.,-493.,217.,-1186.);
    if(mojaveMaterial==-3.){
        region=float3(-1264.,-2992.,2.);
        close=float4(-90.,600.,792.,1260.);
    }
    if(mojaveMaterial==-4.){
        region=float3(-3520.,-4608.,3.);
        close=float4(1576.,-630.,-723.,-1380.);
    }
    const auto one=surveyMix(badge,(p-close.xy)*2.,float2(1024.),float2(0.,3072.));
    const auto two=surveyMix(badge,(p-close.zw)*2.,float2(1024.),float2(1024.,3072.));
    if(simd_all(two.a==1.)) return two.rgb;
    if(simd_all(one.a==1. && two.a==0.)) return one.rgb;
    const auto local=surveyMix(badge,(p-region.xy)/region.z,float2(2048.,3072.),float2(0.));
    if(simd_all(local.a==1.)) return mix(mix(local.rgb,one.rgb,one.a),two.rgb,two.a);
    const auto outer=surveyMix(badge,p/12.+1024.,float2(2048.),float2(2048.,0.));
    const auto basin=surveyMix(badge,p/40.+1024.,float2(2048.),float2(2048.));
    const auto rim=mix(float3(.46,.31,.577),basin.rgb,basin.a);
    const auto material=mix(mix(rim,outer.rgb,outer.a),local.rgb,local.a);
    return mix(mix(material,one.rgb,one.a),two.rgb,two.a);
}

// Flat fans need no side projection. Bound any omitted contribution
// to less than a thousandth, including where the slope crosses a quad.
static float4 mojaveTri(texture2d<float> map,float3 p,float3 axis){
    if(simd_all(axis.y>.9999)) return map.sample(repeatLinear,p.xz+float2(.424,.03));
    return landTri(map,p,axis);
}

struct MojaveSkin { float3 albedo, normal; float cavity, sand; };
static float mojaveSquare(float x) { return x*x; }

// Angular, often porous lapilli on the upper face, slabs of older
// broken basalt interrupted by the windswept sand of the apron.
static MojaveSkin amboyStone(texture2d<float> mineral,texture2d<float> fibers,texture2d<float> slopeMap,float3 p,float3 n,float dist,
                        float3 mat,float4 coarse,float4 fine,float4 chips) {
    const auto radial=length(p.xz+float2(41.,231.));
    const auto cone=1.-smoothstep(175.,292.,radial);
    const auto lens=1.-smoothstep(113.,143.,radial);
    const auto wall=smoothstep(.002,.107,1.-n.y);
    const auto fan=mojaveTri(fibers,p*.037+coarse.grb*.057,landAxes(n));
    const auto flags=mojaveTri(fibers,p*.352+fan.rbg*.063,landAxes(n));
    const auto fragments=mojaveTri(fibers,p*1.82,landAxes(n));
    const auto aggregate=.41*(chips.r-.47)+.59*(fine.g-.5)+.37*(flags.b-.419);
    const auto swale=.244*(fan.g-.54)+.56*(coarse.g-.49)+.69*(flags.r-.471);
    const auto strata=mat.g+.243*swale+.31*aggregate+.063*wall;
    const auto black=smoothstep(.204,.761,strata);
    const auto tide=mix(float3(.424,.302,.204),float3(.586,.462,.319),smoothstep(.348,.59,mat.b+swale*.346));
    const auto chalk=float3(.638,.537,.418)*(.869+.313*fine.g);
    const auto intrusion=smoothstep(.596,.814,.54*flags.r+.57*chips.b+.37*aggregate);
    const auto white=mix(tide,mix(chalk,float3(.089,.061,.052),intrusion*.822),lens*smoothstep(.381,.79,1.-mat.g));
    const auto rusty=smoothstep(.43,.774,mat.b+.226*swale+.119*aggregate);
    const auto oldRock=mix(float3(.039,.035,.032),float3(.119,.062,.038),rusty);
    const auto ash=mix(oldRock,float3(.071,.059,.054),.54*lens);
    const auto clinker=mix(ash,float3(.036,.031,.029),.732*(1.-cone));
    const auto style=swale*.621+aggregate*.615+.31*(fragments.b-.492);
    const auto hollow=smoothstep(.258,.472,.93-flags.g+aggregate*.23)*.41+
            .38*smoothstep(.618,.739,1.-fragments.g+.125*fine.b);
    const auto vesicles=smoothstep(.591,.701,fine.b+.286*(chips.r-.5));
    const auto ambient=1.-black*(.47*hollow+.226*vesicles);
    // Broad ash slopes need a second scale of fractured rock. Project
    // onto the face so a steep wall has the same detail as the apron.
    const auto talus=(flags.r-.488)+.61*(fan.r-.47)-.37*(flags.g-.49);
    const auto cinder=wall*black*(1.-smoothstep(464.,1204.,dist));
    const auto dark=clinker*max(.34,1.+1.63*style+1.21*(flags.g-.43)+cinder*1.74*talus);
    const auto dust=white*max(.47,.904+.503*style+.641*(fragments.b-.397));
    const auto axis=landAxes(n);
    const auto crag=landMineralSlope(slopeMap,p*.062,axis);
    const auto grit=landMineralSlope(slopeMap,p*.408,axis);
    const auto normal=landIncline(n,(1.-smoothstep(310.,1250.,dist))*
                                   ((1.1+.89*cinder)*crag+1.49*grit));
    return MojaveSkin{mix(dust,dark,black),normal,ambient,0.};
}

// Ripples fold, fork and disappear at the slip face. Attenuate both
// wave bands before they become a subpixel line in the distance.
static MojaveSkin eolian(texture2d<float> mineral,texture2d<float> fibers,texture2d<float> slopeMap,float3 p,float3 n,float dist,
                        float3 mat,float4 coarse,float4 fine,float4 chips) {
    const auto slope=smoothstep(.018,.119,1.-n.y);
    const auto mobileSand=smoothstep(.168,.936,mat.g+.223*(coarse.b-.48)+.054*slope);
    // At a grazing angle the footprint can be a long strip down the
    // slope. Preserve crosswind detail without aliasing along the ray.
    constexpr sampler wind(coord::normalized,address::repeat,filter::linear,
                           mip_filter::linear,max_anisotropy(8));
    const auto fieldWind=mineral.sample(wind,p.xz*.00657).gr;
    const auto tangent=float2(.8142,-.58058);
    const auto q=float2(dot(tangent,p.xz),dot(float2(.58058,.8142),p.xz));
    const auto warp=mineral.sample(wind,q*float2(.019,.014));
    const auto f=warp.b-.49;
    const auto changes=.389*sin(q.y*1.12+.63*q.x)+.481*sin(q.y*.665-q.x*.44);
    const auto flow=q.x+.214*q.y+.184*p.y+.085*changes+.083*f+.291*(fieldWind.y-.447);
    const auto angle=flow*23.69+1.344*sin(q.y*1.137+f);
    const auto freq=fwidth(angle);
    const auto tip=sin(angle+f*.32)-.31*cos(angle*2.+.21);
    const auto overlap=sin(flow*25.61+q.y*.812+1.49*cos(q.y*.937+q.x*.213));
    const auto crosswind=smoothstep(.416,.617,warp.g+changes*.12);
    const auto wave=mix(tip,overlap,crosswind);
    const auto moving=(1.-smoothstep(1.13,2.98,freq))*(1.-.79*slope);
    // Wide calm pockets interrupt the scallops. Windward crests retain
    // small, closely spaced wavelets while the steep lee stays smooth.
    const auto quiet=smoothstep(.291,.629,fieldWind.x+.366*(warp.b-.52)-.347*(fieldWind.y-.47));
    const auto train=wave*moving*(.193+.623*quiet);
    const auto halo=sin(11.13*flow+q.y*.754+fieldWind.y)*(1.-smoothstep(31.,87.,dist));
    const auto bright=saturate(.693+.306*(coarse.b-.529)+.227*(warp.r-.527)-.654*(mat.b-.467)+.106*slope);
    const auto dune=mix(float3(.456,.23,.111),float3(.921,.716,.481),bright);
    const auto mortar=fibers.sample(repeatLinear,p.xz*.756+.26).b;
    const auto gravel=float3(.383,.263,.186);
    const auto fineSand=float3(.617,.459,.327);
    const auto sweep=smoothstep(.272,.673,fieldWind.x+.43*(warp.g-.49)+.351*(coarse.r-.516));
    const auto strip=smoothstep(721.,807.,p.y+700.);
    const auto edge=mix(gravel,fineSand,sweep*.612+strip*.223)*(.771+.459*mortar+.412*(chips.g-.481));
    const auto grain=(fine.r-.46)+.46*(chips.g-.482);
    // Larger wind combs remain visible on the next dune. Crosswinds
    // fan the slip face. Filter each frequency against its own footprint.
    const auto drift=flow+.82*warp.g+.097*sin(q.y*.511+f)+.46*fieldWind.x;
    const auto bar=drift*4.23+.37*q.y;
    const auto windward=saturate(.74-.87*dot(tangent,n.xz));
    const auto swell=(sin(bar)+.24*cos(bar*2.))*(1.-smoothstep(.93,3.52,fwidth(bar)))*
                      (.29+.71*windward)*(.41+.59*quiet);
    const auto tail=fibers.sample(wind,q*float2(.089,.026)).rg;
    const auto streak=(tail.x-.45)*.68+(tail.y-.48)*.52+(coarse.r-.481)*.37;
    const auto ripples=.151*train+.032*halo+.063*swell;
    const auto deposits=fibers.sample(wind,q*float2(.013,.007)+.024*fieldWind).rgb;
    const auto strata=(deposits.r-.484)+.43*(deposits.g-.46)-.58*(deposits.b-.475);
    // On slip faces the fine avalanche lines run down the grade.
    // Their ridges are most apparent at grazing incidence.
    const auto fall=p.x*.81+p.z*.47+.31*p.y;
    const auto crest=fall*24.6+1.81*sin(p.z*1.98+p.y*2.3)+5.73*f+2.91*warp.r;
    const auto cover=(.12+.76*slope)*(1.-smoothstep(1.02,2.94,fwidth(crest)))*
                     smoothstep(.15f,.56f,.68f*warp.r+.32f*fieldWind.y);
    const auto rills=cover*(sin(crest)+.27*cos(1.57*crest-.72*p.x));
    // Fine quartz contributes mottled diffuse light in shadow. Its
    // scale follows the grains, independent of the broad slip bands.
    const auto quartz=(coarse.b-.45)*.42+(fine.g-.488)*.68-(fine.b-.49)*.373+(chips.g-.5)*.55;
    const auto bed=streak*.32+.38*strata+.168*rills+.57*quartz;
    const auto dunes=dune*clamp(.919+.175*grain+.135*(fieldWind.x-.481)+ripples+bed,.49,1.31);
    // Differentiate the ripples along the wind and the rills across
    // the slip face. A screen-space difference would share one noisy
    // slope between alternating pairs of pixels.
    const auto turn=float2(.58058,.8142);
    const auto line=tangent+.214*turn;
    const auto tipSlope=23.69*(cos(angle+f*.32)+.62*sin(angle*2.+.21));
    const auto combSlope=25.61*cos(flow*25.61+q.y*.812+1.49*cos(q.y*.937+q.x*.213));
    const auto ripple=.0097*mix(tipSlope,combSlope,crosswind)*moving*(.193+.623*quiet);
    const auto broad=.043*(cos(bar)-.48*sin(2.*bar))*(1.-smoothstep(.93,3.52,fwidth(bar)));
    const auto slip=.131*cover*(cos(crest)-.424*sin(1.57*crest-.72*p.x));
    const auto windSlope=float3(line.x,.184,line.y)*(ripple+broad)+float3(.81,.31,.47)*slip;
    const auto grit=slopeMap.sample(wind,p.xz*.408).rg-.501961f;
    const auto fineGrain=float3(grit.x,0.,grit.y)*(1.42-1.06*mobileSand);
    const auto normal=landIncline(n,windSlope*mobileSand+fineGrain);
    return MojaveSkin{mix(edge*(1.+.66*strata),dunes,mobileSand),normal,clamp(1.+.076*train+.065*swell+.076*rills+.145*quartz,.77,1.19),mobileSand};
}

// The colour is carried by measured folds in the survey. Reserve the
// strongest celadon and mauve for the gullies above the parking spur.
// The pale narrows lie in a different wash from Artists Palette.
// Feather the transition outside the constrictions and below the pass.
static float narrows(float2 q) {
    const auto fall=length((q+float2(206.,3027.))/float2(479.,315.));
    const auto lower=length((q+float2(584.,3329.))/float2(312.,263.));
    return 1.-smoothstep(.542,1.16,min(fall,lower));
}
static MojaveSkin badlands(texture2d<float> mineral,texture2d<float> fibers,texture2d<float> slopeMap,float3 p,float3 n,float dist,
                        float3 mat,float4 coarse,float4 fine,float4 chips) {
    const auto absolute=p.y;
    const auto spill=mojaveTri(fibers,p*.019+.089*coarse.bgr,landAxes(n));
    const auto scarp=mojaveTri(fibers,p*float3(.124,.217,.139)+.029*spill.rgr,landAxes(n));
    const auto plates=mojaveTri(fibers,p*.838,landAxes(n));
    const auto hard=smoothstep(.011,.138,1.-n.y);
    const auto seam=p.y+.487*p.x-.29*p.z+13.48*coarse.g+2.74*spill.b+.421*scarp.g;
    const auto rib=sin(seam*.814)+.559*sin(seam*2.272+.414);
    const auto chip=(scarp.r-.44)+.57*(coarse.g-.48)+.31*(plates.b-.37)+.174*(fine.b-.476);
    const auto ledge=smoothstep(.368,.685,1.-scarp.g+.34*chip);
    const auto stain=saturate(.654*mat.g+.336*spill.r+.38*chip+.053*hard+.038*rib);
    const auto oxide=mat.b+.131*chip+.077*(spill.r-.45)+.042*rib;
    const auto base=mix(float3(.052,.036,.027),float3(.472,.281,.147),smoothstep(.213,.824,stain));
    const auto wash=mix(base,float3(.285,.197,.121),.44*(1.-hard));
    const auto clay=mix(float3(.068,.047,.045),float3(.544,.385,.278),smoothstep(.244,.791,stain));
    const auto rose=mix(float3(.182,.067,.061),float3(.624,.441,.387),stain);
    const auto mint=mix(float3(.058,.112,.099),float3(.273,.411,.355),smoothstep(.238,.831,stain));
    const auto lilac=mix(float3(.063,.028,.037),float3(.298,.149,.158),smoothstep(.173,.703,stain));
    const auto bowl=1.-smoothstep(.593,1.37,length((p.xz-float2(1902.,-413.))/float2(305.,163.)));
    const auto verde=(1.-smoothstep(.205,.339,oxide))*bowl*smoothstep(.238,.468,stain);
    const auto pink=(1.-smoothstep(.019,.079,abs(oxide-.457)))*bowl*smoothstep(.29,.62,stain);
    const auto cool=(1.-smoothstep(.346,.568,oxide))*(.164+.836*bowl)*(.654+.29*hard);
    const auto cold=mix(clay,lilac,(1.-smoothstep(.34,.572,stain))*.813);
    const auto neutral=mix(float3(.029,.022,.019),float3(.204,.163,.125),stain);
    const auto cap=(1.-smoothstep(.195,.547,mat.g+chip*.2))*(.49+.29*hard);
    const auto canyon=narrows(p.xz);
    const auto desert=mix(mix(mix(mix(wash,neutral,cap),cold,cool),rose,pink*.88),mint,verde*.942);
    const auto bands=sin(.67*seam+.648*scarp.r+spill.g)+.284*rib+.961*chip;
    const auto rusty=mix(float3(.169,.105,.082),float3(.531,.351,.207),saturate(.378+.707*stain+.317*bands));
    const auto pale=mix(float3(.201,.154,.142),float3(.657,.523,.417),saturate(.142+.712*stain+.886*chip+.164*bands));
    const auto split=smoothstep(-.56,.417,.419*bands-.533*n.x+.986*(oxide-.488));
    const auto wall=mix(pale,rusty,split*.71);
    const auto inlay=mix(float3(.167,.114,.086),float3(.364,.253,.163),saturate(.53+.383*bands+chip));
    const auto stone=mix(desert,mix(inlay,wall,hard),canyon*.895);
    const auto salt=1.-smoothstep(-78.,-64.,absolute+chip*7.);
    const auto playa=mix(float3(.473,.369,.284),float3(.792,.729,.621),smoothstep(.33,.72,mat.g+.334*chip));
    const auto fissure=1.-smoothstep(.227,.509,spill.g+.138*chip);
    const auto fold=mix(.62,1.075,smoothstep(.207,.71,mat.r+.634*chip+.31*spill.g-.16));
    const auto albedo=mix(stone*fold,playa,salt)*max(.346,.82+.779*chip+.464*plates.g+.043*rib-.212*ledge-.131*fissure);
    const auto axis=landAxes(n);
    const auto slope=landMineralSlope(slopeMap,p*float3(.046,.092,.046),axis);
    const auto gravel=landMineralSlope(slopeMap,p*.411,axis);
    const auto layer=float3(.487,1.,-.29)*(.814*cos(seam*.814)+1.27*cos(seam*2.272+.414));
    const auto normal=landIncline(n,(1.-smoothstep(248.,1180.,dist))*
                                    ((.946+1.13*hard)*slope+1.69*gravel+.063*hard*layer));
    return MojaveSkin{albedo,normal,1.-.152*ledge-.143*fissure,0.};
}

// A few survey-scale overlays travel with each park. Manually pass
// derivatives so that a partial edge quad still filters like the pavement.
static float3 courtPaint(texture2d<float> paving,constant float4* paintData,float2 p) {
    const auto dx=dfdx(p);
    const auto dy=dfdy(p);
    auto a=float3(0.);
    for(uint k=0u;k<8u;k+=2u){
        const auto tile=paintData[k];
        if(tile.z==0.){break;}
        const auto box=(p-tile.xy)/tile.zw;
        const auto near=min(box,1.-box);
        if(min(near.x,near.y)<=0.){continue;}
        const auto page=paintData[k+1u];
        const auto tap=.77*page.zw/tile.zw;
        const auto c=paving.sample(clampLinear,page.xy+page.zw*box,gradient2d(tap*dx,tap*dy));
        const auto m=1.-smoothstep(.478,.498,max(abs(box.x-.5),abs(box.y-.5)));
        a+=float3(2.*c.r-1.00392157,c.gb)*m;
    }
    return a;
}

// Every layer uses the datum in the field catalogue, including split
// races whose camera is following a different piece of the same road.
static float4 mojaveSurface(Out i,bool deck,constant Frame& frame,constant SurveySpace& s,constant float4* paintData,
        depth2d<float> farShadow,depth2d<float> contact,texture2d<float> mineral,texture2d<float> slopeMap,texture2d<float> regionalWay,
        texture2d<float> fibers,texture2d<float> wheelPrint,texture2d<float> fieldWay,texture2d<float> footway,
        texture2d<float> badge,texture2d<float> paving,constant float4* contacts) {
    const auto p=i.p+s.origin.xyz;
    const auto face=normalize(i.n);
    const auto dist=length(frame.eye.xyz-i.p);

    constexpr sampler alongRoad(coord::normalized,address::repeat,filter::linear,
                                mip_filter::linear,max_anisotropy(4));
    const auto grit=mineral.sample(alongRoad,p.xz*1.921);
    const auto gravel=mineral.sample(alongRoad,p.xz*.408);
    const auto dust=mineral.sample(alongRoad,p.xz*.0896);
    const auto rock=fibers.sample(repeatLinear,p.xz*.916).b;
    const auto cone=mojaveMaterial==-2.;
    const auto dunes=mojaveMaterial==-3.;
    const auto uv=(p.xz-s.center.xy)/512.+.50048828125;
    const auto relative=abs(i.p.xz-frame.eye.xz);
    const auto here=1.-smoothstep(144.,202.,max(relative.x,relative.y));
    const auto roadMap=fieldWay.sample(clampLinear,uv,level(0.))*255.;
    const auto point=round(255.*fieldWay.read(uint2(clamp(int2(uv*1024.),int2(0),int2(1023)))).rgb);
    const auto kind=float(uint(point.g)&7u);
    const auto raw=(32.*(roadMap.r-128.)+(roadMap.g-kind)*.125)/384.;
    const auto closest=(32.*(point.r-128.)+(point.g-kind)*.125)/384.;
    const auto lateral=(abs(raw-closest)>.46 ? closest : raw);
    const auto halfWidth=(kind>5.5 ? 3.64 : (kind>4.5 ? 2.85 : 2.35))+point.b/24.;
    const auto walk=cone&&kind==2.;
    const auto width=(walk ? .74 : halfWidth);
    const auto gap=abs(lateral);
    const auto chips=grit.r-.47+.73*(gravel.r-.468);
    const auto pebble=(rock-.42)*.596+.148*(dust.r-.46)+.19*chips;
    const auto pixel=clamp(.642*(abs(dfdx(gap))+abs(dfdy(gap))),.001,.737);
    const auto stamp=(deck ? float3(0.) : courtPaint(paving,paintData,p.xz))*(1.-smoothstep(163.,248.,dist));
    const auto hard=saturate(stamp.r*1.005);
    const auto junction=dunes&&p.x>6347.&&p.x<6442.&&abs(p.z-1091.)<32.;
    const auto axis=(p.x-6425.16)*.99849+(p.z-1091.)*.0548;
    const auto paved=(dunes&&(kind<5.||(junction&&axis< -3.421)) ? 0. : max(step(4.5,kind),hard));
    const auto verge=(junction&&kind==6. ? 3.42-abs(axis) : width-gap)+pebble*mix(.54,.093,paved);
    const auto traffic=here*step(1.5,kind)*smoothstep(-.16+.088*paved-pixel,.19-.153*paved+pixel,verge);
    // Asphalt on the optical deck, exposed alluvium beneath the girders.
    const auto bed=cone&&!deck&&((abs(p.x-1656.45)<8.5&&abs(p.z+1896.745)<6.6&&p.y<.958)||
                (abs(p.x-1037.49)<19.6&&abs(p.z+2087.93)<10.7&&p.y<5.929-(p.x-1037.49)*.01));
    const auto road=(bed ? 0. : max(traffic,hard))*(1.+min(0.,stamp.r)*(frame.race.z<=0. ? 1. : .14));
    // Fully opaque road pixels do not use the geology below. Keep
    // derivative groups intact at paint, wash and bridge transitions.
    const auto covered=road==1. && (!cone || walk || (paved==1. && (verge>.212 || hard==1.)));
    auto ink=float3(.463,0.,0.);
    if(!deck && (cone || dunes || simd_any(!covered || dist>56.))) ink=desertSurvey(badge,p.xz);
    const auto hotSand=dunes && ink.g+.223*(dust.b-.48)+.054*smoothstep(.018,.119,1.-face.y)>.168;
    MojaveSkin skin={float3(.46),face,1.,0.};
    if(simd_any(!covered || hotSand)){
        if(cone){skin=amboyStone(mineral,fibers,slopeMap,p,face,dist,ink,dust,gravel,grit);}
        else if(dunes){skin=eolian(mineral,fibers,slopeMap,p,face,dist,ink,dust,gravel,grit);}
        else{skin=badlands(mineral,fibers,slopeMap,p,face,dist,ink,dust,gravel,grit);}
    }
    // The two walking traces follow washes. Lose the tread completely
    // over a dryfall. The ground colour should continue across the step.
    const auto tread=(!cone&&!dunes ? .287*smoothstep(.812,.993,face.y) : 1.);
    const auto footwayMark=here*tread*(1.-smoothstep(.451,.981,roadMap.a/8.+pebble*.644));
    const auto apron=1.-smoothstep(.16,.794,verge);
    const auto trackOffset=gap-1.124+.256*(dust.g-.48)+.087*(gravel.r-.47);
    const auto lane=abs(trackOffset);
    const auto rut=1.-smoothstep(.08,.681,lane);
    const auto lip=exp(-mojaveSquare(7.5*(lane-.36)));
    const auto chip=smoothstep(.572,.769,grit.r+.346*(gravel.g-.5));
    const auto blendRock=saturate(apron+.71*(1.-rut));
    const auto gritLight=max(.473,.93+.451*chips+.42*(dust.g-.47)+.471*(grit.g-.497)+blendRock*(chip*.177+pebble*.736));
    const auto fire=1.-smoothstep(245.,457.,length(p.xz+float2(41.,231.)));
    const auto cinders=(cone ? max(.661*fire+.204,smoothstep(.34,.76,ink.g)*.914) : 0.);
    const auto trackSoil=mix(float3(.421,.301,.196),float3(.154,.084,.057)+.41*skin.albedo,cinders);
    const auto dirt=(dunes ? float3(.625,.469,.305) : trackSoil);
    const auto twist=.814+(.251*rut+.064*lip-.12*apron+.37*cinders*pebble)*(1.-hard);
    const auto sand=skin.sand;
    // A tail of overlaid narrow tyre traces breaks the wind comb on the
    // slalom. Keep the slip faces uninterrupted when visiting in Explore.
    const auto grainLine=gap+.128*(dust.g-.475)+.031*(gravel.g-.442);
    const auto twins=abs(abs(grainLine-1.52)-.633);
    const auto print=1.-smoothstep(.065-pixel,.163+pixel,twins);
    const auto bead=exp(-mojaveSquare(9.8*(twins-.238)));
    const auto sweep=smoothstep(-.73,.62,width-.246-grainLine+.76*pebble);
    const auto packedSand=skin.albedo*(.953+.063*rut+sweep*(-.129-.127*print+.080*bead-.04*rut+.118*pebble));
    const auto sandLane=(dunes&&frame.race.z>0.&&kind==4. ? packedSand : skin.albedo*(.947+.079*rut));
    const auto woven=mix(dirt*twist*gritLight,sandLane,sand*.917);
    const auto yellow=float3(.839,.504,.049);
    const auto chalk=float3(.883,.827,.69);
    const auto centerStripe=thinLine(gap-.129,.063,pixel);
    const auto curb=thinLine(gap-max(1.04,width-.312),.069,pixel);
    auto paint=(yellow*centerStripe+chalk*curb)*step(5.5,kind);
    if(dunes&&kind==6.){
        // XK01 in the 2024 study. The broken axis is registered to a dash
        // just south of the gravel entrance, then continued along Kelbaker.
        const auto along=dot(p.xz-float2(6424.94,1094.61),float2(-.0548,.998493));
        const auto dash=(1.-smoothstep(1.02-pixel,1.28+pixel,abs(fract(along/7.242+.5)-.5)*7.242));
        paint=chalk*thinLine(gap-3.07,.061,pixel)+yellow*thinLine(gap,.072,pixel)*dash;
    }
    if(kind==5.&&mojaveMaterial==-4.){
        // The spur and its irregular parking bulb have no edge stripe.
        const auto spur=p.x>1402.&&p.x<1725.&&p.z> -358.&&p.z< -221.;
        const auto delta=p.xz-float2(1425.03,-327.77);
        const auto side=dot(delta,float2(.8119,-.5838));
        const auto station=dot(delta,float2(.5838,.8119));
        if(!spur||side< -7.||((station>86.||station< -18.)&&abs(side)<7.3)){
            paint+=(lateral>0. ? yellow : chalk)*curb;
        }else if(side<6.25){
            // Solve against the through line. The nearest axis switches to
            // the return lane inside the fork and would stripe the spur twice.
            const auto bw=(frame.race.z<=0. ? 2.538 : 4.138);
            const auto stripe=thinLine(side+bw,.069,pixel);
            const auto open=smoothstep(-12.,-8.,station)*(1.-smoothstep(20.,24.,station));
            paint+=stripe*yellow+(1.-open)*chalk*thinLine(side-bw,.069,pixel);
        }
    }
    // Keep the painted edges worn but legible at speed. Feather gravel
    // toward the shoulder of the tarmac. Trail markings respond to wind.
    const auto paintPatch=cone&&(distance(p.xz,float2(1410.,-1973.))<15.||distance(p.xz,float2(3530.,-1521.))<18.);
    const auto oldMarks=paint*(1.-max(float(paintPatch)*hard,1.-traffic));
    // A stamp contains full stripes. Do not draw a second axis alongside it.
    const auto crossing=cone&&abs(p.x-3530.)<20.&&abs(p.z+1520.)<21.;
    const auto offset=p.xz-float2(3530.78,-1520.51);
    const auto station=dot(offset,float2(.624,-.782));
    const auto join=1.-smoothstep(16.2,19.,abs(station));
    const auto cover=(crossing ? join : 1.);
    paint=mix(paint,oldMarks+chalk*stamp.g+yellow*stamp.b,cover);
    const auto tar=mineral.sample(repeatLinear,p.xz*.1183).rb;
    const auto band=exp(-mojaveSquare((gap-1.93)*2.74))+exp(-mojaveSquare((gap-.64)*2.97));
    const auto drift=smoothstep(.514,.737,dust.g+.211*(tar.g-.492));
    const auto coal=mix(float3(.054,.055,.058),float3(.145,.131,.117),.31*drift+.16*tar.r)
        *(1.-.107*band*(1.-hard));
    const auto shoulder=saturate(1.-verge*4.73)*(1.-hard);
    const auto drive=coal*(.985+.178*chips+.366*(grit.g-.5)+.32*pebble+.35*(dust.b-.468))+
            .737*paint*saturate(.932+chips-.423*chip)+shoulder*.109*dirt;
    auto material=mix(skin.albedo,dirt*(.78+.284*gritLight),footwayMark*.69*(1.-.72*sand));
    const auto sealant=(walk ? float3(.49,.453,.381)*(.939+.153*gritLight) : drive);
    material=mix(material,(walk ? sealant : mix(woven,sealant,paved)),road);
    const auto outer=(p.xz-s.panorama.xy)/(s.panorama.z*2.)+.5;
    const auto align=regionalWay.sample(clampLinear,outer+.5/s.panorama.z,level(0.)).rg;
    const auto roadDelta=abs(i.p.xz-frame.eye.xz);
    const auto reach=(1.-here)*(1.-smoothstep(920.,1210.,max(roadDelta.x,roadDelta.y)));
    const auto distant=max(align.x,align.y)*reach;
    material=mix(material,mix(mix(dirt,.931*skin.albedo,sand),coal*1.44,align.r),distant);
    if(cone&&p.x>4090.&&p.z< -1611.){
        // Broad apron of bleached gravel behind the Route 66 shoulder.
        const auto lotP=p.xz-float2(4268.,-1811.);
        const auto box=abs(float2(lotP.x-.038*lotP.y,lotP.y+.038*lotP.x))-float2(77.,25.3);
        const auto plaza=(1.-smoothstep(-2.8,5.67,max(box.x,box.y)+pebble*4.6))*(1.-road);
        const auto marl=float3(.308,.265,.224)*max(.31,.873+.44*pebble+.34*gritLight+.27*(tar.x-.47));
        material=mix(material,marl,plaza);
    }
    // Numbered pennants never paint lines onto an Explore arrival.
    if(frame.race.z>0.&&!deck){
        for(uint k=0u;k<2u;k++){
            const auto post=paintData[8+k];
            const auto local=p.xz-post.xy;
            if(simd_all(dot(local,local)>36.)) continue;
            const auto across=dot(float2(-post.w,post.z),local);
            const auto along=dot(post.zw,local);
            const auto xy=float2(across,along);
            const auto aa=clamp(fwidth(xy)*.58,float2(.003),float2(1.03));
            const auto strip=(1.-smoothstep(.735-aa.y,.735+aa.y,abs(along)))*
                    (1.-smoothstep(4.512-aa.x,4.512+aa.x,abs(across)))*step(.81,dot(post.zw,post.zw));
            const auto pair=cos(6.981317*along)*sin(6.981317*across);
            const auto line=1.-smoothstep(.612-aa.y,.612+aa.y,abs(along));
            const auto black=mix(float3(.942,.857,.637),float3(.032,.027,.023),smoothstep(-aa.y*3.,aa.y*3.,pair)*line);
            const auto patina=saturate(.924+chips*.37-.519*chip-.096*drift);
            material=mix(material,black*gritLight,strip*patina);
        }
    }
    const auto camUV=(i.p.xz-floor(frame.kart.xz*32.)/32.)/32.+.5;
    const auto printRange=max(abs(camUV.x-.5),abs(camUV.y-.5));
    auto prints=float3(0.);
    if(simd_any(printRange<.495)) prints=wheelPrint.sample(clampLinear,camUV,level(0.)).rgb*(1.-smoothstep(.389,.495,printRange));
    material*=1.-.394*prints.r-.267*prints.b+.18*prints.g;
    const auto stones=slopeMap.sample(alongRoad,p.xz*.408).rg-.501961f;
    const auto flecks=slopeMap.sample(alongRoad,p.xz*1.921).ba-.501961f;
    const auto roadSlope=(1.22-.84*paved)*stones+.46*flecks;
    const auto grade=.016*trackRampSlope(.08,.681,lane)-1.0125*(lane-.36)*lip;
    const auto wheel=rutGradient(fieldWay,uv,road>0. ? .564*(1.-paved)*grade*sign(trackOffset*lateral):0.);
    const auto banked=roadSlope+wheel;
    const auto fine=landIncline(face,float3(banked.x,0.,banked.y));
    const auto trace=landRelief(p,face,.021*prints.g-.032*prints.r,.9);
    const auto n=normalize(mix(skin.normal,fine,road*(1.-.83*sand))+sand*(trace-face));
    const auto shade=footway.sample(clampLinear,uv+float2(.000489),level(0.))*(1.-smoothstep(91.,127.,dist));
    const auto shadow=mesaLight(s,regionalWay,p,i.p.xz-frame.eye.xz);
    const auto eclipse=(1.-shadow.y)*smoothstep(36.,139.,dist);
    const auto lightRamp=smoothstep(56.,660.,dist);
    const auto terrain=1.+(ink.r-.466)*lightRamp*1.27;
    const auto slope=mix(1.,.837+.316*shadow.x,smoothstep(38.,240.,dist))*max(.239,terrain);
    const auto occlusion=(1.-.587*shade.r)*(1.-.46*shade.b)*mix(skin.cavity,1.,road);
    const auto key=mesaSun(i.p,face,frame,farShadow,contact)*(1.-.856*eclipse)*(1.-.57*shade.g*smoothstep(17.,81.,dist));
    const auto wet=frame.weather.x;
    const auto view=normalize(frame.eye.xyz-i.p);
    // Keep ridges above the basin readable through atmospheric haze.
    // Use the same fracture atlas as the close terrain at outcrop scale.
    auto surface=material*mix(float3(1.),float3(.649,.59,.543),wet);
    const auto ridge=smoothstep(347.,1180.,dist)*smoothstep(.007,.087,1.-face.y);
    const auto plain=(dunes ? smoothstep(517.,2431.,dist) : 0.);
    if(simd_any(ridge>0. || plain>0.)){
        const auto outcrop=mojaveTri(fibers,p*.0027+.008*dust.rbg,landAxes(face));
        const auto veins=(outcrop.g-.454)*.56+(outcrop.r-.478)*.78;
        const auto drainage=fibers.sample(alongRoad,p.xz*.00087+.009*outcrop.rg);
        const auto dry=(drainage.r-.479)*.98+(drainage.g-.474)*.615-(drainage.b-.48)*.35;
        surface*=clamp(1.+ridge*veins+plain*dry,.46,1.53);
    }
    const auto cloud=mineral.sample(repeatLinear,p.xz*.000331).gr;
    const auto veil=1.-.217*smoothstep(.527,.602,cloud.x+.335*(cloud.y-.502))*(.33+.67*lightRamp);
    auto light=redIrradiance(frame,n,face,surface,occlusion,key)*slope*(1.-.46*shade.r)*veil;
    if(!cone&&!dunes){
        // Return warm diffuse light from the facing wall where the floor
        // cannot see the sun. Preserve contact in the shadow of a ledge.
        light+=narrows(p.xz)*float3(.171,.121,.093)*surface*(1.-key)*occlusion*mix(.501,1.,slope);
    }
    const auto glints=smoothstep(.684,.756,grit.b+.382*(gravel.g-.538));
    light+=(.045+.192*sand)*glints*key*(1.-smoothstep(4.,42.,dist))*(1.-paved*road);
    if(wet>0.){
        light+=wet*kartSpec(n,view,frame.sun.xyz,.287,float3(.034))*key*.49;
        light+=wet*pow(1.-saturate(dot(view,n)),3.)*float3(.124,.279,.41)*(.31+.617*road);
    }
    if(frame.race.z>0. && dist<48.) light*=raceContact(i.p*frame.race.y,contacts);
    else if(frame.race.z==0. && frame.kart.w>0.) light*=landContact(i.p,frame);
    return float4(mesaAir(frame,i.p,exposureSurface(light,i.p,n,view,frame,mineral,road)),1.);
}

// The surveyed ground is opaque. A separate entry point keeps the
// foliage coverage tests and per-instance discard out of the terrain
// pipeline so Metal can reject occluded terrain before shading it.
fragment float4 mojaveGround(Out i [[stage_in]],constant Frame& frame [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
        constant float4* paintData [[buffer(9)]],depth2d<float> farShadow [[texture(0)]],depth2d<float> contact [[texture(1)]],
        texture2d<float> mineral [[texture(2)]],texture2d<float> slopeMap [[texture(9)]],texture2d<float> wheelPrint [[texture(10)]],texture2d<float> fieldWay [[texture(15)]],
        texture2d<float> regionalWay [[texture(17)]],texture2d<float> footway [[texture(18)]],texture2d<float> badge [[texture(19)]],
        texture2d<float> fibers [[texture(20)]],texture2d<float> paving [[texture(21)]],
        constant float4* contacts [[buffer(7)]]) {
    return mojaveSurface(i,false,frame,s,paintData,farShadow,contact,mineral,slopeMap,regionalWay,fibers,wheelPrint,
                         fieldWay,footway,badge,paving,contacts);
}

fragment float4 mojaveFragment(Out i [[stage_in]],constant Frame& frame [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
        constant float4* paintData [[buffer(9)]],depth2d<float> farShadow [[texture(0)]],depth2d<float> contact [[texture(1)]],
        texture2d<float> mineral [[texture(2)]],texture2d<float> needles [[texture(4)]],texture2d<float> signs [[texture(5)]],
        texture2d<float> clouds [[texture(8)]],texture2d<float> slopeMap [[texture(9)]],texture2d<float> wheelPrint [[texture(10)]],texture2d<float> fieldWay [[texture(15)]],
        texture2d<float> regionalWay [[texture(17)]],texture2d<float> footway [[texture(18)]],texture2d<float> badge [[texture(19)]],
        texture2d<float> fibers [[texture(20)]],texture2d<float> paving [[texture(21)]],
        constant float4* contacts [[buffer(7)]]) {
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
    if(i.kind==59.f && i.road>.757 && i.road<.778 && normal.y>.8) {
        return fadeStand(mojaveSurface(i,true,frame,s,paintData,farShadow,contact,mineral,slopeMap,regionalWay,fibers,wheelPrint,
                             fieldWay,footway,badge,paving,contacts),opacity);
    }
    if(i.kind!=59.f && i.kind!=58.f) {
        return fadeStand(desertPlant(i,frame,mineral,needles,p,normal,near,visibility,m,faded),opacity);
    }
    const auto look=normalize(frame.eye.xyz-i.p);
    const float night = frame.clock.y==2. ? 1.:0.;
    if(i.kind==59u){
        const auto label=signs.sample(clampLinear,i.uv,bias(-.327)).rgb;
        const auto grain=mineral.sample(repeatLinear,float2(i.uv.x*6.77,i.uv.y*.493)).b;
        const auto a=i.road;

        const auto ink=a>.784&&a<.871;
        const auto neon=a>.898&&a<.95;
        const auto wood=a<.23;
        const auto hardware=a>.25&&a<.465;
        const auto glass=a>.543&&a<.626;
        const auto gnarl=.717+.443*grain+.15*m.r;
        const auto rust=.823+.217*m.b+.12*m.r;
        const auto dust=.946+.084*m.g-.082*smoothstep(.621,.71,m.r);
        // desert_race.py prints the wordmark in a shared sheet. Match the
        // arched fascia in local space, independent of its district's UVs.
        float3 printInk=label;
        if (ink && abs(i.local.z-.619f)<.002f && i.local.y>5.4f && i.local.y<6.85f && abs(i.local.x)<3.15f) {
            float field=smoothstep(.018f,.095f,label.g-max(label.r,label.b));
            printInk=mix(label,float3(.225,.107,.165)*(.73f+label.g),field);
        }
        const auto coating=(ink ? printInk*dust : i.tint*(wood ? gnarl : rust));
        const auto aggregateRock=a>.708&&a<.756;
        const auto clast=mojaveTri(fibers,p*1.821,landAxes(normal));
        const auto sawdust=mineral.sample(repeatLinear,i.uv*float2(12.13,.682)).r;
        const auto height=(aggregateRock ? .045*clast.r+.033*clast.b : (wood ? .011*grain+.0032*sawdust : .0017*m.r));
        const auto n=landRelief(p,normal,height,(aggregateRock ? .817 : .335)*near);
        const auto felt=a>.635&&a<.659;
        const auto fiber=mineral.sample(repeatLinear,i.uv*float2(1.87,2.7)).g;
        const auto lint=.908+.243*fiber+.111*(grain-.52);
        const auto flat=mesaPigment(coating)*(felt ? lint : 1.);
        const auto rough=mix(float3(.046,.038,.032),flat,.57)*(.391+.869*clast.g+.87*clast.r+.461*(m.b-.466));
        const auto base=(aggregateRock ? rough : flat);
        const auto lit=redIrradiance(frame,n,normal,base,.96,visibility);
        const auto shine=pow(saturate(dot(n,normalize(look+frame.sun.xyz))),57.)*visibility*(hardware ? .215 : .039);
        const auto fill=base*(felt ? .336+.29*abs(dot(n,look)) : (ink ? .237 : .023))+float3(shine);
        auto result=mesaAir(frame,i.p,lit+fill);
        if(glass){
            const auto v=reflect(-look,n);
            const auto gold=float3(.35,.173,.058);
            const auto tint=mix(mesaSky(float3(v.x,max(.0,v.y),v.z),frame,clouds,mineral)*.438,gold,1.-smoothstep(-.077,.074,v.y));
            const auto fres=pow(1.-saturate(dot(n,look)),3.1);
            result+=tint*(.26+.57*fres)*(1.-.82*night)+gold*.64*night;
            if(a>.609){
                // Recess behind the glazed prow. Track the back wall and the
                // horizontal shelf as the driver passes the separate window bays.
                const auto d=look/max(.157,dot(look,normal));
                const auto inside=i.local-1.96*d;
                const auto run=inside.x-.72*inside.z;
                const auto y=inside.y;
                const auto mullion=step(abs(fract(run*.477)-.5),.023);
                const auto shells=smoothstep(.41,.51,y)*(1.-smoothstep(1.76,1.85,y))*step(.77,fract(run*.395));
                const auto timber=float3(.174,.052,.026);
                const auto jamb=float3(.037,.031,.038);
                const auto counter=(run>-.63 ? float3(.36,.16,.055) : timber);
                const auto wall=mix(float3(.248,.192,.113),jamb,.64*step(.498,fract(run*.146)));
                const auto piece=mix(mix(wall,counter,1.-smoothstep(.97,1.029,y)),jamb,max(shells,mullion));
                const auto spill=.4+.6*saturate(cos(1.59*run));
                const auto patio=tint*(.14+.655*fres);
                result=mix(result,mesaAir(frame,i.p,piece*(.446+.37*spill))+patio,.744);
                result+=piece*spill*float3(1.84,1.29,.964)*night;
            }
        }
        if(neon){
            const auto tube=(a>.941 ? float3(2.114,1.891,1.276) : (a>.925 ? float3(2.59,1.433,.347) : (a>.9078 ? float3(.202,2.16,.339) : float3(2.37,.061,.017))));
            result+=mix(base*.177,tube,night)*(1.-smoothstep(453.,1693.,depth));
        }
        return fadeStand(float4(result,1.),opacity);
    }
    const auto scoria=mojaveTri(fibers,p*.773,landAxes(normal));
    const auto pebbles=mojaveTri(fibers,p*2.14,landAxes(normal));
    const auto source=mesaPigment(i.tint);
    const auto body=(mojaveMaterial==-2. ? mix(source,float3(.063,.058,.045),.372) : source);
    const auto holes=smoothstep(.547,.758,1.-pebbles.g+.31*(m.r-.51));
    const auto cavity=saturate(.783+.173*i.local.y-.269*holes+.258*(scoria.g-.42));
    const auto height=.117*scoria.r+.039*pebbles.r+.019*pebbles.b-.014*holes;
    const auto n=landRelief(p,normal,height,.886);
    const auto old=body*max(.433,.392+.995*scoria.g+.64*(pebbles.g-.437)+.177*m.b-.366*frame.weather.x);
    const auto lit=redIrradiance(frame,n,normal,old,cavity,visibility);
    return fadeStand(float4(mesaAir(frame,i.p,lit*cavity),1.),opacity);
}
