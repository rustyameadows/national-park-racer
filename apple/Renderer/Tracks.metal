#include <metal_stdlib>
using namespace metal;

struct TireStamp { float4 ends, state; };
struct TirePixel {
    float4 position [[position]];
    float4 shape; // signed width, circumferential phase, age, slip
};

vertex TirePixel trackVertex(uint vertexID [[vertex_id]], uint id [[instance_id]],
                             constant TireStamp* stamps [[buffer(0)]],
                             constant float4& view [[buffer(1)]]) {
    constexpr float2 corners[] = {{-1,0},{1,0},{1,1},{1,1},{-1,1},{-1,0}};
    float2 uv = corners[vertexID];
    TireStamp stamp = stamps[id];
    float2 line = stamp.ends.zw-stamp.ends.xy;
    float lengthM = max(length(line),.00001f);
    float2 direction = line/lengthM;
    float along = lengthM*uv.y+(uv.y-.5)*(.132/1.62);
    float2 p = stamp.ends.xy+direction*along+float2(direction.y,-direction.x)*stamp.state.w*uv.x;
    float phase = stamp.state.y-along*(1.62/.282);
    float age = saturate((view.z-stamp.state.x)/1200.);
    return {float4((p-view.xy)*float2(1./16.,-1./16.),.5,1.),float4(uv.x,phase,age,stamp.state.z)};
}

fragment half4 trackFragment(TirePixel i [[stage_in]]) {
    // The two shoulders stagger around the tire. Hard cornering smears the
    // tread into a broader groove. Max blending keeps overlapping ends even.
    float x = abs(i.shape.x), age = i.shape.z, slip = i.shape.w;
    float ridge = smoothstep(.41,.715,x)*(1.-smoothstep(.65,1.,x));
    float fresh = .44*(1.-smoothstep(0.,.023,age))+.56*(1.-smoothstep(0.,1.,age));
    float phase = fract(i.shape.y-.38*x+.173*i.shape.x);
    float stamp = 1.-smoothstep(.306,.49,abs(phase-.5));
    float tread = .578+.422*mix(stamp,1.,slip);
    float groove = (1.-smoothstep(.534,.811,x))*(.86+.14*slip);
    return half4(float4(groove*tread,ridge,slip*groove,groove)*fresh);
}
