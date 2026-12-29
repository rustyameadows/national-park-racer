#include "Frame.h"
#include "Climate.h"

static float luminance(float3 c) { return dot(c,float3(.2126,.7152,.0722)); }
static float distanceZ(depth2d<float> depth, int2 p, int2 size) {
    return .035f/max(.000005f,depth.read(uint2(clamp(p,int2(0),size-1))));
}
static float2 goldenStep(float2 d) { return float2(-.73736888*d.x-.67549029*d.y,.67549029*d.x-.73736888*d.y); }

// Depth is the original reversed, infinite projection. Recover normals in
// camera space using the nearer depth slope on either side of an edge.
static float obscurance(depth2d<float> depth, int2 p, int2 size, float z, float unit, float phase) {
    if (z>94.f) return 1.f;
    float3 ray = float3((float2(p)+.5-.5*float2(size))*unit,1.f);
    float dr = distanceZ(depth,p+int2(1,0),size)-z, dl = z-distanceZ(depth,p-int2(1,0),size);
    float dd = distanceZ(depth,p+int2(0,1),size)-z, du = z-distanceZ(depth,p-int2(0,1),size);
    float3 dx = float3(unit*z,0,0)+ray*(abs(dl)<abs(dr)?dl:dr);
    float3 dy = float3(0,unit*z,0)+ray*(abs(du)<abs(dd)?du:dd);
    float3 n = normalize(cross(dy,dx));
    float radius = clamp(z*.060f,.14f,1.14f);
    float extent = clamp(radius/(unit*z),5.f,75.f);
    float2 dir = float2(cos(phase),sin(phase));
    float occ = 0.f;
    constexpr int count = 18;
    for (int j=0; j<count; ++j) {
        float t = (float(j)+.46f)/float(count);
        float2 off = round(dir*(1.5+extent*t*t));
        float q = distanceZ(depth,p+int2(off),size);
        float3 delta = ray*(q-z)+float3(off*(unit*q),0.f);
        float d2 = dot(delta,delta);
        float range = saturate(1.-d2/(radius*radius));
        float bias = max(.00064f,z*unit*.25f);
        occ += range*range*max(0.f,(dot(delta,n)-bias)*rsqrt(.00000001f+d2)-.035f);
        dir = goldenStep(dir);
    }
    return max(.34f,1.f-occ*(2.35f/count)*(1.f-smoothstep(45.f,94.f,z)));
}

fragment half4 gatherLight(SkyOut i [[stage_in]], constant Frame& f [[buffer(1)]],
                           texture2d<float> scene [[texture(0)]], depth2d<float> depth [[texture(1)]],
                           depth2d<float> sunMap [[texture(2)]]) {
    int2 size = int2(scene.get_width(),scene.get_height());
    float2 uv = i.clip*float2(.5,-.5)+.5;
    int2 p = int2(uv*float2(size));
    float z = distanceZ(depth,p,size);
    float phase = fract(52.982f*fract(dot(i.position.xy,float2(.06711056,.00583715)))+.618034f*f.temporal.y);
    float ao = obscurance(depth,p,size,z,2.f*f.lens.y/float(size.y),phase*1.1);
    float2 dir = float2(cos(6.283*phase),sin(6.283*phase));
    float3 bloom = 0;
    for (int k=0;k<10;k++) {
        float r = (float(k)+.5)*.1;
        float3 s = scene.sample(clampLinear,uv+dir*(.0014+r*r*.019)*float2(float(size.y)/size.x,1)).rgb;
        bloom += min(s,5.f)*smoothstep(.85,2.12,luminance(s));
        dir = goldenStep(dir);
    }
    // A reversed-Z projection maps zero to a direction at infinity. Keep
    // that direction independent of kilometre-scale world translations.
    float4 farRay = f.inverseViewProjection*float4(i.clip,f.race.x<0.f ? 0.f:.035f,1);
    float3 ray = f.race.x<0.f ? farRay.xyz : farRay.xyz/farRay.w-f.eye.xyz;
    float sun = saturate(dot(normalize(ray),f.sun.xyz));
    float3 beam = 0.f;
    // In the wet forest the ground, sky and distant bank can be visible
    // in a single opening. Integrate only the first few metres of lit
    // spray, using the actual shadow test. Stop before the nearest trunk,
    // respect the end of the shadow map and preserve each seat's scale.
    float scale=f.race.z>0.f ? f.race.y:1.f;
    float rain=0.f;
    if (f.race.x==-9.f)
        rain=1.f-smoothstep(291.f,593.f,length(f.eye.xz/scale-float2(-550,164)));
    if (rain>0.f && z>1.55f) {
        constexpr int steps=14;
        constexpr sampler shadow(coord::normalized,address::clamp_to_edge,
                                  filter::linear,compare_func::less_equal);
        float span=min(31.f,z*length(ray)/scale);
        float3 start=(f.sunView*float4(f.eye.xyz,1)).xyz;
        float3 step=(f.sunView*float4(normalize(ray)*span*scale/float(steps),0)).xyz;
        float3 pos=start+step*phase;
        float transmission=0.f;
        for (int j=0;j<steps;++j) {
            float2 uvSun=pos.xy*float2(.5f,-.5f)+.5f;
            float edge=max(abs(pos.x),abs(pos.y));
            float open=sunMap.sample_compare(shadow,uvSun,pos.z-.000097f);
            transmission+=open*(1.f-smoothstep(.83f,.99f,edge));
            pos+=step;
        }
        float forward=pow(sun,4.f);
        float warmth=(.024f+.069f*forward+.087f*pow(sun,16.f))*span/(31.f*steps);
        float damp=rain*(1.f-.58f*f.weather.x-.32f*f.weather.w);
        beam=float3(1.04f,.839f,.532f)*transmission*warmth*damp;
    }
    if (rain<1.f && sun>.58f && z>1.5f) {
        float distance = min(z,78.f);
        float3 start = (f.sunView*float4(f.eye.xyz,1)).xyz;
        float3 step = (f.sunView*float4(ray*distance/10.f,0)).xyz;
        float3 point = start + step*phase;
        float transmission = 0.;
        constexpr sampler nearestSun(coord::normalized,address::clamp_to_edge,filter::nearest);
        for (int j=0;j<10;++j) {
            float2 coord = point.xy*float2(.5,-.5)+.5;
            float zSun = sunMap.sample(nearestSun,coord);
            transmission += (point.z-.000095<zSun || max(abs(point.x),abs(point.y))>1.) ? 1.f : 0.f;
            point += step;
        }
        beam += (1.f-rain)*float3(1.,.6,.34)*transmission*(.00032+.010*pow(sun,14.f))*min(distance/55.f,1.f);
    }
    return half4(half3(bloom*.0078f+beam),half(ao));
}

// A short edge-directed reconstruction removes hard diagonal steps without
// broadening the fine weave on surfaces that already have continuous coverage.
static float3 resolveColor(texture2d<float> scene, float2 uv, float2 unit, float3 center) {
    float3 a = scene.sample(clampLinear,uv+unit*float2(-.64,-.64)).rgb;
    float3 b = scene.sample(clampLinear,uv+unit*float2(.64,-.64)).rgb;
    float3 c = scene.sample(clampLinear,uv+unit*float2(-.64,.64)).rgb;
    float3 d = scene.sample(clampLinear,uv+unit*float2(.64,.64)).rgb;
    float4 l = sqrt(max(float4(luminance(a),luminance(b),luminance(c),luminance(d)),0.f));
    float y = sqrt(max(0.f,luminance(center)));
    float lo = min(y,min(min(l.x,l.y),min(l.z,l.w)));
    float hi = max(y,max(max(l.x,l.y),max(l.z,l.w)));
    if (hi-lo<max(.031f,.098f*hi)) return center;
    float2 axis = float2(-(l.x+l.y-l.z-l.w),l.x+l.z-l.y-l.w);
    axis = clamp(axis/(min(abs(axis.x),abs(axis.y))+.041f+.021f*hi),-5.f,5.f)*unit;
    float3 core = .5*(scene.sample(clampLinear,uv-axis*.1667).rgb+scene.sample(clampLinear,uv+axis*.1667).rgb);
    float3 wide = core*.5+.25*(scene.sample(clampLinear,uv-axis*.5).rgb+scene.sample(clampLinear,uv+axis*.5).rgb);
    float mid = luminance(wide);
    return mix(center,(mid<lo*lo || mid>hi*hi)?core:wide,.78f);
}

static float3 grade(float3 c) {
    float y = luminance(c);
    float3 saturated = mix(float3(y),c,1.062f);
    float3 hue = mix(float3(.946,.988,1.139),float3(1.045,1.017,.947),smoothstep(.028,.543,y));
    float3 x = max(float3(0),saturated*hue-.0038f);
    float3 a = x*mix(float3(.965,.964,.995),float3(1.042,1.021,1.023),smoothstep(.032,.48,y));
    float3 toned = (a*(2.21*a+.285))/(a*(2.12*a+.83)+.244);
    return min(mix(toned,1.-exp(-x),.247f),.997f);
}

struct Print {
    half4 display [[color(0)]];
    half4 history [[color(1)]];
};

// Alpha in the opaque scene identifies park, kart and spinning tires. In the
// history it holds linear depth with a negative sign for the moving object.
// A newly uncovered patch must not inherit colour from a foreground surface.
static float3 reconstruct(float3 current, float z, float tag, float2 clip, float2 uv, float2 unit,
                          float blur, constant Frame& f, texture2d<float> history, texture2d<float> scene) {
    if (f.temporal.x < .5 || tag > 3.5f) return current;
    float4 currentClip = float4(clip,.035f/z,1);
    bool rider = tag>1.5;
    float4 pp = rider ? f.lastKart*currentClip : f.lastWorld*currentClip;
    if (pp.w<=0.f) return current;
    float2 q = pp.xy/pp.w*float2(.5,-.5)+.5;
    if (any(q<=0.f) || any(q>=1.f)) return current;
    float4 old = history.sample(clampLinear,q,level(0));
    float expected = z*pp.w;
    float target = rider ? -expected : expected;
    float scale = 1.f/max(.25f,expected);
    float miss = abs(old.w-target);
    float confidence = 1.f-smoothstep(.004f,.036f,miss*scale);
    if ((f.race.z > 0.f || f.race.x < 0.f) && confidence < .99f) {
        // A bilinear depth on a silhouette blends sky with leaves, or a
        // moving kart with road. Test the four surfaces before blending
        // their radiance. An uncovered surface still starts fresh.
        float2 pixel = q/unit-.5f;
        int2 base = int2(floor(pixel)), edge = int2(history.get_width(),history.get_height())-1;
        float2 frac = fract(pixel);
        float3 radiance = 0.f;
        float total = 0.f;
        for (int j=0;j<4;++j) {
            int2 offset = int2(j&1,j>>1);
            float4 v = history.read(uint2(clamp(base+offset,int2(0),edge)));
            float2 weights = mix(1.f-frac,frac,float2(offset));
            float weight = weights.x*weights.y*(1.f-smoothstep(.006f,.046f,abs(v.w-target)*scale));
            total += weight;
            radiance += weight*v.rgb;
        }
        if (total<.025f) return current;
        old.rgb = radiance/total;
        confidence = smoothstep(.025f,.65f,total);
    }
    if (confidence<.001f) return current;
    float2 dx = float2(unit.x,0), dy = float2(0,unit.y);
    float3 a = scene.sample(clampLinear,uv+dx).rgb;
    float3 b = scene.sample(clampLinear,uv-dx).rgb;
    float3 c = scene.sample(clampLinear,uv+dy).rgb;
    float3 d = scene.sample(clampLinear,uv-dy).rgb;
    float3 lo = min(current,min(min(a,b),min(c,d)));
    float3 hi = max(current,max(max(a,b),max(c,d)));
    float motion = length((q-uv)/unit);
    float moving = smoothstep(.2f,9.f,motion);
    float3 margin = (.035f+.117f*(1.f-moving))*(hi-lo)+.0018f+.009f*current;
    margin += .12f*smoothstep(.5,3.,blur)*current;
    float3 prior = clamp(old.rgb,lo-margin,hi+margin);
    float blend = mix(.865f,.605f,moving);
    if (tag>2.5) blend *= 1.f-.83f*smoothstep(.025f,2.f,abs(f.lens.w));
    return mix(current,prior,blend*confidence);
}

// Resolve fog and the two lamp beams in world space after temporal history.
// This keeps headlights fixed to the chassis while the chase camera orbits.
static float3 atmosphere(float3 c,float depth,float tag,float2 clip,constant Frame& f,bool sky) {
    if (sky || (f.clock.y==0 && f.weather.w==0)) return c;
    float4 h = f.inverseViewProjection*float4(clip,.035/depth,1.);
    float3 p = h.xyz/h.w;
    float metric = f.race.z>0 ? 1.f : 2.5f;
    float3 to = (p-f.eye.xyz)*metric;
    float dist = length(to);
    float3 offset = (p-f.kart.xyz)*metric;
    float lum = dot(c,float3(.213,.715,.072));
    float3 base = c;
    float show = saturate(1.-smoothstep(2.2,4.3,lum));
    if (f.clock.y==1.) {
        float rim = pow(saturate(dot(normalize(to),f.sun.xyz)),6.f);
        float sunrise=f.race.x<=-22.f && f.race.x>-24.f ? 1.f-smoothstep(.036f,.17f,f.sun.y):0.f;
        c = c*mix(float3(1.23,.812,.627),float3(.821,.94,1.097),sunrise)+float3(.004,.002,.021);
        // The Colorado Plateau already carries an altitude-dependent
        // aerosol layer. Preserve the silhouettes on the camp horizon.
        float dry=f.race.x<=-22.f && f.race.x>-24.f ? .19f-.158f*sunrise:1.f;
        c += float3(.20,.078,.012)*rim*dry*smoothstep(7.,66.,dist);
    }
    if (f.weather.w>0.) {
        float shade = saturate(.66*f.weather.y+.85*f.weather.x);
        c = mix(c,float3(lum)*float3(.79,.961,1.18),.24*shade);
    }
    if (f.clock.y==2.) {
        float3 back = normalize(f.model[2].xyz);
        float3 right = normalize(f.model[0].xyz);
        float ahead = -dot(offset,back), x = dot(offset,right);
        float across = max(0.f,abs(x)-.70);
        float width = 1.28+max(ahead,0.f)*.32;
        float cone = (1.-smoothstep(.31,1.56,across/width))*smoothstep(.74,2.54,ahead)
                   *(1.-smoothstep(15.,46.,ahead))*(1.-smoothstep(2.7,6.9,abs(offset.y)));
        float warm = exp(-abs(ahead-5.)*.079)*cone*f.kart.w;
        float passenger = tag>1.5 ? (1.f-smoothstep(3.1,10.5,length(offset)))*f.kart.w : 0.f;
        float local = exp(-dot(offset,offset)*.114)*f.kart.w;
        float3 blue = mix(float3(lum),c,.84)*float3(.126,.199,.361)+float3(.006,.012,.028);
        c = blue + warm*(base*float3(.98,.747,.412)+float3(.148,.102,.051));
        c += local*float3(.046,.041,.034);
        c = mix(c,base*float3(.69,.76,.92)+float3(.018,.025,.049),passenger*.78);
        c = mix(base*.9,c,show);
    }
    float mist = f.weather.w;
    float height = offset.y;
    if (f.race.x<0.f) {
        // The mesa shader already integrates dry air out to the skyline.
        // Limit drifting dust to the low layer beside the road. Beyond it,
        // use a broad bank across the valley so the rims remain legible.
        float metres = dist/metric;
        float dust = 1.f-exp(-max(0.f,metres-14.f)*.004f);
        float optical = 0.f;
        if (mist>0.f) {
            float2 wind = float2(-2.3f,.47f)*f.clock.x;
            float2 local = mix(f.eye.xz,p.xz,min(1.f,90.f/max(metres,1.f)));
            float eddy = airNoise((local+wind)*.038f);
            float low = exp(-abs(height-.65f)*.28f);
            float ground = 1.f-exp(-max(0.f,metres-2.4f)*.019f);
            float bank = airNoise((p.xz+wind)*.00076f);
            float basin = 1.f-smoothstep(-180.f,385.f,p.y);
            optical = mist*ground*(.23f+.33f*eddy+f.weather.z*.58f*low*eddy);
            optical += mist*(1.f-exp(-metres*.00084f))*(.49f+.37f*bank+.29f*basin);
            optical += mist*.000035f*metres;
        }
        if (f.clock.y == 2.f) optical += .24f*dust+.000043f*metres;
        if (f.clock.y == 1.f) optical += (.12f*dust+.000026f*metres)*
            (f.race.x<=-22.f && f.race.x>-24.f ? .23f*smoothstep(.022f,.148f,f.sun.y):1.f);
        return mix(c,hazeColor(f),.93f*(1.f-exp(-optical)));
    }
    float density = 0.;
    if (mist>0.) {
        float2 q = p.xz*metric*.047+float2(-.062,.013)*f.clock.x;
        float bank = airNoise(q);
        float low = exp(-abs(height-.65)*.34);
        density = (.009+.016*bank)*mist+mist*mist*.029*low*bank;
        if (f.clock.z == 7.) density *= .29+4.5*low*smoothstep(.49,.82,bank);
        if (f.weather.z > 0.) density *= .35+2.1*low;
        if (f.clock.z == 4.) density *= 1.43;
    }
    if (f.clock.y == 2.) density += .005;
    if (f.clock.y == 1.) density += .002;
    float a = 1.-exp(-density*max(0.f,dist-6.1));
    return mix(c,hazeColor(f),a*.93);
}

fragment Print printImage(SkyOut i [[stage_in]], constant Frame& f [[buffer(1)]],
                          texture2d<float> scene [[texture(0)]], depth2d<float> depth [[texture(1)]],
                          texture2d<float> indirect [[texture(2)]], texture2d<float> history [[texture(3)]]) {
    int2 size = int2(scene.get_width(),scene.get_height());
    float2 uv = i.position.xy/float2(size), unit = 1.f/float2(size);
    // Utah's far relief extends tens of kilometres. Only a cleared
    // reversed-Z pixel is sky. Reserve the largest finite half for it,
    // keeping the far land separate in the history buffer as well.
    float rawDepth = depth.read(uint2(i.position.xy));
    bool mesa = f.race.x<0.f;
    bool sky = mesa ? rawDepth==0.f : rawDepth<.035f/5000.f;
    float z = .035f/max(mesa ? .035f/60000.f:.000005f,rawDepth);
    if (mesa && sky) z=65504.f;
    float4 pixel = scene.read(uint2(i.position.xy));
    float3 c = pixel.rgb;
    float phase = fract(52.982f*fract(dot(i.position.xy,float2(.06711056,.00583715)))+.618034f*f.temporal.y);
    // Only pull focus during a close, slow orbit. Keep the road and skyline
    // sharp from the driving camera, and reject near occluders in the blur.
    float aperture = (1.-smoothstep(2.18,3.02,f.lens.z))*(1.-smoothstep(1.f,7.f,abs(f.lens.w)));
    float radius = 6.6f*aperture*smoothstep(.24f,1.f,1.f-f.lens.z/z)*float(size.y)/1080.f;
    if (radius>.55f) {
        float2 dir = float2(cos(phase*6.283),sin(phase*6.283));
        float3 sum = c;
        float weight = 1.f;
        for (int k=0;k<19;++k) {
            float2 q = uv + dir*unit*radius*sqrt((float(k)+.5)/19.);
            float dest = distanceZ(depth,int2(q*float2(size)),size);
            float w = smoothstep(f.lens.z*1.17f,f.lens.z*1.65f,dest);
            sum += scene.sample(clampLinear,q).rgb*w;
            weight += w;
            dir = goldenStep(dir);
        }
        c = mix(c,sum/weight,smoothstep(.55,1.75,radius));
    } else {
        c = mix(c,resolveColor(scene,uv,unit,c),f.temporal.x>.5 ? .43f : 1.f);
    }
    float4 light = indirect.sample(clampLinear,uv);
    float ao = light.w;
    c *= float3(ao,.94*ao+.06,.84*ao+.16);
    c += light.rgb;
    c = reconstruct(c,z,pixel.a,i.clip,uv,unit,radius,f,history,scene);
    // Zero is never valid scene depth. A passing opponent must leave
    // neither negative player depth nor positive scenery depth behind.
    half4 next = half4(half3(c),half(pixel.a>3.5f ? 0.f : (pixel.a>1.5f ? -z : z)));
    c = atmosphere(c,z,pixel.a,i.clip,f,sky);
    float2 axis = uv-.5;
    float radial = dot(axis,axis);
    c *= .861*(1.012-.765*radial*radial-.172*radial);
    // Store linear values. The sRGB color attachment performs the only transfer.
    float3 linear = grade(c);
    linear += .006f*(phase-.5f)*sqrt(max(linear,.001f));
    return {half4(half3(saturate(linear)),1),next};
}
