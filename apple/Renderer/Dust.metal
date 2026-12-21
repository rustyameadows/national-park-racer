#include "Frame.h"

struct DustContact { float4 origin, drift; };
struct DustBillboard {
    float4 clip [[position]];
    float2 uv;
    float3 world;
    float4 info [[flat]]; // opacity, seed, age, grit flag
    float bed [[flat]];
};

// One puff, one low wake and a grain of kicked sand per contact. Evaluate
// flight analytically so a paused camera can orbit the same frozen particles.
vertex DustBillboard dustVertex(uint vertexID [[vertex_id]], uint id [[instance_id]],
                                constant DustContact* contacts [[buffer(0)]],
                                constant Frame& f [[buffer(1)]], constant uint& now [[buffer(2)]]) {
    constexpr float2 corners[] = {{-1,-1},{1,-1},{1,1},{1,1},{-1,1},{-1,-1}};
    float2 q = corners[vertexID % 6u];
    uint kind = vertexID / 6u;
    DustContact event = contacts[id];
    uint birth = uint(event.origin.w);
    float side = sign(event.drift.z), power = abs(event.drift.z), kick = event.drift.w;
    uint hash = (birth * 0x85ebca6bu) ^ (side > 0 ? 0x1b873593u : 0x68bc21ebu);
    hash = (hash ^ (hash >> 16u)) * 0x7feb352du;
    hash ^= hash >> 15u;
    float seed = float(hash & 1023u)/1024.f;
    float scatter = float((hash>>10u)&1023u)/1024.f;
    float lift = float((hash>>20u)&1023u)/1024.f;
    float age = float((now-birth)&65535u)/120.f + .007f*seed;
    float2 velocity = event.drift.xy;
    float2 ahead = normalize(velocity);
    float2 across = float2(-ahead.y,ahead.x)*side;
    float3 p = event.origin.xyz;
    p.xz += velocity*(.29f*age*exp(-age*2.6f)) - ahead*(.033f+age*(.44f+seed));
    p.xz += across*((scatter-.5f)*.12f+age*(.31f+scatter*1.19f+.44f*kick));
    float angle = seed*6.283185f + age*side;
    float2 radius;
    float alpha;
    if (kind == 0) {
        float rise = age*(.27f+1.21f*lift+.39f*kick) - age*age*.91f;
        p.y += .042f + max(0.f,rise);
        radius = float2(1.f,.82f)*(.16f+.077f*seed+age*(1.21f+.31f*kick));
        alpha = (.169f+.138f*lift+.085f*kick)*power*max(0.f,1.f-age/.985f);
    } else if (kind == 1) {
        p.xz -= velocity*.0087f + across*(age*.49f);
        p.y += .037f+.35f*age;
        radius = float2(1.f,.73f)*(.107f+.642f*age);
        alpha = .147f*power*max(0.f,1.f-age/.316f);
        seed = fract(seed+.419f);
        angle = -age*side;
    } else {
        float rise = age*(.66f+1.13f*seed+.50f*kick) - 3.8f*age*age;
        p.y += .013f + rise;
        p.xz += across*(.066f*seed + age*.413f);
        radius = float2(.62f,1.28f)*(.005f+.007f*scatter);
        alpha = (.56f+.29f*kick)*power*smoothstep(0.f,.021f,rise);
        if (scatter > .52f+.44f*kick) alpha = 0.f;
    }

    float3 right = normalize(f.inverseViewProjection[0].xyz);
    float3 up = normalize(f.inverseViewProjection[1].xyz);
    float2 uv = float2(cos(angle)*q.x+sin(angle)*q.y,cos(angle)*q.y-sin(angle)*q.x);
    float2 corner = (kind == 2 ? uv : q)*radius;
    float3 world = p + right*corner.x + up*corner.y;
    float4 clip = f.viewProjection*float4(world,1);
    alpha *= smoothstep(.37f,1.19f,clip.w);
    // Launch samples bunch up while the wheels are still gaining speed.
    if (kind != 2) alpha *= mix(.52f,1.f,smoothstep(.6f,5.f,length(velocity)));
    // Keep the driver's sightline clear as the camera passes through the wake.
    float3 toDriver = f.kart.xyz+float3(0,.39f,0)-f.eye.xyz;
    float u = saturate(dot(p-f.eye.xyz,toDriver)/max(.001f,dot(toDriver,toDriver)));
    float clearance = length(p-f.eye.xyz-u*toDriver);
    alpha *= mix(.26f,1.f,smoothstep(.16f,.47f,clearance));
    if (alpha < .0005f) clip = float4(0,0,-1,1);
    return {clip, kind == 2 ? q : uv, world, float4(alpha,seed,age,float(kind==2)),event.origin.y};
}

fragment half4 dustFragment(DustBillboard i [[stage_in]], constant Frame& f [[buffer(1)]],
                            texture2d<float> stone [[texture(2)]], texture2d<float> solar [[texture(7)]]) {
    constexpr sampler wrap(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
    float2 q = i.uv;
    float r = length(q);
    float alpha = i.info.x, seed = i.info.y, age = i.info.z;
    // Same lower-left solar quadrant and dry Joshua Tree palette as fx.wgsl.
    float2 site = (i.world.xz-f.probeRect.xy)/f.probeRect.z;
    float2 uv = clamp(site,.004f,.996f)*.5f + float2(0,.5f);
    float illumination = solar.sample(clampLinear,uv,level(0)).a;
    float3 light = mix(float3(.234,.312,.535),float3(1.056,1.074,1.01),illumination);
    float3 color;
    if (i.info.w > .5f) {
        color = float3(.197f+.87f*seed,.093f+.409f*seed,.057f+.13f*seed)*light;
        alpha *= 1.f-smoothstep(.24f,.986f,r+.137f*q.y);
    } else {
        float2 coords = float2(seed,seed*.41f)+q*.049f+float2(age*.026f,age*.113f);
        float coarse = stone.sample(wrap,coords).r;
        float fine = stone.sample(wrap,coords*3.31f+float2(.089,.332)).g;
        float variation = coarse*.73f+fine*.27f-.497f;
        float fog = 1.f-smoothstep(.062f,.97f,r+variation*1.367f);
        float phase = saturate(dot(f.sun.xyz,normalize(i.world-f.eye.xyz)));
        float rim = (pow(phase,4.f)*.7f+.34f)*smoothstep(.21f,.834f,r);
        color = float3(.887,.583,.351)*max(.22f,.834f+.219f*q.y+1.42f*variation)*light;
        color += float3(1,.67,.204)*rim*(.142f+.89f*illumination);
        color *= float3(1.12,1.006,.858);
        alpha *= saturate(fog*(.871f+3.47f*variation))*(1.f-smoothstep(.73f,1.f,r));
        alpha *= smoothstep(-.016f,.034f,i.world.y-i.bed);
    }
    return half4(half3(color*alpha),half(alpha));
}
