#version 330 compatibility
#define DIM_NETHER
#define PROGRAM_WATER
#include "lib/settings.glsl"
#include "lib/gbuf_head.glsl"
#include "lib/common.glsl"
#include "lib/sky.glsl"
#include "lib/lighting.glsl"

uniform vec3 cameraPosition;
uniform float frameTimeCounter;

// One rain ripple per world cell: an expanding ring with a random centre and phase. Returns the surface slope.
vec2 rainRipple(vec2 p, float t) {
    vec2 q = p * 1.7;
    vec2 cell = floor(q);
    vec2 f = fract(q) - 0.5;
    float h = hash12(cell);
    float ph = fract(t * 0.9 + h);
    vec2 v = f - (vec2(h, fract(h * 7.3)) - 0.5) * 0.4;
    float r = length(v) + 0.0001;
    float ring = sin(r * 38.0 - ph * 14.0) * (1.0 - ph) * (1.0 - smoothstep(0.12, 0.45, r));
    return (v / r) * ring * 0.45;
}

#ifdef WATER_SKY
// Reflection = cheap haze gradient from per-vertex constants + sun/moon glints + (near water only) a 1-tap cloud layer.
vec3 waterSky(vec3 Rw, float nearW, vec2 p, float t) {
    vec3 col = skyHaze(Rw, wZen, wHor, wDusk, wVio, wSunC, wSunW, rainStrength);
    float mu = max(dot(Rw, wSunW), 0.0);
    float m2 = mu * mu; float m4 = m2 * m2; float m8 = m4 * m4; float m16 = m8 * m8; float m32 = m16 * m16;
    float m64 = m32 * m32; float m128 = m64 * m64; float m256 = m128 * m128;
    col += wSunC * (m256 * m128 * m16 * 1.4 + smoothstep(1.0 - 0.00065 * SUN_SIZE * SUN_SIZE, 1.0 - 0.0003 * SUN_SIZE * SUN_SIZE, mu) * 14.0);
    if (mu > 0.985 && nearW > 0.5) {                                  // sparkle: noise-modulated glitter around the sun's reflection
        float sp = smoothstep(0.60, 0.90, vnoiseq(p * 9.0 + t * vec2(1.3, 0.7)));
        col += wSunC * (sp * (mu - 0.985) * (1.0 / 0.015) * 2.5);
    }
    float mm = max(dot(Rw, wMoonW), 0.0);
    float mm2 = mm * mm; float mm4 = mm2 * mm2; float mm8 = mm4 * mm4; float mm16 = mm8 * mm8;
    float moonVis = smoothstep(-0.10, 0.05, wMoonW.y) * (1.0 - smoothstep(0.05, 0.5, rainStrength));
    col += vec3(0.70, 0.80, 1.00) * (mm16 * mm16 * mm16 * mm16 * 0.05 + smoothstep(1.0 - 0.0007 * SUN_SIZE * SUN_SIZE, 1.0 - 0.0003 * SUN_SIZE * SUN_SIZE, mm) * 3.0) * moonVis * (1.0 - 0.8 * smoothstep(0.0, 0.3, wSunW.y));
    if (nearW > 0.5) {
        vec4 cl = cloudLayer(Rw, cameraPosition, wCLd, wCLc, wCAmb, wCOff, rainStrength, rainSky(wHor + wDusk * 0.5, rainStrength), 0.0);
        col = mix(col, cl.rgb, cl.a);
    }
    return col;
}
#endif

void main() {
    vec3 vp = vViewPos;
    float d2 = dot(vp, vp);
    vec3 N = faceNormal(vp);
    vec4 c = texture2D(texture, vTex) * vColor;

    // Water vs glass: glass vertex colour is white, water carries a biome tint.
    vec4 tex0 = texture2D(texture, vTex);
    bool tinted = max(abs(vColor.r - vColor.g), abs(vColor.g - vColor.b)) > 0.04;
    // Water's texture is a grey-blue ramp, so its channels run r <~ g <~ b. The nether portal's violet swirl never does (green is its lowest channel).
    // 0.6.1 tested only "is green very low" per pixel, so the portal's lighter violet pixels passed as water and the pane came out mottled teal.
    bool waterLike = tex0.g > tex0.r * 0.92 && tex0.b > tex0.g * 0.92;
    bool isWater = tinted && waterLike;

    vec3 albedo = c.rgb * c.rgb;
    vec3 col;
    float alpha = c.a;

    if (isWater) {
        float dist = sqrt(d2);
        vec3 V = vp / max(dist, 0.0001);
        vec3 feet = (gbufferModelViewInverse * vec4(vp, 1.0)).xyz;
        vec2 p = (feet + cameraPosition).xz;
        float t = frameTimeCounter;

        // Waves: top faces only, fading smoothly to flat between 24 and 64 blocks (no hard cut). Chop grows with wind and rain.
        float lodW = 1.0 - smoothstep(576.0, 4096.0, d2);
        if (dot(N, cUpV) > 0.5 && lodW > 0.0) {
            float a1 = dot(p, vec2(0.80, 0.60)) * 1.1 + t * 1.3;
            float a2 = dot(p, vec2(-0.50, 0.87)) * 2.3 - t * 1.7;
            float a3 = dot(p, vec2(0.96, -0.28)) * 4.7 + t * 2.3;
            vec2 g = vec2(0.80, 0.60) * cos(a1) * 0.35 + vec2(-0.50, 0.87) * cos(a2) * 0.18 + vec2(0.96, -0.28) * cos(a3) * 0.07;
            g *= (0.20 + 0.20 * windSpeedAt(t) + 0.18 * rainStrength) / (1.0 + dist * 0.02);
            if (rainStrength > 0.05) g += rainRipple(p, t) * (rainStrength * 0.8 / (1.0 + dist * 0.03));
            N = normalize(mat3(gbufferModelView) * normalize(vec3(-g.x * lodW, 1.0, -g.y * lodW)));
        }

        vec3 R = reflect(V, N);
        vec3 Rw = mat3(gbufferModelViewInverse) * R;
        Rw.y = max(Rw.y, 0.03);
        Rw = normalize(Rw);

        #if defined(DIM_NETHER)
        vec3 refl = vec3(0.30, 0.09, 0.05);
        #elif defined(DIM_END)
        vec3 refl = endSky(Rw, frameTimeCounter, 0.0018);
        #else
        vec3 refl = waterSky(Rw, step(d2, 4900.0), p, t);               // clouds and glitter only within 70 blocks
        refl *= mix(0.06, 1.0, smoothstep(0.25, 0.9, vLm.y));
        #endif

        float fr = 1.0 - clamp(dot(N, -V), 0.0, 1.0);
        float fr2 = fr * fr;
        float f = 0.03 + 0.97 * (fr2 * fr2 * fr);
        col = mix(shade(albedo, N, vp, vLm, 0.0), refl, f);
        alpha = clamp(0.58 + f * 0.40, 0.58, 0.98);
    } else {
        col = shade(albedo, N, vp, vLm, 0.0);
    }
    gl_FragData[0] = vec4(enc(col), alpha);
    // Water marker for the composite's depth colour. Non-water (glass, ice, portals) writes zeros, which the blend leaves untouched.
    // Marker = this surface's own depth split over two 8-bit channels, b = 1, alpha 1 so the blend stores it exactly. Zeros leave the buffer alone.
    float zq = gl_FragCoord.z * 255.0;
    gl_FragData[1] = isWater ? vec4(floor(zq) * (1.0 / 255.0), fract(zq), 1.0, 1.0) : vec4(0.0);
}

/* DRAWBUFFERS:01 */
