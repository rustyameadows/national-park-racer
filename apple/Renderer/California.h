// Four separate marine climates. All distances in the local survey, in m.
// f.race.x orders the districts north to south, from the redwoods to Sequit.
static inline float3 pacificSky(float3 ray,constant Frame& f) {
    float h=max(0.f,ray.y), front=saturate(dot(ray,f.sun.xyz));
    float north=saturate((20.f+f.race.x)*.334f);
    float3 blue=mix(float3(.041,.258,.602),float3(.041,.216,.45),north);
    float3 milk=mix(float3(.484,.724,.942),float3(1.12,1.007,.87),pow(front,5.f));
    float3 sky=mix(milk,blue,smoothstep(-.068f,.362f+.102f*north,h));
    // A compressed horizon band casts a low marine layer. The higher
    // puffs project onto the sky dome itself instead of stretching
    // parallel to the view when a camera approaches the sun.
    float2 drift=float2(.0054,-.0016)*f.clock.x;
    float2 st=ray.xz/(.245+h)*float2(2.63,3.34)+drift;
    float billow=.5f*airNoise(st)+.271f*airNoise(st*2.14f)+.167f*airNoise(st*5.26f)+.062f*airNoise(st*10.81f);
    float bank=smoothstep(.52f,.712f,billow+.062f*north)*smoothstep(.006f,.054f,h);
    bank*=1.f-smoothstep(.074f,.248f+north*.133f,h);
    float2 q=ray.xz/(.72f+h)*7.14f+drift*.553f;
    float cotton=.501f*airNoise(q)+.252f*airNoise(q*2.79f+.65f*billow)
                 +.139f*airNoise(q*7.4f)+.068f*airNoise(q*16.5f)+.041f*airNoise(q*37.13f);
    float cap=smoothstep(.58f,.722f,cotton)*smoothstep(.029f,.15f,h);
    float3 white=mix(float3(.616,.757,.912),float3(1.25,1.279,1.304),smoothstep(.481f,.771f,max(billow,cotton)));
    sky=mix(sky,white,max(bank*.834f,cap*.797f));
    float wisp=smoothstep(.555f,.78f,.657f*airNoise(st*float2(.71,3.76))+.343f*billow);
    sky=mix(sky,float3(.997,1.09,1.173),.147f*wisp*smoothstep(.131f,.34f,h));
    return sky+float3(.957,.719,.417)*pow(front,61.f)+float3(14,11,6)*smoothstep(.99946f,.99982f,front);
}

static inline float3 pacificAir(float3 c,float d,float3 ray,constant Frame& f) {
    float sun=pow(saturate(dot(ray,f.sun.xyz)),5.f);
    float layer=1.f-smoothstep(62.f,558.f,f.eye.y+d*ray.y);
    float bald=float(f.race.x==-17.f);
    float3 marine=mix(float3(.061,.165,.29),float3(.301,.522,.715),smoothstep(1050.f,10620.f,d));
    marine=mix(marine,float3(.18,.379,.45),bald*.33f);
    marine=mix(marine,float3(.994,.791,.578),sun*.76f);
    // Keep the contours behind the first row of trees in blue half tones.
    float amount=1.f-exp2(-d*(.000143f+layer*.000057f+bald*.000993f+sun*.000117f));
    // The first hundred metres of the redwood understory pick up
    // cool reflected light between the trunks, strongest towards the sun.
    if (bald>0.f) {
        marine+=float3(.109,.159,.137)*(1.f-smoothstep(41.f,398.f,d))*(.66f+.59f*sun);
        c+=mix(float3(.011,.014,.014),float3(.034,.028,.014),sun)
                      *smoothstep(1.f,19.f,d)*(1.f-smoothstep(28.f,169.f,d));
    }
    c=mix(c,marine,amount);
    if (d>2600.f) {
        float2 p=f.eye.xz+ray.xz*d;
        float2 gap=min(p+24576.f,float2(32768,24576)-p);
        float limit=max(1.f-smoothstep(80.f,4160.f,min(gap.x,gap.y)),smoothstep(2600.f,26700.f,d));
        c=mix(c,pacificSky(ray,f),limit);
    }
    return c;
}

// Habitat is a linear survey page. R = live ground cover, G = reflectance,
// B = signed distance from the waterline, A = dense woody cover. Project
// slope light in that same frame, across both Explore and the race.
static inline float3 pacificGround(float3 p,thread float3& n,float d,float3 tint,float3 grain,float3 cloud,
        float zone,texture2d<float> stone,texture2d<float> habitat,texture2d<float> canopy,
        texture2d<float> flanks,float3 sun,thread float& light) {
    bool grove=zone==-17.f, bluff=zone==-18.f, south=zone==-20.f;
    float2 st=.5f+p.xz/(16.f*float2(habitat.get_width(),habitat.get_height()));
    float valid=1.f-smoothstep(.461f,.5f,max(abs(st.x-.5f),abs(st.y-.5f)));
    float4 field=habitat.sample(clampLinear,st);
    float4 cut=flanks.sample(clampLinear,st);
    float2 slope=cut.rg*2.f-1.f;
    float3 hill=float3(slope.x,sqrt(max(.03f,1.f-dot(slope,slope))),slope.y);
    n=normalize(mix(n,hill,.925f*valid*smoothstep(103.f,535.f,d)));
    light=mix(1.f,mix(.12f,1.f,mix(cut.a,cut.b,smoothstep(.225f,.411f,sun.y))),
              valid*smoothstep(26.f,97.f,d));
    float2 q=p.xz+p.y*float2(.162,-.184);
    float4 colony=canopy.sample(repeatLinear,q*.0094f);
    float4 blades=canopy.sample(repeatLinear,q*.091f+.056f*colony.rb);
    float3 range=stone.sample(repeatLinear,q*.00272f).rgb;
    float patch=(colony.r-.5f)*.65f+(blades.g-.5f)*.47f+(range.b-.5f)*.67f;
    float cover=mix(grove?.84f:.33f,field.r,valid);
    float stand=mix(grove?.82f:.15f,field.a,valid);
    float value=mix(.40f,field.g,valid);
    float green=saturate(cover*.63f+.37f*tint.x+.45f*patch);
    float high=smoothstep(.196f,.766f,stand+.33f*patch);
    float bright=clamp(.79f+.61f*value+.225f*patch,.62f,1.31f);
    float3 duff=grove ? float3(.161,.079,.037) : float3(.392,.249,.136);
    float3 gold=south ? float3(.514,.307,.096) : float3(.475,.318,.121);
    float3 pasture=mix(gold,bluff ? float3(.182,.244,.048):float3(.213,.22,.048),green);
    float3 brush=grove ? float3(.052,.116,.027) : float3(.097,.136,.04);
    float3 wood=grove ? float3(.029,.069,.05) : float3(.043,.092,.044);
    float canopyDistance=smoothstep(95.f,590.f,d);
    float3 turf=mix(grove ? duff:pasture,brush,green*.704f);
    if (zone==-19.f || south) {
        float standEdge=smoothstep(.128f,.93f,cover+.237f*(colony.r-.472f)+.194f*patch);
        float depth=mix(.69f,1.12f,colony.b);
        float3 oak=mix(float3(.161,.169,.049),float3(.071,.121,.048),standEdge);
        float broken=standEdge*(.32f+.46f*smoothstep(33.f,193.f,d));
        turf=mix(turf,oak*depth,broken);
    }
    turf=mix(turf,wood,high*(.26f+(grove ? .71f:.481f)*canopyDistance));
    if (grove) turf=mix(turf,duff,(1.f-canopyDistance)*(.63f-.57f*patch));
    float dust=saturate((value-.484f)*1.49f+.39f*tint.y-.293f*green+.296f*patch);
    turf=mix(turf,duff,dust);
    float sand=(1.f-smoothstep(2.5f,9.6f,p.y))*(1.f-smoothstep(.24f,.67f,cover));
    sand*=smoothstep(.23f,.485f,field.b)*smoothstep(.718f,.943f,n.y);
    float3 beach=mix(float3(.279,.186,.112),float3(.69,.496,.282),smoothstep(.84f,2.5f,p.y+.4f*patch));
    // Pale gravel bars below the redwood trail, and the white spit
    // between Little Sur's tidal arms, stay distinct from golden hills.
    if (grove) {
        sand=max(sand,smoothstep(.49f,.727f,value)*(1.f-smoothstep(10.f,19.f,p.y))*(1.f-green));
        beach=float3(.443,.374,.251)*(.756f+.449f*grain.g);
    } else if (zone==-19.f) {
        float spit=(1.f-smoothstep(5.4f,10.f,p.y))*smoothstep(.72f,.938f,value)
                  *(1.f-smoothstep(311.f,433.f,length(p.xz-float2(404,1452))));
        sand=max(sand,spit);
        beach=mix(beach,float3(.846,.741,.537),spit*.96f);
    } else if (south) {
        sand=max(sand,(1.f-smoothstep(1.3f,7.2f,p.y))*smoothstep(.39f,.83f,value)*smoothstep(.68f,.95f,n.y));
    }
    turf=mix(turf,beach,sand);
    float fleck=.31f*(grain.g-.46f)+.285f*(cloud.b-.47f)+.232f*(blades.b-.463f)
                    +.183f*(blades.a-.32f)+.13f*(colony.g-.49f);
    turf*=max(.456f,(.91f+fleck+.284f*patch)*bright);
    float shoulder=smoothstep(.179f,.603f,1.f-n.y+.21f*patch-.067f*cover);
    if (zone==-19.f) {
        float cut=smoothstep(.071f,.384f,1.f-n.y+.066f*patch);
        shoulder=max(shoulder,cut*(1.f-green)*.747f);
    }
    float3 face=mix(float3(.151,.117,.103),float3(.416,.317,.209),saturate(range.r+.56f*patch));
    if (d<725.f) {
        float3 w=n*n; w*=w; w/=max(.02f,w.x+w.y+w.z);
        float3 split=bendStrata(stone,p*float3(.087,.179,.092),w);
        float3 seam=bendStrata(stone,(p+float3(0,.17f*split.r,0))*float3(.152,.78,.131),w);
        float strength=.75f*(split.r-.49f)+1.14f*(seam.b-.487f)+.59f*fleck;
        float relief=1.f-smoothstep(175.f,725.f,d);
        // Broken bedding on the sea bluffs catches the low western sun.
        float2 crust=split.rb+seam.gb-1.f;
        float3 chip=float3(crust.x,.62f*(seam.r-.45f),crust.y);
        n=normalize(n+chip*(.44f*shoulder*relief));
        face*=max(.309f,1.f+strength*relief);
    }
    face*=mix(float3(.42,.54,.62),float3(1),smoothstep(.73f,4.7f,p.y));
    float rock=smoothstep(.24f,.631f,1.f-n.y+.22f*patch);
    float edge=(1.f-smoothstep(12.f,92.f,p.y))*smoothstep(.133f,.49f,field.b);
    float3 shale=mix(float3(.136,.119,.12),float3(.46,.428,.342),saturate(.7f*range.b+.63f*patch+.149f*grain.g));
    face=mix(face,shale*(.74f+fleck),edge*.46f);
    shoulder=max(shoulder,edge*rock);
    if (zone==-19.f || south) {
        float bracken=smoothstep(.24f,.79f,green-.093f+blades.g*.17f+patch*.22f);
        float coarse=mix(.69f,1.4f,blades.r);
        face=mix(face,brush*coarse,bracken*smoothstep(.398f,.807f,n.y));
    }
    if (south) {
        // Low intertidal ledges form one dark apron with Sequit Point.
        float ledge=length((p.xz-float2(-589.68f,2289.f))*float2(.81f,.77f));
        float beachRock=(1.f-smoothstep(10.f,24.f,ledge+.68f*patch))
                      *(1.f-smoothstep(6.4f,11.f,p.y));
        shoulder=max(shoulder,beachRock);
        float3 foot=float3(.11,.081,.05)*(.97f+fleck+.67f*patch);
        face=mix(face,face*.19f+foot*.419f,beachRock*.979f);
    }
    return mix(turf,face,shoulder);
}
// Tidal shelves and open water share the same wind field so there's no
// second horizon at the edge of the detailed, signed-distance surf mesh.
static inline float3 pacificWater(float3 c,float3 p,float3 v,float3 sun,float d,float t,
                                    texture2d<float> stone,float region) {
    float2 axes=float2(.955*p.x+.297*p.z,.955*p.z-.297*p.x);
    float2 shift=float2(.037,.006)*t;
    float2 push=stone.sample(repeatLinear,axes*float2(.011,.0041)+shift*.069).rg-.5;
    float3 wave=stone.sample(repeatLinear,axes*float2(.092,.023)+shift+.413*push).rgb;
    float3 crosswind=stone.sample(repeatLinear,p.xz*float2(.0241,.048)+shift.yx*.412+push*.34).rgb;
    float broken=saturate(.5f+.781f*push.x+.717f*(wave.g-.48f)+1.12f*(crosswind.r-.46f));
    float depth=1.f-smoothstep(.04f,.37f,v.y);
    float3 deep=mix(float3(.006,.089,.176),float3(.013,.045,.117),depth);
    float3 coast=mix(deep,float3(.015,.158,.209),broken*.58f);
    float3 packets=coast*(.79f+1.277f*(wave.b-.397f)+.472f*crosswind.g);
    float shine=pow(saturate(dot(reflect(-v,float3(0,1,0)),sun)),15.f);
    c=mix(c,packets,(.684f+.185f*smoothstep(188.f,1042.f,d))*(1.f-.47f*shine));
    float tip=smoothstep(.81f,1.06f,wave.r*.67f+crosswind.b*.53f+push.y*.36f);
    return c+tip*tip*(float3(.204,.263,.308)+shine*float3(.986,.763,.417));
}

// PCH has a wider paved shoulder and two travel lanes either side of
// the centre line. Integrate both edges of the dashes at a grazing angle.
static inline float3 coastHighway(float3 asphalt,float2 uv,float wear) {
    float2 width=max(fwidth(uv),float2(.0001));
    float middle=paintStripe(abs(uv.x)-.123f,.056f,width.x);
    float side=paintStripe(abs(uv.x)-6.94f,.072f,width.x);
    float2 end=fract(uv.y/12.2f)*12.2f+float2(-.5,.5)*width.y;
    float2 dash=floor(end/12.2f)*3.05f+clamp(fract(end/12.2f)*12.2f,0.f,3.05f);
    side+=paintStripe(abs(uv.x)-3.57f,.06f,width.x)*saturate((dash.y-dash.x)/width.y);
    return asphalt*(1.f-saturate(side+middle))+wear*(side*float3(.868,.825,.755)+middle*float3(1,.565,.058));
}

// Incoming sets break on the sub-cell shoreline, in world metres. Thin
// spindrift is interrupted by pockets of open water under the sea arches.
// Big River has sheltered water on the inland side of the sandbar.
static inline float3 pacificBreakers(float3 p,float3 sea,float offshore,float t,float d,
                                      texture2d<float> stone,float zone) {
    if (offshore>162.f || d>8800.f) return sea;
    float shoal=max(0.f,offshore);
    float estuary=zone==-18.f ? smoothstep(-85.f,131.f,p.x)*smoothstep(174.f,290.f,p.z):0.f;
    float2 incoming=zone==-20.f ? float2(.558,-.830) :
                    zone==-19.f ? float2(.881,-.473):float2(.976,.218);
    float2 along=float2(dot(p.xz,incoming),dot(p.xz,incoming.yx*float2(-1,1)));
    float2 ripple=float2(-.035,.011)*t;
    float3 shelf=stone.sample(repeatLinear,along*float2(.0098,.0057)+ripple*.1f).rgb;
    float3 curl=stone.sample(repeatLinear,along*float2(.024,.016)+ripple*.31f+.21*shelf.rb).rgb;
    float3 foam=stone.sample(repeatLinear,along*float2(.103,.072)+.247*curl.gb+ripple).rgb;
    float3 lace=stone.sample(repeatLinear,along*float2(.299,.329)-ripple*1.36f+foam.gb*.21f).rgb;
    float noise=.74f*(curl.r-.47f)+.51f*(foam.b-.471f)+.58f*(lace.g-.475f);
    float width=zone==-20.f ? 1.17f:.84f;
    float limit=1.f-smoothstep(18.f,95.f,shoal/width);
    // A swell arrives from offshore, then refracts in the shallows.
    // Distance alone would draw a bullseye around every small rock.
    float drift=1.28f*sin(along.y*.056f+t*.117f)+2.92f*(shelf.r-.48f)+1.5f*(curl.b-.49f);
    float phase=(.083f*shoal-.177f*along.x)/width+drift+t*1.28f;
    float set=sin(phase*.44f+along.y*.028f-.24f*t);
    float thin=1.f-smoothstep(2.1f,6.1f,fwidth(phase));
    float lip=sin(phase+.62f*set)+.51f*noise;
    float crest=smoothstep(.46f,.986f,lip);
    float white=crest*smoothstep(.288f,.69f,.58f*shelf.b+.47f*curl.r+.31f*noise+.133f*set);
    float wake=smoothstep(-.5f,.48f,cos(phase+.62f*set))*(.43f+.19f*set);
    float flow=sin(along.x*.082f+curl.g*3.72f-t*.692f)*.5f+.5f;
    float edge=1.f-smoothstep(0.f,1.8f+6.7f*flow+5.f*curl.b,shoal);
    float froth=smoothstep(.29f,.93f,edge*.472f+white*.724f*thin+noise*1.63f+.087f*limit+.387f*wake);
    // The rock windows shelter tide pools. Keep the colour underneath
    // the arch dark enough that the far edge of the opening is legible.
    float pools=zone==-20.f ? 1.f-smoothstep(6.f,20.f,length(p.xz-float2(-589.68,2288.6))):0.f;
    float depth=(1.f-smoothstep(10.f,119.f,shoal))*saturate(.76f+.617f*noise);
    float3 jade=mix(float3(.011,.127,.188),float3(.032,.34,.324),saturate(.03f+.81f*curl.g+.333f*flow));
    float3 brine=mix(sea,jade*(.69f+.622f*foam.r+.364f*crest*thin),depth);
    float3 cream=mix(float3(.307,.519,.587),float3(1.19,1.258,1.313),saturate(.18f+.49f*white+.37f*edge+noise));
    float3 inlet=mix(float3(.022,.087,.098),float3(.093,.232,.247),.56*foam.g+.42*curl.b);
    float3 wash=mix(brine,cream,froth*limit);
    if (pools>0.f) {
        // Froth catches on the teeth on both sides of the windows.
        // Darker slack water in the throat separates successive surges.
        float2 origin=p.xz-float2(-589.68f,2288.62f);
        float rim=smoothstep(1.12f,5.28f,abs(origin.x)+abs(origin.y)*.45f);
        float current=sin(1.23f*t+.76f*origin.x-1.75f*foam.b);
        float spray=smoothstep(.19f,.734f,noise*1.34f+.181f*current+rim*.323f);
        inlet*=.671f+.71f*rim+.155f*current;
        inlet=mix(inlet,cream,(.243f+.59f*rim)*spray);
    }
    float3 result=mix(wash,inlet,max(estuary,.83f*pools));
    return mix(sea,result,1.f-smoothstep(2580.f,8800.f,d));
}

// Integrate lit air through actual canopy openings on Bald Hills Road.
// Sample at fixed distances along the sightline. More distant trees and
// passing karts mustn't slide the shadows on the mist in the foreground.
static inline float3 redwoodMist(float3 ray,float d,constant Frame& f,depth2d<float> canopy) {
    float glow=smoothstep(.08f,.45f,f.sun.y)*(1.f-saturate(f.weather.w+.48f*f.weather.x));
    float forward=saturate(dot(ray,f.sun.xyz));
    glow*=.19f+.81f*forward*forward;
    if (glow<.025f || d<3.f) return 0.f;
    float3 eye=(f.sunView*float4(f.eye.xyz,1)).xyz;
    float3 dir=(f.sunView*float4(ray,0)).xyz;
    float light=0.f;
    for (int j=0;j<12;j++) {
        float z=3.2f+1.92f*float(j);
        float3 q=eye+dir*z;
        if (d<z-1.f) break;
        float fade=smoothstep(z-1.f,z+1.f,d)*(1.f-smoothstep(.85f,1.f,max(abs(q.x),abs(q.y))));
        float2 uv=q.xy*float2(.5,-.5)+.5;
        light+=fade*canopy.sample_compare(sunSample,uv,q.z-.00006f);
    }
    return glow*light*float3(.0047,.00387,.00239);
}
