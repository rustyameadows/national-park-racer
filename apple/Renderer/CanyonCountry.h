#pragma once

// Canyon Country. The four stops share one continuous field in Cedar Mesa
// metres. The San Juan is in the south (+z), White Canyon in the north.
// Use the same coordinates on rims, talus, crowns and at every LOD.
static inline float2 countryUV(float3 p) {
    return (p.xz+float2(16384,40960))/float2(32768,57344);
}
// Tent lamps in camp.py. Halfway planes are well beyond the falloff
// radius, allowing a single local light per visible surface.
static inline float3 countryLantern(float3 p) {
    if (p.z>0.f) return p.x<1554.f ? float3(1484.207,9.638,11162.287):float3(1613.592,6.981,11218.814);
    if (p.x< -4423.f) return float3(-4432.706,472.544,-36942.113);
    return p.x< -4399.f ? float3(-4413.04,472.321,-36937.086):float3(-4384.297,472.962,-36958.723);
}

// Matching windows in exposure.py. Samples and their fade live in world
// metres so neither the light nor the vegetation changes with camera LOD.
static inline float4 countrySheet(float3 p,float4 field,texture2d<float> ledges) {
    float2 c;
    int tile;
    float pitch;
    if (p.z>8500.f) { tile=0; c=float2(1056,12112); pitch=4.f; }
    else if (p.z< -32500.f) {
        pitch=1.f;
        if (p.z< -36750.f) { tile=4; c=float2(-6757,-37674); }
        else if (p.z< -34900.f) { tile=5; c=float2(-8472,-35898); }
        else { tile=6; c=float2(-6954,-33932); }
    } else if (p.x< -2000.f) { tile=7; c=float2(-4700,4776); pitch=2.f; }
    else if (p.x<3300.f) { tile=1; c=float2(0,256); pitch=2.f; }
    else if (p.x<8720.f) { tile=2; c=float2(7504,-4336); pitch=2.f; }
    else { tile=3; c=float2(10944,-1264); pitch=4.f; }
    float2 delta=(p.xz-c)/(pitch*1024.f);
    float r=max(abs(delta.x),abs(delta.y));
    float2 st=(delta+.5f+float2(tile%4,tile/4))*float2(.25,.5);
    if (r>=.491f) return field;
    float4 detail=ledges.sample(clampLinear,st);
    return mix(detail,field,smoothstep(.386f,.491f,r));
}

static inline float3 countryAir(float3 c,float d,float3 ray,constant Frame& f) {
    float3 p=f.eye.xyz+ray*d;
    float opposing=pow(saturate(dot(ray,f.sun.xyz)),5.f);
    float sand=1.f-smoothstep(-183.f,312.f,p.y*.71f+f.eye.y*.29f);
    // Preserve long horizontal sight lines. At low angles the blue between
    // ridges gradually warms on the sunward side of the valley.
    float depth=1.f-exp2(-d*.000126f);
    float3 veil=mix(float3(.113,.161,.291),float3(.354,.528,.816),depth);
    veil=mix(veil,float3(.977,.714,.527),opposing*.62f);
    float a=1.f-exp2(-d*(.000031f+.000034f*sand+.000021f*opposing));
    float early=earlyMorning(f);
    float lit=smoothstep(.008f,.118f,f.sun.y);
    float3 predawn=mix(float3(.018,.029,.073),float3(.256,.092,.061),lit*opposing);
    veil=mix(veil,predawn,early);
    c+=float3(.19,.059,.016)*early*lit*opposing*smoothstep(230.f,18400.f,d);
    c=mix(c,veil,a);
    if (d>11400.f) {
        float2 band=min(p.xz+float2(65536,73728),float2(65536,49152)-p.xz);
        float outmost=max(smoothstep(40800.f,61000.f,d),1.f-smoothstep(250.f,8370.f,min(band.x,band.y)));
        if (outmost>.0f) c=mix(c,campSky(staircaseSky(ray,f),ray,f),outmost);
    }
    return c;
}

// Highlights sit on the resistant shelves. The broad units stay visible
// independently of pixel size. Filter the thin seams by projected width.
static inline float3 countryStone(float3 p,thread float3& n,float d,float3 grain,float3 cloud,
                                  float rust,texture2d<float> stone) {
    float south=smoothstep(6110.f,9210.f,p.z);
    float white=smoothstep(12800.f,29600.f,-p.z);
    float cliff=1.f-smoothstep(.13f,.852f,n.y);
    float3 w=n*n;
    w*=w;
    w/=max(.01f,w.x+w.y+w.z);
    float2 warp=stone.sample(repeatLinear,p.xz*float2(.00069,.00082)).gb-.481f;
    float h=p.y+dot(warp,float2(3.21,4.36));
    float bed=h+dot(p.xz,mix(float2(.008,.014),float2(.004,-.006),south));
    float3 flank=stone.sample(repeatLinear,float2(p.z,bed)*float2(.009,.042)).rgb*w.x
                +stone.sample(repeatLinear,p.xz*.014f).rgb*w.y
                +stone.sample(repeatLinear,float2(p.x,bed)*float2(.011,.035)).rgb*w.z;
    float2 wall=float2(p.x+.712f*p.z,p.y);
    float3 seams=stone.sample(repeatLinear,wall*float2(.065,.0048)+flank.rg*.073f).rgb;
    float stain=smoothstep(.52f,.764f,seams.r+.421f*(flank.g-.48f)+.244f*warp.y);
    float a=bed+2.23f*(flank.g-.5f)+.461f*(cloud.r-.46f)+.626f*(seams.b-.5f);
    float visible=1.f-smoothstep(.43f,2.53f,fwidth(a));
    float ledge=sin(a*.182f+flank.g*2.69f)+.72f*sin(a*.416f+2.46f*seams.g);
    float seam=sin(a*1.192f)+.52f*sin(a*2.47f+flank.b*5.45f);
    float light=saturate(.426f+.138f*ledge+.079f*seam*visible+.219f*flank.b);
    // Full-colour bands change along the drive. Only adjacent rock
    // families mix within a transition. Others have zero weight.
    float3 red=0,ledges=0;
    if (white<1.f && south<1.f) {
        red=mix(float3(.191,.043,.024),float3(.666,.205,.087),light);
        // The Dugway climbs past resistant beds near 290 and 318 m above
        // datum. The lowest towers in the valley have a ledge around 183 m.
        float cap=smoothstep(378.f,416.f,h+13.f*flank.r);
        float tier=exp2(-abs(h-291.f)*.144f)+exp2(-abs(h-318.f)*.179f);
        tier+=smoothstep(3400.f,5700.f,p.x)*exp2(-abs(h-183.f)*.138f);
        float3 tan=mix(float3(.398,.173,.086),float3(.816,.574,.316),light);
        red=mix(red,tan,saturate(cap+.19f*tier+.38f*(1.f-rust)));
    }
    if (south>0.f) {
        float band=sin(.075f*a+.583f*flank.r)+.37f*ledge;
        ledges=mix(float3(.139,.082,.066),float3(.418,.274,.187),.27f+.72f*light);
        float stripe=smoothstep(.44f,1.246f,band);
        // Broken bands of warm limestone interrupt the gray-brown shale.
        // Narrow recesses follow the same beds as the limestone above them.
        float shelf=sin(.181f*a+.562f*flank.r)+.263f*sin(.337f*a+warp.g);
        float erosion=smoothstep(.42f,.736f,seams.r+.316f*flank.b-.143f);
        float rim=smoothstep(.41f,.992f,shelf+.39f*erosion);
        ledges=mix(ledges,float3(.679,.442,.243),.61f*stripe+.25f*rim);
        ledges*=1.f+(.241f*rim-.281f*erosion)*smoothstep(.21f,.821f,cliff);
        ledges*=1.f-.27f*smoothstep(.57f,.97f,-shelf-.174f*seam*visible);
    }
    float3 cream=mix(float3(.367,.179,.086),float3(.825,.617,.385),smoothstep(.08f,.963f,light));
    float3 rock=mix(mix(red,ledges,south),cream,white);
    rock*=1.f+(.058f*seam*visible+.128f*ledge)*(.41f+.59f*cliff);
    rock*=1.f+.44f*(cloud.b-.456f)+.281f*(grain.g-.494f);
    float varnish=cliff*stain*(.384f+.273f*white+.21f*flank.r);
    rock*=mix(float3(1.f),float3(.233,.238,.298),varnish);
    // Split the ledges at changes in resistance. The two widths are
    // measured in metres and roll off before a detail becomes subpixel.
    // The wall projection collapses to a line on a level surface.
    // Keep cliff bands vertical and project loose chips onto the floor.
    float2 floorUV=float2(.237f*p.x+.161f*p.z,.237f*p.z-.161f*p.x);
    float3 chips=stone.sample(repeatLinear,floorUV+warp*.12f).rgb;
    float3 fine=mix(chips,stone.sample(repeatLinear,wall*float2(.325,.231)+warp*.12f).rgb,cliff);
    float bench=smoothstep(.26f,.812f,cliff+.322f*south);
    // Where the rock has no ledge, both the cut and its normal correction are zero.
    if (bench>0.f) {
        float plates=sin(bed*.948f+flank.g*1.83f)+.46f*sin(bed*1.44f+.97f*cloud.g);
        float lip=smoothstep(.18f,.76f,plates)-smoothstep(.97f,1.18f,plates);
        float crack=smoothstep(.52f,.78f,seams.g+.56f*(fine.r-.49f)+.57f*(cloud.g-.48f));
        float knife=visible*bench;
        rock*=1.f+knife*(.173f*lip-.065f-.296f*crack+.418f*(fine.b-.5f));
        rock*=1.f-.21f*stain*bench;
        n.y+=knife*(.188f*lip-.137f*crack-.066f);
    }
    // Coarse and fine rubble on the apron. Filter the same patterns
    // on an elevated photo as on the shoulder at kart height.
    float flakeLight=smoothstep(.42f,.624f,fine.g+.431f*(grain.g-.48f));
    rock*=1.f+(1.f-.773f*cliff)*(.572f*(flakeLight-.514f)+.183f*(cloud.b-.5f));
    float3 flake=float3(seams.r-grain.g,flank.r-.49f,flank.g-cloud.g);
    n=normalize(n+flake*cliff*(.139f+.177f*(1.f-smoothstep(23.f,337.f,d))));
    return max(rock,.004f);
}

static inline float3 countryGround(float3 p,thread float3& n,float d,float3 tint,float3 grain,
                                   float3 cloud,texture2d<float> stone,texture2d<float> habitat,
                                   texture2d<float> canopy,texture2d<float> flanks,
                                   texture2d<float> ledges,float3 sun,
                                   thread float& light,bool relief=false,float joint=0.f) {
    float2 st=countryUV(p);
    float valid=1.f-smoothstep(.472f,.499f,max(abs(st.x-.5f),abs(st.y-.5f)));
    float4 field=habitat.sample(clampLinear,st);
    if (d>27.f) {
        float4 cut=countrySheet(p,flanks.sample(clampLinear,st),ledges);
        float2 slope=cut.rg*2.f-1.f;
        float3 hill=float3(slope.x,sqrt(max(.02f,1.f-dot(slope,slope))),slope.y);
        // Keep the opposing walls in relief. Farther back, use the survey
        // normals at a fixed world resolution all the way to the skyline.
        float weight=relief ? .61f*joint:.867f*smoothstep(216.f,1170.f,d);
        n=normalize(mix(n,hill,weight*valid));
        float exposure=mix(cut.a,cut.b,smoothstep(.226f,.446f,sun.y));
        light=mix(1.f,mix(.036f,1.f,smoothstep(.12f,.821f,exposure)),valid*smoothstep(27.f,89.f,d));
    }
    // Break up repetition on the low-relief desert floor. The movement
    // is stored in world space, independent of camera and patch level.
    float2 drift=stone.sample(repeatLinear,p.xz*float2(.00079f,.00083f)).rg-.489f;
    float2 q=float2(.912f*p.x-.409f*p.z,.409f*p.x+.912f*p.z)
             +p.y*float2(-.174,.246)+22.f*drift;
    float4 scrub=canopy.sample(repeatLinear,q*.0117f);
    float4 tufts=canopy.sample(repeatLinear,q*.119f+.026f*scrub.rg);
    float3 wash=stone.sample(repeatLinear,q*.00216f).rgb;
    float patch=(scrub.r-.16f)*.421f+(tufts.b-.37f)*.26f+(wash.g-.5f)*.81f;
    float forest=smoothstep(.109f,.524f,field.a+.193f*patch)*valid;
    float life=mix(.031f,field.r,valid);
    float bright=mix(.461f,field.g,valid);
    float rust=saturate(mix(.601f,field.b,valid)+.246f*patch);
    float3 rock=countryStone(p,n,d,grain,cloud,rust,stone);
    if (relief && joint==0.f) return rock*(.78f+.342f*tint);
    float up=smoothstep(.578f,.937f,n.y+.142f*patch);
    float3 ground=rock;
    // A bare vertical face carries no soil, plants or scree.
    if (up>0.f) {
        float white=smoothstep(14200.f,28400.f,-p.z);
        float sanJuan=smoothstep(6410.f,9230.f,p.z);
        float bank=sanJuan*(1.f-smoothstep(-293.f,-222.f,p.y));
        float3 desert=mix(float3(.563,.314,.153),float3(.366,.106,.035),rust);
        desert=mix(desert,float3(.272,.18,.133),sanJuan);
        desert=mix(desert,float3(.443,.269,.143),white);
        float mantle=up*saturate(.921f-.704f*bright+.33f*patch+.14f*rust-.267f*white);
        float3 soil=mix(rock,desert,mantle);
        float needle=smoothstep(.311f,.783f,scrub.g+.67f*patch+.177f*cloud.b);
        float3 pine=mix(float3(.03,.048,.023),float3(.154,.172,.067),needle);
        float3 shrub=mix(float3(.193,.172,.061),pine,forest);
        shrub=mix(shrub,float3(.231,.296,.042),bank);
        float cover=smoothstep(.047f,.538f,life*.817f+.281f*(relief ? life:tint.x)+.416f*patch)*up;
        ground=mix(soil,shrub,cover*(.42f+.58f*needle));
        float3 shade=0;
        float shrubCoverage=0;
        // Resolve individual stands above the bridge loop, thinning into
        // sparse greasewood on the open floor of the valley.
        if (d>73.f) {
            float range=smoothstep(73.f,292.f,d);
            float4 colony=canopy.sample(repeatLinear,q*.0169f+.022f*wash.rb);
            float moss=saturate(.127f+1.102f*sqrt(life)+.398f*forest+white*.182f);
            float stand=smoothstep(.241f,.649f,colony.r+.513f*colony.a+.177f*patch);
            float speckle=smoothstep(.183f,.813f,scrub.r+.49f*scrub.a+.14f*colony.b);
            float islands=saturate(.86f*stand+.71f*speckle);
            float shadow=range*up*moss*islands;
            ground=mix(ground,pine,shadow);
            float4 leaf=canopy.sample(repeatLinear,q*.0274f+.067f*wash.rb);
            float bush=smoothstep(.126f,.729f,leaf.r+.25f*leaf.a+.17f*patch);
            float clusters=saturate(.371f+.41f*life+.743f*(wash.r-.5f)+.71f*(cloud.g-.47f));
            float3 plants=mix(float3(.154,.124,.051),pine,moss);
            shrubCoverage=bush*clusters*up*range;
            shade=plants;
        }
        float rubble=smoothstep(.228f,.762f,tufts.b+.31f*tufts.a+.15f*(cloud.g-.5f));
        float scree=up*(1.f-.77f*forest);
        ground*=1.f+scree*(.241f*rubble-.097f+.39f*(grain.r-.47f));
        ground=mix(ground,shade,shrubCoverage);
    }
    float value=clamp(.722f+.551f*bright+.314f*patch+.288f*(cloud.b-.5f),.541f,1.255f);
    if (relief) ground=mix(rock*(.78f+.342f*tint),ground,joint);
    if (d<=244.f) return ground*value;
    float3 bankShade=stone.sample(repeatLinear,p.xz*float2(.000221,.000328)+.042f*wash.rg).rgb;
    float dark=smoothstep(.476f,.671f,bankShade.r+.43f*(bankShade.g-.5f)+.43f*(wash.b-.5f));
    return ground*value*mix(float3(1.),float3(.644,.721,.833),dark*smoothstep(244.f,1060.f,d));
}

// The channel is 36 km long. World metres avoid low precision phase along
// the sweep. Only the short coordinate, distance across the river, is used.
static inline float3 countryRiver(float3 p,thread float3& n,float3 v,float edge,float d,
                                  float time,texture2d<float> stone,thread float3& emit) {
    float2 lane=p.xz*float2(.054f,.128f)-time*float2(.061f,.017f);
    float3 wave=stone.sample(repeatLinear,lane).rgb;
    float3 ripple=stone.sample(repeatLinear,lane*2.53f-wave.rg*.11f+time*.037f).rgb;
    n=normalize(float3(wave.g-.47f,4.86f,ripple.g-.46f));
    float rim=pow(saturate(1.f-dot(n,v)),3.2f);
    // A stable broad current remains legible at the overlook. The wet
    // margin follows the channel even where a thin arm of rock cuts in.
    float2 bend=p.xz*float2(.0051f,.0076f);
    float rippleScale=airNoise(bend*6.91f-time*.019f);
    float bar=airNoise(bend+float2(.031f,.014f)*rippleScale-time*.0017f);
    float laneEdge=abs(edge+.337f*(bar-.51f)+.091f*(rippleScale-.5f));
    float shoal=smoothstep(.48f,.993f,laneEdge+.135f*(wave.r-.48f));
    float channel=1.f-smoothstep(.12f,.983f,laneEdge+.263f*(bar-.5f));
    float current=saturate(.256f+.391f*bar+.281f*rippleScale+.092f*channel);
    float3 bed=mix(float3(.183,.149,.087),float3(.474,.271,.117),shoal);
    bed*=.726f+.427f*current;
    float foam=smoothstep(.697f,.843f,ripple.b+.42f*(wave.g-.48f));
    float glint=smoothstep(.43f,.659f,wave.g+.415f*ripple.r-.19f);
    bed=mix(bed,float3(.529,.624,.529),foam*.53f);
    float glass=saturate(.32f+rim+.416f*channel-.455f*shoal);
    float3 sky=mix(float3(.016,.047,.093),float3(.041,.123,.211),current);
    emit=sky*glass*(.391f+.61f*rim+.21f*glint);
    return bed*(.677f+.375f*wave.g);
}
