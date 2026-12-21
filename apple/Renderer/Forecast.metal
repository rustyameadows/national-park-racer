#include "Frame.h"
struct WeatherOut {
    float4 position [[position]];
    float2 uv;
    float4 tint;
    float shape [[flat]];
};

static float3 seeds(uint i) {
    uint3 v = (i+1u)*uint3(234683u,834191u,398267u);
    v ^= v >> 16u;
    v *= uint3(0x7feb352du,0x846ca68bu,0x9e3779b9u);
    return float3(v ^ (v>>15u))*(1.f/4294967296.f);
}

vertex WeatherOut weatherVertex(uint id [[vertex_id]],uint i [[instance_id]],
             constant Frame& f [[buffer(1)]],constant uint &first [[buffer(2)]],constant float4 *axles [[buffer(3)]]) {
    constexpr float2 corners[6] = { {-1,-1},{1,-1},{-1,1},{-1,1},{1,-1},{1,1} };
    const float2 uv = corners[id];
    const float3 r = seeds(i), b = seeds(i+100003u);
    const float t = f.clock.x;
    const float unit = f.race.z>0 ? 1.f : .43f;
    const uint mode = uint(f.clock.z);
    bool rain = mode == 1 || mode == 6, snow = mode == 2, leaf = mode == 5;
    float3 color = rain ? float3(.79,1.06,1.47) : snow ? float3(1.52,1.65,1.89) :
        mode == 8 ? float3(1.62,1.48,1.29) : mode == 9 ? float3(.49,.34,.26) : float3(1.31,.79,.39);
    float3 p;
    float2 extent;
    float angle = 0, alpha = 0, shape = 0;
    if (i >= first) {
        uint j = (i-first)/112*3;
        float3 right = axles[j+1].xyz, back = axles[j+2].xyz;
        float side = i%2 ? 1.f : -1.f;
        float age = fract(t*(1.73+r.x)+r.z);
        float v = saturate(axles[j].w/26.f);
        p = axles[j].xyz+unit*(right*side*(.69+age*(.14+b.y*.87)) + back*(.83+age*v*(5.+5.*r.y)));
        p.y += unit*(.1+age*(1.-age)*(.64+2.35*b.x));
        extent = float2(unit*(.018+age*.24)*(.6+b.z));
        alpha = (.24+.15*b.x)*v*(1.-age)*(1.-age);
        shape = 3;
    } else {
        float3 box = float3(47,22,47)*unit;
        float3 velocity = rain ? float3(3.2,-20.5,1.31) : snow ? float3(1.57,-2.73,.51) :
                          leaf ? float3(2.8,-2.64,1.2) : float3(10.6,-.39,-2.03);
        float3 drift = velocity*t*(.77+b.y*.38)*unit;
        if (!rain) drift += float3(sin(t*1.7+r.x*42.),sin(t*2.1+r.y*21.)*.57,cos(t*1.41+r.z*39.))*unit;
        float3 center = f.eye.xyz;
        p = center+(fract(r+(drift-center)/box+.5)-.5)*box;
        float dist = distance(f.eye.xyz,p)/unit;
        float fade = smoothstep(.72,3.75,dist)*(1.-smoothstep(14.,23.,dist));
        if (rain) {
            extent = float2(.008+.013*b.x,.21+.21*b.z)*unit;
            angle = .14;
            alpha = fade*(.19+.38*b.z)*f.weather.x;
            shape = 1;
        } else if (leaf) {
            angle = 6.28*r.x+t*(2.1+2.47*b.x);
            color = mix(float3(.64,.076,.016),float3(1.64,.81,.055),r.z);
            extent = unit*(.073+.095*b.y)*float2(.13+.87*abs(sin(angle)),1.05);
            alpha = fade*.97;
            shape = 2;
        } else {
            extent = (snow ? float2(.029) : float2(.055,.015))*(.56+b.z)*unit;
            angle = snow ? 0.f : .16;
            alpha = fade*(snow ? .94:.55)*(.56+.44*b.y);
            if (!snow) alpha *= 1.-smoothstep(1.,6.,(p.y-f.kart.y)/unit);
        }
    }
    float2 q = uv*extent;
    q = float2(cos(angle)*q.x-sin(angle)*q.y,sin(angle)*q.x+cos(angle)*q.y);
    float4 clip = f.viewProjection*float4(p,1);
    float2 lens = float2(length(float3(f.viewProjection[0].x,f.viewProjection[1].x,f.viewProjection[2].x)),1./f.lens.y);
    clip.xy += q*lens;
    if (alpha<.001 || clip.w<.16) clip = float4(2,2,2,1);
    return {clip,uv,float4(color,alpha),shape};
}
fragment half4 weatherFragment(WeatherOut i [[stage_in]]) {
    float2 v = i.uv;
    float radius = dot(v,v);
    float falloff = 1.-smoothstep(.06,1.,radius);
    if (i.shape == 2.) {
        float angle = atan2(v.x,v.y);
        float lobe = cos(5.*angle)*.18+cos(9.*angle)*.055;
        falloff = 1.-smoothstep(.59+lobe,.69+lobe,sqrt(radius));
    } else if (i.shape == 3.) falloff *= falloff;
    return half4(half3(i.tint.rgb),half(i.tint.a*falloff));
}
