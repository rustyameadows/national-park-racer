// High Sierra. In every district heights here are local, in metres.
// The same sky lights distant granite, water and the seam at the far grid.
static inline float3 sierraSky(float3 r, constant Frame& f) {
    bool pass=f.race.x==-29.f;
    float h=max(0.f,r.y), sun=saturate(dot(r,f.sun.xyz));
    float3 blue=pass ? float3(.032,.166,.432):float3(.046,.222,.512);
    float3 edge=mix(float3(.552,.774,1.01),float3(1.167,1.078,.869),pow(sun,4.82f));
    float3 sky=mix(edge,blue,smoothstep(-.095f,pass ? .412f:.522f,h));
    // Cumulus above the high ridgeline, stretched into intermittent shelves
    // towards the western horizon. Slow the advection at the lower bank.
    float2 drift=float2(.0021f,.00089f)*f.clock.x;
    float2 st=r.xz*float2(1.76,2.31)/(h+.321f)+drift;
    float pool=airNoise(st)*.58f+airNoise(st*2.63f)*.265f+airNoise(st*6.1f)*.155f;
    float2 arc=r.xz*float2(4.41,7.16)/(h+.486f)+drift*2.25f+.816f*pool;
    float form=.524f*airNoise(arc)+.264f*airNoise(arc*2.46f)+.124f*airNoise(arc*5.719f)
              +.057f*airNoise(arc*12.773f)+.031f*airNoise(arc*27.92f);
    float stack=pool*.32f+form*.68f;
    float roll=airNoise(arc-f.sun.xz*.41f)-form;
    float3 white=mix(float3(.422,.546,.718),float3(1.27,1.22,1.139),
                     smoothstep(.484f,.741f,form+.093f*h+.059f*sun-.34f*roll));
    float opacity=smoothstep(.518f,.704f,stack)*smoothstep(.003f,.172f,h);
    sky=mix(sky,white,.94f*opacity);
    return sky+float3(1.28,.878,.53)*pow(sun,83.f)+float3(12,9,7)*smoothstep(.99981f,.99995f,sun);
}

static inline float3 sierraAir(float3 c,float d,float3 ray,constant Frame& f) {
    float3 p=f.eye.xyz+ray*d;
    bool pass=f.race.x==-29.f,canyon=f.race.x==-28.f;
    float sun=pow(saturate(dot(ray,f.sun.xyz)),5.f);
    float low=1.f-smoothstep(-190.f,937.f,p.y);
    float3 high=float3(.294,.529,.793),valley=float3(.076,.168,.306);
    float3 mist=mix(valley,high,smoothstep(1100.f,13910.f,d));
    mist=mix(mist,float3(.958,.812,.632),.477f*sun);
    float density=(pass ? .000082f:.000106f)+low*(canyon ? .000113f:.000053f)+sun*.000049f;
    if (!pass && !canyon) density+=.00026f*(1.f-smoothstep(234.f,976.f,d));
    c=mix(c,mist,1.f-exp2(-d*density));
    if (d>10000.f) {
        float4 bounds=canyon ? float4(-30720,-20480,32768,32768):
                     (pass ? float4(-32768,-32768,26624,32768):float4(-32768,-32768,32768,32768));
        float2 gap=min(p.xz-bounds.xy,bounds.zw-p.xz);
        float fade=max(1.f-smoothstep(73.f,4352.f,min(gap.x,gap.y)),smoothstep(15400.f,33700.f,d));
        c=mix(c,sierraSky(ray,f),fade);
    }
    return c;
}

// Joint systems use the same coordinates on the 2 m insets, 16 m hills,
// distant grid and nearby broken slabs. Filter the seams across pixels.
static inline float3 sierraGranite(float3 p,thread float3& n,float d,float zone,
    texture2d<float> stone,float3 grain,float3 cloud) {
    float2 axis=zone==-28.f ? float2(.56,-.829f):float2(.817,.577);
    float2 crossAxis=float2(-axis.y,axis.x);
    float along=dot(p.xz,axis),across=dot(p.xz,crossAxis);
    float2 st=float2(along+.526f*across,p.y-.118f*across);
    float3 band=stone.sample(repeatLinear,st*float2(.0093,.0036)).rgb;
    float3 slab=stone.sample(repeatLinear,st*float2(.0347,.0139)+band.gr*.066f).rgb;
    float steep=1.f-smoothstep(.317f,.862f,n.y);
    // Granite fractures follow two discontinuous joint sets. A coarse
    // displacement field varies the spacing and rotates each outcrop.
    // Contours of the displaced field avoid a repeated rectangular grid.
    float3 fold=stone.sample(repeatLinear,(p.xz+float2(.41,-.74)*p.y)*.00291f).rgb;
    float2 drift=st+float2(61,78)*(fold.rb-.5f)+float2(8,10)*(band.bg-.5f);
    float2 u=float2(drift.x+.179f*drift.y,drift.y-.302f*drift.x);
    float2 split=stone.sample(repeatLinear,u*float2(.0108,.0072)+.019f*slab.gb).gr-.508f;
    float2 width=max(fwidth(split),float2(.00042f));
    float2 seam=(1.f-smoothstep(.002f+width*.12f,.015f+width*.53f,abs(split)))
                *(1.f-smoothstep(.015f,.132f,width));
    float2 unbroken=smoothstep(float2(.432f),float2(.65f),float2(band.r,fold.g)+.37f*(slab.bg-.51f));
    float shadow=dot(seam*unbroken,float2(.41f,.325f))*(1.f-smoothstep(125.f,700.f,d));
    float seep=smoothstep(.451f,.765f,.62f*slab.b+.493f*band.g+.172f*(cloud.r-.512f));
    float damp=steep*seep;
    float3 warm=zone==-29.f ? float3(.456,.395,.323):float3(.48,.351,.248);
    float3 cool=zone==-29.f ? float3(.303,.314,.369):float3(.279,.279,.306);
    float3 rock=mix(cool,warm,smoothstep(.284f,.66f,band.r+.296f*(slab.g-.46f)));
    rock*=mix(float3(1.f),float3(.467,.516,.552),damp);
    rock*=clamp(.537f+.54f*slab.g+.387f*cloud.g+.48f*(grain.g-.51f)-shadow,.24f,1.48f);
    float grains=smoothstep(.566f,.804f,grain.b+.273f*cloud.g);
    rock+=float3(.067,.059,.053)*grains*(1.f-smoothstep(10.f,92.f,d));
    float3 cut=float3(slab.r-.48f,cloud.r-.48f,band.g-.5f);
    n=normalize(n+cut*(.137f+.251f*steep)+.11f*(grain-.49f));
    return rock;
}

// Crown cover and near-infrared response separate forest from meadow.
// Outside the photographed basin, elevation and slope carry the transition.
static inline float3 sierraGround(float3 p,thread float3& n,float d,float3 tint,float3 grain,float3 cloud,
        float zone,texture2d<float> stone,texture2d<float> habitat,texture2d<float> canopy,
        texture2d<float> flanks,float3 sun,thread float& light) {
    bool pass=zone==-29.f,seq=zone==-27.f;
    float h=p.y+(pass ? 3000.f:seq ? 2050.f:1730.f);
    float2 st=.5f+p.xz/16384.f;
    float valid=1.f-smoothstep(.454f,.5f,max(abs(st.x-.5f),abs(st.y-.5f)));
    float4 field=habitat.sample(clampLinear,st), cut=flanks.sample(clampLinear,st);
    float2 slope=cut.rg*2.f-1.f;
    float3 hill=float3(slope.x,sqrt(max(.012f,1.f-dot(slope,slope))),slope.y);
    n=normalize(mix(n,hill,.883f*valid*smoothstep(101.f,479.f,d)));
    light=mix(1.f,mix(.121f,1.f,mix(cut.a,cut.b,smoothstep(.22f,.411f,sun.y))),
              valid*smoothstep(32.f,120.f,d));
    float2 q=p.xz+p.y*float2(-.37,.316);
    float4 seed=canopy.sample(repeatLinear,q*.0108f);
    float4 grass=canopy.sample(repeatLinear,q*.107f+.071f*seed.rb);
    float3 range=stone.sample(repeatLinear,q*.00234f).rgb;
    float patch=(seed.r-.5f)*.669f+(grass.g-.5f)*.272f+(range.b-.5f)*.769f;
    float high=smoothstep(2840.f,3410.f,h+193.f*patch);
    float plain=smoothstep(.643f,.957f,n.y);
    float forest=(1.f-high)*plain;
    float cover=mix(.81f*forest,field.r,valid);
    float crowns=mix(.734f*forest,field.a,valid);
    float wet=valid*smoothstep(.28f,.548f,field.b);
    float green=saturate(cover+.459f*patch+.17f*tint.x);
    float tall=smoothstep(.066f,.714f,crowns+.367f*patch);
    float sunlit=mix(.53f-.22f*forest,field.g,valid);
    float value=clamp(.726f+.731f*sunlit+.29f*patch,.575f,1.404f);
    float3 gold=pass ? float3(.421,.311,.107):float3(.326,.216,.094);
    float3 leaf=mix(float3(.117,.171,.041),float3(.192,.326,.066),smoothstep(.286f,.816f,grass.b));
    float3 grassland=mix(gold,leaf,saturate(green*.914f+wet*.127f+.337f*patch+.119f*(1.f-high)));
    float3 floorColor=seq ? float3(.201,.109,.057):float3(.163,.121,.067);
    floorColor=mix(floorColor,leaf*.772f,smoothstep(.516f,.891f,green+.12f*cloud.r)*.525f);
    float3 pine=mix(float3(.026,.055,.037),float3(.092,.136,.066),smoothstep(.211f,.803f,seed.g+.43f*patch));
    float3 land=mix(grassland,mix(floorColor,pine,smoothstep(121.f,409.f,d)),tall);
    land*=value*clamp(.715f+.518f*cloud.r+.572f*(grain.r-.41f)+.331f*(grass.g-.451f),.489f,1.47f);
    float gravel=1.f-smoothstep(.025f,.295f,cover+.18f*patch);
    float exposed=max(max(1.f-plain,gravel*(.762f+.182f*high)),.73f*high);
    float talus=smoothstep(2976.f,3270.f,h+149.f*patch+315.f*(1.f-plain));
    if (pass) exposed=max(exposed,talus*.966f);
    float rock=smoothstep(.117f,.849f,exposed+.31f*patch+.312f*(cloud.b-.468f));
    float3 face=n;
    float3 granite=sierraGranite(p,face,d,zone,stone,grain,cloud);
    granite*=clamp(.644f+.501f*sunlit+.345f*(range.r-.42f),.57f,1.27f);
    // Small late snowfields held on the high, shaded shoulders. Keep
    // travelled surfaces clear in fair weather. Snowfall has its own pass.
    float cold=h+161.f*n.z-92.f*n.x+237.f*patch+77.f*(grain.r-.5f);
    float ice=smoothstep(3515.f,3780.f,cold)*smoothstep(.492f,.841f,n.y);
    float3 base=mix(land,granite,rock);
    base=mix(base,float3(.823,.898,.976)*(.83f+.254f*range.b),ice);
    n=normalize(mix(n,face,rock)+float3(grain.x-.45f,0,grain.z-.45f)*.184f*(1.f-rock));
    return base;
}

static inline float3 sierraBark(float3 color,float2 uv,uint k,float d,thread float3& n,texture2d<float> stone) {
    bool down=k==51;
    float2 q=down ? float2(uv.y*2.37f,uv.x):uv;
    if (k==52) {
        float3 sap=stone.sample(repeatLinear,q*float2(.573f,.158f)).rgb;
        float2 ring=float2(q.x*.81f,q.y-1.13f);
        float t=length(ring)*5.8f+.49f*sap.g;
        float wear=1.f-smoothstep(.124f,.56f,fwidth(t));
        float ink=.5f+.5f*cos(t*6.283185f);
        return color*clamp(.683f+.719f*sap.r+.126f*wear*(ink-.47f),.54f,1.53f);
    }
    float3 broad=stone.sample(repeatLinear,q*float2(.395f,.048f)).rgb;
    float2 threadUV=q*float2(3.41,.17)+.44f*broad.rg;
    float3 fibres=stone.sample(repeatLinear,threadUV).rgb;
    float3 hair=stone.sample(repeatLinear,threadUV*float2(4.8f,3.77f)+.389f*fibres.rg).rgb;
    float fissure=1.f-smoothstep(.31f,.584f,fibres.g+.33f*(broad.g-.48f));
    float rough=clamp(.743f+.57f*broad.r+.35f*(hair.g-.45f)+.321f*(fibres.r-.43f)-.466f*fissure,.235f,1.45f);
    float3 tangent=down ? float3(.971f,0,-.24f):float3(n.z,0,-n.x);
    n=normalize(n+tangent*(.27f*(hair.g-.5f)+.46f*(fibres.r-.51f))*(1.f-smoothstep(12.f,79.f,d)));
    if (down) color=mix(color,float3(.577,.554,.526),.48f*smoothstep(.06f,.81f,n.y+.34f));
    return color*rough*mix(float3(1.193,1.05,.815),float3(.713,.787,.87),fissure);
}

// Flow follows the surveyed centreline. Each span resets its along-channel
// coordinate at a multiple of 256 m. All longitudinal repeats divide 256.
static inline float3 sierraFlow(float3 p,float2 uv,float3 v,float3 tint,float d,constant Frame& f,texture2d<float> stone,
                               thread float3& n,thread float3& emit) {
    float steep=1.f-smoothstep(.753f,.989f,abs(n.y));
    float2 along=uv*float2(.41f,.125f)-float2(.013f,.194f)*f.clock.x;
    float2 curl=stone.sample(repeatLinear,p.xz*.065f).rg-.5f;
    float3 current=stone.sample(repeatLinear,along+curl*.39f).rgb;
    float3 riffle=stone.sample(repeatLinear,along*3.f+.317f*current.br+float2(.027,.19)*f.clock.x).rgb;
    float rapids=1.f-smoothstep(19.f,37.f,distance(p.xz,float2(1525,1032)));
    if (f.race.x!=-28.f) rapids=0.f;
    float white=smoothstep(.626f,.829f,current.g+.364f*(riffle.b-.49f)+.152f*steep+.123f*rapids);
    float shallow=smoothstep(.414f,.97f,abs(uv.x)+.16f*curl.y);
    float3 flow=mix(float3(.012,.104,.106),tint*.325f,shallow);
    float close=1.f-smoothstep(29.f,159.f,d);
    n=normalize(float3(.534f*n.x,.66f+abs(n.y),.534f*n.z)+float3(current.g-.482f,0,riffle.b-.572f)*(.15f+.41f*close));
    float3 ray=reflect(-v,n);
    float edge=pow(1.f-saturate(dot(v,n)),3.54f);
    float3 reflected=mix(float3(.036,.132,.154),sierraSky(ray,f),smoothstep(.035f,.324f,ray.y));
    float3 whitewater=float3(.651,.812,.807);
    float froth=saturate(white*(.44f+.34f*shallow+.13f*rapids)+.14f*steep);
    if (rapids>0.f) {
        // The NHD centreline skirts the pool. Use the fitted impact and
        // shade from both granite walls, independent of the camera bearing.
        float2 hit=p.xz-float2(1524.67,1037.18);
        float2 wave=hit*float2(.837f,1.f)+curl*.762f;
        float impact=length(wave);
        float fan=1.f-smoothstep(2.54f,7.98f,impact+2.13f*(current.r-.476f)+.97f*riffle.r);
        float jet=steep*(1.f-smoothstep(1.9f,4.19f,abs(hit.x+.76f)+.616f*riffle.b));
        float2 stripes=float2(p.x*.86f,p.y*.153f+.852f*f.clock.x);
        float3 trail=stone.sample(repeatLinear,stripes+curl*.238f).rgb;
        float3 breaking=stone.sample(repeatLinear,stripes*float2(3.8,2.34)+.13f*trail.bg).rgb;
        float air=smoothstep(.315f,.786f,.67f*trail.g+.354f*breaking.b+.254f*current.g);
        float veil=.496f+.39f*air+.139f*riffle.b;
        float ring=.5f+.5f*cos(impact*4.12f-6.32f*f.clock.x+5.1f*current.b);
        float ripples=ring*ring*(1.f-smoothstep(2.f,13.f,impact));
        float bubbles=smoothstep(.421f,.78f,.686f*current.r+.44f*riffle.g+.27f*ripples);
        float spray=max(veil*jet,saturate(fan*(.43f+.47f*air+.315f*bubbles)+.28f*ripples*bubbles));
        float surfaceBand=1.f-smoothstep(.35f,2.1f,p.y+242.76f);
        float active=1.f-smoothstep(8.f,17.f,impact);
        froth=mix(froth,max(spray,.11f*froth+.043f*bubbles+.117f*ripples),rapids);
        // A low reflection of the dark walls instead of the bright open sky.
        float3 wall=mix(float3(.043,.061,.057),float3(.218,.217,.193),
                        smoothstep(.487f,.814f,current.g+.361f*(riffle.b-.45f)));
        flow=mix(flow,float3(.007,.033,.028),rapids*surfaceBand);
        reflected=mix(reflected,wall,rapids*(.887f+.099f*active));
        whitewater=mix(whitewater,float3(.79,.853,.94)*(.823f+.19f*air),rapids);
    }
    emit=reflected*(.113f+.56f*edge)*(1.f-froth)+(.133f+.122f*rapids)*whitewater*froth;
    return mix(flow*(.64f+.727f*riffle.b),whitewater,froth);
}
