#version 330 compatibility
#define DIM_NETHER
#include "lib/settings.glsl"
#include "lib/common.glsl"
#include "lib/sky.glsl"
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform float rainStrength;
uniform float frameTimeCounter;
uniform mat4 gbufferProjection;
uniform float viewHeight;
#ifdef DIM_NETHER
uniform vec3 fogColor;
#endif
out vec2 texcoord;
out vec3 sunW;
out vec3 moonW;
out vec3 cZen;
out vec3 cHor;
out vec3 cDusk;
out vec3 cVio;
out vec3 cSunC;
out float cNight;     // night-sky strength 0..1 (includes rain)
out vec3 cCloudAmb;   // cloud ambient
out vec3 cCloudLd;    // dominant cloud light direction (world)
out vec3 cCloudLc;    // dominant cloud light colour (sun and/or moon)
out vec2 cCloudOff;   // wind-integrated cloud drift (p-space)
out float cPx;        // angular size of one screen pixel (radians): star sizes are specified in pixels
out vec3 cWaterDeep;  // colour of deep water in-scatter this frame
void main() {
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.st;
    sunW = vec3(0.0, 1.0, 0.0);
    moonW = vec3(0.0, -1.0, 0.0);
    cZen = vec3(0.0); cHor = vec3(0.0); cDusk = vec3(0.0); cVio = vec3(0.0); cSunC = vec3(0.0);
    cPx = 2.0 / (gbufferProjection[1][1] * viewHeight);
    cWaterDeep = vec3(0.0);
    cNight = 0.0; cCloudAmb = vec3(0.0); cCloudLd = vec3(0.0, 1.0, 0.0); cCloudLc = vec3(0.0); cCloudOff = vec2(0.0);
    #ifdef DIM_NETHER
    // Nether fog colour from the biome (fallback red if the uniform is missing), computed on 4 vertices; passed in cHor.
    vec3 nfc = (luma(fogColor) < 0.01) ? vec3(0.20, 0.05, 0.04) : fogColor;
    cHor = nfc * 1.6 + vec3(0.01);
    #endif
    #ifdef OVERWORLD
    // Per-frame sky constants: computed on 4 vertices instead of 2.5 million pixels.
    sunW = normalize((gbufferModelViewInverse * vec4(sunPosition, 0.0)).xyz);
    moonW = normalize((gbufferModelViewInverse * vec4(moonPosition, 0.0)).xyz);
    {
        vec3 z1, h1, d1, v1, s1, a1, ld1, lc1; float n1; vec2 o1;
        skyConstants(sunW, moonW, rainStrength, frameTimeCounter, z1, h1, d1, v1, s1, n1, a1, ld1, lc1, o1);
        cZen = z1; cHor = h1; cDusk = d1; cVio = v1; cSunC = s1; cNight = n1; cCloudAmb = a1; cCloudLd = ld1; cCloudLc = lc1; cCloudOff = o1;
    }
    float dayW = dayFactor(sunW.y);
    cWaterDeep = vec3(0.012, 0.075, 0.12) * (0.12 + 0.88 * dayW * (1.0 - 0.5 * rainStrength));
    #endif
}
