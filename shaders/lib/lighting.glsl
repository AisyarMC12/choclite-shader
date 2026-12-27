// Needs gbuf_head.glsl declarations, common.glsl and sky.glsl before it.
#ifdef OVERWORLD
float shadowVis(vec3 vp, vec3 N, float ndl) {
    vec3 feet = (gbufferModelViewInverse * vec4(vp, 1.0)).xyz;
    feet += (mat3(gbufferModelViewInverse) * N) * (0.04 + 0.0012 * length(vp));
    vec3 sp = (shadowProjection * (shadowModelView * vec4(feet, 1.0))).xyz;
    sp.xy /= (1.0 - SHADOW_DISTORT) + length(sp.xy) * SHADOW_DISTORT;
    sp = sp * 0.5 + 0.5;
    if (sp.x < 0.0 || sp.x > 1.0 || sp.y < 0.0 || sp.y > 1.0 || sp.z > 1.0) return 1.0;
    sp.z -= 0.0005 + 0.0015 * (1.0 - ndl);
    // 2 taps on the hardware comparison sampler (each already bilinear-filtered), rotated per pixel.
    float a = ign(gl_FragCoord.xy) * 6.2831853;
    vec2 r = vec2(cos(a), sin(a)) * (1.6 / float(shadowMapResolution));
    float s = shadow2DLod(shadowtex0, vec3(sp.xy + r, sp.z), 0.0).x
            + shadow2DLod(shadowtex0, vec3(sp.xy - r, sp.z), 0.0).x;
    return s * 0.5;
}
#endif

vec3 faceNormal(vec3 vp) {
    vec3 n = normalize(cross(dFdx(vp), dFdy(vp)));
    return dot(n, vp) > 0.0 ? -n : n;   // face the camera whatever the API's Y flip does
}

vec3 shade(vec3 albedo, vec3 N, vec3 vp, vec2 lm, float emit) {
    float tl = lm.x;
    float t2 = tl * tl; float t4 = t2 * t2; float t8 = t4 * t4;
    vec3 torch = vec3(1.0, 0.50, 0.18) * (t4 * 1.6 + t8 * t4 * 1.2);

    vec3 held = vec3(0.0);
    if (heldBlockLightValue > 0) {
        float hl = float(heldBlockLightValue);
        float hf = clamp(1.0 - length(vp) / hl, 0.0, 1.0);
        held = vec3(1.0, 0.55, 0.22) * hf * hf * 1.5;
    }

    float up = dot(N, cUpV) * 0.5 + 0.5;
    vec3 amb = mix(cAmbBot, cAmbTop, up);
    vec3 light;

    #if defined(DIM_NETHER)
        float head = max(dot(N, -normalize(vp)), 0.0);                 // soft "lantern" headlight keeps shapes readable
        light = amb + vec3(1.0, 0.58, 0.30) * head * (0.12 / (1.0 + 0.02 * dot(vp, vp))) + torch * 1.25 + held;
    #elif defined(DIM_END)
        float diff = clamp((dot(N, cLv) + 0.15) / 1.15, 0.0, 1.0);
        light = cLc * diff + amb + torch + held;
    #else
        float ndl = dot(N, cLv);
        float diff = clamp((ndl + 0.15) / 1.15, 0.0, 1.0);
        float skyExp = smoothstep(0.78, 0.96, lm.y);
        float vis = skyExp;                                            // fake shadow from skylight
        #ifdef SHADOWS
        if (cShadow > 0.5 && diff > 0.0 && lm.y > 0.30) {      // below 0.30 skylight the result is multiplied by 0 anyway: skip the 2 shadow reads
            float dist = length(vp);
            float fade = smoothstep(shadowDistance * 0.55, shadowDistance * 0.90, dist);
            if (fade < 1.0) {
                float s = shadowVis(vp, N, max(ndl, 0.0)) * smoothstep(0.30, 0.65, lm.y);
                vis = mix(s, skyExp, fade);
            }
        }
        #endif
        amb = amb * mix(cLight2.w, 1.0, lm.y * lm.y) + cLight2.xyz;
        vec3 fill = cFill * max(dot(N, -cLwhV), 0.0) * lm.y;
        light = cLc * (diff * vis) + amb + fill + torch + held;
    #endif

    vec3 col = albedo * light;
    float em = smoothstep(0.95, 0.99, lm.x) * smoothstep(0.55, 0.85, luma(albedo));   // fake emissives
    col += albedo * (em * 1.6 + emit);
    return col;
}

// One light model for everything that is part of the weather: rain/snow streaks and particles (rain splashes, smoke, ...).
// Sky ambient (already weather- and time-adjusted per vertex) + a sliver of directional light + torch. No sun diffuse,
// no shadow map: billboards have no meaningful normal and must not flash white under a sun they never face.
vec3 weatherLight(vec2 lm) {
    float t2 = lm.x * lm.x; float t4 = t2 * t2; float t8 = t4 * t4;
    vec3 torch = vec3(1.0, 0.50, 0.18) * (t4 * 1.6 + t8 * t4 * 1.2);
    vec3 amb = mix(cAmbBot, cAmbTop, 0.65);
    #ifdef OVERWORLD
    amb = amb * mix(cLight2.w, 1.0, lm.y * lm.y) + cLight2.xyz;
    amb += cLc * (0.22 * smoothstep(0.78, 0.96, lm.y));
    #elif defined(DIM_END)
    amb += cLc * 0.2;
    #endif
    return amb + torch;
}
