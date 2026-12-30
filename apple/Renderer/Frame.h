#pragma once
#include <metal_stdlib>
using namespace metal;

// Mirrors Frame in Renderer.swift, including the strand renderer.
struct Frame {
    float4x4 viewProjection, inverseViewProjection, sunView, closeView, model;
    float4 eye, sun, kart, motion, hubs[4];
    float4 probeRect;
    float4 lens;  // irradiance height, tan(vertical FOV/2), orbit radius, speed
    float4x4 lastWorld, lastKart; // unjittered current clip space into prior clip space
    float4 temporal; // history validity, sample sequence, subsample offset
    float4 race; // park + 1, course scale, circuit length, race seconds
    float4 weather; // rain, snow, dust, fog
    float4 clock;   // elapsed, solar phase, local effect, reserved
    float4 eyeRemainder; // sub-Float residual, w enables camera-relative perspective
    float4 bodyOffset;   // model origin relative to the exact eye
};

// Soft cover may grow across an off-road run. Clear only the cone
// between the attached chase camera and the driver. Detached views
// and the shadow passes keep the whole canopy.
static inline bool betweenEyeAndKart(constant Frame& f,float3 toEye) {
    if (f.kart.w<1.5f || dot(toEye,toEye)>=25.f) return false;
    float3 arm=f.kart.xyz+float3(0,.48,0)-f.eye.xyz;
    float reach2=dot(arm,arm);
    if (reach2<=.64f || reach2>=36.f) return false;
    float ratio=dot(-toEye,arm)/reach2;
    float3 offset=toEye+arm*ratio;
    float radius=.94f+.29f*(1.f-ratio);
    return ratio<1.17f && dot(offset,offset)<radius*radius;
}

// Keep fine geometry out of the large translation column of the world
// matrix. The first three columns include the jitter and any survey scale.
static inline float4 relativeClip(constant Frame& f,float3 delta) {
    return f.viewProjection*float4(delta,0.f)+float4(0.f,0.f,f.viewProjection[3].z,0.f);
}
static inline float4 landscapeClip(constant Frame& f,float3 p) {
    if (f.eyeRemainder.w==0.f) return f.viewProjection*float4(p,1.f);
    return relativeClip(f,(p-f.eye.xyz)-f.eyeRemainder.xyz);
}

struct SkyOut { float4 position [[position]]; float2 clip; };
constexpr sampler clampLinear(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);
