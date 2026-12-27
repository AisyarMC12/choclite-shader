#version 330 compatibility
#define DIM_NETHER
#define MODE_WEATHER
#include "lib/settings.glsl"
#include "lib/gbuf_head.glsl"
#include "lib/common.glsl"
#include "lib/sky.glsl"
#include "lib/lighting.glsl"

void main() {
    vec4 t = texture2D(texture, vTex);
    float d2 = dot(vViewPos, vViewPos);
    // Streaks right in front of the camera are the huge, distracting ones: they fade in between ~1.2 and 4.5 blocks.
    // Far streaks thin to half by 48 blocks. v0.4: opacity 0.55 (too much). v0.5: 0.16 (too little, streaks flickered in and out).
    // Now RAIN_OPACITY * 0.55 = 0.275 by default.
    float fade = smoothstep(1.5, 20.0, d2) * (1.0 - 0.5 * smoothstep(150.0, 2304.0, d2));
    float a = t.a * (RAIN_OPACITY * 0.55) * fade;
    if (a < 0.02) discard;                        // cheaper than blending a nearly invisible fragment
    // Pale neutral streaks lit by the shared weather light, brighter than 0.5 so they read against a grey overcast sky.
    float l = luma(weatherLight(vLm)) * 2.2 + 0.02;
    gl_FragData[0] = vec4(enc(vec3(l) * vec3(0.92, 0.97, 1.04)), a);
}

/* DRAWBUFFERS:0 */
