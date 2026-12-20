#pragma once
#include <metal_stdlib>
using namespace metal;

// Mirrors Frame in Renderer.swift. The strand renderer reads the prefix through hubs.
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
};

struct SkyOut { float4 position [[position]]; float2 clip; };
constexpr sampler clampLinear(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);
