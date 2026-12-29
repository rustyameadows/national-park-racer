// Pacific Passage. The inland lake is in a 640 m local datum. The two
// marine districts share the same tidal plane and never use lake heights.
static inline float3 passageSky(float3 ray,constant Frame& f) {
    float h=max(0.f,ray.y),front=saturate(dot(ray,f.sun.xyz));
    bool lake=f.race.x==-24.f;
    float3 blue=lake ? float3(.038,.196,.436):float3(.041,.269,.539);
    float3 edge=mix(float3(.494,.725,.926),float3(1.084,1.039,.964),pow(front,5.f));
    float3 sky=mix(edge,blue,smoothstep(-.063f,lake ? .526f:.391f,h));
    float2 wind=f.clock.x*float2(.0033f,-.0011f);
    float2 st=ray.xz/(.328f+h)*float2(2.17f,3.43f)+wind;
    float swell=.554f*airNoise(st)+.313f*airNoise(st*2.61f)+.133f*airNoise(st*6.32f);
    float2 arc=ray.xz/(.645f+h)*float2(5.961f,7.25f)+.72f*wind+float2(.68,.36)*swell;
    float puff=.485f*airNoise(arc)+.27f*airNoise(arc*2.472f)+.141f*airNoise(arc*6.645f)
               +.07f*airNoise(arc*14.53f)+.034f*airNoise(arc*35.182f);
    float bank=smoothstep(.478f,.709f,swell+.06f*puff)*smoothstep(.002f,.053f,h)
               *(1.f-smoothstep(.063f,lake ? .175f:.227f,h));
    float cloud=smoothstep(.503f,.699f,puff+.211f*(swell-.45f))*smoothstep(.045f,.197f,h);
    float3 white=mix(float3(.466,.635,.818),float3(1.301,1.32,1.34),
                     smoothstep(.482f,.756f,.74f*puff+.26f*swell+.057f*h));
    sky=mix(sky,white,max(bank*.868f,cloud*.895f));
    return sky+float3(.95,.73,.52)*pow(front,74.f)+float3(14,11,7)*smoothstep(.99948f,.99983f,front);
}

static inline float3 passageAir(float3 c,float d,float3 ray,constant Frame& f) {
    bool lake=f.race.x==-24.f;
    float3 p=f.eye.xyz+ray*d;
    float sun=pow(saturate(dot(ray,f.sun.xyz)),5.f);
    float low=1.f-smoothstep(51.f,lake ? 987.f:478.f,p.y);
    float3 air=mix(float3(.057,.173,.302),float3(.369,.61,.822),smoothstep(900.f,13420.f,d));
    air=mix(air,float3(.839,.817,.716),.517f*sun);
    // Open the foreground while retaining blue half-tones between ridgelines.
    float k=(lake ? .000087f:.000069f)+low*(lake ? .000055f:.000043f)+sun*.000061f;
    c=mix(c,air,1.f-exp2(-d*k));
    if (d>12000.f) {
        float4 bounds=lake ? float4(-32768,-28672,32768,32768) :
            (f.race.x==-25.f ? float4(-49152,-24576,32768,65536):float4(-45056,-32768,32768,65536));
        float2 gap=min(p.xz-bounds.xy,bounds.zw-p.xz);
        float fade=max(1.f-smoothstep(80.f,5290.f,min(gap.x,gap.y)),smoothstep(12000.f,lake ? 32400.f:61800.f,d));
        c=mix(c,passageSky(ray,f),fade);
    }
    return c;
}

// Habitat channels carry vegetation, brightness, water distance and woody
// cover. All are linear, aggregated from the 2023 flights. French gray rock
// and the snow line belong to the Cascades, wind rows to the open prairie.
static inline float3 passageGround(float3 p,thread float3& n,float d,float3 tint,float3 grain,float3 cloud,
        float zone,texture2d<float> stone,texture2d<float> habitat,texture2d<float> canopy,
        texture2d<float> flanks,float3 sun,thread float& light) {
    bool lake=zone==-24.f, prairie=zone==-26.f;
    float2 st=.5f+p.xz/16384.f;
    float valid=1.f-smoothstep(.456f,.5f,max(abs(st.x-.5f),abs(st.y-.5f)));
    float4 field=habitat.sample(clampLinear,st);
    float4 cut=flanks.sample(clampLinear,st);
    float2 slope=cut.rg*2.f-1.f;
    float3 hill=float3(slope.x,sqrt(max(.018f,1.f-dot(slope,slope))),slope.y);
    n=normalize(mix(n,hill,.907f*valid*smoothstep(91.f,419.f,d)));
    light=mix(1.f,mix(.114f,1.f,mix(cut.a,cut.b,smoothstep(.22f,.411f,sun.y))),
              valid*smoothstep(28.f,103.f,d));
    float2 q=p.xz+p.y*float2(.162,-.184);
    float4 colony=canopy.sample(repeatLinear,q*.0094f),blades=canopy.sample(repeatLinear,q*.096f+.067f*colony.rb);
    float3 range=stone.sample(repeatLinear,q*.00272f).rgb;
    float patch=(colony.r-.5f)*.56f+(blades.g-.5f)*.471f+(range.b-.5f)*.634f;
    float cover=mix(.688f,field.r,valid);
    float stand=mix(.673f,field.a,valid);
    float value=mix(.41f,field.g,valid);
    float green=saturate(cover*.843f+.198f*tint.x+.499f*patch);
    float high=smoothstep(.135f,.851f,stand+.33f*patch);
    float bright=clamp(.723f+.758f*value+.219f*patch,.633f,1.349f);
    float3 duff=float3(.149,.085,.044);
    float3 gold=prairie ? float3(.593,.409,.132):float3(.352,.204,.074);
    float3 meadow=mix(gold,prairie ? float3(.178,.257,.057):float3(.115,.171,.036),green);
    float3 moss=mix(duff,float3(.087,.144,.023),saturate(green*.76f+.32f*patch));
    float3 fir=mix(float3(.019,.058,.041),float3(.058,.112,.048),saturate(value+.423f*patch));
    float distant=smoothstep(113.f,693.f,d);
    float3 turf=mix(meadow,moss,high);
    turf=mix(turf,duff,(1.f-distant)*high*saturate(.51f-.469f*patch));
    turf=mix(turf,fir,high*(.166f+.831f*distant));
    float dust=saturate((value-.593f)*1.13f+.59f*tint.y-.263f*green+.162f*patch);
    turf=mix(turf,float3(.267,.183,.122),dust);
    float broadField=0.f;
    if (prairie) {
        // The northern fields parallel the diagonal run from the
        // landing. The road south of Hill Road follows a different grid.
        float2 furrow=float2(dot(p.xz,float2(.807,.591)),dot(p.xz,float2(-.591,.807)));
        bool diagonal=p.x<286.f && furrow.y>562.f && furrow.y<2281.f && p.y>13.f;
        float2 rowPoint=diagonal ? furrow:p.xz;
        float2 line=float2(rowPoint.x+.0062f*rowPoint.y,rowPoint.y+.012f*rowPoint.x);
        float shortSide=diagonal ? line.x:line.y;
        float flat=smoothstep(.969f,.997f,hill.y)*(1.f-smoothstep(.124f,.473f,stand));
        float farm=flat*smoothstep(8.f,21.f,p.y)*valid;
        broadField=farm*smoothstep(43.f,295.f,d);
        float leaf=smoothstep(.172f,.744f,cover);
        float straw=smoothstep(.571f,.782f,value);
        float3 stubble=mix(float3(.111,.061,.046),float3(.662,.469,.179),straw);
        float3 crop=mix(float3(.336,.366,.083),float3(.065,.181,.068),leaf);
        float planted=smoothstep(.088f,.407f,cover);
        float3 soil=mix(stubble,crop,planted)*(.921f+.148f*value+.146f*patch);
        soil*=.864f+.31f*stone.sample(repeatLinear,(q+colony.rr*5.81f)*.0016f).r;
        float stripe=shortSide*.372f+.067f*colony.b;
        float wide=shortSide*.057f+.006f*colony.r;
        float row=cos(stripe*6.283f)*(1.f-smoothstep(.126f,.486f,fwidth(stripe)));
        float swath=cos(wide*6.283f)*(1.f-smoothstep(.126f,.486f,fwidth(wide)));
        turf=mix(turf,soil*(1.f+.093f*row+.032f*swath),farm*.946f);
        // Grass along the working edge of a plot catches the sun.
        turf*=1.f+flat*.16f*smoothstep(.631f,.951f,blades.g);
    }
    float fleck=.307f*(grain.g-.46f)+.362f*(cloud.b-.47f)+.232f*(blades.b-.463f)
                    +.26f*(blades.a-.32f)+.141f*(colony.g-.49f);
    turf*=mix(max(.433f,(.911f+fleck+.303f*patch)*bright),.987f+.41f*fleck,.832f*broadField);
    float3 face=mix(float3(.113,.114,.109),float3(.424,.39,.317),saturate(range.r+.616f*patch));
    if (d<998.f) {
        float3 w=n*n; w*=w; w/=max(.02f,w.x+w.y+w.z);
        float3 split=bendStrata(stone,p*float3(.102,.151,.089),w);
        float3 seam=bendStrata(stone,(p+float3(0,.194f*split.r,0))*float3(.136,.689,.151),w);
        float strength=.88f*(split.r-.49f)+1.24f*(seam.b-.487f)+.57f*fleck;
        float relief=1.f-smoothstep(241.f,998.f,d);
        face*=max(.376f,1.f+relief*strength);
        // Recessed joints follow two inclined fracture directions.
        // Filter the glints in the camera footprint at grazing angles.
        if (zone==-25.f || lake) {
            float2 along=float2(p.x+.48f*p.z,p.z-.391f*p.x);
            float2 joint=float2(dot(along,float2(.276,.087))-.159f*p.y,
                                dot(along,float2(.061,.038))+.217f*p.y);
            joint+=.23f*split.rb+.146f*cloud.gr;
            float2 px=max(.001f,fwidth(joint));
            float2 gap=abs(fract(joint+.5f)-.5f);
            float2 crack=(1.f-smoothstep(float2(0),.036f+.73f*px,gap))*(1.f-smoothstep(.081f,.418f,px));
            float bare=smoothstep(.142f,.364f,1.f-n.y);
            float ledge=smoothstep(.16f,.631f,split.g-.15f*seam.b+.35f*fleck);
            face*=mix(1.f,.738f+.492f*ledge-.28f*crack.x-.22f*crack.y,relief*bare);
            float lichens=smoothstep(.605f,.745f,.44f*range.b+.56f*cloud.g+.247f*fleck);
            face=mix(face,float3(.304,.279,.129),bare*lichens*relief*.348f);
        }
        n=normalize(n+float3(seam.r-.5f,split.g-.5f,seam.b-.5f)*.178f*relief);
    }
    float rock=smoothstep(.098f,.473f,1.f-n.y+.246f*patch-.061f*cover);
    if (lake) {
        // A wall of firs continues above the individual trees. Keep
        // a dark value on shadowed (low reflectance) timber slopes;
        // let exposed granite, tall crags and the ice cap interrupt it.
        float layer=smoothstep(326.f,1040.f,d)*(1.f-smoothstep(712.f,1223.f,p.y));
        float canopyEdge=1.f-smoothstep(.589f,.861f,value-.23f*stand);
        float3 forest=mix(float3(.014,.042,.037),float3(.056,.115,.067),saturate(.361f*green+.55f*value+.735f*patch));
        float needles=.59f*colony.r+.285f*blades.b+.126f*range.g;
        turf=mix(turf,forest*(.527f+.884f*needles),canopyEdge*layer);
        rock*=1.f-.63f*canopyEdge*layer*smoothstep(.364f,.842f,n.y);
        float alpine=smoothstep(618.f,1130.f,p.y+.32f*1443.f*patch+167.f*(1.f-n.y));
        rock=max(rock,max(alpine,smoothstep(.413f,.823f,value-.342f*green)));
        float ice=smoothstep(1060.f,1439.f,p.y+649.f*patch-266.f*n.z);
        ice*=smoothstep(.226f,.748f,n.y+.531f*patch);
        face=mix(face,float3(.758,.821,.88)*(.87f+.22f*range.b),ice);
    } else {
        if (!prairie) {
            float edge=(1.f-smoothstep(24.f,78.f,p.y))*smoothstep(.042f,.263f,1.f-n.y);
            float bedrock=saturate(rock+edge*.88f);
            float3 gray=mix(float3(.107,.111,.129),float3(.274,.259,.212),saturate(range.b+.169f*patch));
            face=mix(face,gray*(.79f+.381f*patch+.46f*grain.g+.82f*fleck),edge*.372f);
            rock=max(rock,bedrock);
        }
        float beach=(1.f-smoothstep(2.81f,9.87f,p.y))*(1.f-smoothstep(.23f,.699f,cover));
        beach*=smoothstep(.236f,.486f,field.b)*smoothstep(.676f,.949f,n.y);
        float3 gravel=mix(float3(.121,.093,.074),float3(.553,.435,.297),smoothstep(1.5f,3.72f,p.y+.72f*patch));
        turf=mix(turf,gravel*max(.33f,.88f+1.61f*fleck),beach);
        face*=mix(float3(.338,.481,.533),float3(1),smoothstep(1.39f,4.49f,p.y));
    }
    return mix(turf,face,rock);
}

// Planar reflection, wind and ground colour are independent. A tidal race
// under the bridge runs along the strait, not across the lake or the inlet.
static inline float3 passageWater(float3 p,float3 v,float3 s,float d,float shore,bool ocean,
    constant Frame& f,texture2d<float> stone,texture2d<float> lake,
    thread float3& n,thread float3& emission) {
    float time=f.clock.x;
    bool sierra=f.race.x==-29.f;
    bool alpine=f.race.x==-24.f || sierra,main=alpine && !sierra && abs(p.y+271.7f)<.06f;
    bool marine=!alpine && abs(p.y-1.38f)<.065f;
    float2 st=p.xz*float2(.0012,.0017)+time*float2(.00083,-.00063);
    float3 depth=stone.sample(repeatLinear,st).rgb;
    float2 axis=float2(.817f,-.577f);
    float current=0.f;
    if (marine && f.race.x==-25.f) {
        float2 at=p.xz-float2(-689,-541);
        current=1.f-smoothstep(.24f,1.f,length(float2(at.x/988.f,(at.y+.35f*at.x)/312.f)));
        axis=normalize(mix(axis,float2(.96,-.28),current));
    }
    float2 across=float2(-axis.y,axis.x);
    float2 loc=float2(dot(p.xz,axis),dot(p.xz,across));
    float2 wind=loc-float2(time*.396f,0);
    float2 drift=time*float2(.0048,-.0036);
    float2 roll=stone.sample(repeatLinear,wind*float2(.0071,.0263)-drift).rg-.5f;
    float2 chop=stone.sample(repeatLinear,wind*float2(.159,.047)+roll*.56f+drift).br-.5f;
    float2 gust=stone.sample(repeatLinear,wind*float2(.239,.527)+drift*.678f+.21f*chop).rg-.5f;
    float size=(marine ? 1.27f:.743f)*(1.f+f.weather.x*1.52f+.51f*current);
    float2 wave=(roll*.104f+chop*.063f+gust*.046f)*size;
    float2 slope=wave.x*axis+wave.y*across;
    n=normalize(float3(slope.x,1.f,slope.y));
    float3 ray=reflect(-v,n);
    float fresnel=pow(1.f-saturate(dot(v,n)),3.84f);
    float power=mix(main ? .124f:.165f,.857f,fresnel);
    float3 sky=sierra ? sierraSky(ray,f):passageSky(ray,f);
    float3 reflected=mix(float3(.055,.122,.147),sky,smoothstep(.013f,.231f,ray.y));
    if (f.bodyOffset.w==-1.f && abs(f.bodyOffset.x-p.y)<.066f) {
        float4 clip=landscapeClip(f,p);
        float2 at=(clip.xy/max(.001f,clip.w))*float2(.5,-.5)+.5;
        float2 uv=at+slope*(.164f+.38f*smoothstep(.02f,.24f,v.y));
        float2 edge=min(uv,1.f-uv);
        float4 image=lake.sample(clampLinear,uv);
        float opacity=smoothstep(.001f,.026f,min(edge.x,edge.y))*(sierra ? f.bodyOffset.y:1.f);
        reflected=mix(reflected,image.rgb+(1.f-image.a)*sky,opacity);
    }
    float3 tint=main ? float3(.014,.171,.146):alpine ? float3(.029,.196,.223):float3(.011,.064,.126);
    if (sierra) tint=mix(float3(.012,.095,.127),float3(.022,.201,.195),smoothstep(.27f,.796f,depth.b));
    if (!alpine && !marine) tint=float3(.042,.129,.112);
    float haze=.791f+.287f*depth.g+.166f*depth.r+.522f*roll.x;
    if (marine && ocean) {
        float shoal=1.f-smoothstep(3.f,72.f,shore+9.f*roll.y);
        tint=mix(tint,float3(.019,.177,.152),shoal);
        float tide=shore+3.63f*roll.y+1.289f*gust.x;
        float breakers=(1.f-smoothstep(1.4f,7.71f,tide))*smoothstep(.23f,.85f,.5f+chop.y+.48f*roll.y);
        float foam=breakers*(.36f+.57f*sin(1.08f*tide+1.49f*time))*.618f;
        if (current>0.f) {
            float fast=stone.sample(repeatLinear,(loc-float2(time*2.38f,0))*float2(.013,.137)+roll*.43f).b;
            foam+=current*smoothstep(.611f,.854f,fast+.17f*chop.x)*.683f;
            tint+=current*float3(.006,.047,.038);
        }
        tint=mix(tint,float3(.674,.846,.831),saturate(foam));
    }
    // The ferry uses the same ocean surface across the local and
    // regional sheets. No second floating layer or static foam decal.
    float wake=0.f;
    if (marine && f.motion.w<0.f && f.race.x==-26.f) {
        float2 rel=p.xz-f.model[3].xz;
        float x=abs(dot(rel,f.model[0].xz));
        float aft=dot(rel,f.model[2].xz)+40.78f;
        float power=smoothstep(.0f,6.87f,f.motion.z);
        float age=max(0.f,aft-74.f);
        if (aft>-2.f && age<152.f && x<78.f) {
            float fizz=.44f+chop.x+gust.x*.63f+.58f*roll.y;
            float front=6.65f+min(aft,9.f)*.38f+.056f*aft;
            float wave=abs(x-front+roll.y*1.64f+chop.x*.94f);
            float lip=(1.f-smoothstep(.62f,2.16f+.011f*aft,wave))*smoothstep(-2.f,3.f,aft)
                *(1.f-smoothstep(34.f,152.f,aft));
            float tail=abs(x-8.f-.304f*age+2.93f*roll.x);
            float stream=smoothstep(6.f,21.f,age)*(1.f-smoothstep(11.f,152.f,age));
            float plume=(1.f-smoothstep(.7f,2.61f+.064f*age,tail))*stream;
            float prop=smoothstep(4.f,12.f,age)*(1.f-smoothstep(2.f,147.f,age))
                *(1.f-smoothstep(3.1f,8.18f+.106f*age,x+4.5f*chop.y));
            wake=saturate((lip*.841f+plume*.67f+prop*.703f)*(.33f+.86f*smoothstep(.13f,.854f,fizz)))*power;
            tint=mix(tint,float3(.38f,.679f,.703f),wake*.92f);
        }
    }
    float spec=pow(saturate(dot(ray,s)),427.f);
    emission=reflected*power+float3(2.75,2.411,1.768)*spec;
    emission=mix(emission,float3(.398f,.47f,.494f),wake);
    emission+=tint*haze*(main ? .128f:.073f)*(1.f-power);
    return tint*haze*(1.f-power*.887f);
}
