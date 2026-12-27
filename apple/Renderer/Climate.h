#pragma once

// Lighting in linear scene space. The original film response, contact pass and
// temporal filtering remain shared between both cameras and all four forecasts.
static float airHash(float2 x) {
    float3 p = fract(x.xyx*float3(.1031,.1030,.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
static float airNoise(float2 x) {
    float2 p = floor(x), q = fract(x);
    q *= q*(3.-2.*q);
    return mix(mix(airHash(p),airHash(p+float2(1,0)),q.x),
               mix(airHash(p+float2(0,1)),airHash(p+1.),q.x),q.y);
}
static float3 hazeColor(constant Frame& f) {
    float3 c = mix(float3(.42,.514,.64),float3(.70,.78,.91),f.weather.y);
    if (f.clock.z == 7) c = float3(.71,.724,.731);
    if (f.weather.z>0) c = f.clock.z==8 ? float3(.93,.83,.71) :
        f.clock.z==9 ? float3(.35,.278,.27) : float3(.82,.516,.289);
    if (f.clock.y == 1.) c *= float3(1.27,.73,.52);
    if (f.clock.y == 2.) c *= float3(.038,.067,.124);
    return c;
}
static inline float3 changedSky(float3 c, float3 dir, constant Frame& f) {
    if (f.clock.y == 0 && f.weather.w == 0) return c;
    float3 s = f.sun.xyz;
    float h = saturate(dir.y), dist = length(dir-s);
    float2 sky = dir.xz/(h+.24);
    float2 flow = sky*2.36+float2(.013,-.005)*f.clock.x;
    float vapor = airNoise(flow)*.52+airNoise(flow*2.8)*.30+airNoise(flow*7.4)*.18;
    if (f.clock.y == 1.) {
        float w = pow(saturate(dot(dir,s)),6.f);
        float3 hot = mix(float3(1.55,.56,.267),float3(3.28,1.18,.375),w);
        float3 gradient = mix(hot,float3(.082,.134,.399),smoothstep(-.06,.52,h));
        c = mix(c*float3(1.33,.704,.58),gradient,.46);
        c += float3(1.66,.53,.104)*exp(-dist*4.9);
    } else if (f.clock.y == 2.) {
        float2 st = float2(atan2(dir.z,dir.x),asin(clamp(dir.y,-1.f,1.f)))*127.324f;
        float rnd = airHash(floor(st));
        float2 delta = fract(st)-float2(.18+.64*fract(53.2*rnd),.18+.64*fract(1.327*rnd*227.));
        float star = smoothstep(.962,.999,rnd)*exp(-dot(delta,delta)*74.)*smoothstep(.005,.24,h);
        float3 midnight = mix(float3(.045,.084,.162),float3(.0028,.008,.034),smoothstep(-.08,.49,h));
        c = midnight+float3(.017,.025,.049)*vapor+float3(.74,.92,1.38)*star;
        float moon = 1.-smoothstep(.028,.031,dist);
        c += float3(.49,.68,1.12)*(2.74*moon+.39*exp(-dist*12.8)+.088*exp(-dist*4.8));
    }
    float overcast = saturate(f.weather.w*1.8+f.weather.x*.28+f.weather.y*.22);
    // At island overlooks the sky continues below the eye line. The
    // horizontal cloud projection flattens there. Let it disappear
    // continuously into the same mist colour as the distant terrain.
    if (f.race.x<=-9.f && f.race.x>=-12.f) vapor=mix(.507f,vapor,smoothstep(-.002f,.099f,dir.y));
    float3 layer = hazeColor(f)*mix(.55,1.14,smoothstep(.22,.73,vapor));
    layer *= 1.06-.44*smoothstep(.025,.43,h);
    return mix(c,layer,saturate(overcast*(1.04-.26*smoothstep(.12,.69,h))));
}

// Stable world-space water and snow cover. Puddles fill shallow patches,
// wet shoulders pick up the sky, and flakes settle on upward-facing surfaces.
static inline float3 exposureSurface(float3 c, float3 p, float3 n, float3 v, constant Frame& f,
                              texture2d<float> stone, float track) {
    if (f.weather.x+f.weather.y<.001 || n.y<.09) return c;
    float size = f.race.z>0 ? 1.f : 2.5f;
    float2 q = p.xz*size;
    constexpr sampler climateRepeat(coord::normalized,address::repeat,filter::linear);
    float2 grain = stone.sample(climateRepeat,q*.073,level(1)).rg;
    float field = grain.x*.42 + airNoise(q*.31)*.58;
    float face = smoothstep(.29,.92,n.y);
    if (f.weather.y>.1) {
        float fleck = smoothstep(.12,.67,field);
        float cover = face*mix(.58,.88,fleck)*mix(1.,.58,track);
        float3 white = float3(.947,1.05,1.26)*(.113+.54*sqrt(max(.001f,dot(c,float3(.24,.62,.14))))+.19*grain.g);
        return mix(c,white,cover);
    }
    float wet = f.weather.x*face, nv = saturate(dot(n,v));
    float pool = smoothstep(.50,.69,field)*smoothstep(.72,.98,n.y);
    float2 cells = q*2.16;
    float cycle = fract(f.clock.x*1.78+airHash(floor(cells)));
    float splash = abs(length(fract(cells)-.5)-cycle*.42);
    float ring = (1.-smoothstep(.018,.053,splash))*(1.-cycle)*pool;
    float reflection = pow(1.-nv,3.85f);
    float glint = pow(saturate(dot(reflect(-v,n),f.sun.xyz)),36.f);
    c *= 1.-wet*(.18+.19*pool);
    return c+wet*(float3(.35,.493,.685)*((.28+.82*pool)*reflection+.15*ring+.075*pool)
               +float3(1.12,1.06,.906)*glint*(.073+.8*pool));
}
