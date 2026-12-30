#version 330 compatibility
#include "lib/settings.glsl"

uniform sampler2D colortex0;
uniform sampler2D depthtex0;
#ifdef WATER_DEPTH
uniform sampler2D depthtex1;
uniform sampler2D colortex1;      // water marker: written ONLY by the water shader (glass, ice, portals never touch it)
#endif
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform float viewWidth;
uniform float viewHeight;
uniform float near;
uniform float far;
uniform float rainStrength;
uniform float frameTimeCounter;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;      // x = block light, y = sky light at the player (0..240)

in vec2 texcoord;
in vec3 sunW;
in vec3 moonW;
in vec3 cZen;
in vec3 cHor;
in vec3 cDusk;
in vec3 cVio;
in vec3 cSunC;
in float cNight;
in vec3 cCloudAmb;
in vec3 cCloudLd;
in vec3 cCloudLc;
in vec2 cCloudOff;
in float cPx;
in vec3 cWaterDeep;

#ifdef MILKY_WAY
#define NO_OLD_STARS   // nightSky() draws the stars
#endif

#include "lib/common.glsl"
#include "lib/sky.glsl"

float linZ(float d) { return 2.0 * near * far / (far + near - (d * 2.0 - 1.0) * (far - near)); }

void main() {
    vec4 src = texture2D(colortex0, texcoord);
    float depth = texture2D(depthtex0, texcoord).r;
    vec4 vp4 = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec3 vp = vp4.xyz / vp4.w;
    vec3 dirV = normalize(vp);
    vec3 dirW = normalize(mat3(gbufferModelViewInverse) * dirV);
    float dist = (depth >= 1.0) ? far : length(vp);
    vec3 col;

    // Nether fog colour comes from the biome; fall back to a sane red if the uniform is missing.
    #if defined(DIM_NETHER)
    vec3 fogCol = cHor;                                  // per-vertex, see composite.vsh
    #endif

    if (depth >= 1.0) {
        #if defined(NO_ATMOS)
            col = vec3(0.10, 0.18, 0.35);
        #elif defined(DIM_NETHER)
            col = fogCol;
        #elif defined(DIM_END)
            col = endSky(dirW, frameTimeCounter, cPx);
        #else
            col = skyGradient(dirW, sunW, moonW, rainStrength, 1.0);
            #ifdef MILKY_WAY
            if (cNight > 0.01) col += nightSky(dirW, cNight, frameTimeCounter, cPx);
            #endif
            #ifdef CLOUDS
            vec4 cl = cloudLayer(dirW, cameraPosition, cCloudLd, cCloudLc, cCloudAmb, cCloudOff, rainStrength, rainSky(cHor + cDusk * 0.5, rainStrength), 1.0);
            col = mix(col, cl.rgb, cl.a);
            #endif
        #endif
    } else {
        col = dec(src.rgb);

        #ifdef AMBIENT_OCCLUSION
        // AO fades out smoothly between 18 and 36 blocks (no visible cut-off line) and is not evaluated at all beyond that.
        if (depth > 0.56 && dist < 36.0) {               // not the held item, not the far field
            float zc = linZ(depth);
            float rad = clamp(0.30 * gbufferProjection[1][1] / zc, 2.0 / viewHeight, 0.035);
            vec2 asp = vec2(viewHeight / viewWidth, 1.0);
            float a0 = ign(gl_FragCoord.xy) * 6.2831853;
            vec2 cs = vec2(cos(a0), sin(a0));            // one sincos; the other 3 taps are 90 degree rotations of it
            float occ = 0.0;
            for (int i = 0; i < 4; i++) {
                vec2 dir = (i == 0) ? cs : ((i == 1) ? vec2(-cs.y, cs.x) : ((i == 2) ? -cs : vec2(cs.y, -cs.x)));
                vec2 off = dir * asp * rad * (0.6 + 0.4 * float(i) * 0.3333);
                float dz = zc - linZ(texture2D(depthtex0, texcoord + off).r);
                occ += clamp(dz * 2.0 - 0.06, 0.0, 1.0) * (1.0 - smoothstep(0.7, 2.0, dz));
            }
            col *= mix(1.0, 1.0 - occ * 0.225, 0.85 * (1.0 - smoothstep(18.0, 36.0, dist)));
        }
        #endif

        #if defined(WATER_DEPTH) && defined(OVERWORLD)
        // Water colour from depth. A pixel counts as water only if the water shader marked it in colortex1 (v0.5 guessed from alpha,
        // which also caught portals, glass and ice). Thickness = opaque depth behind the surface minus the surface depth.
        vec4 wm = (isEyeInWater == 0 && dist < 96.0) ? texture2D(colortex1, texcoord) : vec4(0.0);
        // The marker stores the water surface's own depth (16 bits in r,g) and only counts if it matches THIS frame's depth at this pixel.
        // A stale value from an earlier frame (if the loader does not clear colortex1) can then never tint rain, glass or a portal.
        if (wm.b > 0.5 && abs(wm.r + wm.g * (1.0 / 255.0) - depth) < 0.000025) {
            float d1 = texture2D(depthtex1, texcoord).r;
            if (d1 - depth > 0.000001) {
                float thick = linZ(d1) - linZ(depth);
                vec3 absorb = exp(-thick * vec3(0.42, 0.13, 0.07));        // red dies first, then green: the classic blue-green deep
                float k = 1.0 - exp(-thick * 0.30);
                col = col * absorb + cWaterDeep * k;
                #ifdef WATER_FOAM
                if (thick < 0.30) {
                    vec3 fw = (gbufferModelViewInverse * vec4(vp, 1.0)).xyz + cameraPosition;
                    float fn = vnoiseq(fw.xz * 3.5 + vec2(frameTimeCounter * 0.35, -frameTimeCounter * 0.2));
                    float foam = (1.0 - smoothstep(0.03, 0.30, thick)) * smoothstep(0.50, 0.80, fn) * (1.0 - smoothstep(24.0, 48.0, dist));
                    col += vec3(0.45, 0.50, 0.54) * (foam * (0.15 + 0.85 * dayFactor(sunW.y)));
                }
                #endif
                #ifdef WATER_CAUSTICS
                // Screen-space caustics: reconstruct the opaque surface behind the marked water surface.
                if (d1 < 1.0 && thick > 0.25 && thick < 12.0) {
                    vec4 backVP4 = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, d1 * 2.0 - 1.0, 1.0);
                    vec3 backVP = backVP4.xyz / backVP4.w;
                    vec3 worldP = (gbufferModelViewInverse * vec4(backVP, 1.0)).xyz + cameraPosition;
                    vec2 cp = worldP.xz;
                    float ct = frameTimeCounter;
                    float ca = sin(dot(cp, vec2(0.82, 0.57)) * 2.4 + ct * 0.85);
                    float cb = sin(dot(cp, vec2(-0.46, 0.89)) * 2.9 - ct * 0.63);
                    float cc = sin(dot(cp, vec2(0.96, -0.28)) * 4.1 + ct * 0.47);
                    float pattern = pow(max(0.0, 0.5 + 0.5 * ca * cb), 9.0);
                    pattern = max(pattern, pow(max(0.0, 0.5 + 0.5 * cb * cc), 11.0) * 0.65);
                    float sunLit = smoothstep(-0.12, 0.28, sunW.y) * (1.0 - rainStrength * 0.65);
                    float depthFade = exp(-thick * 0.16);
                    col *= 1.0 + pattern * sunLit * depthFade * 0.22;
                }
                #endif
            }
        }
        #endif

        #ifndef NO_ATMOS
        // The loaded world ends at a square border, measured horizontally. Fog must be fully opaque exactly there, or the cut-off terrain
        // shows as streaky columns. It must also stay out of the way before that: the ramp only starts at 78% of the range (0.5 started at 55% and
        // buried the middle distance). RENDER_DIST 0 = AUTO, far/4 blocks (vanilla relation); otherwise chunks*16.
        vec3 feetP = (gbufferModelViewInverse * vec4(vp, 1.0)).xyz;
        float rdBlocks = (RENDER_DIST > 0) ? float(RENDER_DIST) * 16.0 : max(far * 0.25, 48.0);
        float fogEnd = min(far * 0.98, rdBlocks - 6.0);
        float edge = smoothstep(fogEnd * 0.78, fogEnd, max(abs(feetP.x), abs(feetP.z)));
        #if defined(DIM_NETHER)
            float haze = 1.0 - exp(-dist * 0.008 * FOG_DENSITY);
            float f = 1.0 - (1.0 - haze) * (1.0 - edge);
            col = mix(col, fogCol, clamp(f, 0.0, 1.0));
        #elif defined(DIM_END)
            float haze = 1.0 - exp(-dist * 0.0012 * FOG_DENSITY);
            float f = 1.0 - (1.0 - haze) * (1.0 - edge);
            col = mix(col, vec3(0.035, 0.025, 0.065), clamp(f, 0.0, 1.0));
        #else
            float skyAtt = smoothstep(0.0, 0.75, src.a);                                  // alpha = skylight of the opaque surface
            // Fog is scattering in the AIR between you and the surface, so a distant cave mouth in the open must be fogged like everything around it
            // (v0.6 faded fog by the surface's own skylight, which turned far cave openings into black holes). Only when the PLAYER is underground
            // (eyeBrightness) does the surface's skylight dim the fog again, so caves still get no bright haze.
            float camSky = float(eyeBrightnessSmooth.y) * (1.0 / 240.0);
            float fogSky = mix(skyAtt, 1.0, camSky * smoothstep(8.0, 40.0, dist));
            float worldY = feetP.y + cameraPosition.y;
            float hf = exp(-max(worldY - 60.0, 0.0) * 0.012);
            float haze = 1.0 - exp(-dist * 0.0012 * (1.0 + rainStrength * 1.5) * FOG_DENSITY * mix(0.35, 1.0, hf));
            vec3 fdir = normalize(vec3(dirW.x, max(dirW.y, 0.0) * 0.5, dirW.z));
            vec3 fogCol = skyHaze(fdir, cZen, cHor, cDusk, cVio, cSunC, sunW, rainStrength) * mix(0.04, 1.0, fogSky);
            float f = 1.0 - (1.0 - haze * mix(0.15, 1.0, fogSky)) * (1.0 - edge);
            col = mix(col, fogCol, clamp(f, 0.0, 1.0));
        #endif
        #endif
    }

    // Subtle white silhouette: detect foreground depth discontinuities around opaque pixels.
    #ifdef SILHOUETTE_OUTLINE
    if (depth < 1.0) {
        float centerZ = linZ(depth);
        vec2 px = vec2(SILHOUETTE_RADIUS / viewWidth, SILHOUETTE_RADIUS / viewHeight);
        float edgeStrength = 0.0;
        float d0 = texture2D(depthtex0, texcoord + vec2(px.x, 0.0)).r;
        float d1 = texture2D(depthtex0, texcoord - vec2(px.x, 0.0)).r;
        float d2 = texture2D(depthtex0, texcoord + vec2(0.0, px.y)).r;
        float d3 = texture2D(depthtex0, texcoord - vec2(0.0, px.y)).r;
        float z0 = (d0 >= 1.0) ? far : linZ(d0);
        float z1 = (d1 >= 1.0) ? far : linZ(d1);
        float z2 = (d2 >= 1.0) ? far : linZ(d2);
        float z3 = (d3 >= 1.0) ? far : linZ(d3);
        float e0 = abs(z0 - centerZ) / max(min(z0, centerZ), 1.0);
        float e1 = abs(z1 - centerZ) / max(min(z1, centerZ), 1.0);
        float e2 = abs(z2 - centerZ) / max(min(z2, centerZ), 1.0);
        float e3 = abs(z3 - centerZ) / max(min(z3, centerZ), 1.0);
        edgeStrength = max(max(e0, e1), max(e2, e3));
        edgeStrength = smoothstep(0.012, 0.060, edgeStrength);
        col = mix(col, vec3(1.0), edgeStrength * SILHOUETTE_OPACITY);
    }
    #endif

    #if defined(GODRAYS) && defined(OVERWORLD)
    if (isEyeInWater == 0) {
        vec3 sunV = normalize(sunPosition);
        float facing = max(dot(dirV, sunV), 0.0);
        vec4 sc = gbufferProjection * vec4(sunPosition, 1.0);
        if (facing > 0.25 && sc.w > 0.0 && sunW.y > -0.05) {
            vec2 suv = sc.xy / sc.w * 0.5 + 0.5;
            vec2 stepv = (suv - texcoord) * (0.8 / 6.0);
            vec2 uv = texcoord + stepv * ign(gl_FragCoord.xy);
            float acc = 0.0;
            for (int i = 0; i < 6; i++) {
                uv += stepv;
                acc += step(0.9999, texture2D(depthtex0, clamp(uv, vec2(0.001), vec2(0.999))).r);
            }
            float f2 = facing * facing; f2 *= f2;
            col += cSunC * (acc * (1.0 / 6.0)) * f2 * smoothstep(-0.05, 0.25, sunW.y) * 0.30;
        }
    }
    #endif

    if (isEyeInWater == 1) {
        float d = (depth >= 1.0) ? 80.0 : dist;
        vec3 scatter = vec3(0.02, 0.10, 0.16) * (0.25 + 0.75 * clamp(sunW.y + 0.3, 0.0, 1.0));
        col *= exp(-d * vec3(0.30, 0.10, 0.05));
        col += scatter * (1.0 - exp(-d * 0.08));
    } else if (isEyeInWater == 2) {
        float d = (depth >= 1.0) ? 10.0 : dist;
        col = mix(col, vec3(0.8, 0.3, 0.05), 1.0 - exp(-d * 1.5));
    }

    gl_FragData[0] = vec4(enc(col), 1.0);
}

/* DRAWBUFFERS:0 */
