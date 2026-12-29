#include "Frame.h"

// Directly consume the release's 32-byte driver vertices. A packed position
// keeps the signed normal at offset 12, followed by paint and the morph span.
struct CoatSource {
    packed_float3 p;
    uint axis, ink;
    float offset, span;
    uint tag;
};
struct CoatDelta { float4 p, n; };
struct CoatSample { float3 p, n; };
struct CoatCounts { uint guides, moving, runCount, parts, vertices, indices, deltas, weights, weightStart, first; };
struct CoatPose { float4 a, b, c; };
static float3 coatUnit(float3 v) {
    return v * rsqrt(max(1e-12f, dot(v,v)));
}
static uint coatPermutation(uint x) {
    uint a = (x ^ (x >> 16u)) * 0x7feb352du;
    uint b = (a ^ (a >> 15u)) * 0x846ca68bu;
    return b ^ (b >> 16u);
}
static float3 coatNormal(uint word) {
    return max(float3(-1), float3(as_type<char4>(word).xyz) / 127.f);
}
static float4 coatTint(uint word) {
    return float4(as_type<uchar4>(word)) / 255.f;
}
static CoatSample coatSkin(CoatSource src, const device CoatDelta* morph, const device float* weight,
                           constant CoatCounts& limits, bool moving) {
    CoatSample result = { float3(src.p), coatNormal(src.axis) };
    if (!moving) return result;
    if (!(src.offset >= 0 && src.offset <= float(limits.deltas) &&
          src.span >= 0 && src.span <= float((limits.weights + limits.weightStart) * 16u + 15u))) return result;
    uint offset = uint(src.offset), slots = uint(src.span);
    uint slot = slots >> 4u, count = slots & 15u;
    if (slot < limits.weightStart) return result;
    uint start = slot - limits.weightStart;
    if (offset + count > limits.deltas || start + count > limits.weights) return result;
    for (uint j = 0; j < count; ++j) {
        float amount = weight[start + j];
        if (amount > .00001f) {
            result.p += morph[offset+j].p.xyz * amount;
            result.n += morph[offset+j].n.xyz * amount;
        }
    }
    return result;
}

// The initial dispatch places all fibres. Later dispatches skip the static
// prefix and only follow the morphing triangles on cheeks and fingers.
kernel void growDriverCoat(const device CoatSource* vb [[buffer(0)]],
                          const device uint* ib [[buffer(1)]],
                          const device uint* runs [[buffer(2)]],
                          const device uint2* naps [[buffer(3)]],
                          const device CoatDelta* morph [[buffer(4)]],
                          const device float* weights [[buffer(5)]],
                          device uint4* output [[buffer(6)]],
                          constant CoatCounts& limits [[buffer(7)]],
                          uint index [[thread_position_in_grid]]) {
    uint id = limits.first + index;
    if (id >= limits.guides + limits.moving) return;
    bool moving = id >= limits.guides;
    uint start, seed, span;
    if (moving) {
        uint2 record = naps[id-limits.guides];
        start = record.x;
        seed = record.y & 0xffffffu;
        span = record.y >> 24u;
    } else {
        uint k = (id * runs[3]) % runs[0];
        uint lo = 2, hi = limits.runCount;
        while (lo + 1 < hi) {
            uint j = (lo + hi) >> 1u;
            if (runs[3*j] > k) hi = j; else lo = j;
        }
        start = runs[3*lo+1];
        seed = runs[3*lo+2] + k - runs[3*lo];
        span = 0;
    }
    if (start > limits.indices - 3) { output[id] = 0; return; }
    uint3 triangle = uint3(ib[start], ib[start+1], ib[start+2]);
    if (any(triangle >= limits.vertices)) { output[id] = 0; return; }
    CoatSource a = vb[triangle.x], b = vb[triangle.y], c = vb[triangle.z];
    uint part = (a.tag >> 16u) - runs[1];
    if (part >= limits.parts || (a.tag & 65535u) != 21u || a.tag != b.tag || a.tag != c.tag) {
        output[id] = 0;
        return;
    }
    uint bits = coatPermutation(seed);
    float2 q = (float2(bits & 65535u, bits >> 16u) + .5f) / 65536.f;
    if (q.x + q.y > 1.f) q = 1.f - q;
    float t = 1.f - (q.x + q.y);
    CoatSample A = coatSkin(a,morph,weights,limits,moving);
    CoatSample B = coatSkin(b,morph,weights,limits,moving);
    CoatSample C = coatSkin(c,morph,weights,limits,moving);
    float3 p = A.p*q.x + B.p*q.y + C.p*t;
    float3 n = coatUnit(A.n*q.x + B.n*q.y + C.n*t);
    float4 tint = coatTint(a.ink)*q.x + coatTint(b.ink)*q.y + coatTint(c.ink)*t;
    if (!moving) {
        float amount = .72f;
        if (part == 0) {
            float front = saturate((-p.z - .209f) * 7.3f);
            float nearFace = saturate((.361f - abs(p.x)) * 11.f);
            amount = 1.f - .683f * front * nearFace;
            uint species = runs[2];
            if (species == 2u || species == 9u) {
                amount += .441f * saturate((-p.y-.141f)*9.f) * front * nearFace;
                amount *= 1.f+.15f*cos(61.f*p.z+23.f*p.x)*sin(108.f*p.y);
            } else if (species == 1u || species == 6u || species == 7u || species == 10u) {
                amount *= 1.f+.56f*saturate((abs(p.x)-.27f)*5.f);
            }
        }
        float jitter = float(coatPermutation(seed ^ 0xaa264c11u) >> 8u) / 16777216.f;
        span = uint(floor(67.f * amount * (float(runs[4]) * .000001f) * (.53f + .73f*jitter)));
    }
    short4 root = short4(short3(rint(clamp(p*16384.f, -32768.f, 32767.f))), short(part));
    char4 axis = char4(char3(rint(n * 127.f)), char(min(span,127u)));
    uchar4 dye = uchar4(rint(saturate(tint)*255.f));
    output[id] = uint4(as_type<uint2>(root), as_type<uint>(axis), as_type<uint>(dye));
}

struct CoatStrand {
    float4 clip [[position]];
    float3 p, n, dir;
    float4 pigment;
    float3 flags;
};

vertex CoatStrand driverCoatVertex(uint index [[vertex_id]],
                                  const device uint4* guides [[buffer(0)]],
                                  constant Frame& frame [[buffer(1)]],
                                  const device CoatPose* poses [[buffer(2)]],
                                  constant float4& motion [[buffer(3)]]) {
    // The guide index also seeds the groom. Start it at zero for both
    // the complete coat and the smaller moving set, as in Coat.draw.
    bool close = motion.z > .5f;
    uint verticesPerStrand = close ? 9u : 3u;
    uint i = index / verticesPerStrand;
    uint id = index % verticesPerStrand;
    uint4 guide = guides[i];
    short4 coordinates = as_type<short4>(guide.xy);
    CoatPose pose = poses[coordinates.w];
    float3 root = float3(coordinates.xyz) / 16384.f;
    float3 n = coatUnit(coatNormal(guide.z));
    float lengthByte = float(guide.z >> 24u) / 127.f;
    float3x3 car = float3x3(frame.model[0].xyz, frame.model[1].xyz, frame.model[2].xyz);
    float3x3 rot = car * transpose(float3x3(pose.a.xyz, pose.b.xyz, pose.c.xyz)) * .62f;
    float3 anchor = float3(pose.a.w,pose.b.w,pose.c.w);
    float3 body = (rot*root + car*anchor*.62f) / 1.62f;
    float3 p = frame.model[3].xyz + body;
    float3 delta=frame.bodyOffset.xyz+body;
    float3 nv = coatUnit(rot*n);
    float3 view = coatUnit(frame.eyeRemainder.w>0.f ? -delta : frame.eye.xyz-p);
    if (dot(view,nv) < -.23f || guide.z == 0) return {float4(0,0,-1,1),0,0,0,0,0};
    float unit = length(float3(rot[0].x,rot[1].x,rot[2].x));
    float size = lengthByte * 1.91f * unit;
    uint bits = (i ^ ((i << 11u) | (i >> 21u))) * 0x9e3779b9u;
    float3 f = float3(bits & 1023u, (bits >> 10u) & 1023u, float(bits >> 20u)*.25f) / 1024.f;
    uint species = uint(motion.w);
    bool wool = species == 2u || species == 9u;
    bool plume = species == 4u || species == 11u;
    bool sleek = species == 3u || species == 5u;
    float3 tuft = root * (wool ? 38.f : 64.f);
    float3 waves = float3(sin(tuft.x+tuft.y*.634f), cos(tuft.y+tuft.z), sin(tuft.z+tuft.x*.831f));
    float3 comb = float3(.21f*root.x, -.868f, .54f+.484f*root.z);
    if (coordinates.w < 2) {
        float brow = smoothstep(-.095f,.159f,root.y);
        float flare = clamp(root.x*5.f,-1.f,1.f);
        float sweep = smoothstep(-.24f,.02f,-root.z);
        comb = float3(flare*(.584f+.213f*sweep), mix(-.663f,.53f,brow), .719f);
        if (plume) comb = float3(flare*.197f,-.24f+.219f*waves.x,1);
        if (wool) comb = float3(flare*.453f,-.9f+.293f*brow,.432f);
    }
    float3 scatter = .161f*waves + float3(.392f,.277f,.476f)*(f-.5f);
    float3 strand = comb + scatter + (wool ? .307f : .047f)*waves.yzx;
    float wind = saturate(abs(motion.x)*1.62f/46.f);
    float breeze = .039f*sin(15.f*motion.y + dot(root,float3(9,4,3))) + .217f*wind;
    float release = (sleek || plume ? .204f : .339f) + .19f*f.y;
    float3 flow = coatUnit(rot*(strand-n*dot(strand,n)+n*release) + coatUnit(car[2])*breeze);
    float edge = 1.f-abs(dot(nv,view));
    float len = (.012f+.014f*f.x)*size*(wool ? 1.36f : sleek ? .83f : 1.09f);
    float3 fuse = coatUnit(cross(nv,flow));
    float t = id == 2 ? 1.f : 0.f;
    float signX = id == 1 ? 1.f : -1.f;
    if (close) {
        constexpr ushort knots[] = {0,1,2,1,3,2,2,3,4};
        uint knot = knots[id];
        t = knot == 4 ? 1.f : .477f*float(knot >> 1u);
        signX = (knot & 1u) ? 1.f : -1.f;
    }
    float3 bend = nv*(.119f+.09f*f.y) + fuse*((wool ? .139f : .031f)*(waves.x+.641f*waves.y+.533f*(f.z-.5f)));
    float3 tangent = coatUnit(flow + 4.f*(1.f-2.f*t)*bend);
    float3 side = coatUnit(cross(tangent,view));
    float rootWidth = (close ? .00104f : .00116f)*size*(1.02f+.392f*(f.y-.5f));
    float width = max(.000487f,rootWidth)*(1.f-t*(.559f+.441f*t));
    float3 sweepBack = flow*t+4.f*t*(1.f-t)*bend;
    float3 tip = (side*width*signX+len*sweepBack-nv*(.0021f-.0017f*t)*size)/1.62f;
    float3 world = p + tip;
    float3 N = coatUnit(nv+.11f*t*(tangent-nv)+.066f*waves.z*rot[0]);
    float4 clip = frame.eyeRemainder.w>0.f ? relativeClip(frame,delta+tip) : frame.viewProjection*float4(world,1.f);
    return { clip, world, N, tangent, coatTint(guide.w), float3(t,edge,.271f*waves.z+.74f*f.z+.13f) };
}

static float coatShadow(depth2d<float> map, float4 clip, float biasZ) {
    if (max(abs(clip.x),abs(clip.y)) >= 1.f || clip.z <= 0.f || clip.z >= 1.f) return 1.f;
    constexpr sampler shadow(coord::normalized,address::clamp_to_edge,filter::linear,compare_func::less_equal);
    float2 uv = clip.xy * float2(.5f,-.5f) + .5f;
    return map.sample_compare(shadow,uv,clip.z-biasZ);
}

// Dry afternoon in the original shader's linear HDR.
fragment half4 driverCoatFragment(CoatStrand i [[stage_in]], constant Frame& frame [[buffer(1)]],
                                 depth2d<float> shadows [[texture(0)]], depth2d<float> contact [[texture(1)]]) {
    float3 n = coatUnit(i.n), l = frame.sun.xyz, v = coatUnit(frame.eye.xyz-i.p);
    float3 coat = pow(i.pigment.rgb,float3(2.18f));
    float4 samplePoint = float4(i.p+n*.0037f,1.f);
    float visible = min(coatShadow(shadows,frame.sunView*samplePoint,.00013f),
                        coatShadow(contact,frame.closeView*samplePoint,.000022f));
    float edge = i.flags.y, tip = i.flags.x;
    float3 halfVector = coatUnit(v+l);
    float axial = dot(halfVector,coatUnit(i.dir+n*.111f));
    float sheen = pow(saturate(1.f-axial*axial),8.f);
    float back = pow(saturate(dot(l,-v)),4.f);
    float exposed = saturate(dot(n,l)*.813f+.238f);
    float overhead = saturate(.32f+.69f*n.y);
    float soft = saturate(dot(n,coatUnit(v+float3(-.34f,.28f,.29f))));
    float3 key = float3(.314f,.391f,.642f)*(.21f+overhead) + float3(.367f,.243f,.153f)
                 + float3(2.52f,1.83f,.963f)*visible*exposed;
    float3 body = coat*(key+soft*.51f+.147f) + pow(coat,float3(.575f))*(.072f+.163f*overhead);
    float brightness = .766f+.384f*i.flags.z+.171f*tip;
    float3 scatter = mix(float3(.818f,.877f,1),float3(1,.741f,.448f),visible);
    float rim = visible*(.073f*exposed+.087f*back)*sheen+.307f*edge*edge*(.13f+.32f*overhead+.31f*visible+back*visible);
    float glint = .006f+.009f*overhead+.009f*soft+.024f*sheen*soft;
    float3 color = (body*brightness + scatter*(glint+rim)*(.558f+.481f*tip+sqrt(coat)))*(.629f+.397f*i.pigment.a);
    return half4(half3(color),2);
}
