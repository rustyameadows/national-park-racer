#pragma once
// Island Time, all distances in survey metres. The habitat map stores filtered
// cover, woodland likelihood, warmth and lightness. It is intentionally not a
// surface photograph. Ledges, road cuts, water and shader relief use the same
// coordinate frame as the heightfield, including in the mirrored camera.

static float3 islandHorizon(float facing, bool humid) {
    float3 sky=humid ? float3(.729,.913,1.08):float3(.633,.836,1.08);
    return mix(sky,float3(1.3,1.15,.92),pow(facing,5.f));
}

// A shallow shelf of cumulus. Warp an angular sheet with a second scale
// of rolls. Sample toward the sun as well as straight ahead, so the lit
// edge of a cell turns with the view, even in the pond reflections.
static float3 islandSky(float3 d, constant Frame& f) {
    float h=max(0.f,d.y);
    float facing=saturate(dot(d,f.sun.xyz));
    bool wet=f.race.x>=-10.f;
    float3 horizon=islandHorizon(facing,wet);
    float high=wet ? 0.f:smoothstep(-388.f,434.f,f.eye.y);
    float3 zenith=wet ? float3(.035,.255,.689):float3(.023,.162,.544);
    float3 blue=mix(horizon,zenith,1.f-exp2(-h*(5.32f+7.4f*high)));
    float2 drift=float2(.0051,-.0023)*f.clock.x;
    float2 q=2.18f*d.xz/(.182f+h)+drift+f.eye.xz*.00027f;
    float2 roll=float2(airNoise(q*1.31f),airNoise(q*1.49f+16.8f))-.5f;
    q+=.436f*roll;
    float2 shade=float2(-.802f*f.sun.x-.483f*d.x,-.802f*f.sun.z-.483f*d.z);
    float broad=airNoise(q), mid=airNoise(q*2.69f);
    float fine=airNoise(q*6.19f+roll);
    float ripple=airNoise(q*15.72f)+.46f*airNoise(q*36.41f);
    float field=.515f*broad+.247f*mid+.143f*fine+.0651f*ripple;
    float h0=mix(.013f,.003f,high);
    float below=smoothstep(h0,h0+.056f,h);
    float base=wet ? .504f:.49f;
    float low=base+.084f*high;
    float body=below*smoothstep(low-.04f,low+.053f,field);
    // A warm updraft faces the light and a cooler base shades the
    // underside. Thin cloud lifts detail above the horizon at sea.
    float rim=.62f*(broad-airNoise(q+.215f*shade))
             +.36f*(mid-airNoise(q*2.69f+.33f*shade))+.1f*(fine-.47f);
    float belly=smoothstep(low+.017f,low+.247f,field);
    float front=smoothstep(-.244f,.237f,rim-belly*.134f+.179f*h);
    float3 cloud=mix(float3(.317,.417,.59),float3(1.53,1.55,1.55),front);
    cloud+=float3(.619,.482,.242)*(.094f+facing*facing)*(1.f-belly);
    cloud=mix(horizon*1.078f,cloud,smoothstep(.0f,.156f,h));
    // Leave a clear band toward both peaks across Hilo Bay.
    if (f.race.x==-10.f) {
        float opening=smoothstep(.18f,.78f,-d.x);
        blue=mix(blue,mix(float3(.499,.703,.98),float3(.042,.231,.57),
                        smoothstep(-.012f,.316f,h)),.87f*opening);
        body*=1.f-.795f*opening*(1.f-smoothstep(.105f,.271f,h));
    }
    float2 veil=d.xz*float2(2.22,3.71)/(.2f+h)-drift*.53f;
    float trace=.649f*airNoise(veil)+.351f*airNoise(veil*3.98f);
    blue=mix(blue,float3(.889,.994,1.14),.21f*below*smoothstep(.402f,.774f,trace));
    float3 sky=mix(blue,cloud,.979f*body);
    return sky+float3(.81,.69,.48)*pow(facing,29.f)+float3(12.,9.,5.6)*smoothstep(.99934,.99967,facing);
}

// Integrate mist within a small volume intersected by the real camera ray.
// The segment ends at the first opaque surface. Rock faces, bridge posts and
// the far shore hide vapour correctly in stills, free flight and split play.
static float plume(float3 start,float3 dir,float len,float3 center,float3 scale,
                   float clock,float rise,float drift) {
    float3 o=(start-center)/scale;
    float3 a=dir/scale;
    float b=dot(a,o),q=dot(a,a),disc=b*b-q*(dot(o,o)-1.f);
    if (disc<=0.f) return 0.f;
    float lo=max(0.f,(-b-sqrt(disc))/q),hi=min(len,(-b+sqrt(disc))/q);
    if (lo>=hi) return 0.f;
    float step=(hi-lo)*.125f, volume=0.f;
    for (int i=0;i<8;++i) {
        float3 t=o+a*(lo+step*(float(i)+.5f));
        float2 uv=float2(t.x-t.z*.47f,t.y+.17f*t.z);
        uv.x-=t.y*drift;
        uv.y-=clock*rise;
        float vapor=airNoise(uv*float2(3.2,4.4)+float2(.17*t.z,0));
        float edge=airNoise(uv*float2(8.7,11.2)+float2(.05*clock,.74*t.z)+.18f*vapor);
        float curl=0.f;
        if (scale.y>29.f && center.x<-9000.f) {
            float2 q=float2(uv.x+.217f*t.z,uv.y-.084f*t.x);
            float2 fold=float2(vapor,edge)-.5f;
            float a=airNoise(16.3f*q+fold*2.18f);
            float b=airNoise(41.6f*q+fold*1.8f+.16f*t.z);
            float c=airNoise(95.6f*q+fold*1.4f+.21f*a);
            curl=.212f*(a-.5f)+.147f*(b-.5f)+.089f*(c-.5f);
        }
        float mask=saturate(1.f-dot(t,t)+curl*.72f);
        volume+=mask*mask*smoothstep(.255f,.736f,.62f*vapor+.38f*edge+curl);
    }
    return volume*step;
}

static float3 islandMist(float3 c,float len,float3 ray,constant Frame& f,float region) {
    float3 eye=f.eye.xyz;
    float vapor=0.f,t=f.clock.x;
    if (region==-9.f && distance(eye.xz,float2(-643,120))<850.f) {
        vapor+=.126f*plume(eye,ray,len,float3(-768,-114,295),float3(15,8,15),t,.162f,.88f);
        vapor+=.026f*plume(eye,ray,len,float3(-755,-111,282),float3(28,21,26),t,.116f,1.21f);
        vapor+=.047f*plume(eye,ray,len,float3(-768,-87,295),float3(11,47,10),t,-.379f,.16f);
        vapor+=.14f*plume(eye,ray,len,float3(-498,-105,-134),float3(18,12,14),t,.124f,.67f);
    } else if (region<=-11.f && distance(eye.xz,float2(-7062,-9035))<1160.f) {
        vapor+=.39f*plume(eye,ray,len,float3(-7096,567,-9113),float3(7,7,4.7),t,.194f,.71f);
        vapor+=.27f*plume(eye,ray,len,float3(-7089,571,-9113),float3(12,8,6),t,.107f,.97f);
        vapor+=.24f*plume(eye,ray,len,float3(-7156,569,-9131),float3(14,9,8),t,.147f,.67f);
        vapor+=.23f*plume(eye,ray,len,float3(-7024,566,-8989),float3(16,11,7),t,.159f,.78f);
        vapor+=.19f*plume(eye,ray,len,float3(-7057,564,-9018),float3(7,9,6),t,.189f,.29f);
    } else if (region<=-11.f && distance(eye.xz,float2(-5181,-4873))<1250.f) {
        // Faint steam low on the far wall of Puhimau. Carry the ribbons
        // back over the ledges. Fade with the eye, never with yaw.
        vapor+=.047f*plume(eye,ray,len,float3(-5224,444,-4963),float3(12,20,8),t,.084f,.53f);
        vapor+=.024f*plume(eye,ray,len,float3(-5235,464,-4957),float3(23,17,12),t,.064f,.46f);
        vapor+=.038f*plume(eye,ray,len,float3(-5165,410,-4964),float3(10,17,9),t,.12f,.48f);
        vapor+=.022f*plume(eye,ray,len,float3(-5175,428,-4960),float3(19,18,14),t,.091f,.42f);
        vapor*=1.f-smoothstep(786.f,1240.f,distance(eye.xz,float2(-5181,-4873)));
    }
    if (region<=-11.f) {
        // Interpret quiet outgassing at the north and south vents on
        // the west rim. Wind carries the widening wisps southwest.
        float3 base=float3(-9642,544,-6107);
        float3 offset=base-eye;
        float reach=length(offset);
        float3 at=offset-ray*clamp(dot(offset,ray),0.f,len);
        if (reach<6790.f && dot(at,at)<608.f*608.f) {
            // Keep a narrow core at each source before the plumes
            // merge. The southern vent is on a lower terrace.
            float gas=.195f*plume(eye,ray,len,float3(-9584,469,-6167),float3(18,41,18),t,.095f,-.27f);
            gas+=.143f*plume(eye,ray,len,float3(-9622,453,-6091),float3(17,55,19),t,.084f,-.35f);
            gas+=.042f*plume(eye,ray,len,float3(-9597,509,-6162),float3(42,76,39),t,.046f,-.45f);
            gas+=.038f*plume(eye,ray,len,float3(-9638,493,-6084),float3(34,81,41),t,.049f,-.54f);
            gas+=.018f*plume(eye,ray,len,float3(-9629,546,-6132),float3(83,77,82),t,.032f,-.64f);
            gas+=.017f*plume(eye,ray,len,float3(-9669,586,-6081),float3(143,126,127),t,.029f,-.68f);
            gas+=.0095f*plume(eye,ray,len,float3(-9758,664,-5950),float3(172,103,149),t,.025f,-.73f);
            gas+=.0041f*plume(eye,ray,len,float3(-9812,731,-5879),float3(166,106,161),t,.023f,-.82f);
            vapor+=gas*(1.f-smoothstep(4370.f,6790.f,reach));
        }
    }
    float glow=pow(saturate(dot(ray,f.sun.xyz)),4.f);
    return mix(c,float3(.819,.911,1.04)+glow*.36f,1.f-exp2(-vapor));
}

static float3 islandAir(float3 c,float dist,float3 ray,constant Frame& f,float region) {
    float facing=saturate(dot(ray,f.sun.xyz));
    bool wet=region>=-10.f;
    float3 blue=mix(float3(.086,.202,.379),float3(.569,.622,.684),pow(facing,5.f));
    float3 vapor=islandHorizon(facing,wet);
    float high=wet ? 0.f:smoothstep(-388.f,434.f,f.eye.y);
    if (region==-10.f) {
        // The bay sits below a much taller island. Look through the moist
        // layer, then through thinner air on the two exposed summits. At
        // clear noon Mauna Loa is visible over 60 km across the town.
        float3 at=f.eye.xyz+ray*dist;
        float rise=smoothstep(192.f,3160.f,at.y);
        float path=dist/(1.f+dist*(.000042f+rise*.000073f));
        float3 air=mix(float3(.081,.16,.312),float3(.533,.591,.646),pow(facing,5.f));
        c=mix(c,air,.794f*(1.f-exp2(-path*.000153f)));
        c=mix(c,vapor,1.f-exp2(-path*.0000185f));
        // Forest gives way to the higher, exposed slopes. Successive
        // ridges have lower contrast with a cooler, less green fill.
        float upper=smoothstep(5170.f,22660.f,dist);
        float Y=dot(c,float3(.22f,.72f,.06f));
        float3 crest=mix(float3(.093,.123,.193),float3(.149,.209,.296),rise);
        crest+=float3(.28f,.29f,.31f)*(Y-.175f)+.17f*pow(facing,5.f);
        float haze=airNoise(at.xz*.00015f+float2(.4,.9));
        crest*=.839f+.299f*haze;
        c=mix(c,crest,.847f*upper);
        // Fade only the last rows of the Hilo sheet. The old distance
        // cap clipped the high slopes before either crest was visible.
        float2 margin=min(at.xz+float2(65536,32768),float2(16384,40960)-at.xz);
        float border=1.f-smoothstep(256.f,4976.f,min(margin.x,margin.y));
        if (border>0.f) c=mix(c,islandSky(ray,f),border);
        return c;
    }
    // Keep the black flows separate across the bowl. Ramp back
    // into blue haze over the more distant flanks of Mauna Loa.
    float clear=1.f-high*.41f*(1.f-smoothstep(2750.f,7850.f,dist));
    // Keep nearby flows visible on the sunlit seaward escarpment
    // without losing the distant horizon or the sea under the cliffs.
    if (!wet) {
        float3 at=f.eye.xyz+ray*dist;
        float ledge=smoothstep(1680.f,3550.f,at.z)*smoothstep(-640.f,-610.f,at.y)*
                    (1.f-smoothstep(-153.f,141.f,at.y));
        clear*=1.f-.65f*ledge*(1.f-smoothstep(2780.f,6520.f,dist));
    }
    float a=wet ? .000289f:mix(.000127f,.000105f,high)*clear/(1.f+dist*.000064f);
    c=mix(c,blue,.774f*(1.f-exp2(-dist*a)));
    c=mix(c,vapor,1.f-exp2(-dist*(wet ? .000073f:mix(.000046f,.000027f,high)*clear/(1.f+dist*.000093f))));
    // Cut haze above the trade-wind layer. The slopes of both summits
    // are in the terrain pages. Fade on the last rows of those pages
    // instead of removing the western horizon at a fixed radius.
    if (dist>6450.f) {
        float3 at=f.eye.xyz+ray*dist;
        float altitude=at.y+(wet ? 355.f:640.f);
        float crest=smoothstep(900.f,3610.f,altitude);
        float low=smoothstep(35.f,202.f,altitude);
        float fleck=airNoise(.00018f*at.xz);
        float roll=airNoise(.00064f*at.xz+.13f);
        float mantle=airNoise(.00155f*at.xz);
        float cloudMask=.454f*fleck+.314f*roll+.232f*mantle;
        float ridge=smoothstep(6750.f,28640.f,dist);
        float Y=dot(c,float3(.2126f,.7152f,.0722f));
        float3 peaks=mix(float3(.138,.211,.338),float3(.109,.147,.257),crest);
        peaks+=float3(.045,.047,.049)*(cloudMask-.53f)+float3(.177,.129,.116)*pow(facing,5.f);
        peaks+=float3(.43,.413,.39)*(Y-.239f);
        float vapor=1.f-smoothstep(56.f,946.f,abs(altitude-1862.f-397.f*(fleck-.5f)));
        float cumulus=vapor*smoothstep(.502f,.731f,cloudMask);
        peaks=mix(peaks,float3(.524,.621,.765),cumulus*.567f);
        c=mix(c,peaks,ridge*low*mix(.65f,.835f,crest));
        // A broken horizon of trade clouds sits below the summit,
        // set back from the caldera rim. Sample in metres along the
        // view to keep the bank in front of the slopes in free flight.
        if (!wet && dist>8740.f) {
            float3 front=f.eye.xyz+ray*14600.f;
            if (abs(front.y-1132.f)<1120.f) {
                float2 wind=float2(.0021,-.0011)*f.clock.x;
                float2 cloudPoint=front.xz*.00046f+wind;
                float layer=airNoise(cloudPoint);
                float ridgelet=.62f*airNoise(3.15f*cloudPoint)+.38f*airNoise(7.44f*cloudPoint);
                // Two nonparallel cuts of the billows avoid a flat spot
                // in the bank when the camera turns down either axis.
                float2 billow=float2(front.x-front.z*.39f,front.y)*.0046f+wind*3.7f;
                float2 second=float2(front.z+.62f*front.x,front.y)*.0061f-wind*1.92f;
                float2 curl=float2(airNoise(billow),airNoise(second))-.5f;
                billow+=1.15f*curl;
                second-=.79f*curl.yx;
                float ruffle=.315f*airNoise(2.3f*billow)+.27f*airNoise(3.3f*second)
                            +.24f*airNoise(7.11f*billow)+.116f*airNoise(12.92f*second)
                            +.059f*airNoise(22.7f*billow);
                float wisp=.5f+.344f*curl.x+.22f*curl.y+.483f*(ruffle-.5f);
                float sill=front.y-1072.f+481.f*(layer-.521f);
                float density=layer*.436f+ridgelet*.255f+wisp*.309f;
                float rise=sill-1722.f*(density-.497f)-177.f*(ruffle-.5f);
                float under=smoothstep(-112.f,24.f,sill+52.f+291.f*(wisp-.5f));
                float visible=under*(1.f-smoothstep(39.f,152.f,rise));
                visible*=smoothstep(.399f,.613f,density)*smoothstep(8740.f,16850.f,dist);
                float light=smoothstep(-.162f,.49f,.706f*(wisp-.5f)+sill*.00151f+
                                       .61f*(ruffle-.46f)+.119f*smoothstep(-95.f,84.f,rise));
                c=mix(c,mix(float3(.261,.354,.49),float3(1.13,1.19,1.24),light),visible*.91f);
            }
        }
        float2 margin=wet ? min(at.xz+float2(57344,20480),float2(16384,65536)-at.xz)
                          : min(at.xz+float2(53248,63488),float2(45056,30720)-at.xz);
        float fade=1.f-smoothstep(329.f,4938.f,min(margin.x,margin.y));
        float sea=smoothstep(11700.f,22000.f,dist)*(1.f-low);
        if (max(sea,fade)>0.f) c=mix(c,islandSky(ray,f),max(sea,fade));
    }
    return islandMist(c,dist,ray,f,region);
}

constexpr sampler basaltGrain(coord::normalized,address::repeat,filter::linear,
                              mip_filter::linear,max_anisotropy(4));

// The texture covers a little over twelve metres at the kart. Combine
// another, rotated sample at the scale of a whole flow front. Normal
// components come back to survey axes before lighting. Keep texture
// derivatives in world space so changing the lens cannot rotate a fold.
static float volcanicRelief(float3 p, thread float3& n, float d, float exposed,
                            texture2d<float> lava) {
    float2 xz=p.xz+float2(.189,-.347)*p.y;
    float2 along=float2(.8*xz.x-.6*xz.y,.6*xz.x+.8*xz.y);
    float4 longWave=lava.sample(repeatLinear,xz*.000937f);
    float4 banks=lava.sample(repeatLinear,along*float2(.0049,.0038));
    float2 large=longWave.rg-.5f;
    float2 slope=large*.146f+float2(.8*banks.r+.6*banks.g-.7,.8*banks.g-.6*banks.r-.1)*.484f;
    // Cooling joints read at boot scale. At a kilometre the observer
    // should see broad overlapping flow fronts, never giant polygon seams.
    float field=(.652f+.487f*longWave.a)*(.913f+.104f*longWave.b);
    field*=mix(.74f,1.16f,banks.a)*(.814f+.219f*banks.b);
    if (d<529.f) {
        float fade=1.f-smoothstep(179.f,529.f,d);
        float4 crown=lava.sample(basaltGrain,xz*.0231f);
        slope+=(crown.rg-.5f)*fade*.642f;
        field*=1.f+fade*(.695f*(crown.a-.66f)+.407f*(crown.b-.815f));
    }
    if (d<171.f) {
        float fade=1.f-smoothstep(64.f,171.f,d);
        float4 flow=lava.sample(basaltGrain,along*float2(.0693,.0838));
        slope+=float2(.8*flow.r+.6*flow.g-.7,.8*flow.g-.6*flow.r-.1)*1.17f*fade;
        field*=1.f+fade*(.782f*(flow.a-.63f)+.64f*(flow.b-.8f));
    }
    float3 detail=float3(slope.x,0,slope.y);
    n=normalize(n+exposed*(detail-n*dot(n,detail)));
    return mix(1.f,clamp(field,.17f,1.53f),exposed);
}

// Match strata.SHELVES. Explicit gradients keep an inset boundary from
// dragging a coarse mip of a different inset onto the rim on a fast turn.
constexpr sampler surveyGrain(coord::normalized,address::clamp_to_edge,filter::linear,
                               mip_filter::linear,max_anisotropy(8));
static float4 islandStrata(float2 p,texture2d<float> strata) {
    float2 dx=dfdx(p)/2560.f, dy=dfdy(p)/2560.f;
    float2 uv;
    if (all(p>=float2(-9800,-7758)) && all(p<float2(-6820,-5498))) {
        uv=(p+float2(9800,7758))*.5f;
        dx*=.5f;
        dy*=.5f;
    } else if (all(p>=float2(-6000,-7500)) && all(p<float2(-5000,-6500))) {
        uv=p+float2(6000,7500)+float2(1520,0);
    } else if (all(p>=float2(9700,5500)) && all(p<float2(11400,6750))) {
        uv=p-float2(9700,5500)+float2(0,1184);
    } else if (all(p>=float2(-5500,-5000)) && all(p<float2(-5000,-4500))) {
        uv=p+float2(5500,5000)+float2(1800,1200);
    } else return float4(.5f,.5f,.5f,0.f);
    return strata.sample(surveyGrain,uv/2560.f,gradient2d(dx,dy));
}

// First-return envelope and its neighbourhood. The two little shelves
// share the relief atlas, kept clear of the measured normal maps.
// Offsets and scale match rimwoods.carpet. Fade to the satellite cover
// as we leave either first-return window.
static float4 rimCanopy(float2 p) {
    float2 q=p+float2(6000,7500);
    bool north=q.y<1500.f;
    if (!north) q=p+float2(5500,5000);
    float2 edge=min(q,(north ? 1000.f:500.f)-q);
    float weight=smoothstep(1.f,33.f,min(edge.x,edge.y));
    float2 uv=(.5f*q+(north ? float2(1760,1808):float2(2296,1808)))/2560.f;
    return float4(uv,weight,north ? 1.f:0.f);
}

// One surface across the ground returns and their projecting ledges.
// Repeat counts are integral over a turn, keeping the back seam closed.
// The weathered talus at the base projects in plan instead of converging
// to a point at the centre of the pit.
static float3 pitFace(float3 p,thread float3& n,texture2d<float> stone,texture2d<float> lava) {
    float2 radial=p.xz+float2(5187,4874);
    float radius=length(radial);
    float side=smoothstep(31.f,75.f,radius)*(1.f-smoothstep(.63f,.943f,n.y));
    float turn=atan2(radial.y,radial.x+1.e-5f)*.159154943f;
    float2 plane=p.xz+float2(.107,-.159)*p.y;
    float4 wear=stone.sample(repeatLinear,plane*.043f);
    float2 faultPlane=float2(58.f*turn,p.y*.152f);
    float4 stain=stone.sample(repeatLinear,faultPlane*.236f);
    wear=mix(wear,stain,side);
    float2 shear=(wear.gb-.5f)*float2(.237f,.364f);
    float4 beds=lava.sample(basaltGrain,float2(19.f*turn,p.y*.066f)+shear);
    float4 toe=lava.sample(basaltGrain,plane*.062f);
    beds=mix(toe,beds,side);
    float3 gravel=stone.sample(repeatLinear,plane*.973f).rbg;
    float4 grain=stone.sample(repeatLinear,float2(132.f*turn,p.y*.17f+sin(turn*31.415927f)*.129f));
    float3 joints=mix(gravel,grain.brg,side);
    float3 chips=stone.sample(repeatLinear,plane*.334f+shear).rbg;
    chips=mix(chips,stone.sample(repeatLinear,faultPlane*2.13f+shear).rbg,side);
    gravel=mix(gravel,grain.rbg,side*.85f);
    float3 tangent=float3(-radial.y,0.f,radial.x)/max(1.f,radius);
    float3 ledge=tangent*(beds.r-.5)+float3(0,beds.g-.5,0);
    float3 fault=mix(float3(toe.r-.5,0,toe.g-.5),ledge,side);
    float3 crag=fault*.89f+(chips-.5f)*.416f+(gravel-.5f)*.334f;
    n=normalize(n+crag-n*dot(n,crag));
    float ash=.418f+1.63f*(beds.a-.562f)+1.9f*(chips.g-.491f)+1.17f*(joints.r-.5f);
    float3 basalt=mix(float3(.018,.019,.024),float3(.153,.159,.167),saturate(ash));
    float crust=smoothstep(.51f,.84f,wear.r+.37f*(joints.g-.5f)+.23f*(chips.b-.5f));
    basalt=mix(basalt,float3(.119,.093,.076),crust*.6f);
    float bleached=smoothstep(.42f,.681f,stain.r+.18f*(grain.b-.46f)+.22f*(wear.g-.46f));
    basalt=mix(basalt,float3(.217,.229,.256),side*bleached*.361f);
    return basalt*(.44f+.839f*beds.b)*max(.32f,.994f+.82f*(gravel.b-.48f)+.81f*(chips.r-.5f));
}

// Same 40 m composite in all three local frames. Inputs are true colour
// and clipped NDVI. Use their relative values to place distant lava,
// bare cinder, grass and woodland, without baking clouds into the sky.
static float3 islandFlanks(float2 p,float h,float light,float region,texture2d<float> slab) {
    float2 delta=region==-9.f ? float2(275000,2197000)
                :region==-10.f ? float2(283000,2182500):float2(269000,2141000);
    float2 fromCorner=(delta-float2(214980.5f,2215220.5f))*float2(1,-1);
    float2 q=(p+fromCorner)/float2(87040,115200);
    float4 tile=slab.sample(surveyGrain,q);
    float bright=dot(tile.rgb,float3(.27,.58,.15));
    float oxidation=smoothstep(.001f,.145f,tile.r-tile.b);
    float vigor=smoothstep(.165f,.622f,tile.a);
    float forest=smoothstep(.43f,.855f,tile.a);
    float3 ash=mix(float3(.009,.009,.014),float3(.224,.192,.184),
                   smoothstep(.074f,.393f,bright));
    ash*=mix(float3(.789,.871,.964),float3(1.184,.813,.641),oxidation);
    float3 grass=mix(float3(.074,.112,.026),float3(.203,.277,.086),
                     smoothstep(.158f,.308f,bright));
    float3 canopy=mix(float3(.013,.048,.021),float3(.067,.158,.049),
                      smoothstep(.098f,.243f,bright));
    float3 c=mix(ash,mix(grass,canopy,forest),vigor);
    return c*clamp(.832f+.454f*light,.719f,1.324f);
}

static float3 islandSurface(float3 p,thread float3& n,float d,float3 tint,float3 grain,
                float3 cloud,float variation,float region,texture2d<float> habitat,
                texture2d<float> fabric,texture2d<float> stone,texture2d<float> lava,
                texture2d<float> strata,texture2d<float> summit,texture2d<float> flanks) {
    bool akaka=region==-9.f, bay=region==-10.f;
    bool volcano=region<=-11.f;
    float2 st=(p.xz-float2(akaka ? 1536.f:bay ? -5120.f:0.f,0))/(10.f*float(habitat.get_width()))+.5f;
    float4 map=habitat.sample(clampLinear,st);
    // Beyond the imagery footprint choose between open ocean and the high
    // flanks of the island. Never smear a single coastal texel up a mountain.
    float boundary=max(abs(st.x-.5f),abs(st.y-.5f));
    float h=p.y+(akaka ? 355.f:bay ? 0.f:640.f);
    // Measure distance from the local sheets, never from the kart. The
    // shore and the approach through Honomū extend far off centre.
    float4 local=volcano ? float4(-10500,-9640,11970,10345):
                 akaka ? float4(-1950,-2130,4870,1700):float4(-11760,-8180,2980,3070);
    float2 outside=max(max(local.xy-p.xz,p.xz-local.zw),float2(0));
    float farMix=smoothstep(.0f,2130.f,length(outside));
    float3 mountains=0.f;
    if (farMix>0.f) mountains=islandFlanks(p.xz,h,cloud.b,region,flanks);
    if (farMix>=1.f) return mountains;
    float green=1.f-smoothstep(1624.f,3481.f,h);
    float fade=smoothstep(.47f,.502f,boundary);
    map=mix(map,float4(.68f*green,.64f*green,.23,.39),fade);
    float2 q=p.xz+p.y*float2(.25f,-.53f);
    float2 slant=abs(n.x)>abs(n.z) ? p.zy:p.xy;
    float wall=1.-smoothstep(.31f,.83f,abs(n.y));
    float3 seams=stone.sample(repeatLinear,slant*float2(.172,.618)).rgb;
    float4 leaf=fabric.sample(repeatLinear,q*.116f);
    float4 crown=fabric.sample(repeatLinear,p.xz*.0059f+p.y*float2(.00034,-.00036));
    float3 clump=stone.sample(repeatLinear,p.xz*.0031).rgb;
    float fleck=variation+.293*(leaf.b-.46f);
    float cover=map.r+(cloud.r-.49f)*.151f+.059f*fleck;
    float grove=map.g;
    float stem=saturate(grove*.855f+.37f*(clump.g-.31f)+.39f*(crown.r-.5f));
    float3 field=mix(float3(.141,.246,.048),float3(.356,.441,.109),saturate(.46+fleck+.84*(clump.g-.51)));
    float3 forest=mix(float3(.029,.074,.027),float3(.108,.239,.047),
                      saturate(.16+.62*crown.r+.32*crown.g+fleck));
    forest*=.595f+.675f*crown.g+.386f*leaf.g;
    if (bay) {
        float lane=dot(p.xz,float2(.096,.057))+.16f*crown.r;
        float mow=(.5f+.5f*cos(lane*3.142f))*(1.-smoothstep(.25f,.91f,fwidth(lane)));
        float open=1.-smoothstep(.08f,.77f,map.b);
        float fairway=smoothstep(286.f,381.f,p.x)*(1.-smoothstep(730.f,810.f,p.x))
                     *smoothstep(-255.f,-119.f,p.z)*(1.-smoothstep(320.f,412.f,p.z));
        field*=float3(.83,1.089,1.23)*(1.+fairway*open*(mow-.49f)*.13f);
        stem*=.34f+.41f*smoothstep(92.f,320.f,d);
        stem=saturate(stem+.49f*map.b);
        // Bare port and commercial strips: the bright roofs should not
        // all emerge from an uninterrupted green lawn.
        float pavement=smoothstep(.55f,.946f,map.a)*(1.-smoothstep(.11f,.54f,cover));
        field=mix(field,float3(.219,.191,.167),pavement*.887f);
    }
    float3 ground=mix(field,forest,stem);
    float3 face=mix(float3(.037,.036,.036),float3(.158,.131,.102),
                    saturate(.44+1.8*(seams.g-.49)+fleck*.62));
    if (volcano) {
        // Basalt, cinder and ash live within the sparse measured cover.
        // Use the 1959 lake's nearly level floor to keep the bordering
        // forest dark and full right up to its lip.
        float2 lake=(p.xz-float2(-5129,-7150))/float2(942,494);
        float young=(1.f-smoothstep(.793f,1.102f,dot(lake,lake)))*(1.f-smoothstep(1075.f,1087.f,h));
        float2 pit=(p.xz-float2(-5181,-4873))/float2(129,109);
        float steep=(1.f-smoothstep(.81f,1.17f,dot(pit,pit)))*(1.f-smoothstep(1080.f,1101.f,h));
        float2 vent=(p.xz-float2(-5595,-7057))/float2(194,145);
        float cone=1.f-smoothstep(.22f,1.27f,dot(vent,vent)+1.27f*variation);
        cover*=1.-max(young,.87f*steep);
        float grassLine=smoothstep(.231,.578,cover+.096*(clump.b-.48f));
        float oxid=smoothstep(.384,.676,map.b+.117*(cloud.r-.486f))*(1.-.81*young);
        float3 basalt=mix(float3(.021,.022,.029),float3(.107,.105,.111),
                           saturate(1.1*map.a+fleck*.36-.11));
        float3 cinder=mix(float3(.052,.037,.038),float3(.147,.099,.071),
                           saturate(.79*map.a+.57*fleck+.13));
        float ash=smoothstep(.49,.92,map.a+.36*variation);
        basalt=mix(basalt,cinder,oxid*.763);
        basalt=mix(basalt,float3(.148,.138,.123),ash*.524);
        basalt=mix(basalt,float3(.071,.073,.079)*(.742f+.562f*clump.b),young*.55);
        // The sulphur and oxidised streaks on Puʻupuaʻi occur on the
        // exposed headwall. Keep the dark strip and the talus between them.
        float rust=cone*smoothstep(.59f,.932f,map.b+.16f*fleck);
        basalt=mix(basalt,float3(.207,.061,.038)*(.456f+grain.g),rust*.867);
        // Use the 1–2 m observed relief under the 4 m contact mesh.
        // Keep the paving cut, previous epoch and grass clearings intact.
        float4 survey=islandStrata(p.xz,strata);
        float wSurvey=survey.a*(1.f-tint.y)*(1.f-.66f*grassLine)*(1.f-smoothstep(4200.f,7600.f,d));
        float2 slope=survey.rg*2.f-1.f;
        float3 measured=float3(slope.x,sqrt(max(.001f,1.f-dot(slope,slope))),slope.y);
        n=normalize(mix(n,measured,.792f*wSurvey));
        float crag=1.f-smoothstep(.58f,.932f,n.y);
        float3 undisturbed=n;
        float relief=volcanicRelief(p,n,d,1.-.87*grassLine,lava);
        basalt*=relief;
        float3 grass=mix(float3(.165,.133,.066),float3(.321,.257,.121),saturate(.44+1.1*fleck+.54*(clump.r-.39)));
        grass=mix(grass,field,smoothstep(.431f,.671f,cover));
        ground=mix(basalt,mix(grass,forest,stem),grassLine);
        if (crag>.001f) {
            // Project ledges on both vertical axes and blend on oblique
            // walls. A slightly different local strike for each stacked flow
            // breaks up the traverses without sliding under camera motion.
            float2 drift=float2(.026f*(clump.b-.48f),.131f*(cloud.g-.49f)+.201f*(crown.r-.47f));
            float2 freq=float2(.0134,.0843);
            float w=smoothstep(.122f,.799f,abs(undisturbed.x));
            float4 west=lava.sample(repeatLinear,p.zy*freq+drift);
            float4 north=lava.sample(repeatLinear,p.xy*freq+drift);
            float4 ledge=mix(north,west,w);
            float3 scarp=float3((north.r-.5f)*(1.f-w),ledge.g-.5f,(west.r-.5f)*w);
            n=normalize(n+crag*.96f*(scarp-undisturbed*dot(undisturbed,scarp)));
            float light=smoothstep(.35,.76,ledge.a+.13f*fleck+.153f*(clump.g-.46f));
            float chalk=smoothstep(.499f,.734f,map.a+.17f*(clump.b-.5f))*(1.f-rust);
            chalk*=smoothstep(1.07f,1.32f,dot(pit,pit))*(.1f+.9f*smoothstep(26.f,65.f,h));
            float3 talus=mix(basalt*.84,face*relief,.1f+.214f*light);
            talus=mix(talus,float3(.214,.185,.152)*relief,chalk*light*.48f);
            face=talus*(.463f+.827f*light)*(.411f+.717f*ledge.b);
            face=mix(face,forest,grassLine*smoothstep(.42,.77,cover)*.72);
        } else face=basalt;
        // Dark, crumbling bands below the grassy rim. Project these on
        // the wall in metres to avoid stretching the vertical texels.
        float inside=1.f-smoothstep(1.1f,1.69f,dot(pit,pit));
        if (inside>.0f) {
            float rock=inside*(1.f-smoothstep(1100.f,1112.f,h-4*fleck));
            float3 unbroken=n;
            float3 cliff=pitFace(p,n,stone,lava);
            n=normalize(mix(unbroken,n,rock));
            face=mix(face,cliff,rock*.97f);
            ground=mix(ground,cliff*(.89f+.21f*saturate(n.y)),rock*.918f);
            float moss=inside*smoothstep(1053.f,1104.f,h);
            float weathered=smoothstep(.252f,.873f,crown.g+1.3f*fleck+.28f*seams.g-.23f);
            face=mix(face,float3(.051,.083,.022)*(.55f+leaf.b),weathered*moss*.676);
            ground=mix(ground,float3(.084,.131,.028)*(.58f+leaf.g),moss*weathered*.56f);
        }
        // The measured inner floor is a mosaic of overlapping flows.
        // Draw broad changes from the September scene. Suppress its white
        // highlights on level ground and retain pale streaks on the scarps.
        float2 bowl=(p.xz+float2(8366,6655))/float2(1768,1236);
        float inner=(1.f-smoothstep(.853f,1.34f,dot(bowl,bowl)))*(1.f-smoothstep(1074.f,1147.f,h));
        if (inner>.001f) {
            float raw=map.a+.079f*(cloud.b-.47f)+.099f*(clump.g-.48f);
            float oxidized=smoothstep(.38f,.677f,map.b+.12f*(crown.g-.52f));
            float3 cool=mix(float3(.014,.015,.019),float3(.075,.081,.095),
                            smoothstep(.19f,.74f,raw+.33f*(crown.r-.41f)));
            float dark=.767f+.27f*clump.b+.25f*(cloud.r-.46f);
            float3 cap=mix(cool,float3(.104,.058,.043)*dark,oxidized*.842f);
            float old=smoothstep(1024.f,1096.f,h+13.f*fleck);
            float chalk=smoothstep(.517f,.913f,raw)*smoothstep(.107f,.6f,1.f-undisturbed.y);
            float strip=clamp(.88f+1.51f*(clump.g-.407f)+.49f*(leaf.b-.5f),.43f,1.51f);
            float3 washed=mix(float3(.134,.115,.12),float3(.408,.35,.236),oxidized);
            float3 darkFace=face*(.68f+raw*.52f);
            face=mix(face,mix(darkFace,washed*strip,chalk*.78f),inner);
            ground=mix(ground,mix(cap,cap*1.35f,old)*relief,inner*.704f);
        }
        // Bright deposits alongside the two quiet gas sources. Keep the
        // warm margins broken and the younger surrounding flows dark.
        float2 deposits=p.xz+float2(9602,6127);
        if (dot(deposits,deposits)<101000.f) {
            float2 scoria=deposits+float2(37,24)*(cloud.gr-.49f)+17.f*float2(variation,clump.g-.41f);
            float band=length((scoria+float2(-19,40))*float2(.014,.023));
            float low=length((scoria-float2(-20,36))*float2(.012,.016));
            float ridge=length((scoria+float2(117,95))*float2(.0079,.031));
            float stonework=min(min(band,low),ridge);
            float powder=smoothstep(.408f,.791f,.22f*map.a+leaf.b+.21f*fleck+.29f*(cloud.b-.43f));
            float cream=(1.f-smoothstep(.27f,1.49f,stonework))*powder;
            float3 ore=mix(float3(.271,.215,.081),float3(.572,.517,.384),powder)*relief;
            ground=mix(ground,ore,cream*.641f);
            face=mix(face,ore,cream*.76f);
        }
        // Keep the measured relief visible across the crater, including
        // the old flow fronts at grazing incidence. Filter on the actual
        // footprint, so a driver sees the same seams as the free camera.
        float caldera=1.f-smoothstep(1.28f,2.07f,dot(bowl,bowl));
        float escarpment=caldera*smoothstep(.025f,.245f,1.f-undisturbed.y);
        float ambient=clamp(1.f+(1.16f+1.48f*caldera)*(survey.b-.502f)*wSurvey,.39f,1.69f);
        if (caldera>.002f) {
            // This is a rendering of cooled deposits. The uncalibrated
            // published colour pattern controls the silver sheen only.
            // Use the 1 m gradient and curvature to reveal the actual
            // sequence of low levees under grazing light.
            float2 flowUV=(p.xz+float2(9800,7758))/float2(2980,2260);
            float4 shelf=summit.sample(surveyGrain,flowUV);
            float strength=wSurvey*smoothstep(89.f,267.f,length(p.xz+float2(9652,6127)));
            float2 dn=shelf.rg*2.f-1.f;
            float3 reliefNormal=normalize(float3(dn.x,sqrt(max(.007f,1.f-dot(dn,dn))),dn.y));
            float flat=(1.f-smoothstep(1008.f,1048.f,h))*(1.f-escarpment);
            n=normalize(mix(n,reliefNormal,strength*(.24f+.57f*flat)));
            float2 fdir=normalize(float2(max(46.f,p.x+9562),p.z+6360));
            float2 q=float2(dot(fdir,p.xz+float2(9562,6360)),p.z+6420);
            float4 levee=lava.sample(basaltGrain,q*float2(.0042f,.0131f)+.089f*(clump.rg-.47f));
            float ridge=shelf.b-.502f;
            float luminance=clamp(.924f+2.73f*ridge+.75f*(levee.b-.49f)+1.24f*(levee.a-.496f),.29f,1.89f);
            float fresh=smoothstep(.087f,.991f,shelf.a+.083f*(clump.g-.42f)+.16f*ridge);
            float3 floorColor=mix(float3(.011,.012,.019),float3(.048,.057,.068),fresh);
            floorColor+=float3(.044,.048,.052)*smoothstep(.612f,.972f,shelf.a);
            ground=mix(ground,floorColor*luminance*relief,flat*strength*.907f);
            // Rough pale beds on the south scarp remain visible from
            // across the bowl. Their margins follow the measured ledges.
            float2 bed=(p.xz+float2(8870,5731))/float2(691,314);
            float wash=1.f-smoothstep(.32f,1.04f,dot(bed,bed));
            float broken=smoothstep(.302f,.709f,map.a+.19f*(clump.r-.439f)+.247f*ridge);
            float exposure=wash*broken*smoothstep(981.f,1024.f,h)*(1.f-smoothstep(1089.f,1128.f,h));
            float3 pale=float3(.42,.34,.233)*clamp(.91f+1.87f*ridge+.81f*(levee.a-.511f),.22f,1.77f);
            face=mix(face,pale,exposure*.872f);
            ground=mix(ground,pale,exposure*.721f);
            ambient*=mix(1.f,clamp(1.03f+2.13f*ridge,.39f,1.58f),strength*(1.f-flat*.62f));
            float2 c=p.xz+float2(.47f,.35f)*p.y;
            // Coarse deposits vary along the flow. Avoid enlarging the
            // cooling-joint texture to the scale of the whole crater.
            float2 sheets=float2(.83*c.x+.56*c.y,.83*c.y-.56*c.x);
            float2 offset=.029f*(clump.rg-.45f);
            float3 caps=stone.sample(basaltGrain,sheets*float2(.00142,.00317)+offset).rgb;
            float3 veins=stone.sample(basaltGrain,float2(sheets.x*.00127f,
                                     p.y*.0059f+clump.r*.067f)+offset).rgb;
            float3 flows=mix(caps,veins,escarpment);
            float surface=clamp(1.f+1.52f*(flows.r-.45f)+1.11f*(flows.g-.49f)+.79f*(flows.b-.49f),.52f,1.61f);
            ambient*=mix(1.f,surface,caldera*(.67f+.31f*escarpment));
        }
        ground*=ambient;
        face*=ambient;
        // Hōlei Pali. A cascade of young, nearly black flows cuts the
        // olive grass on the scarp. Keep the registered image boundaries
        // legible at road level on the plain. Micro relief only breaks
        // up the margins of the large measured bands.
        float coast=smoothstep(1690.f,3380.f,p.z)*(1.f-smoothstep(491.f,781.f,h));
        if (coast>.001f) {
            float slope=smoothstep(.0022f,.044f,1.f-undisturbed.y);
            float2 along=float2(dot(p.xz,float2(.89,-.456)),dot(p.xz,float2(.456,.89)));
            float2 warp=clump.rg-.45f;
            float3 cap=stone.sample(basaltGrain,along*float2(.0049,.0028)+warp*.076f).rgb;
            float3 blocks=stone.sample(basaltGrain,(along+float2(-.26,.65)*p.y)*
                                             float2(.046,.022)+cap.rg*.099f).rgb;
            float chip=(blocks.r-.457f)+.51f*(blocks.b-.48f);
            float lens=map.a+.26f*(cap.g-.444f)+.131f*chip;
            float coal=(1.f-smoothstep(.256f,.538f,lens))*(1.f-smoothstep(.049f,.29f,cover));
            float turf=smoothstep(.214f,.503f,cover+.114f*chip+.346f*(cap.r-.48f));
            float3 bed=mix(float3(.016,.015,.021),float3(.084,.078,.081),
                           smoothstep(.228f,.61f,lens))*(1.f-.39f*coal);
            float3 dried=mix(float3(.119,.089,.059),float3(.178,.191,.058),
                             smoothstep(.232f,.516f,cover));
            bed=mix(bed,dried,turf*.932f);
            float folded=clamp(1.f+1.72f*(cap.r-.45f)+1.29f*(cap.b-.48f)+1.37f*chip,.384f,1.92f);
            float mark=saturate(coast*(.484f+.492f*slope))*(1.f-.89f*tint.y);
            ground=mix(ground,bed*relief,mark);
            face=mix(face,bed*relief,.66f*mark);
            float weathering=mix(1.f,folded,coast*(.76f+.136f*slope));
            ground*=weathering;
            face*=weathering;
        }
        // The Iki trail cuts across a steep wall. Top-down vegetation
        // coverage defines the forest edge, but cannot supply detail on
        // the exposed risers. Project the joints and moss on the two
        // vertical planes in world metres, even where the grid blends
        // the top of the cut with the lower terrace.
        float rim=(1.f-smoothstep(1.5f,2.13f,dot(lake,lake)))*
                  smoothstep(429.f,458.f,p.y)*(1.f-smoothstep(90.f,212.f,d));
        if (rim>.001f) {
            float3 grad=cross(dfdx(p),dfdy(p));
            float3 geometric=grad*rsqrt(max(1.e-16f,dot(grad,grad)));
            float steepness=max(1.f-abs(geometric.y),1.f-abs(undisturbed.y));
            float blend=smoothstep(.034f,.294f,steepness)*rim;
            float side=smoothstep(.092f,.931f,abs(undisturbed.x));
            float2 cutScale=float2(.124f,.312f);
            float2 twist=cloud.bg*.154f+clump.br*.084f;
            float4 a=lava.sample(basaltGrain,p.xy*cutScale+twist);
            float4 b=lava.sample(basaltGrain,p.zy*cutScale+twist);
            float4 joint=mix(a,b,side);
            float3 grit=mix(stone.sample(basaltGrain,p.xy*.43f).rgb,
                            stone.sample(basaltGrain,p.zy*.43f).rgb,side);
            float3 moss=mix(fabric.sample(repeatLinear,p.xy*.186f+twist).rgb,
                            fabric.sample(repeatLinear,p.zy*.186f+twist).rgb,side);
            float stoneLight=saturate(.45f+1.28f*(joint.a-.52f)+1.99f*(grit.r-.47f));
            float3 rock=mix(float3(.014,.012,.015),float3(.138,.114,.096),stoneLight);
            float growth=smoothstep(.376f,.741f,.26f*cover+.79f*moss.b+.76f*(moss.g-.47f)
                          +.47f*(grit.b-.48f)-.17f*steepness);
            float3 bank=mix(rock,float3(.04,.078,.016)*(.21f+1.67f*moss.g),growth);
            bank*=clamp(.373f+.57f*joint.b+.74f*grit.g,.32f,1.32f);
            ground=mix(ground,bank,blend*.962f);
            face=mix(face,bank,blend);
            float3 crease=float3((a.r-.5f)*(1.f-side),joint.g-.5f,(b.r-.5f)*side);
            crease=crease*.734f+(grit-.5f)*.416f;
            n=normalize(n+blend*(crease-n*dot(n,crease)));
        }
        // Preserve the boundary between the steep scar of Puʻupuaʻi and
        // the taller forest around it. A lower, cool understorey fills
        // gaps below individual crowns and carries on beyond their LOD.
        float4 page=rimCanopy(p.xz);
        if (page.z>.001f) {
            float4 trees=strata.sample(surveyGrain,page.xy,gradient2d(dfdx(p.xz)/5120.f,dfdy(p.xz)/5120.f));
            float mask=page.z*mix(.84f,1.f,page.w)*(1.f-tint.y);
            float growth=mask*smoothstep(.054f,.68f,trees.r+.23f*(trees.a-.41f));
            float lights=saturate(.51f*trees.g+1.1f*(trees.b-.36f)+.46f*(crown.b-.5f)+fleck);
            float branch=smoothstep(.257f,.724f,1.f-undisturbed.y);
            if (branch>.001f) {
                // A metre of canopy in plan can span a tall vertical
                // band. Carry folded leaves across the face in metres.
                float2 faceUV=float2(dot(p.xz,float2(.787f,.617f)),p.y);
                float3 cluster=fabric.sample(repeatLinear,faceUV*.061f+cloud.rg*.082f).rgb;
                float3 young=fabric.sample(repeatLinear,faceUV*.26f).rgb;
                float lobes=1.39f*(cluster.g-.465f)+.941f*(young.r-.439f);
                lights=saturate(lights+branch*lobes);
                growth*=saturate(1.f+lobes*branch*.56f);
            }
            float3 grove=mix(float3(.012,.019,.014),float3(.066,.089,.036),lights);
            grove*=clamp(.799f+.66f*(crown.r-.391f)+1.3f*(leaf.g-.477f)+.42f*clump.b,.29f,1.7f);
            float exterior=smoothstep(810.f,1530.f,d);
            grove*=.663f+.49f*exterior;
            face=mix(face,grove,growth*.967f);
            ground=mix(ground,grove,growth*.923f);
        }
        wall=max(wall,crag*.857f);
    } else {
        ground=mix(float3(.119,.078,.039),ground,smoothstep(.17,.51,cover+.34f*float(bay)));
        float moss=smoothstep(.305f,.779f,leaf.g+.43*seams.b-.143);
        face=mix(face,float3(.108,.163,.033)*(.59f+leaf.g),moss*.89f);
    }
    if (akaka && wall>0.f && d<474.f) {
        // Stream gorges expose wet stacked rock. Project the moss and
        // fractures into both vertical planes, including through a turn
        // in the river where top-down survey colour would stretch.
        float2 warp=float2(.31f,-.16f)*(leaf.g-.5f);
        float blend=smoothstep(.103f,.876f,abs(n.z));
        float2 tile=float2(.041f,.095f);
        float4 a=stone.sample(basaltGrain,p.zy*tile+warp);
        float4 b=stone.sample(basaltGrain,p.xy*tile+warp);
        float4 joints=mix(a,b,blend);
        float3 fine=mix(stone.sample(basaltGrain,p.zy*.956f).rgb,
                        stone.sample(basaltGrain,p.xy*.956f).rgb,blend);
        float2 ridge=float2(dot(p.xz,float2(.517f,.856f)),p.y);
        float4 basalt=stone.sample(basaltGrain,ridge*float2(.152f,.332f)+.138f*joints.rg);
        float growth=airNoise(ridge*float2(.29f,.17f))+.31f*airNoise(ridge*.681f);
        float moss=smoothstep(.424f,.779f,.32f*joints.g+.362f*basalt.b+.39f*growth+.156f*(fine.g-.376f));
        float3 cliff=mix(float3(.017,.018,.024),float3(.151,.104,.073),smoothstep(.231,.72,joints.b));
        cliff=mix(cliff,mix(float3(.017,.052,.011),float3(.148,.196,.041),smoothstep(.309,.67,fine.b)),moss);
        float band=1.f-smoothstep(.04f,.186f,abs(fract(p.y*.46f+joints.g*.447f)-.45f));
        cliff*=clamp(.51f*joints.g+.62f*fine.r+.861f*basalt.r-.315f*band,.31f,1.49f);
        float3 seam=float3((a.r-.5f)*(1.f-blend),joints.g-.5f,(b.r-.5f)*blend);
        float3 relief=seam*.854f+(fine-.5f)*.51f;
        float close=1.f-smoothstep(231.f,474.f,d);
        face=mix(face,cliff,close);
        wall=max(wall,(1.f-smoothstep(.381f,.927f,abs(n.y)))*close);
        n=normalize(n+wall*close*(relief-n*dot(n,relief)));
    }
    if (bay) {
        // The far shore is an uneven, narrow dark margin below the town.
        // Use lower contrast on the flanks, preserving the breaks in the
        // September cover and the bright roofs low on the western slope.
        float shore=smoothstep(390.f,808.f,-p.x)*(1.f-smoothstep(.73f,3.8f,h+.68f*cloud.y));
        float3 bank=mix(float3(.016,.021,.026),float3(.076,.068,.055),leaf.b);
        ground=mix(ground,bank,.92f*shore);
        float hill=smoothstep(2510.f,4369.f,-p.x);
        if (hill>0.f) {
            float2 axis=p.xz*float2(.0037,.0021);
            float4 landscape=habitat.sample(clampLinear,st,bias(-.91f));
            float patch=airNoise(axis*.61f)+.41f*airNoise(axis*2.87f)+.187f*airNoise(axis*5.94f);
            float roof=(1.f-smoothstep(.093f,.49f,landscape.r))*smoothstep(.29f,.639f,landscape.a);
            float open=1.f-smoothstep(.53f,.895f,landscape.r+.13f*(patch-.683f));
            float3 trees=mix(float3(.016,.039,.017),float3(.077,.109,.043),saturate(.98f*open));
            trees*=.41f+.79f*patch+.52f*(crown.b-.413f)+.21f*(clump.r-.45f);
            float3 farms=mix(trees,float3(.316,.287,.257),saturate(roof*(.65f+1.21f*fleck)));
            ground=mix(ground,farms,hill*(1.f-.58f*fade));
        }
    }
    ground=mix(ground,face,wall);
    float track=tint.y*(volcano ? .493f:1.f);
    ground=mix(ground,volcano ? float3(.108,.095,.082):float3(.206,.146,.074),.73*track);
    ground=mix(ground,float3(.034,.047,.042),tint.z);
    return mix(ground*clamp(.94f+fleck+.29f*(grain.r-.384f),.43f,1.68f),mountains,farMix);
}

// A glossy top to each cluster and a warm transmitted rim. Combine the
// smooth and pointed motifs at two scales, using filtered survey-space
// samples for the edges. There are no stochastic holes in the silhouettes.
static void islandFoliage(thread float3& base,thread float3& glow,thread float3& n,
                          float3 p,float3 v,float3 s,float d,float3 tint,float4 bunch,
                          float3 grain,float3 cloud,uint kind,texture2d<float> foliage) {
    // Keep the same shoot anchored to the branch as the camera circles it.
    // Filter each projection before blending. Deriving a UV from a blended
    // normal instead makes the veining swim as the crown changes detail.
    float3 w=n*n;
    w*=w;
    w/=max(.001f,dot(w,float3(1)));
    float3 q=p*.202f;
    float4 top=foliage.sample(basaltGrain,q.zx);
    float4 east=foliage.sample(basaltGrain,q.yz);
    float4 north=foliage.sample(basaltGrain,q.xy);
    float4 leaf=w.x*east+w.y*top+w.z*north;
    float3 tilt=w.x*float3(0,east.r-.5f,east.g-.5f)+w.y*float3(top.g-.5f,0,top.r-.5f)
               +w.z*float3(north.r-.5f,north.g-.5f,0);
    float near=1.f-smoothstep(65.f,364.f,d);
    float diffuse=smoothstep(-.5f,.71f,dot(n,s));
    float3 normal=normalize(n+tilt*(1.42f*near+.43f));
    float3 h=normalize(s+v+float3(0,1.e-5f,0));
    float shine=pow(saturate(dot(h,normal)),23.f);
    float rim=pow(1.f-saturate(dot(n,v)),2.57f);
    float transmitted=smoothstep(.14f,.95f,dot(-v,s));
    if (kind==0) {
        // The larger scale breaks up the silhouette wherever a single
        // leaf has become smaller than a pixel on a distant wall.
        float2 axis=float2(.842f*p.x+.538f*p.z,.842f*p.z-.538f*p.x)+p.y*float2(-.23f,.764f);
        float4 canopy=foliage.sample(basaltGrain,axis*.0467f);
        float broad=clamp(.88f+.934f*(canopy.b-.418f)+.337f*(bunch.g-.56f),.39f,1.49f);
        float layer=mix(broad,.844f*broad+.151f,near);
        float fresh=saturate(.68f*leaf.a+.417f*(canopy.a-.361f)+.357f*(bunch.r-.397f));
        float lit=clamp(1.f+1.464f*(leaf.b-.54f)+.228f*(cloud.b-.45f),.277f,1.69f);
        float3 stem=mix(float3(.623,.824,.812),float3(1.231,1.21,.883),fresh);
        float gold=saturate((tint.r-.224f)*2.61f);
        float3 cool=mix(float3(.89f,.923f,1.f),float3(.45f,.651f,.84f),gold);
        base*=stem*cool*layer*mix(1.f,lit,.52f+near*.48f);
        // Blue-green light reaches the underside of the higher sprays.
        // Keep their warm scattered tips separate from that soft fill.
        float tip=smoothstep(.493f,.891f,leaf.b)*smoothstep(.22f,.756f,leaf.a);
        base+=float3(.102,.14,.027)*tip*(.234f+.76f*diffuse)*near;
        glow*=.71f*layer*lit;
        glow+=float3(.008,.018,.012)*lit*near*(1.f-.56f*diffuse);
        glow+=float3(.049,.077,.024)*rim*tip*(.32f+.68f*transmitted);
    } else {
        // Actual folded blades already have a strong midrib in the mesh.
        normal=normalize(n+.412f*tilt);
        base*=float3(.922,1.,.977)*clamp(.999f+.57f*(leaf.b-.531f),.64f,1.282f);
    }
    float gloss=smoothstep(.103f,.845f,leaf.b);
    glow+=near*gloss*(rim*.187f+shine*.561f)*(.21f+.79f*diffuse)*float3(.158,.241,.11);
    n=normal;
}

// Rain caught in hollows in the forest trail. The brightest patches
// reflect the green lip of the canopy. Cut the pool by grade so the
// wet red earth on a bank never looks like a standing sheet of water.
static void forestTread(thread float3& base,thread float3& glow,thread float3& n,
                          float3 p,float3 v,float3 s,float d,float2 uv,float streak,
                          float4 fall,float3 grain,float3 cloud,texture2d<float> stone) {
    float2 q=p.xz;
    float3 chip=stone.sample(basaltGrain,q*3.215f).rgb;
    float3 gravel=stone.sample(basaltGrain,q*.84f).rgb;
    float3 shade=stone.sample(repeatLinear,q*.181f).rgb;
    float angle=saturate(dot(n,v));
    float flat=smoothstep(.985f,.998f,n.y);
    float a=abs(uv.x);
    float wheel=1.f-smoothstep(.069f,.38f,abs(abs(a-1.932f)-.74f));
    float margin=smoothstep(2.4f,4.26f,a+.59f*(shade.g-.382f));
    float ruts=streak*.26f+.74f*wheel;
    float rough=chip.g*.77f+gravel.r*.361f+grain.r*.18f-.625f;
    float level=shade.r*.68f+grain.g*.117f+.247f*cloud.b+.067f*gravel.b+.094f*ruts;
    float damp=smoothstep(.459f,.728f,level);
    float pool=smoothstep(.656f,.715f,level)*flat;
    float petal=smoothstep(.245f,.854f,fall.a)*(.021f+.67f*margin);
    float bristle=smoothstep(.64f,.88f,gravel.g+.34f*(chip.g-.481f));
    float3 loam=base*float3(.859f,.641f,.564f);
    loam*=clamp(1.13f+rough+.63f*(shade.g-.429f)-.265f*ruts,.44f,1.87f);
    loam*=1.f-.341f*damp-.219f*pool;
    loam=mix(loam,float3(.232,.191,.112),bristle*.61f);
    loam=mix(loam,mix(float3(.174,.083,.021),float3(.351,.239,.056),fall.b),petal);
    float fade=1.f-smoothstep(36.f,119.f,d);
    base=mix(base*float3(.881,.756,.712),loam,fade);
    float2 bump=(gravel.br-.478f)*.33f+(chip.gb-.511f)*.31f;
    n=normalize(n+float3(bump.x,0.f,bump.y)*fade*(.97f-.865f*pool));
    float facing=saturate(dot(reflect(-v,n),s));
    float sheen=pow(1.f-angle,3.f)*(.018f+.106f*damp+.617f*pool);
    float glint=pow(facing,42.f)*(.11f+.69f*damp);
    float3 sky=mix(float3(.07,.12,.063),float3(.586,.706,.851),smoothstep(.31f,.76f,fall.g));
    glow+=fade*(sky*sheen+float3(1.31,.97,.617)*glint);
}

// The same registered cover map shades the rim pavement, the white
// edge stripe and its shoulder. Cross the last tree line onto exposed
// cinders continuously. Project wear in survey metres so it follows a
// bend through the extra strips at a turnout without sliding in a replay.
// Island Time painted reaches (routes.py). Integrate paint over a pixel in
// road metres. Unlike narrow raised quads this preserves partial coverage
// on the long, oblique views from the pali and cannot fight the asphalt.
static float paintStripe(float x,float radius,float pixel) {
    float halfPixel=.5f*pixel;
    return saturate((min(radius,x+halfPixel)-max(-radius,x-halfPixel))/pixel);
}
static float3 islandPaint(float3 asphalt,uint style,float width,float2 uv,float wear) {
    float2 footprint=max(float2(.001f),fwidth(uv));
    float edge=width-.24f;
    float sides=paintStripe(uv.x-edge,.061f,footprint.x)+paintStripe(uv.x+edge,.061f,footprint.x);
    float middle=0.f;
    if (style==41u) {
        middle=paintStripe(uv.x-.107f,.054f,footprint.x)+paintStripe(uv.x+.107f,.054f,footprint.x);
    } else if (style>=42u) {
        float period=style==42u ? 11.f:12.2f;
        float length=style==42u ? 3.4f:3.07f;
        // Integral of the periodic dash over the full depth of one pixel.
        float start=fract((uv.y-1.2f)/period)*period;
        float2 ends=start+float2(-.5f,.5f)*footprint.y;
        float2 turns=floor(ends/period);
        float2 coverage=turns*length+clamp(ends-turns*period,0.f,length);
        middle=paintStripe(uv.x,.067f,footprint.x)*saturate((coverage.y-coverage.x)/footprint.y);
    }
    return asphalt*(1.f-saturate(sides+middle))
         + wear*(sides*float3(.895f,.834f,.71f)+middle*float3(1.f,.582f,.057f));
}

static float3 islandPavement(float3 c, float3 p, float edge, float d, float3 grain,
                      float3 cloud, float4 fall, float streak, float speck, uint material,
                      texture2d<float> habitat) {
    float2 st=p.xz/(10.f*float(habitat.get_width()))+.5f;
    float2 grove=habitat.sample(clampLinear,st).rg;
    float sheltered=smoothstep(.29f,.828f,grove.x+.31f*grove.y);
    float light=smoothstep(.224f,.796f,fall.g+.42f*(cloud.g-.47f));
    float shade=1.f-sheltered*(.083f+.305f*smoothstep(29.f,91.f,d))*(1.19f-.64f*light);
    float close=1.f-smoothstep(29.f,84.f,d);
    float edgeGrit=smoothstep(3.87f,4.68f,edge+.28f*(grain.r-.47f)+.42f*(cloud.r-.52f));
    float abrasion=smoothstep(.531f,.849f,.33f*speck+.47f*grain.b+.38f*cloud.g);
    if (material==16) {
        c*=float3(.946f,.879f,.843f)*(1.f-.27f*close*abrasion);
        c=mix(c,float3(.144f,.122f,.086f),edgeGrit*.249f);
    } else {
        float tire=1.f-smoothstep(.129f,.48f,abs(abs(edge-2.216f)-.83f));
        float patch=(grain.b-.48f)*.48f+(speck-.47f)*.59f+(cloud.g-.432f)*.24f;
        c*=mix(float3(.776f,.874f,.823f),float3(.534f,.693f,.735f),sheltered);
        c*=max(.342f,1.f+patch*(.67f+edgeGrit)-.152f*tire*(.67f+.71f*streak));
        float3 grit=mix(float3(.071f,.057f,.051f),float3(.212f,.128f,.051f),sheltered*light);
        c=mix(c,grit,(.39f+abrasion*.334f)*edgeGrit);
    }
    return c*shade;
}

// The trace across the frozen lake is a worn part of the flow itself.
// Match the surrounding cooling joints, then lighten only the worn centre.
// Forest approaches stay earthy, with a separate granular cinder shoulder.
static float3 cinderPath(float3 p,thread float3& n,float d,float a,float3 grain,float3 cloud,
                          float3 base,bool edge,texture2d<float> lava) {
    float2 q=(p.xz+float2(5129,7150))/float2(942,494);
    float lake=(1.f-smoothstep(.816f,1.12f,dot(q,q)))*(1.f-smoothstep(433.f,448.f,p.y));
    float marks=cloud.b-.49f+.684f*(grain.g-.5f);
    float wear=1.f-smoothstep(.34f,1.721f,a+.946f*marks);
    float ash=volcanicRelief(p,n,d,.381f+lake*.611f,lava);
    float3 soil=mix(base*float3(.47f,.44f,.43f),float3(.083,.073,.068),saturate(.806f-wear*.673f+marks));
    float3 trace=mix(float3(.072,.068,.071),float3(.184,.176,.168),saturate(wear+.713f*marks));
    if (edge) trace=float3(.073,.068,.071);
    return mix(soil,trace,lake)*ash*max(.39f,.967f+marks*.732f);
}

// Signed pool coordinates are in metres at ʻAkaka and scaled at Kahūnā.
// Distort the advancing fronts with a slower recirculating eddy. All the
// way to the margin, highlights share the depth of the underlying water.
static float3 plungePool(float2 st,float t,float3 grain,float3 stream,texture2d<float> stone) {
    float r=length(st);
    float2 v=st/max(1.2f,r);
    float2 side=float2(-v.y,v.x);
    float2 shift=stone.sample(basaltGrain,st*.068f+float2(.006f,-.013f)*t).br-.5f;
    float2 bend=st+2.41f*shift;
    float radius=length(bend)+.389f*sin(dot(st,float2(.49f,.317f))+.483f*t)+.554f*shift.g;
    float2 sweep=st+shift*.873f+side*(.415f*sin(.86f*t+.28f*radius));
    float3 surf=stone.sample(basaltGrain,sweep*.274f-v*float2(1.29f,.77f)-.09f*t).rgb;
    float crest=sin(radius*1.61f-t*4.1f+3.12f*surf.g+.45f*sin(.49f*t+radius*.351f));
    float ripple=.5f+.5f*crest;
    float bubbles=.61f*(surf.b-.45f)+.87f*(grain.g-.426f)+.19f*(ripple-.5f);
    float head=1.f-smoothstep(3.98f,10.177f,radius+1.68f*bubbles);
    float spray=smoothstep(.29f,.742f,bubbles+.94f*head);
    float wash=smoothstep(.175f,.39f,bubbles+.24f*ripple-.137f);
    wash*=1.f-smoothstep(6.31f,17.68f,radius);
    float3 water=mix(float3(.003,.004,.007),float3(.012,.018,.027),saturate(.751f-r*.041f+.38f*bubbles));
    water+=.011f*stream.bgr;
    water+=float3(.003,.011,.012)*smoothstep(.35f,.69f,grain.g+.111f*crest);
    water+=float3(.019,.028,.034)*pow(ripple,5.f)*(.41f+.83f*surf.r)*(1.f-smoothstep(8.f,21.f,r));
    float3 white=float3(.916,.985,1.074)*(.786f+.714f*bubbles+.51f*head);
    return mix(water,white,saturate(spray+.077f*wash+.094f*head));
}

// t is the elapsed fraction of a fall, rather than its height. The threads
// accelerate towards the pool without shrinking the texture on the banks.
static float3 cascadeColor(uint k,float2 uv,float3 p,float3 grain,float t,texture2d<float> stone) {
    if (k==26) {
        float drop=p.x<-620.f ? 5.243f:3.832f;
        float2 flow=float2(uv.x*.17f+p.z*.16f,uv.y-t/drop);
        float3 filament=stone.sample(repeatLinear,flow*float2(.24f,5.63f)).rgb;
        float3 spray=stone.sample(repeatLinear,flow*float2(.79f,14.31f)+.076f*filament.rg).rgb;
        float fingers=airNoise(flow*float2(5.f,36.f));
        float body=saturate(.45f+1.31f*(filament.r-.48f)+1.13f*(spray.g-.51f)+.89f*(fingers-.5));
        float light=uv.x<1.01 ? .67f : .43f+.78f*airNoise(float2(uv.x*.28f,flow.y*12.f));
        float3 jet=mix(float3(.137,.188,.281),float3(1.63,1.697,1.72),body)*light;
        float foot=smoothstep(.946f,1.f,uv.y+.031f*(fingers-.49f));
        return mix(jet,float3(.931,1.001,1.07)*(.55f+.83f*body),foot);
    }
    if (k==28) {
        float churn=.5f+.5f*sin(3.81f*t+uv.x*1.37f+uv.y*2.39f);
        return float3(.967f,1.026f,1.073f)*(.46f+.473f*churn+.316f*grain.g+.121f*uv.y);
    }
    return float3(0.f);
}

// Long patches of rough and smooth water below the pali. A small wave
// covers less than one pixel from 600 m up. Sample the swept wave groups
// in metres, allowing the mip filter to integrate across the horizon.
static float3 seaFromAbove(float3 p, float3 view, float3 sun, float d, float t,
                           float3 sea, texture2d<float> stone) {
    float span=smoothstep(188.f,1050.f,d)*smoothstep(.004f,.046f,view.y);
    if (span<.001f) return sea;
    float2 q=float2(.922f*p.x-.387f*p.z,.387f*p.x+.922f*p.z);
    float2 drift=t*float2(-.36f,.74f);
    float3 front=stone.sample(basaltGrain,(q+drift)*float2(.000246f,.000567f)).rgb;
    float2 wave=q+358.f*(front.rg-.445f);
    float3 rill=stone.sample(basaltGrain,(wave+drift*1.28f)*float2(.00128f,.00432f)).rgb;
    float3 chop=stone.sample(basaltGrain,(q+drift*1.39f+15.7f*rill.gr)*float2(.00413f,.021f)).rgb;
    float3 squall=stone.sample(basaltGrain,(p.xz+.83f*drift)*float2(.00037,.00042)).rgb;
    float scud=.654f*front.b+.438f*squall.r+.16f*(rill.g-.47f);
    float rough=smoothstep(.344f,.676f,scud);
    float roll=clamp(1.f+2.11f*(front.g-.435f)+1.12f*(squall.b-.441f)+.84f*(rill.b-.443f),.406f,1.62f);
    float rim=smoothstep(.461f,.691f,.61f*chop.g+.48f*rill.r+.089f*(squall.b-.5f));
    float sparkle=.061f+.352f*pow(saturate(dot(normalize(float3(-view.x,.36f,-view.z)),sun)),6.f);
    float3 deep=sea*roll*float3(.836f,.978f,1.021f);
    float3 sky=float3(.502f,.621f,.674f)*(.058f+.25f*rough)*(.46f+rim);
    float3 light=mix(float3(.78,.885,.997),float3(1.13,.989,.798),sparkle);
    return mix(sea,deep+sky+light*rim*rim*sparkle,span*.642f);
}

// The whitewater follows a signed distance to the actual cliff in metres.
// Two incoming swells break in separate pockets. Leave open sections of
// blue water and vary the length of wash around protruding shelves.
static float3 coastalLight(float3 p,float offshore,float3 grain,float t,float dist,float3 sea,
                           texture2d<float> stone) {
    if (offshore>155.f || dist>12000.f) return sea;
    float2 q=p.xz-float2(8960,7168);
    float2 wind=float2(.427,.904);
    float2 shore=float2(dot(q,wind.yx*float2(1,-1)),dot(q,wind));
    float swell=airNoise(shore*.022f+float2(t*.038,t*.061));
    float2 drift=float2(.017,.059)*t;
    float3 lace=stone.sample(repeatLinear,shore*float2(.068,.111)+drift).rgb;
    float3 fleck=stone.sample(repeatLinear,shore*float2(.193,.314)-drift*1.27+.116*lace.rg).rgb;
    float distance=max(0.f,offshore);
    float wash=.52+.26*sin(shore.x*.031+1.2f*swell-t*.41)+.19*sin(.106*shore.x-t*.24);
    float pulse=sin(shore.y*.35+t*1.37+3.2*swell+lace.g*.83);
    float crest=pow(saturate(.5+.5*pulse),4.6f)*smoothstep(.16,.56,swell);
    float fringe=1.-smoothstep(0.f,5.3f+13.2f*wash+8.7f*swell,distance);
    float width=1.-smoothstep(0.f,28.f+28.f*swell,distance);
    float foam=saturate(.91*fringe+.59*width*crest+.27*width*wash);
    float sparkle=.81*(lace.g-.5)+.91*(fleck.r-.52)+.47*(grain.r-.5);
    foam=smoothstep(.224,.811,foam+sparkle*.94f)*saturate(3.4f*width);
    float3 shallow=mix(float3(.009,.078,.178),float3(.019,.345,.397),.14+.53*width+.24*swell);
    float3 brine=mix(sea,shallow*(.53+.68*lace.b+.336*crest),.71*(1.-smoothstep(14.,139.,distance)));
    float3 surf=mix(float3(.41,.717,.745),float3(1.31,1.47,1.56),
                    saturate(.28+.52*fringe+.36*crest+1.12*sparkle));
    return mix(sea,mix(brine,surf,foam),1.-smoothstep(5270.,12000.,dist));
}
