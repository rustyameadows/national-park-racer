#include <metal_stdlib>
using namespace metal;

struct Vertex {
    float3 position, normal;
    float4 color;
    float part;
    float2 uv;
};
struct Frame {
    float4x4 viewProjection, inverseViewProjection, sunView, closeView, model;
    float4 eye, sun, kart, motion, hubs[4];
};
struct Out {
    float4 position [[position]];
    float3 p, n, tint, local;
    float kind [[flat]];
    float2 uv;
    float road;
};
static float3 turnWheel(float3 v, float phase, float yaw) {
    float s = sin(phase), c = cos(phase);
    v.yz = float2(c*v.y - s*v.z, s*v.y + c*v.z);
    s = sin(yaw); c = cos(yaw);
    v.xz = float2(c*v.x + s*v.z, -s*v.x + c*v.z);
    return v;
}
static void transform(thread float3& p, thread float3& n, float part, constant Frame& f) {
    if (part >= 0 && part < 4) {
        float4 hub = f.hubs[int(part)];
        float yaw = part >= 2 ? -f.motion.y*(.328 + .026*sign(hub.x)*f.motion.y) : 0;
        float spin = -f.motion.x/max(.025f, hub.y);
        p = turnWheel(p-hub.xyz, spin, yaw) + hub.xyz;
        p.y += hub.w;
        n = turnWheel(n, spin, yaw);
    }
    p = (f.model*float4(p,1)).xyz;
    n = (f.model*float4(n,0)).xyz;
}
vertex Out parkVertex(uint id [[vertex_id]], const device Vertex *v [[buffer(0)]],
                      constant Frame& f [[buffer(1)]]) {
    Vertex a = v[id];
    float3 p = a.position, n = a.normal;
    transform(p,n,a.part,f);
    return { f.viewProjection * float4(p,1), p, n, a.color.rgb, a.position, a.color.a, a.uv, -a.part-1 };
}
vertex float4 shadowVertex(uint id [[vertex_id]], const device Vertex *v [[buffer(0)]],
                           constant Frame& f [[buffer(1)]], constant uint& close [[buffer(2)]]) {
    float3 p = v[id].position, n = 0;
    transform(p,n,v[id].part,f);
    return (close ? f.closeView : f.sunView)*float4(p,1);
}
constexpr sampler repeatLinear(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
constexpr sampler sunSample(coord::normalized,address::clamp_to_edge,filter::linear,compare_func::less_equal);
static float shade(depth2d<float> map, float4 pp, float bias) {
    float3 p = pp.xyz;
    float2 coord = p.xy*float2(.5,-.5)+.5;
    float margin = max(abs(p.x),abs(p.y));
    if (margin>=1 || p.z<=0 || p.z>=1) return 1;
    float2 d = float2(.64/map.get_width(),.64/map.get_height());
    float z = p.z-bias;
    float shadow = map.sample_compare(sunSample,coord-d,z) + map.sample_compare(sunSample,coord+d,z)
                 + map.sample_compare(sunSample,coord+float2(-d.x,d.y),z)
                 + map.sample_compare(sunSample,coord+float2(d.x,-d.y),z);
    return mix(.25*shadow,1.,smoothstep(.84,1.,margin));
}
static float3 curve(float3 c) {
    c = max(c,0.);
    return saturate((c*(1.65*c+.12))/(c*(1.65*c+.53)+.19));
}
static float3 skyColor(float3 ray, float3 sun, texture2d<float> stone) {
    float h = saturate(ray.y), toward = saturate(dot(ray,sun));
    float3 col = mix(float3(.42,.67,1.15),float3(.023,.17,.46),smoothstep(.0,.36,h));
    float2 uv = ray.xz*.063/max(h+.04,.06);
    float noise = .61*stone.sample(repeatLinear,uv).r+.26*stone.sample(repeatLinear,uv*2.3).g
                +.13*stone.sample(repeatLinear,uv*5.7).r;
    float cloud = smoothstep(.55,.68,noise)*smoothstep(.015,.21,h);
    col = mix(col,float3(1.2,1.12,1.01),cloud*.86);
    return col+float3(1.,.82,.53)*(.36*pow(toward,8.)+2.*pow(toward,130.)+14.*smoothstep(.99969, .99981,toward));
}
struct SkyOut { float4 position [[position]]; float2 clip; };
vertex SkyOut skyVertex(uint id [[vertex_id]]) {
    float2 p = float2(id==1 ? 3 : -1, id==2 ? 3 : -1);
    return {float4(p,0,1),p};
}
fragment half4 skyFragment(SkyOut i [[stage_in]],constant Frame& f [[buffer(1)]],
                           texture2d<float> stone [[texture(2)]]) {
    float4 h = f.inverseViewProjection*float4(i.clip,.01,1);
    float3 ray = normalize(h.xyz/h.w-f.eye.xyz);
    return half4(half3(curve(skyColor(ray,f.sun.xyz,stone))),1);
}
static float3 trailSign(texture2d<float> signs, float2 uv, float grain) {
    constexpr sampler signSampler(coord::normalized, address::clamp_to_edge,
                                  filter::linear, mip_filter::linear);
    float3 label = signs.sample(signSampler, uv, bias(-.53f)).rgb;
    float3 stock = sqrt(max(float3(.003f), label)) * (.961f + .077f * grain);
    return pow(stock, float3(2.18f));
}

fragment half4 parkFragment(Out i [[stage_in]], constant Frame& f [[buffer(1)]],
                             depth2d<float> shadows [[texture(0)]], depth2d<float> contact [[texture(1)]],
                             texture2d<float> stone [[texture(2)]], texture2d<float> loom [[texture(3)]],
                             texture2d<float> leaves [[texture(4)]], texture2d<float> signs [[texture(5)]]) {
    float3 n = normalize(i.n + 1e-8), toEye = f.eye.xyz-i.p;
    float3 v = normalize(toEye), s = f.sun.xyz;
    if (dot(n,v)<0) n = -n;
    float nl = saturate(dot(n,s));
    float3 albedo = max(i.tint,0.);
    bool hero = i.kind >= 16.;
    float3 texP = hero ? i.local : i.p;
    float2 uv = texP.xz+float2(.519,.872)*texP.y;
    float4 grit = stone.sample(repeatLinear,uv*.57);
    float4 grain = stone.sample(repeatLinear,uv*4.31);
    float4 woven = loom.sample(repeatLinear,uv*5.);
    float shadeSun = shade(shadows, f.sunView*float4(i.p+n*.012,1), .0001+.00017*(1-nl));
    float nearShade = shade(contact,f.closeView*float4(i.p+n*.0018,1),.000018+.000027*(1-nl));
    float vis = min(shadeSun,nearShade);
    if (i.kind == 8.) {
        float4 leaf = leaves.sample(repeatLinear,i.uv);
        if (leaf.a < .4) discard_fragment();
        albedo *= .42+.97*leaf.g;
    }
    if (i.kind == 1.) {
        float pavement = 1.-smoothstep(-.09,.09,i.uv.x);
        float3 asphalt = float3(.145,.139,.133);
        float w = max(.01,fwidth(i.uv.y)*.6);
        float q = abs(i.uv.y);
        float yellow = (1.-smoothstep(.045-w,.045+w,abs(q-.114)))*saturate(i.road);
        float white = (1.-smoothstep(.055-w,.055+w,abs(q-3.396)))*saturate(i.road);
        asphalt = mix(asphalt,float3(.88,.55,.093),yellow*.82);
        asphalt = mix(asphalt,float3(.92,.86,.76),white*.80);
        albedo = mix(albedo,asphalt,pavement);
    }
    if (!hero) {
        float rough = .59*(grit.g-.48)+.42*(grain.g-.48)+.29*(grain.r-.48);
        albedo *= max(.50,1.+rough);
        if (i.kind<2.5) {
            float3 q = i.p-f.kart.xyz;
            float occlusion = exp(-dot(q.xz,q.xz)*6.)*exp(-abs(q.y)*3.);
            albedo *= 1.-.54*occlusion;
        }
    } else {
        albedo *= .92+.19*woven.g;
    }
    if (i.kind == 9.) albedo = trailSign(signs,i.uv,woven.r);
    float sky = saturate(n.y*.5+.5);
    float3 diffuse = mix(float3(.34,.205,.145),float3(.34,.465,.635),sky);
    if (hero) diffuse += float3(.32,.31,.295);
    float3 light = diffuse + float3(1.58,1.19,.84)*vis*(.07+.93*nl);
    float3 radiance = albedo*light;
    float ndh = saturate(dot(n,normalize(v+s)));
    float rim = pow(1.-saturate(dot(v,n)),3.);
    if (hero) {
        bool eye = i.kind == 25 || i.kind == 29;
        radiance += (.018+.052*rim)*float3(.85,.93,1.)*(.46+.54*sky);
        radiance += vis * pow(ndh,eye ? 90.f : 28.f)*(eye ? .85 : .045);
    } else {
        radiance += vis*pow(ndh,22.)*.023;
    }
    float distance = length(toEye);
    float haze = 1.-exp(-.0035*max(0.,distance-9.));
    radiance = mix(radiance,float3(.35,.54,.84),haze);
    return half4(half3(curve(radiance)),1);
}
