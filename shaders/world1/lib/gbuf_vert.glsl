// Shared vertex stage. All per-frame lighting constants are computed HERE (per vertex) and handed to the
// fragment shader as varyings, so pixels never recompute sun colours, exp(), or matrix products.
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 cameraPosition;
uniform float rainStrength;
uniform float frameTimeCounter;
#ifdef DIM_NETHER
uniform vec3 fogColor;
#endif

#if defined(WIND) && defined(PROGRAM_TERRAIN) && !defined(DIM_NETHER) && !defined(DIM_END)
  #define DO_WIND
  attribute vec4 mc_Entity;
  attribute vec4 mc_midTexCoord;
#endif

out vec4 vColor;
out vec2 vTex;
out vec2 vLm;
out vec3 vViewPos;
out vec3 cLc;       // directional light colour
out vec3 cLv;       // directional light direction (view space)
out vec3 cAmbTop;   // ambient from above
out vec3 cAmbBot;   // ambient from below (ground bounce)
out vec3 cFill;     // fill-light colour
out vec3 cLwhV;     // horizontal sun direction (view space), for the fill light
out vec3 cUpV;      // world up in view space
out float cShadow;  // 1 when the shadow map should be used
out vec4 cLight2;   // xyz = minimum ambient (so dark places are never pitch black), w = how little skylight is needed for full ambient (rain flattens it)
#ifdef WATER_SKY
// Per-frame sky constants for water reflections, computed per vertex (water has few vertices) so the pixel stage does no sky maths.
out vec3 wZen;
out vec3 wHor;
out vec3 wDusk;
out vec3 wVio;
out vec3 wSunC;
out vec3 wSunW;
out vec3 wMoonW;
out vec3 wCAmb;
out vec3 wCLc;
out vec3 wCLd;
out vec2 wCOff;
#endif

void main() {
    vTex = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vec4 vp = gl_ModelViewMatrix * gl_Vertex;

    #ifdef DO_WIND
    {
        float id = mc_Entity.x;
        float isLeaf  = step(10017.5, id) * step(id, 10018.5);
        float isPlant = step(10030.5, id) * step(id, 10031.5) + step(10174.5, id) * step(id, 10175.5);
        float w = isLeaf + isPlant * step(vTex.y, mc_midTexCoord.y);   // plants: only the top of the sprite moves
        float d2w = dot(vp.xyz, vp.xyz);
        float lodw = 1.0 - smoothstep(576.0, 2304.0, d2w);                  // sway fades out between 24 and 48 blocks: no pop, no work far away
        if (w > 0.0 && lodw > 0.0) {
            vec3 wp = (gbufferModelViewInverse * vp).xyz + cameraPosition;
            float t = frameTimeCounter;
            float ph = dot(wp.xz, vec2(0.55, 0.35));
            float gust = 0.5 + 0.5 * sin(t * 0.5 + ph * 0.35);                 // slow gust front rolling across the world
            vec2 d = vec2(sin(t * 1.7 + ph + wp.y * 0.35), cos(t * 1.3 + ph * 1.3 + 1.7));
            float amp = (isLeaf * 0.035 + isPlant * 0.09) * WIND_STRENGTH * (1.0 + rainStrength * 0.8) * (0.4 + 0.6 * gust) * lodw;
            vec3 dw = vec3(0.8 * (0.6 + 0.4 * d.x), -0.15 * abs(d.y) * isPlant, 0.6 * (0.6 + 0.4 * d.y)) * (amp * w);
            vp.xyz += mat3(gbufferModelView) * dw;
        }
    }
    #endif

    #if defined(PROGRAM_WEATHER) && defined(WIND)
    {
        // Wind-driven rain: shear the whole streak field along the shared wind heading, proportional to height above the eye.
        // Zero at eye level, continuous between neighbouring quads, no per-drop state. Wind blows TOWARD +WIND_DIR, so the top leans upwind (-).
        float hy = dot(vec3(gbufferModelViewInverse[0][1], gbufferModelViewInverse[1][1], gbufferModelViewInverse[2][1]), vp.xyz);
        float k = windSpeedAt(frameTimeCounter) * 0.28 * (0.7 + 0.6 * rainStrength) * WIND_STRENGTH;
        vp.xyz -= mat3(gbufferModelView) * vec3(WIND_DIR.x, 0.0, WIND_DIR.y) * (k * hy);
    }
    #endif

    vViewPos = vp.xyz;
    gl_Position = gl_ProjectionMatrix * vp;
    vColor = gl_Color;
    vec2 l = (gl_TextureMatrix[1] * gl_MultiTexCoord1).st;
    vLm = vec2(clamp(l.x * 33.05 / 32.0 - 0.0328125, 0.0, 1.0),
               clamp(l.y * 33.75 / 32.0 - 0.0328125, 0.0, 1.0));

    cUpV = mat3(gbufferModelView) * vec3(0.0, 1.0, 0.0);
    cLwhV = vec3(0.0, 0.0, 1.0);
    cFill = vec3(0.0);
    cShadow = 0.0;
    cLight2 = vec4(0.0, 0.0, 0.0, 1.0);

    #if defined(DIM_NETHER)
        // No sun, no sky. A warm hemispheric ambient tinted by the biome's fog colour, so every Nether biome keeps its identity.
        float fl = luma(fogColor);
        vec3 chroma = (fl < 0.01) ? vec3(1.0, 0.72, 0.58) : clamp(fogColor / max(fl, 0.02), 0.3, 2.2);
        cAmbTop = vec3(0.50) * mix(vec3(1.0, 0.72, 0.58), chroma, 0.45);
        cAmbBot = cAmbTop * 0.55;
        cLc = vec3(0.0);
        cLv = cUpV;
    #elif defined(DIM_END)
        // The overworld night recipe without a moon: cool violet ambient plus one faint fixed light from above.
        cAmbTop = vec3(0.10, 0.085, 0.17);
        cAmbBot = cAmbTop * 0.5;
        cLc = vec3(0.22, 0.18, 0.34);
        cLv = normalize(mat3(gbufferModelView) * vec3(0.3, 1.0, 0.2));
    #else
        vec3 sunW = normalize((gbufferModelViewInverse * vec4(sunPosition, 0.0)).xyz);
        float sh = sunW.y;
        float day = dayFactor(sh);
        float sunUp  = smoothstep(-0.04, 0.10, sh);
        float moonUp = 1.0 - smoothstep(-0.14, -0.04, sh);
        vec3 sunCol  = sunColorAt(sh) * sunUp * 2.6;
        vec3 moonCol = vec3(0.30, 0.42, 0.80) * 0.07 * moonUp;
        cLv = normalize(sh > -0.04 ? sunPosition : moonPosition);
        cLc = (sunCol + moonCol) * (1.0 - rainStrength * 0.85);
        float dusk = exp(-sh * sh * 28.0);
        vec3 top = mix(vec3(0.020, 0.032, 0.075), vec3(0.34, 0.50, 0.88), day) + vec3(0.20, 0.10, 0.10) * dusk * 0.5;
        top = mix(top, vec3(luma(top)), rainStrength * 0.6) * (1.0 - rainStrength * 0.3);
        cAmbTop = top;
        cAmbBot = top * 0.35 + sunCol * 0.06 + vec3(0.006, 0.008, 0.016);
        cFill = sunCol * 0.09;
        cLwhV = mat3(gbufferModelView) * normalize(vec3(sunW.x, 0.0, sunW.z) + vec3(0.0001));
        cShadow = step(0.001, sunUp);                    // moon never uses the shadow map
        {
            // The overworld must not depend on the sun to be readable: a time-of-day minimum ambient (cool, never zero) is always added,
            // and in rain the light is diffuse, so how dark a place is stops depending so hard on its skylight value.
            float rk2 = smoothstep(0.08, 0.65, rainStrength);
            cLight2 = vec4(mix(vec3(0.010, 0.013, 0.026), vec3(0.060, 0.068, 0.088), day) * (1.0 + 0.8 * rk2), 0.025 + 0.22 * rk2);
        }
        #ifdef WATER_SKY
        {
            vec3 moonW2 = normalize((gbufferModelViewInverse * vec4(moonPosition, 0.0)).xyz);
            vec3 z1, h1, d1, v1, s1, a1, ld1, lc1; float n1; vec2 o1;
            skyConstants(sunW, moonW2, rainStrength, frameTimeCounter, z1, h1, d1, v1, s1, n1, a1, ld1, lc1, o1);
            wZen = z1; wHor = h1; wDusk = d1; wVio = v1; wSunC = s1; wSunW = sunW; wMoonW = moonW2;
            wCAmb = a1; wCLd = ld1; wCLc = lc1; wCOff = o1;
        }
        #endif
    #endif
}
