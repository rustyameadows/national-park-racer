#pragma once

// At Slickrock camp the Sun rises in the notch over the Henry Mountains.
// Sky and air use the same solar elevation, including on a restored vista.
static inline float earlyMorning(constant Frame& f) {
    return (f.race.x==-22.f || f.race.x==-23.f) && f.clock.y==1.f ? 1.f-smoothstep(.013f,.133f,f.sun.y):0.f;
}
static inline float3 campSky(float3 c,float3 ray,constant Frame& f) {
    float early=earlyMorning(f);
    if (early<=0.f) return c;
    float h=max(0.f,ray.y),hot=saturate(dot(ray,f.sun.xyz));
    float dawn=smoothstep(.009f,.103f,f.sun.y);
    float3 ice=mix(float3(.018,.036,.103),float3(.114,.182,.391),dawn);
    float3 rose=mix(float3(.412,.111,.065),float3(1.473,.511,.161),dawn);
    float3 base=mix(ice,rose,pow(hot,3.f)*.93f);
    base=mix(base,float3(.0021,.0062,.0341),smoothstep(.018f,.357f,h));
    float after=smoothstep(.013f,.077f,f.sun.y)*pow(hot,174.f);
    float3 edge=float3(1.147,.277,.066)*(after+.031f*pow(hot,6.f));
    float2 star=ray.xz/(1.f+h)*176.f;
    float grain=airHash(floor(star));
    float2 delta=fract(star)-float2(.23+.55*fract(grain*354.f),.21+.57*fract(grain*46.f));
    float points=smoothstep(.951f,.997f,grain)*exp2(-dot(delta,delta)*120.f);
    edge+=float3(.64,.799,1.06)*points*smoothstep(.084f,.249f,h)*pow(1.f-dawn,3.f);
    edge+=float3(12.,6.3,1.71)*smoothstep(.99994f,.999959f,hot)*smoothstep(.014f,.031f,h);
    float haze=exp2(-h*13.f);
    base+=haze*float3(.169,.071,.033)*dawn;
    return mix(c,base+edge+.097f*dawn*c,early);
}

// High desert air. The stretching wisps and sunlit heaps move together
// while the change in altitude makes separate cloud decks visible.
static inline float3 staircaseSky(float3 ray,constant Frame& f) {
    float h=saturate(ray.y), lit=saturate(dot(ray,f.sun.xyz));
    float halo=pow(lit,6.f);
    float3 horizon=mix(float3(.55,.713,.893),float3(1.71,1.253,.826),halo);
    float3 zenith=mix(float3(.046,.293,.677),float3(.009,.069,.219),smoothstep(.132f,.94f,h));
    float3 blue=mix(horizon,zenith,smoothstep(-.086f,.37f,h));
    float2 drift=float2(.0015,-.0007)*f.clock.x;
    float2 sheet=ray.xz/(.367f+.816f*h)+drift;
    float stream=airNoise(sheet*float2(1.94,6.73)+2.81f);
    float wisp=airNoise(sheet*float2(4.68,17.14)+stream*1.84f);
    float veil=smoothstep(.607f,.833f,stream*.37f+wisp*.63f)*smoothstep(.014f,.31f,h);
    blue=mix(blue,float3(.881,.938,1.07),veil*.19f);
    float2 q=ray.xz/(.149f+h)*float2(2.01,2.41)+drift*1.8f;
    float broad=airNoise(q);
    float2 knot=2.17f*q+float2(.44f,.17f)*broad;
    float mid=airNoise(knot);
    float pile=.463f*broad+.25f*mid+.157f*airNoise(q*4.39f)
              +.089f*airNoise(knot*4.48f)+.041f*airNoise(q*21.9f);
    float cotton=smoothstep(.561f,.655f,pile)*smoothstep(.001f,.118f,h);
    // One displaced sample toward the light separates the shaded centre
    // of each cumulus stack from its fine, warm edge.
    float sunward=airNoise(q+f.sun.xz*.276f);
    float depth=smoothstep(.523f,.776f,pile+.14f*(mid-.55f)+.32f*(broad-sunward));
    float silver=pow(halo,1.85f)*(1.f-smoothstep(.559f,.704f,pile));
    float3 cloud=mix(float3(.376,.504,.742),float3(1.451,1.394,1.345),depth);
    cloud+=float3(1.221,.951,.711)*(.223f*halo+.871f*silver);
    float3 sky=mix(blue,cloud,.962f*cotton);
    float disc=smoothstep(.999874f,.99993f,lit);
    sky+=float3(1.06,.714,.382)*(.376f*halo+1.43f*pow(lit,79.f)+14.f*disc);
    return sky;
}

static inline float3 staircaseAir(float3 c,float d,float3 ray,constant Frame& f) {
    bool rim=f.race.x==-21.f;
    float3 p=f.eye.xyz+ray*d;
    float facing=saturate(dot(ray,f.sun.xyz));
    float bloom=pow(facing,5.f);
    float basin=1.f-smoothstep(-286.f,217.f,p.y);
    float valley=1.f-exp2(-.000156f*d);
    float3 blue=mix(float3(.134,.134,.294),float3(.291,.461,.794),valley);
    float3 veil=mix(blue,float3(.912,.608,.473),.556f*bloom);
    float haze=1.f-exp2(-d*((rim ? .000054f:.000032f)+.000024f*bloom+.000027f*basin));
    float early=earlyMorning(f);
    float light=smoothstep(.017f,.118f,f.sun.y);
    float3 slate=mix(float3(.031,.033,.091),float3(.246,.119,.171),light);
    veil=mix(veil,slate*(.664f+.53f*valley),early);
    // The first light catches suspended dust in the layered valleys.
    // At Pennell this keeps the outline against the emerging disk.
    float orange=early*light*bloom*smoothstep(90.f,17800.f,d);
    c+=float3(.226,.059,.023)*orange;
    c=mix(c,veil,haze);
    if (!rim && f.eye.x < -16550.f && f.eye.z>1630.f && f.eye.z<5540.f) {
        // Integrate a small cloud of suspended spray only along the
        // visible portion of the eye ray. Foreground boulders occlude it.
        bool upper=f.eye.x<-18000.f;
        float3 pool=upper ? float3(-19756,-62.2,2178):float3(-16977,-176.6,5054);
        float3 eye=f.eye.xyz-pool;
        if (dot(eye,eye)<118336.f) {
            float time=f.clock.x;
            float3 centre=float3(.684f*sin(time*1.73f),1.27f,.539f*cos(time*2.48f));
            float3 pos=(eye-centre)*float3(.169,.217,.168);
            float3 slope=ray*float3(.169,.217,.168);
            float t=-dot(pos,slope)/dot(slope,slope);
            float3 q=pos+t*slope;
            float skin=dot(q,q);
            if (skin<2.6f && t>-11.f && t<d+11.f) {
                float front=max(0.f,t-6.f), back=min(d,t+6.f);
                float3 ripple=sin(float3(4.3,3.2,5.67)*q.yzx
                               +time*float3(-2.31,-1.753,.936)+1.311f*sin(q.zxy*3.1f));
                float volume=exp2(-2.83f*skin)*saturate((back-front)/12.f);
                float spray=volume*(.581f+.112f*dot(ripple,float3(.87,.69,.62)));
                float3 fog=float3(.432,.617,.72)+.21f*light+.34f*facing;
                c=mix(c,fog,.79f*spray);
            }
        }
    }
    if (d>9500.f) {
        float2 apron=(rim ? float2(32768):float2(65536,49152))-abs(p.xz);
        float outer=1.f-smoothstep(128.f,7210.f,min(apron.x,apron.y));
        outer=max(outer,smoothstep(rim ? 26100.f:43900.f,rim ? 37800.f:64800.f,d));
        if (outer>0.f) c=mix(c,campSky(staircaseSky(ray,f),ray,f),outer);
    }
    return c;
}

// Join the carved forms to the survey on the same bedding planes.
// Colour, joints and contacts are interpretations of the exposed stone.
// Calf Creek cuts through pale domes. Further east the red wall runs
// up to a buff cap. South of Strike Valley the beds tip into the Fold.
static inline float3 staircaseStone(float3 p,thread float3& n,float d,bool rim,float3 grain,
                                   float3 cloud,float stain,texture2d<float> stone) {
    float wingate=rim ? 0.f:smoothstep(-10030.f,-7430.f,p.x)*(1.f-smoothstep(-2350.f,2100.f,p.x));
    float fold=rim ? 0.f:smoothstep(13200.f,17700.f,p.x);
    float front=(1.f-smoothstep(.12f,.84f,n.y));
    float2 east=float2(.864,-.503);
    float dip=dot(p.xz-float2(17765,3140),east);
    // The eastern valley is alluvium. Let the formation soften once
    // it clears the scarp. The road and flats do not carry cliff bands.
    float scarp=fold*(1.f-smoothstep(630.f,1460.f,dip));
    float3 slow=sin(p.xyz*float3(.0121,.00732,.0196)+p.yzx*float3(.0051,.0139,.0017));
    float bed=p.y+(rim?.012f:.017f)*p.x+.019f*p.z+fold*(.44f*dip+.173f*min(870.f,dip));
    bed+=1.69f*slow.x+3.28f*slow.z+.57f*slow.y;
    float3 s=p+float3(1.4,0,1.9)*slow;
    float3 weights=n*n;
    weights*=weights;
    weights/=max(.01f,weights.x+weights.y+weights.z);
    float3 broad=stone.sample(repeatLinear,float2(s.z,bed)*float2(.0081,.0347)).rgb*weights.x
                +stone.sample(repeatLinear,s.xz*float2(.0167,.0124)).rgb*weights.y
                +stone.sample(repeatLinear,float2(s.x,bed)*float2(.0093,.0347)).rgb*weights.z;
    float2 steep=float2(s.x+.569f*s.z,p.y)+float2(2.37,.63)*(broad.rg-.49f);
    float3 streak=stone.sample(repeatLinear,steep*float2(.0476,.0047)).rgb;
    float run=smoothstep(.531f,.723f,streak.b+.387f*(broad.r-.5f));
    float interval=bed+2.42f*(broad.g-.482f)+.79f*(streak.g-.5f)+.217f*(cloud.r-.49f);
    // Split ribs bend back into the bed. Non-uniform spacing and a
    // separate sand cover keep distant strike valleys legible.
    float swell=sin(interval*.037f+slow.x*1.097f);
    float dune=cos(interval*(rim ? .143f:.0913f)+.791f*slow.z+.716f*swell);
    float seam=sin(interval*.623f+1.18f*dune)*(1.f-smoothstep(.78f,2.93f,abs(fwidth(interval))*.623f));
    float thins=sin(interval*2.164f+2.84f*broad.g)*(1.f-smoothstep(.69f,2.57f,abs(fwidth(interval))*2.164f));
    float bright=smoothstep(.62f,.95f,seam+.241f*thins+.22f*dune);
    float line=smoothstep(.37f,.958f,-thins+.376f*seam);
    float3 light=float3(.748,.466,.259);
    float3 oxide=float3(.53,.159,.055);
    float3 red=float3(.487,.102,.047);
    float3 alabaster=float3(.934,.752,.505);
    float3 color;
    if (rim) {
        float salmon=smoothstep(-.763f,.83f,cos(interval*.181f+.12f*seam));
        float cap=smoothstep(101.f,141.f,p.y+11.f*dune+6.f*seam-.013f*p.z);
        color=mix(float3(.663,.193,.066),float3(.896,.409,.161),salmon);
        color=mix(color,alabaster,saturate(.21f*bright+.62f*cap+.147f*seam));
        color=mix(color,float3(.567,.142,.066),.32f*line*front);
    } else {
        float cap=smoothstep(-47.f,8.f,p.y+7.f*dune+(-p.x-7030.f)*.037f+.009f*p.z);
        float pale=1.f-smoothstep(-12080.f,-7780.f,p.x);
        float bands=smoothstep(-.477f,.927f,dune*.863f+seam*.238f+.67f*(stain-.52f));
        color=mix(light,oxide,.292f+.671f*stain);
        float3 clay=mix(red,float3(.741,.238,.083),.18f+.68f*bands);
        color=mix(color,mix(clay,light,cap*.83f),wingate);
        float3 ivory=mix(float3(.663,.414,.254),float3(.895,.735,.539),bands);
        color=mix(color,mix(ivory,oxide,.21f*stain),pale);
        float white=smoothstep(-.249f,.702f,cos(interval*.063f)+dune*.336f+.38f*(broad.r-.5f));
        float3 flint=mix(float3(.492,.236,.134),float3(.746,.511,.34),bands);
        float3 wrinkles=mix(flint,ivory,white*(.439f+.382f*front));
        color=mix(color,wrinkles,fold*.891f);
        color=mix(color,alabaster,bright*(.133f+.17f*pale));
        float3 streaks=stone.sample(repeatLinear,steep*float2(.0191,.0026)).rgb;
        float varnish=smoothstep(.465f,.676f,.73f*streaks.g+.411f*streak.r+.16f*run);
        color=mix(color,float3(.074,.027,.025),run*front*(.293f+.114f*wingate));
        color=mix(color,float3(.123,.053,.052),varnish*front*(.16f+.526f*wingate));
    }
    float flake=cloud.b-.482f, chips=grain.g-.485f;
    float layering=mix(rim?.421f:.237f,1.f,front);
    layering*=1.f-.49f*(fold-scarp);
    float layer=1.f+layering*(.083f*seam+.103f*dune-.174f*line)+.692f*(broad.b-.51f);
    float3 fractured=stone.sample(repeatLinear,float2(s.z+.257f*s.x,interval)*float2(.227,.716)).rgb;
    float chisel=fractured.g-.497f;
    float close=1.f-smoothstep(184.f,508.f,d);
    float strata=sin(10.53f*interval+1.61f*streak.g+2.36f*seam+.192f*s.x);
    float fine=1.f-smoothstep(.89f,3.06f,abs(fwidth(interval))*10.53f);
    float scratch=chisel*.49f+.61f*chips+.37f*flake+.053f*strata*fine;
    n=normalize(n+(broad.gbr-.5f)*.159f+(fractured.rbg-.516f)*.201f*close
                +float3(.065f*chips,(.116f*thins+.078f*strata*fine)*front,.19f*flake)*close);
    return color*clamp(layer+scratch*close,.39f,1.46f);
}

static inline float3 staircaseGround(float3 p,thread float3& n,float d,float3 tint,float3 grain,
                                     float3 cloud,bool rim,texture2d<float> stone,texture2d<float> habitat,
                                     texture2d<float> canopy,texture2d<float> flanks,float3 sun,thread float& light,
                                     bool column,float joint) {
    float2 st=.5f+p.xz/(rim ? float2(16384.f):float2(57344.f,32768.f));
    float valid=1.f-smoothstep(.472f,.499f,max(abs(st.x-.5f),abs(st.y-.5f)));
    float4 field=habitat.sample(clampLinear,st);
    float4 cut=flanks.sample(clampLinear,st);
    float2 slope=cut.rg*2.f-1.f;
    float3 hill=float3(slope.x,sqrt(max(.02f,1.f-dot(slope,slope))),slope.y);
    float weight=column ? .94f*joint:.872f*smoothstep(146.f,538.f,d);
    n=normalize(mix(n,hill,weight*valid));
    light=mix(1.f,mix(.052f,1.f,mix(cut.a,cut.b,smoothstep(.22f,.418f,sun.y))),
              valid*smoothstep(21.f,93.f,d));
    float2 q=p.xz+p.y*float2(-.274,.246);
    float4 scrub=canopy.sample(repeatLinear,q*.0117f);
    float4 tufts=canopy.sample(repeatLinear,q*.119f+.026f*scrub.rg);
    float3 wash=stone.sample(repeatLinear,q*.00216f).rgb;
    float patch=(scrub.r-.16f)*.489f+(tufts.b-.37f)*.31f+(wash.g-.5f)*.78f;
    float high=smoothstep(.122f,.512f,field.a+.294f*patch);
    float life=mix(.22f,field.r,valid);
    float bright=mix(.437f,field.g,valid);
    float rust=saturate(mix(.417f,field.b,valid)+.33f*patch);
    float3 rock=staircaseStone(p,n,d,rim,grain,cloud,rust,stone);
    float up=smoothstep(.536f,.898f,n.y+.143f*patch);
    float cover=smoothstep(.055f,.493f,life*.962f+.369f*(column ? life:tint.x)+.567f*patch)*up;
    float needle=smoothstep(.394f,.747f,scrub.g+.56f*patch+.123f*cloud.b);
    float3 forest=mix(float3(.036,.061,.043),float3(.148,.161,.064),needle);
    float3 clump=mix(float3(.209,.211,.091),forest,high);
    float3 loam=mix(float3(.491,.288,.143),float3(.273,.129,.048),rust);
    float3 dirt=rim ? float3(.304,.144,.047):loam;
    float3 shrub=mix(dirt,clump,.36f+.64f*needle);
    float fold=rim?0.f:smoothstep(13200.f,18100.f,p.x);
    float valley=fold*smoothstep(17780.f,19730.f,p.x);
    float mantle=up*saturate(.698f-.493f*bright+.41f*patch+.285f*fold+.394f*valley);
    float3 sand=mix(float3(.472,.243,.123),float3(.65,.468,.312),saturate(bright+.28f*patch-.44f*rust));
    dirt=mix(dirt,sand,fold);
    float3 soil=mix(rock,dirt,mantle);
    // Resolve dark pinyon crowns from a distance as the last mesh
    // gives way to the near-infrared survey. All frequencies are in
    // ground metres and sampled through the same mip chain.
    float range=smoothstep(59.f,236.f,d);
    float4 colony=canopy.sample(repeatLinear,q*.0169f+.022f*wash.rb);
    float arid=rim ? .09f:.524f*(1.f-.51f*valley);
    float moss=saturate(.143f+1.17f*sqrt(life)+.396f*field.a+arid*(.934f-bright));
    float stand=smoothstep(.257f,.683f,colony.r+.53f*colony.a+.295f*(patch+.47f*wash.b-.235f));
    float speckle=smoothstep(.157f,.789f,scrub.r+.48f*scrub.a+.15f*colony.b);
    float islands=saturate(.829f*stand+.82f*speckle);
    float shadow=range*up*saturate(moss*1.53f)*islands;
    float3 juniper=mix(float3(.047,.048,.024),float3(.141,.138,.054),stand);
    soil=mix(soil,juniper,shadow);
    shrub=mix(shrub,juniper,shadow);
    float value=clamp(.706f+.573f*bright+.25f*patch+.235f*(cloud.b-.5f),.579f,1.273f);
    float3 terrain=mix(soil,shrub,saturate(cover+.487f*high*up))*value;
    if (!rim && !column) {
        // Pasture on the irrigated flats in Boulder. The infrared
        // channel carries the actual breaks at the edge of the fields.
        float2 offset=(p.xz-float2(-17401,-2863))/float2(1721,1187);
        float farm=up*(1.f-smoothstep(.66f,1.16f,dot(offset,offset)));
        float orchard=smoothstep(.099f,.56f,life+.152f*patch);
        float3 straw=mix(float3(.318,.214,.062),float3(.461,.396,.15),wash.r);
        float3 hay=mix(straw,float3(.066,.151,.026),orchard);
        float3 fieldColor=mix(hay,forest,high*.75f);
        terrain=mix(terrain,fieldColor*value*(.78f+.55f*tufts.g),.85f*farm);
    }
    if (column) {
        // Match the bed at the joint and keep etched bands across it.
        // A free-standing cap still has distinct convex relief.
        float3 exposed=rock*(.829f+.271f*tint)*value;
        terrain=mix(exposed,terrain,joint);
    }
    // Screen-wide colour shifts follow the cloud layer without
    // re-randomising at every LOD or every frame.
    float3 bank=stone.sample(repeatLinear,p.xz*float2(.000285,.00040)+.035f*wash.rg).rgb;
    float shade=smoothstep(.476f,.646f,bank.r+.42f*(bank.g-.5f)+.47f*(wash.b-.5f));
    terrain*=mix(float3(1.),float3(.663,.713,.815),shade*smoothstep(265.f,1100.f,d));
    return terrain;
}

static inline float3 pasturePond(float3 p,float3 v,float clock,float shelf,texture2d<float> stone) {
    float2 wind=clock*float2(.063,.012);
    float2 a=stone.sample(repeatLinear,p.xz*float2(.077,.041)+wind).gb;
    float2 b=stone.sample(repeatLinear,p.xz*float2(.169,.058)-.71f*wind+.12f*a).rg;
    float2 slope=.136f*(a-.5f)+.119f*(b-.51f);
    float3 n=normalize(float3(slope.x,1.f,slope.y));
    float3 ray=reflect(-v,n);
    float shine=pow(1.f-saturate(dot(n,v)),3.f);
    float3 bed=mix(float3(.012,.069,.077),float3(.086,.153,.082),shelf);
    float3 sky=mix(float3(.081,.173,.076),float3(.312,.481,.608),smoothstep(.043f,.37f,ray.y));
    return mix(bed*(.842f+.396f*b.y),sky,.082f+.66f*shine);
}

// Coordinates on the two Calf Creek pools are fractions of an ellipse.
// Only the impact zone froths. Expand to metres before advecting waves so
// a small pool never turns into a single featureless white patch.
static inline float3 calfCreekPool(float2 uv,float3 p,float3 v,float clock,
                                    float3 grain,texture2d<float> stone) {
    bool upper=p.x < -18000.f;
    float2 at=uv*(upper ? float2(4.8,6.6):float2(10.6,14.4));
    float2 drift=clock*float2(.049,.118);
    float2 detail=stone.sample(repeatLinear,at*.141f+drift).gb-.5f;
    float2 direction=normalize(at+.39f*detail+.001f);
    float3 wake=stone.sample(repeatLinear,at*.302f-direction*.371f-drift+.47f*detail).rgb;
    float r=length(at+.76f*detail);
    float swell=r*5.71f-4.48f*clock+.13f*sin(3.17f*r-clock)+5.3f*wake.g;
    float ripple=cos(swell)*(1.f-smoothstep(.73f,3.f,fwidth(r)*5.71f));
    float2 slope=.267f*detail+.163f*(wake.br-.5f)+.081f*ripple*direction;
    float3 n=normalize(float3(slope.x,1.f,slope.y));
    float3 ray=reflect(-v,n);
    float fresnel=pow(1.f-saturate(dot(v,n)),3.6f);
    float shallow=smoothstep(.42f,1.04f,length(uv)+.31f*detail.y);
    float3 water=mix(float3(.011,.126,.122),float3(.121,.344,.269),shallow);
    water=mix(water,float3(.099,.211,.111),smoothstep(.783f,1.09f,length(uv)));
    float light=.391f+.87f*wake.b+.46f*grain.g+.11f*ripple;
    float3 wall=mix(float3(.196,.169,.127),float3(.771,.429,.204),smoothstep(-.36f,.44f,ray.x));
    float3 bounce=mix(wall,float3(.396,.761,.96),smoothstep(.672f,.821f,ray.y+.51f*detail.x));
    float3 color=mix(water*light,bounce,.082f+.63f*fresnel);
    float impact=1.f-smoothstep(.63f,upper?3.28f:4.74f,r);
    float spray=smoothstep(.673f,.928f,.534f*wake.g+.5f*grain.b+.61f*impact+.099f*ripple);
    float glint=pow(saturate(.55f+.48f*ripple),9.f)*smoothstep(.509f,.661f,wake.r);
    return mix(color+.121f*glint,float3(.854,.976,.994),saturate(spray+.23f*impact));
}
