#include <metal_stdlib>
using namespace metal;

// A compact list of the retained, non-rolling vertices. Their source positions
// stay immutable, so a repeated frame can never accumulate another transform.
struct ActingPoint {
    packed_float3 local;
    uint normal, destination, part, delta, span;
};
struct ActingDelta { float4 p, n; };
struct ActingVertex {
    float3 position, normal;
    float4 color;
    float part, rootHeight;
    float2 uv;
};

kernel void performDriver(const device ActingPoint *points [[buffer(0)]],
                          const device ActingDelta *shapes [[buffer(1)]],
                          constant float4 *pose [[buffer(2)]],
                          constant float *weights [[buffer(3)]],
                          device ActingVertex *mesh [[buffer(4)]],
                          uint i [[thread_position_in_grid]]) {
    ActingPoint a = points[i];
    float3 p = float3(a.local), n = max(float3(-1), float3(as_type<char4>(a.normal).xyz) / 127.f);
    for (uint j = 0; j < (a.span & 15u); ++j) {
        float weight = weights[(a.span >> 4) + j];
        if (weight > .00001f) {
            p += weight * shapes[a.delta+j].p.xyz;
            n += weight * shapes[a.delta+j].n.xyz;
        }
    }
    uint start = a.part * 3;
    float4 x = pose[start], y = pose[start+1], z = pose[start+2];
    float3x3 basis = transpose(float3x3(x.xyz, y.xyz, z.xyz));
    float3 q = basis*p + float3(x.w, y.w, z.w);
    // Inverse transpose preserves the sleeve and suspension shears. Retain
    // the determinant sign for reflected meshes from the authoring scene.
    float3x3 cof = float3x3(cross(basis[1],basis[2]), cross(basis[2],basis[0]), cross(basis[0],basis[1]));
    float3 transformed = (cof * n) * (dot(cof[0],basis[0]) < 0.f ? -1.f : 1.f);
    mesh[a.destination].position = q * (.62f/1.62f);
    mesh[a.destination].normal = dot(transformed,transformed) > 1e-15f ? normalize(transformed) : float3(0,1,0);
}
