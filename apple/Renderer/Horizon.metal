#include "Frame.h"

struct RidgePoint {
    float4 position [[position]];
    float3 p;
    float3 normal;
    float scrub;
};

// Keep the original survey posts along the horizon. Closer to Skull Rock,
// sample the same field more often so the transition has no long facets.
static float2 ridgeAxis(float2 index, float step) {
    float2 k = index-128.f;
    return sign(k)*step*(min(abs(k),24.f)*.25f+max(abs(k)-24.f,0.f));
}

vertex RidgePoint horizonVertex(uint id [[vertex_id]], uint row [[instance_id]],
                               constant float4& grid [[buffer(0)]],
                               constant Frame& f [[buffer(1)]],
                               texture2d<float> survey [[texture(0)]]) {
    float2 anchor = round((grid.xy+f.kart.xz)/grid.w)*grid.w-grid.xy;
    float2 xz = anchor+ridgeAxis(float2(id>>1,row+(id&1)),grid.w);
    float2 inverse = 1.f/float2(survey.get_width(),survey.get_height());
    float2 uv = ((xz+grid.xy)/grid.w+.5f)*inverse;
    float2 sample = survey.sample(clampLinear,uv,level(0.)).rg;
    constexpr float heightScale = 65535.f/12.f;
    float distance = length(xz-f.kart.xz);
    float y = sample.r*heightScale-grid.z;
    // Sink only the inner transition under the hand-sculpted ground.
    // Keep the true DEM heights beyond it and include the geodetic drop
    // used in web/gpu/runtime/contours.js at long range.
    y -= (1.-smoothstep(175.,660.,distance))*32.;
    y -= smoothstep(4536.,11008.,distance)*(distance*distance)/12742000.;
    float2 dx = float2(.5*inverse.x,0), dz = float2(0,.5*inverse.y);
    float x = survey.sample(clampLinear,uv-dx,level(0.)).r-survey.sample(clampLinear,uv+dx,level(0.)).r;
    float z = survey.sample(clampLinear,uv-dz,level(0.)).r-survey.sample(clampLinear,uv+dz,level(0.)).r;
    float3 n = normalize(float3(x*heightScale,grid.w,z*heightScale));
    float3 p = float3(xz.x,y,xz.y);
    float scrub = 1.-smoothstep(25.,60.,sample.g*255.);
    return {f.viewProjection*float4(p,1),p,n,scrub};
}

fragment half4 horizonFragment(RidgePoint i [[stage_in]], constant Frame& f [[buffer(1)]],
                              texture2d<float> stone [[texture(2)]]) {
    constexpr sampler repeatStone(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
    float3 ray = i.p-f.eye.xyz;
    float d = max(length(ray),.001f);
    ray /= d;
    float3 n = normalize(i.normal);
    float3 sun = f.sun.xyz;
    float west = pow(saturate(dot(ray,sun)),7.f);
    // Match frame.wgsl's warm sunward haze and blue-violet shadowed air.
    float3 air = mix(float3(.193,.196,.327),float3(.634,.383,.304),west);
    float4 broad = stone.sample(repeatStone,i.p.xz*.0013);
    float4 grain = stone.sample(repeatStone,i.p.xz*.019+.023*broad.r);
    float slope = saturate(.40+3.22*(dot(n,sun)-sun.y));
    float3 rock = mix(float3(.161,.123,.154),float3(.462,.296,.211),slope);
    rock *= mix(float3(1.),float3(.83,.87,.77),i.scrub);
    float detail = (.52*(broad.r-.5)+.39*(grain.g-.49)+.24*(grain.a-.45))*(1.-smoothstep(680.,4900.,d));
    rock *= 1.+detail;
    float aerial = 1.-exp(-max(0.f,d-47.f)*.000123f);
    float veil = mix(.38f,.965f,aerial);
    float3 ridge = mix(rock,air,veil);
    return half4(half3(ridge),1);
}
