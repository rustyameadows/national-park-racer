#pragma once
// The desert has a high blue sky and a much longer view than the eastern
// woods. Retain the cut in the limestone escarpment 23.5 km from Sotol.
static inline float3 bendSky(float3 ray,constant Frame& f) {
    float h=max(0.f,ray.y);
    float front=saturate(dot(ray,f.sun.xyz));
    float glow=pow(front,7.f);
    float3 horizon=mix(float3(.517,.694,.915),float3(1.233,1.019,.713),glow);
    float3 blue=mix(float3(.078,.317,.694),float3(.023,.127,.361),smoothstep(.16f,.91f,h));
    float3 sky=mix(horizon,blue,smoothstep(-.088f,.375f,h));
    float2 plane=ray.xz/(.112f+h)*float2(1.33,2.63)+float2(.00198,-.00113)*f.clock.x;
    float cloud=airNoise(plane)*.478f+airNoise(plane*2.13f)*.237f+airNoise(plane*4.81f)*.124f+
                airNoise(plane*11.93f)*.084f+airNoise(plane*24.511f)*.05f+airNoise(plane*57.03f)*.027f;
    float edge=smoothstep(.558f,.678f,cloud)*smoothstep(.015f,.179f,h);
    float3 rim=mix(float3(.79,.813,.909),float3(1.73,1.56,1.233),smoothstep(.565f,.67f,cloud));
    sky=mix(sky,rim,.84f*edge);
    return sky+float3(1.09,.692,.341)*pow(front,43.f)+float3(14.4,10.3,5.8)*smoothstep(.99954f,.99982f,front);
}

static inline float3 bendAir(float3 c,float distance,float3 ray,constant Frame& f) {
    float facing=saturate(dot(ray,f.sun.xyz));
    float3 vapor=mix(float3(.172,.296,.577),float3(.817,.587,.417),pow(facing,5.3f));
    vapor=mix(vapor,float3(.439,.592,.832),smoothstep(3000.f,23400.f,distance)*.692f);
    float fog=1.f-exp2(-distance*(.000049f+.000027f*pow(facing,2.f)));
    c=mix(c,vapor,fog);
    if (distance>24250.f) c=mix(c,bendSky(ray,f),smoothstep(24250.f,31000.f,distance));
    return c;
}

// Blend three independent, survey-anchored projections. Rotating a single
// set of UVs with the interpolated normal stretches the limestone and
// selects the wrong mip levels as the surface changes detail.
static inline float3 bendStrata(texture2d<float> stone,float3 p,float3 w) {
    return stone.sample(repeatLinear,p.zy).rgb*w.x+stone.sample(repeatLinear,p.xz).rgb*w.y+
           stone.sample(repeatLinear,p.xy).rgb*w.z;
}

static inline float3 bendRock(float3 p,thread float3& n,float d,float3 tint,float3 grain,float3 dust,
                              texture2d<float> stone,texture2d<float> habitat,texture2d<float> prairie) {
    float3 w=n*n;
    w*=w;
    w/=max(.01f,w.x+w.y+w.z);
    float3 ledge=bendStrata(stone,p*float3(.0049,.0181,.0049),w);
    float3 flake=bendStrata(stone,p*float3(.046,.108,.046),w);
    float3 run=bendStrata(stone,p*float3(.0202,.0036,.0202),w);
    float2 plain=p.xz+float2(.482,-.39)*p.y;
    float mesa=airNoise(plain*.00161f);
    float wash=airNoise(plain*.0117f);
    float gravel=airNoise(plain*.0853f);
    float patch=.46f*mesa+.32f*wash+.22f*gravel;
    float heat=saturate(.52f+1.69f*(patch-.5f)+.41f*(ledge.b-.5f));
    float high=smoothstep(391.f,804.f,p.y+124.f*(mesa-.5f));
    float west=1.f-smoothstep(-26500.f,-16400.f,p.x);
    float east=smoothstep(23000.f,30000.f,p.x);
    float limestone=max(west,east);
    float tuff=1.f-smoothstep(315.f,2550.f,length((p.xz-float2(-20850,10440))*float2(.83,1.6)));
    // Red and near-infrared separate vegetated washes from exposed
    // alluvium. Fade at the edge of the 73.728 × 32.768 km survey.
    float2 st=p.xz/float2(73728,32768)+.5f;
    float4 land=habitat.sample(clampLinear,st);
    float2 border=abs(st-.5f);
    float weight=1.f-smoothstep(.475f,.50f,max(border.x,border.y));
    land=mix(float4(.1f+.365f*high,.55f,.44f,.49f),land,weight);
    heat=saturate(heat+.522f*(land.g-.528f)-.47f*(land.a-.486f));
    float3 loam=mix(float3(.281,.126,.061),float3(.678,.435,.214),heat);
    float3 caliche=mix(float3(.389,.224,.126),float3(.777,.587,.404),heat);
    float3 lava=mix(float3(.163,.071,.058),float3(.411,.204,.123),heat);
    float3 base=mix(loam,caliche,limestone*.62f);
    base=mix(base,lava,high*.73f);
    base=mix(base,float3(.758,.597,.419),.79f*tuff);
    // Keep the scrub and riparian cover at grazing angles. Green is
    // measured at 8 m and cannot resolve individual leaves on the cliff.
    float slope=n.y+.113f*(ledge.r-.47f)+.089f*(flake.b-.46f);
    float steep=1.f-smoothstep(.611f,.948f,slope);
    float crown=mix(land.r,tint.x,.27f*(1.f-smoothstep(42.f,196.f,d)));
    float fertile=saturate(crown*1.15f+.167f*high);
    float brush=.55f*gravel+.55f*flake.r+.58f*ledge.g+.37f*wash+.28f*dust.r;
    float leaves=smoothstep(1.28f,1.65f,brush+.535f*fertile);
    float3 shrub=mix(float3(.264,.211,.065),float3(.052,.101,.048),saturate(fertile*1.5f));
    float3 soil=mix(base,shrub,leaves*.808f);
    base=mix(soil,shrub,mix(.045f,.54f,fertile*fertile));
    float4 broad=prairie.sample(repeatLinear,p.xz*.01061f);
    float2 spin=float2(.797*p.x+.604*p.z,.797*p.z-.604*p.x);
    float4 fine=prairie.sample(repeatLinear,spin*.02271f);
    float shrubs=clamp((.51f+fertile*.733f)+.911f*(patch-.55f),.18f,1.03f);
    float plant=saturate((broad.r+.705f*fine.r)*shrubs);
    float3 brushColor=mix(float3(.207,.184,.072),float3(.034,.083,.049),saturate(fertile*1.52f));
    float3 clump=brushColor*(.226f+1.27f*broad.g+.72f*(fine.g-.524f));
    float turf=1.f-smoothstep(.018f,.87f,tint.y);
    float hill=smoothstep(.64f,.938f,n.y)*turf;
    float3 gritColor=base*(1.f-.63f*saturate(broad.b+fine.b*.67f)*shrubs);
    gritColor=mix(gritColor,clump,plant);
    float tuft=saturate((broad.a+.78f*fine.a)*(.38f+fertile));
    gritColor+=tuft*float3(.24,.176,.062);
    base=mix(base,gritColor,hill);
    base=mix(base,base*float3(.55,.736,.758),smoothstep(.26f,.684f,land.r)*.89f);
    // Tilt coarse strata through the escarpment. Fine seams fade across
    // one pixel. Differential erosion and vertical streaks break the beds.
    float h=p.y+dot(p.xz,float2(.037,-.013))+2.43f*wash+.56f*flake.r;
    float stack=airNoise(float2(.0271,.0081)*h);
    float seam=airNoise(float2(.138,.029)*h);
    float coarse=airNoise(p.xz*.032f+.0018f*p.y);
    float rill=abs(.37f*coarse+.63f*run.b-.47f);
    float dark=1.f-smoothstep(.021f,.097f,rill);
    float groove=abs(fract(.097f*h+.157f*seam+.074f*coarse)-.5f);
    float joint=(1.f-smoothstep(.007f,.059f,groove))*(1.f-smoothstep(.19f,1.83f,fwidth(h)));
    float3 sandstone=mix(float3(.277,.103,.034),float3(.73,.459,.222),saturate(.23f+stack*.6f+heat*.227f));
    float3 cliff=mix(lava,sandstone,.21f+limestone*.75f);
    // Iron-rich ledges below the pale upper cap catch the grazing light.
    float oxide=smoothstep(.26f,.71f,.37f*run.r+.529f*stack+.214f*coarse);
    cliff*=mix(float3(.96f,.807f,.68f),float3(1.156f,1.084f,.915f),oxide);
    cliff=mix(cliff,caliche,.43f*smoothstep(.29f,.77f,ledge.g+.3f*(stack-.5f)));
    cliff=mix(cliff,float3(.728,.554,.386),tuff);
    float relief=1.f+.624f*(stack-.49f)+.373f*(seam-.52f)-.226f*joint-.163f*dark;
    relief+=1.33f*(ledge.r-.482f)+.93f*(flake.g-.488f)+.88f*(run.g-.479f);
    base=mix(base,cliff*clamp(relief,.243f,1.58f),steep);
    float gully=clamp(1.f+.689f*(land.g-.53f)-.731f*(land.b-.44f),.41f,1.307f);
    base*=mix(gully,1.f,.55f*steep);
    base=mix(base,mix(caliche,loam,.58f),tint.y*.514f);
    float grit=.489f*(gravel-.5f)+.564f*(flake.r-.47f)+.494f*(dust.g-.48f)+.842f*(grain.r-.467f);
    base*=clamp(1.f+grit,.44f,1.37f);
    // Weathered facets in shadow and chipped ledges in direct light.
    float3 face=(run.brg-.48f)*.74f+(ledge.rgb-.47f)*.556f+(flake.gbr-.49f)*.598f;
    n=normalize(n+face*(.42f+.893f*steep)+float3(.09,.27,.13)*(seam-.53f)*steep);
    return base;
}

// Reflect the facing bank at the current reach of the river. Soften the
// planar result where the channel changes elevation or leaves the frame.
static inline void bendWater(thread float3& base,thread float3& emit,thread float3& n,
                             float3 p,float3 s,float3 v,float amount,constant Frame& f,
                             texture2d<float> stone,texture2d<float> lake) {
    constexpr sampler current(coord::normalized,address::repeat,filter::linear,
                              mip_filter::linear,max_anisotropy(8));
    float2 along=float2(.812*p.x+.583*p.z,.812*p.z-.583*p.x);
    float2 flow=along*float2(.083,.23)+float2(-.036,.014)*f.clock.x;
    float2 ridge=stone.sample(current,along*float2(.021,.067)-.009f*f.clock.x).rg-.5;
    float2 ripple=stone.sample(current,flow).rg-.5;
    ripple+=stone.sample(current,flow.yx*.439f-.038f*f.clock.x).gb-.5;
    ripple=(ripple+ridge*1.03f)*(.88f+1.31f*f.weather.x);
    float3 normal=normalize(float3(.138f*ripple.x,1.f,.211f*ripple.y));
    float3 ray=reflect(-v,normal);
    float glint=pow(saturate(dot(ray,s)),168.f);
    float3 water=mix(float3(.253,.201,.112),float3(.047,.137,.109),smoothstep(.214f,.893f,amount));
    float fresnel=pow(1.f-saturate(dot(normal,v)),3.61f);
    float a=smoothstep(.198f,.71f,amount+.36f*ripple.x);
    float3 hills=mix(float3(.124,.166,.149),bendSky(ray,f),smoothstep(.05f,.33f,ray.y));
    if (f.bodyOffset.w==-1.f) {
        float4 clip=landscapeClip(f,p);
        float2 st=(clip.xy/max(.001f,clip.w))*float2(.5,-.5)+.5f;
        float2 offset=ripple*float2(.051,.093);
        float4 mirror=lake.sample(clampLinear,st+offset);
        float level=1.f-smoothstep(.15f,2.1f,abs(p.y-f.bodyOffset.x));
        float range=1.f-smoothstep(144.f,293.f,distance(p,f.eye.xyz));
        float bounds=1.f-smoothstep(.44f,.51f,max(abs(st.x-.5f),abs(st.y-.5f)));
        float3 light=mirror.rgb+(1.f-mirror.a)*bendSky(ray,f);
        hills=mix(hills,light,level*bounds*range*f.bodyOffset.y);
    }
    float power=.187f+.552f*fresnel;
    float silt=smoothstep(.016f,.366f,ripple.x+.38f*ridge.y);
    water*=.701f+.53f*silt+.54f*(ridge.g+.113f);
    n=normalize(mix(n,normal,a));
    base=mix(base,water*(1.f-power),a);
    emit+=a*(hills*power*(.88f+.161f*silt)+float3(1.84,1.43,.78)*glint
             +float3(.017,.041,.035)*(.65f+.631f*silt));
}
