#include "Frame.h"
#include "Climate.h"
struct Vertex {
    float3 position, normal;
    float4 color;
    float part, rootHeight;
    float2 uv;
};
struct Out {
    float4 position [[position]];
    float3 p, n, tint, local;
    float kind [[flat]];
    float2 uv;
    float road;
    float2 feather;
};
static float3 turnWheel(float3 v, float phase, float yaw) {
    float s = sin(phase), c = cos(phase);
    v.yz = float2(c*v.y - s*v.z, s*v.y + c*v.z);
    s = sin(yaw); c = cos(yaw);
    v.xz = float2(c*v.x + s*v.z, -s*v.x + c*v.z);
    return v;
}
static float3 transform(thread float3& p, thread float3& n, float part, constant Frame& f) {
    if (part >= 0 && part < 4) {
        float4 hub = f.hubs[int(part)];
        float yaw = part >= 2 ? -f.motion.y*(.328 + .026*sign(hub.x)*f.motion.y) : 0;
        float spin = -f.motion.x/max(.025f, hub.y);
        p = turnWheel(p-hub.xyz, spin, yaw) + hub.xyz;
        p.y += hub.w;
        n = turnWheel(n, spin, yaw);
    }
    float3 body = (f.model*float4(p,0)).xyz;
    p = body+f.model[3].xyz;
    n = (f.model*float4(n,0)).xyz;
    return body;
}
vertex Out parkVertex(uint id [[vertex_id]], const device Vertex *v [[buffer(0)]],
                      constant Frame& f [[buffer(1)]]) {
    Vertex a = v[id];
    float3 p = a.position, n = a.normal;
    float3 body=transform(p,n,a.part,f);
    float4 clip=f.eyeRemainder.w>0.f ? relativeClip(f,body+f.bodyOffset.xyz) : f.viewProjection*float4(p,1);
    float3 local = float3(a.position.x,a.rootHeight,a.position.z);
    float2 uv = a.uv;
    if (a.color.a >= 16) {
        half2 xy = as_type<half2>(a.uv.x), za = as_type<half2>(a.uv.y);
        local = float3(float2(xy), float(za.x));
        uv = float2(float(za.y), a.part);
    }
    return { clip, p, n, a.color.rgb, local, a.color.a, uv, -a.part-1, float2(as_type<half2>(a.rootHeight)) };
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
// The near pass contains only the kart. The penumbra grows with the
// separation between a blocker and the receiving surface, staying small
// beneath the wheels while the hat casts a softer shadow into the sand.
static float kartVisibility(depth2d<float> map, float4 p, float bias, float phase) {
    if (max(abs(p.x),abs(p.y))>=1. || p.z<=0. || p.z>=1.) return 1.;
    float2 uv = p.xy*float2(.5,-.5)+.5;
    float z = p.z-bias;
    constexpr sampler raw(coord::normalized,address::clamp_to_edge,filter::nearest);
    float gap = 0.;
    const float2 r = float2(.0026,.0013);
    for (int j=0;j<4;++j) {
        float2 step = float2(j&1 ? r.x : -r.x,j&2 ? r.y : -r.y);
        gap = max(gap,z-map.sample(raw,uv+step));
    }
    float span = min(.0072f,.00081f+gap*.335f);
    if (gap<.00024f) return shade(map,p,bias);
    float2 dir = float2(cos(phase),sin(phase))*span;
    float shadow = map.sample_compare(sunSample,uv,z);
    for (int j=0; j<11; ++j) {
        shadow += map.sample_compare(sunSample,uv+dir*sqrt((float(j)+.5)/11.),z);
        dir = float2(-.73736888*dir.x-.67549029*dir.y,.67549029*dir.x-.73736888*dir.y);
    }
    return shadow/12.f;
}
vertex SkyOut skyVertex(uint id [[vertex_id]]) {
    float2 p = float2(id==1 ? 3 : -1, id==2 ? 3 : -1);
    return {float4(p,0,1),p};
}
static float3 trailSign(texture2d<float> signs, float2 uv, float grain) {
    constexpr sampler signSampler(coord::normalized, address::clamp_to_edge,
                                  filter::linear, mip_filter::linear);
    float3 label = signs.sample(signSampler, uv, bias(-.53f)).rgb;
    float3 stock = sqrt(max(float3(.003f), label)) * (.961f + .077f * grain);
    return pow(stock, float3(2.18f));
}

#include "Land.h"
#include "Kart.h"

// Precompute wrapped, mipmapped surface gradients once per asset load. Off-axis
// faces retain their fine relief without differentiating undersampled heights.
kernel void mineralGradient(texture2d<float,access::read> source [[texture(0)]],
                            texture2d<float,access::write> target [[texture(1)]],
                            uint2 pixel [[thread_position_in_grid]]) {
    float4 sum = 0.f;
    for (int y=-2; y<=2; ++y) for (int x=-2; x<=2; ++x) {
        float2 d = float2(x,y);
        float2 h = source.read(uint2((int2(pixel)+int2(x,y))&1023)).rb;
        sum += float4(d*h.x,d*h.y)*exp(-dot(d,d)*.43f);
    }
    target.write(saturate(.501961f+sum*.642f),pixel);
}

struct Canopy { float4 position [[position]]; float2 uv; float leaf [[flat]]; };
vertex Canopy canopyVertex(uint id [[vertex_id]], const device Vertex *v [[buffer(0)]],
                           constant Frame& f [[buffer(1)]]) {
    return {f.sunView*float4(v[id].position,1),v[id].uv,v[id].color.w};
}
fragment void canopyMask(Canopy i [[stage_in]], texture2d<float> leaves [[texture(0)]]) {
    if (i.leaf==8. && leaves.sample(clampLinear,i.uv).a<.38) discard_fragment();
}

// The light transport atlas is packed into floor, canopy, and height quadrants.
// The source atlas is in game units. probeRect and lens.x arrive in metres.
struct Probe { float3 bounce; float sky, ao, direct; };
static Probe readProbe(float3 p, constant Frame& f, texture2d<float> field) {
    float2 uv = (p.xz-f.probeRect.xy)/f.probeRect.z;
    float2 q = clamp(uv,.004f,.996f)*.5f;
    float lod = clamp(log2(max(.9f,length(fwidth(p))*2.17f)),0.f,5.f);
    float4 base = field.sample(clampLinear,q,level(lod));
    float4 cap = field.sample(clampLinear,q+float2(.5,0),level(lod));
    float4 extra = field.sample(clampLinear,q+float2(0,.5),level(lod));
    float2 bounds = extra.xy*f.lens.x+f.probeRect.w;
    float height = p.y-bounds.x;
    float t = smoothstep(.08,.92,(height+.105)/max(.432f,bounds.y-bounds.x));
    float4 light = mix(base,cap,t);
    return {light.rgb*light.rgb*float3(.757576,.571429,.454545),light.a,
            mix(extra.b,1.,smoothstep(.5,3.09,height)),extra.a};
}

// The survey supplies a cylindrical RGB scattering atlas. R carries lit vapour,
// G carries warm bounce and B carries optical coverage, all in linear space.
static float3 desertSky(float3 d, float3 sun, texture2d<float> clouds, texture2d<float> stone) {
    float west = pow(saturate(dot(d,sun)),5.4f);
    float3 blue = mix(float3(.146,.371,.673),float3(.041,.162,.462),smoothstep(-.04,.722,d.y));
    float3 hot = mix(float3(.736,.592,.591),float3(2.52,1.007,.358),west);
    float3 sky = mix(hot,blue,smoothstep(-.084,.196,d.y)*(.999-.217*west));
    float2 high = d.xz*float2(.196,.347)/max(.051f,d.y);
    float curl = stone.sample(repeatLinear,high*.47,level(2)).r;
    float trace = stone.sample(repeatLinear,high*1.55+.284*curl,level(1)).g;
    sky += smoothstep(.432,.675,.514*curl+.486*trace)*float3(.027,.03,.036)*smoothstep(.096,.39,d.y);
    float dist = length(d-sun);
    sky += float3(2.88,1.16,.355)*exp(-dist*6.04);
    float2 uv = float2(.5+atan2(d.x,-d.z)/6.283185,clamp(d.y,.002f,.998f));
    float3 field = clouds.sample(repeatLinear,uv,level(.01)).rgb;
    float3 shade = mix(float3(.373,.286,.367),float3(.337,.389,.604),smoothstep(.08,.53,d.y));
    float3 lower = mix(float3(.872,.612,.483),float3(.634,.408,.446),west);
    float3 light = field.b*shade + field.g*lower*.541
                 + field.r*float3(1.84,.807,.327)*(.992+1.03*west+1.1*exp(-dist*9.));
    sky = mix(sky,sky*(1.-field.b)+light,smoothstep(.01,.249,d.y)*.62+.304);
    return sky+float3(6.8,3.57,1.36)*exp(-dist*37.)+float3(28.,19.,11.)*(1.-smoothstep(.013,.015,dist));
}

static float3 mesaSky(float3, constant Frame&, texture2d<float>, texture2d<float>);
static float3 raceSky(float3, constant Frame&, texture2d<float>, texture2d<float>);
#include "IslandTime.h"
#include "BigBend.h"
#include "Arizona.h"
#include "California.h"
#include "Sierra.h"
#include "Passage.h"
#include "Staircase.h"
#include "CanyonCountry.h"
static float3 mountainSky(float3,constant Frame&);
fragment half4 skyFragment(SkyOut i [[stage_in]],constant Frame& f [[buffer(1)]],
                           texture2d<float> stone [[texture(2)]], texture2d<float> clouds [[texture(8)]]) {
    float4 h = f.inverseViewProjection*float4(i.clip,f.race.x<0.f ? 0.f:.01f,1);
    float3 ray = normalize(f.race.x<0.f ? h.xyz : h.xyz/h.w-f.eye.xyz);
    float3 c = f.race.x < -4.5 ? mountainSky(ray,f) : f.race.x < 0. ? mesaSky(ray,f,clouds,stone) : f.race.x > 0. ? raceSky(ray,f,clouds,stone) : desertSky(ray,f.sun.xyz,clouds,stone);
    if (f.race.x<=-9.f && f.race.x>=-12.f) c=islandMist(c,10000.f,ray,f,f.race.x);
    c=changedSky(c,ray,f);
    if (f.race.x==-22.f || f.race.x==-23.f) c=campSky(c,ray,f);
    return half4(half3(c),1);
}

static float3 aerial(float3 lit, float3 toEye, float3 sun) {
    float dist = length(toEye)*1.62;
    float3 ray = -normalize(toEye);
    float w = pow(saturate(dot(ray,sun)),7.f);
    float3 air = mix(float3(.193,.196,.327),float3(.634,.383,.304),w);
    float mist = 1.-exp(-max(0.f,dist-5.f)*.001075f);
    float3 transmission = mix(float3(1),float3(.871,.877,1.02),smoothstep(14.,215.,dist));
    return mix(lit*transmission,air,mist*(.63+.41*saturate(.36-ray.y*.59)));
}

#include "Race.h"
#include "Country.h"
#include "CedarMesa.h"
#include "Explore.h"

// Ground contact remains visible in soft forest light. Each footprint is
// expressed in the kart's own horizontal axes, including the wheel pairs.
static float raceContact(float3 p, constant float4* cars) {
    float dim = 0.f;
    for (uint j=0;j<uint(cars[0].x);j++) {
        float4 car = cars[2*j+1];
        float3 off = p-car.xyz;
        if (dot(off,off)>8.f) continue;
        float4 basis = cars[2*j+2];
        float2 q = float2(abs(dot(off.xz,basis.xy)),dot(off.xz,basis.zw));
        float2 a = q*float2(1.19,.87);
        float2 w = (q-float2(q.y>0 ? .70:.59,q.y>0 ? .75:-.78))*float2(5.1,4.1);
        float tire = exp2(-1.6*dot(w,w)-car.w*10.f);
        dim = max(dim, (.35*exp2(-1.47*dot(a,a))+.52*tire)*exp2(-car.w*3.7));
    }
    return 1.f-dim;
}
#include "Mojave.h"
#include "BlueRidge.h"

static inline half4 shadeSurface(bool raceOnly, bool driverOnly, Out i, constant Frame& f,
                                 constant float4* contacts,
                                 depth2d<float> shadows, depth2d<float> contact,
                                 texture2d<float> stone, texture2d<float> loom,
                                 texture2d<float> leaves, texture2d<float> signs,
                                 texture2d<float> nap, texture2d<float> field,
                                 texture2d<float> slopeMap, texture2d<float> tracks,
                                 texture2d<float> cedar) {
    float3 n = normalize(i.n+1e-8), toEye = f.eye.xyz-i.p;
    float3 v = normalize(toEye), s = f.sun.xyz;
    if (dot(n,v)<0) n = -n;
    float slope = 1.f-saturate(dot(n,s));
    float4 sunPos = f.sunView*float4(i.p+n*(.010+.018*slope),1);
    float farVis = shade(shadows,sunPos,(.000069+.000079*slope)*(f.race.z>0.f ? 1.f/3.f:1.f));
    float nearVis = kartVisibility(contact,f.closeView*float4(i.p+n*.0014,1),.000013+.000021*slope,
                                   f.temporal.y*2.39996f);
    float vis = min(farVis,nearVis);
    vis *= 1.-saturate(f.weather.w*1.05+.15*f.weather.x);
    if (!driverOnly && (raceOnly || f.race.x>0) && i.kind<16.) {
        float coverage = 1.f;
        float3 c = raceRadiance(i,n,v,f,vis,stone,loom,leaves,cedar,slopeMap,field,coverage);
        if (i.kind == 3.) c *= raceContact(i.p,contacts);
        if (i.kind < 10.) c = exposureSurface(c,i.p,n,v,f,stone,i.kind == 3. ? 1.f:0.f);
        return half4(half3(max(c,0.f)),half(coverage));
    }
    Probe probe = f.race.x< -4.5 ? Probe{float3(.097,.083,.038),.92,1.,1.} : f.race.x<0 ? Probe{float3(.144,.056,.028),.97,1.,1.} : readProbe(i.p,f,field);
    if (raceOnly || i.kind >= 16.) {
        float3 lit = kartRadiance(i,n,v,f,vis,stone,loom,nap,probe.bounce,probe.sky);
        // The camera kart's transform cannot reproject a passing rival.
        half tag = f.clock.w < -.5f ? 5.h : (i.uv.y>=0.f ? 3.h : 2.h);
        return half4(half3(max(lit,0.f)),tag);
    }
    vis *= mix(1.f,probe.direct,smoothstep(.84,1.,max(abs(sunPos.x),abs(sunPos.y))));
    float openness = landOpenness(i,n,stone);
    float3 mat = landMaterial(i,n,v,f,stone,loom,leaves,signs,slopeMap,cedar);
    if (i.kind==1.) mat = landTracks(mat,i,f,tracks);
    float hemi = .14+.86*saturate(n.y*.5+.5);
    float3 bounce = probe.bounce*(1.05-.49*n.y)*float3(.929,.937,.977);
    float3 ambient = hemi*float3(.237,.281,.452)*mix(.29f,1.f,probe.sky)+bounce+float3(.057,.033,.021);
    float nl = saturate(dot(n,s));
    float3 direct = float3(2.816,1.896,1.188)*nl*vis;
    float3 lit = mat*(ambient*mix(.55f,1.f,probe.ao)+direct)*openness;
    if (i.kind==1. || i.kind==2.) {
        float nh = saturate(dot(n,normalize(s+v)));
        float fresnel = pow(1.-saturate(dot(n,v)),4.f);
        lit += float3(1.,.775,.521)*vis*(.012+.023*fresnel)*pow(nh,i.kind==2. ? 13.f : 6.f);
        if (i.kind==2.) {
            lit *= mix(float3(.981,.973,1.043),float3(.967,.926,.927),smoothstep(0.,.44,vis*nl));
            lit += mat*(float3(.026,.038,.062)*(1.-vis)*openness
                        +float3(.248,.102,.041)*saturate(i.road-smoothstep(.11,.95,i.road)));
        } else {
            lit += mat*float3(.017,.032,.084)*(1.-vis);
        }
        lit *= landContact(i.p,f);
    } else if (i.kind==4. || i.kind==8.) {
        float leaf = i.kind==8. ? 1. : smoothstep(.305,.407,i.road);
        // Translucent foliage and waxy spines pass warm light through their
        // edges. The exposed tips receive more skylight than the dense base.
        float sky = mix(probe.sky,.94f,smoothstep(.5,14.,i.local.y));
        float wrap = saturate(.22f+.64f*dot(n,s));
        float facing = saturate(.25f+.75f*dot(-v,s));
        float3 key = float3(2.192,1.623,.914);
        float3 fill = float3(.247,.33,.48)*(.37+.63*sky)*(.744+.286*max(0.f,n.y));
        float3 leavesLit = mat*(fill+probe.bounce+.057+key*vis*wrap);
        leavesLit += mat*leaf*(key*(facing*.55+.158)*vis*(1.-.68*wrap)+float3(.134,.131,.067));
        leavesLit += mat*leaf*float3(.126,.117,.038)*pow(saturate(.61+.441*sky),3.f);
        float3 dry = mix(float3(.761,.757,.748),float3(.446,.586,.711),saturate(.28f+leaf));
        float3 cool = mix(float3(.68,.776,.982),float3(1.018,.962,.963),vis);
        float3 flora = leavesLit*dry*cool*mix(.71f,1.12f,probe.ao);
        float neutral = dot(flora,float3(.288,.58,.132));
        float root = smoothstep(0.,.876,i.local.y);
        lit = mix(neutral*float3(1.055,.977,.867),flora,.794f)*(.68+.537*root);
        lit += float3(.01,.005,.003)*(1.-smoothstep(13.,53.,length(toEye)));
    } else if (i.kind==7.) {
        lit = lit*(.36+.62*smoothstep(-.011,.36,i.local.y))+.063*mat*max(0.f,n.y);
    } else if (i.kind==9.) {
        lit += mat*(.19+.12*probe.sky);
    }
    if (i.kind < 10.) lit = exposureSurface(lit,i.p,n,v,f,stone,i.kind == 1. ? 1.f:0.f);
    return half4(half3(max(aerial(lit,toEye,s),0.f)),1);
}

fragment half4 parkFragment(Out i [[stage_in]], constant Frame& f [[buffer(1)]],
                             constant float4* contacts [[buffer(7)]],
                             depth2d<float> shadows [[texture(0)]], depth2d<float> contact [[texture(1)]],
                             texture2d<float> stone [[texture(2)]], texture2d<float> loom [[texture(3)]],
                             texture2d<float> leaves [[texture(4)]], texture2d<float> signs [[texture(5)]],
                             texture2d<float> nap [[texture(6)]], texture2d<float> field [[texture(7)]],
                             texture2d<float> slopeMap [[texture(9)]], texture2d<float> tracks [[texture(10)]],
                             texture2d<float> cedar [[texture(11)]]) {
    half4 c = shadeSurface(false,false,i,f,contacts,shadows,contact,stone,loom,leaves,signs,nap,field,slopeMap,tracks,cedar);
    if (c.a <= .001h) discard_fragment();
    return c;
}

fragment half4 groveFragment(Out i [[stage_in]], constant Frame& f [[buffer(1)]],
                             constant float4* contacts [[buffer(7)]],
                             depth2d<float> shadows [[texture(0)]], depth2d<float> contact [[texture(1)]],
                             texture2d<float> stone [[texture(2)]], texture2d<float> loom [[texture(3)]],
                             texture2d<float> leaves [[texture(4)]], texture2d<float> signs [[texture(5)]],
                             texture2d<float> nap [[texture(6)]], texture2d<float> field [[texture(7)]],
                             texture2d<float> slopeMap [[texture(9)]], texture2d<float> tracks [[texture(10)]],
                             texture2d<float> cedar [[texture(11)]]) {
    Out tree=i;
    tree.kind=8.f;
    half4 c = shadeSurface(true,false,tree,f,contacts,shadows,contact,stone,loom,leaves,signs,nap,field,slopeMap,tracks,cedar);
    if (c.a <= .001h) discard_fragment();
    return c;
}

// Opaque races have no fragment kill or alpha-to-coverage. Let the tile
// renderer reject hidden rock, road and kart fragments before shading.
constant float raceMaterial [[function_constant(4)]];
fragment half4 raceOpaque(Out i [[stage_in]], constant Frame& f [[buffer(1)]],
                             constant float4* contacts [[buffer(7)]],
                             depth2d<float> shadows [[texture(0)]], depth2d<float> contact [[texture(1)]],
                             texture2d<float> stone [[texture(2)]], texture2d<float> loom [[texture(3)]],
                             texture2d<float> leaves [[texture(4)]], texture2d<float> signs [[texture(5)]],
                             texture2d<float> nap [[texture(6)]], texture2d<float> field [[texture(7)]],
                             texture2d<float> slopeMap [[texture(9)]], texture2d<float> tracks [[texture(10)]],
                             texture2d<float> cedar [[texture(11)]]) {
    Out surface=i;
    bool driver=raceMaterial==16.f;
    if (raceMaterial>=0.f && !driver) surface.kind=raceMaterial;
    return shadeSurface(true,driver,surface,f,contacts,shadows,contact,stone,loom,leaves,signs,nap,field,slopeMap,tracks,cedar);
}

// Solid painted lava uses kind 5 and the -1 tag from makeRaceVertex.
fragment half4 basaltFragment(BasaltOut i [[stage_in]], constant Frame& f [[buffer(1)]],
                             constant float4* contacts [[buffer(7)]],
                             depth2d<float> shadows [[texture(0)]], depth2d<float> contact [[texture(1)]],
                             texture2d<float> stone [[texture(2)]], texture2d<float> loom [[texture(3)]],
                             texture2d<float> leaves [[texture(4)]], texture2d<float> signs [[texture(5)]],
                             texture2d<float> nap [[texture(6)]], texture2d<float> field [[texture(7)]],
                             texture2d<float> slopeMap [[texture(9)]], texture2d<float> tracks [[texture(10)]],
                             texture2d<float> cedar [[texture(11)]]) {
    Out surface={i.position,i.p,i.n,i.tint,i.local,5.f,float2(0),-1.f,i.feather};
    return shadeSurface(true,false,surface,f,contacts,shadows,contact,stone,loom,leaves,signs,nap,field,slopeMap,tracks,cedar);
}

fragment half4 glassFragment(Out i [[stage_in]], constant Frame& f [[buffer(1)]],
                            texture2d<float> stone [[texture(2)]], texture2d<float> field [[texture(7)]],
                            texture2d<float> clouds [[texture(8)]]) {
    float3 v = normalize(f.eye.xyz-i.p), n = normalize(i.n);
    float nv = dot(n,v);
    if (nv<=0.) discard_fragment();
    float rim = pow(1.-saturate(nv),4.f);
    float3 r = reflect(-v,n);
    if (i.kind == 11.) {
        // March the low-resolution skyline of the parked vehicles' surroundings.
        float3 sky = f.race.x< -4.5 ? mountainSky(r,f) : f.race.x<0 ? mesaSky(r,f,clouds,stone) : desertSky(r,f.sun.xyz,clouds,stone);
        float3 reflected = mix(float3(.091,.067,.045),sky,smoothstep(-.32,.21,r.y));
        float d = 3.15;
        for (int j=0;j<23 && f.race.x>=0;++j) {
            float3 pos = i.p+r*d;
            float2 uv = (pos.xz-f.probeRect.xy)/f.probeRect.z*.5;
            float4 heights = field.sample(clampLinear,uv+float2(0,.5),level(0));
            if (heights.y*f.lens.x+f.probeRect.w>pos.y-.08) {
                float3 cap = field.sample(clampLinear,uv+float2(.5,0),level(0)).rgb;
                float rock = smoothstep(.41,2.11,(heights.y-heights.x)*f.lens.x);
                float3 hit = mix(float3(.113,.081,.054),float3(.31,.149,.066),rock)*(.312+.754*heights.a)+.26*cap*cap;
                reflected = mix(hit,reflected,smoothstep(52.,111.,d));
                break;
            }
            d += .68+.162*d;
        }
        float3 c = float3(.014,.024,.022)+reflected*float3(.403,.454,.472)*(.35+rim+.125*abs(i.uv.y-.5));
        return half4(half3(aerial(c,f.eye.xyz-i.p,f.sun.xyz)),half(.76+.192*rim));
    }
    float glint = pow(saturate(dot(r,normalize(float3(.61,.43,.343)))),152.f);
    float light = pow(saturate(dot(r,normalize(float3(-.5,.633,.41)))),59.f);
    float3 tint = i.kind==28. ? float3(.154,.132,.126) : float3(.75,.682,.557);
    float3 color = mix(tint,float3(.834,.907,.958),.62*rim+.27*glint)+float3(1.8,1.764,1.7)*light;
    float alpha = saturate((i.kind==28. ? .022 : .238)+.179*rim+.74*glint+.68*light);
    return half4(half3(color),half(alpha));
}
