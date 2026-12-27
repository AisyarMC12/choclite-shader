// Analytic skies. World-aligned directions, y up.
// Night gradient endpoints are shared by skyGradient (per pixel) and composite.vsh (cZen/cHor, per vertex).
const vec3 NIGHT_ZEN = vec3(0.005, 0.010, 0.034);
const vec3 NIGHT_HOR = vec3(0.018, 0.028, 0.072);

// Rain: darker, less saturated, still cool-tinted. One function so sky, fog and haze agree.
vec3 rainSky(vec3 col, float rain) {
    float k = smoothstep(0.0, 1.0, rain) * 0.90;       // at full rain 90% of the blue is gone: overcast grey, not a blue sky with holes
    return mix(col, vec3(luma(col)) * vec3(0.86, 0.93, 1.03) * 0.72 + 0.014, k);
}
vec3 sunColorAt(float sh) {
    float k = smoothstep(0.0, 0.5, sh);
    return mix(vec3(1.0, 0.42, 0.16), vec3(1.0, 0.92, 0.78), k);
}
float dayFactor(float sh) { return smoothstep(-0.10, 0.20, sh); }

// Hashed star cells on the view direction. Returns brightness 0..1.
float starField(vec3 d, float thresh) {
    vec3 g = d * 420.0;
    vec3 id = floor(g);
    vec3 f = fract(g) - 0.5;
    float hs = hash12(id.xz + id.y * 57.0);
    float star = step(thresh, hs) * (1.0 - smoothstep(0.1, 0.5, length(f)));
    return star * (hs - thresh) * (1.0 / (1.0 - thresh)) ;
}

// Full overworld sky (sky pixels and water reflections). fullAmt = 0 drops the discs and stars.
vec3 skyGradient(vec3 d, vec3 sunD, vec3 moonD, float rain, float fullAmt) {
    float sh = sunD.y;
    float day = dayFactor(sh);
    float dusk = exp(-sh * sh * 28.0);
    float u = 1.0 - clamp(d.y, 0.0, 1.0);
    float t = u * u * u * sqrt(u);                       // ~ (1-h)^3.5

    vec3 col = mix(mix(NIGHT_ZEN, vec3(0.075, 0.20, 0.52), day),
                   mix(NIGHT_HOR, vec3(0.42, 0.58, 0.80), day), t);

    float az = dot(normalize(d.xz + vec2(0.0001)), normalize(sunD.xz + vec2(0.0001))) * 0.5 + 0.5;
    col += vec3(1.0, 0.38, 0.12) * dusk * (0.15 + 0.85 * az) * t * 0.9;
    col += vec3(0.05, 0.02, 0.05) * dusk * (1.0 - t);

    float mu = max(dot(d, sunD), 0.0);
    float m2 = mu * mu; float m4 = m2 * m2; float m8 = m4 * m4; float m16 = m8 * m8; float m32 = m16 * m16;
    float m64 = m32 * m32; float m128 = m64 * m64; float m256 = m128 * m128;   // mu^400 = m256*m128*m16, no pow()
    float rh = 1.0 - smoothstep(0.05, 0.5, rain);          // sun and moon disappear behind rain cloud
    float sunVis = smoothstep(-0.12, 0.05, sh) * rh;
    vec3 sc = sunColorAt(sh);
    col += sc * (m4 * m2 * 0.10 + m32 * m16 * 0.35 + m256 * m128 * m16 * 1.4) * sunVis;
    col += sc * (smoothstep(1.0 - 0.00065 * SUN_SIZE * SUN_SIZE, 1.0 - 0.0003 * SUN_SIZE * SUN_SIZE, mu) * 14.0 * sunVis * fullAmt);   // round disc, SUN_SIZE scales it

    float mm = max(dot(d, moonD), 0.0);
    float mm2 = mm * mm; float mm4 = mm2 * mm2; float mm8 = mm4 * mm4; float mm16 = mm8 * mm8; float mm64 = mm16 * mm16 * mm16 * mm16;
    float moonVis = smoothstep(-0.10, 0.05, moonD.y) * (1.0 - 0.8 * day) * rh;
    col += vec3(0.70, 0.80, 1.00) * (mm64 * 0.05) * moonVis;
    col += vec3(0.70, 0.80, 1.00) * (smoothstep(1.0 - 0.0007 * SUN_SIZE * SUN_SIZE, 1.0 - 0.0003 * SUN_SIZE * SUN_SIZE, mm) * 3.0 * fullAmt) * moonVis;

    #ifndef NO_OLD_STARS   // composite defines this when the layered night sky (nightSky) draws the stars instead
    float night = (1.0 - day) * (1.0 - day) * rh;
    if (night > 0.01 && fullAmt > 0.5 && d.y > 0.0) {
        col += vec3(0.8, 0.9, 1.0) * starField(d, 0.9965) * 0.9 * night * smoothstep(0.0, 0.2, d.y);
    }
    #endif
    return rainSky(col, rain);
}

// Haze colour only, from per-frame constants computed once in the composite vertex shader. No pow, no exp.
vec3 skyHaze(vec3 d, vec3 zen, vec3 hor, vec3 duskC, vec3 vio, vec3 sunC, vec3 sunD, float rain) {
    float u = 1.0 - clamp(d.y, 0.0, 1.0);
    float t = u * u * u;
    vec3 col = mix(zen, hor, t);
    float dd = dot(d.xz, d.xz) + 0.0001;
    float ss = dot(sunD.xz, sunD.xz) + 0.0001;
    float az = dot(d.xz, sunD.xz) * inversesqrt(dd * ss) * 0.5 + 0.5;
    col += duskC * (0.15 + 0.85 * az) * t + vio * (1.0 - t);
    float mu = max(dot(d, sunD), 0.0);
    float m2 = mu * mu; float m4 = m2 * m2; float m8 = m4 * m4; float m16 = m8 * m8; float m32 = m16 * m16;
    col += sunC * (m4 * m2 * 0.10 + m32 * m16 * 0.35);
    return rainSky(col, rain);
}


// ---------------------------------------------------------------------------------------------------------------
// Per-frame sky constants. Called from the composite vertex shader (4 vertices) and the water vertex shader, never per pixel.
void skyConstants(vec3 sunW, vec3 moonW, float rain, float time,
                  out vec3 zen, out vec3 hor, out vec3 duskC, out vec3 vio, out vec3 sunC, out float night,
                  out vec3 cAmb, out vec3 cLd, out vec3 cLc, out vec2 cOff) {
    float sh = sunW.y;
    float day = dayFactor(sh);
    float dusk = exp(-sh * sh * 28.0);
    zen = mix(NIGHT_ZEN, vec3(0.075, 0.20, 0.52), day);
    hor = mix(NIGHT_HOR, vec3(0.42, 0.58, 0.80), day);
    duskC = vec3(1.0, 0.38, 0.12) * dusk * 0.9;
    vio = vec3(0.05, 0.02, 0.05) * dusk;
    sunC = sunColorAt(sh) * smoothstep(-0.12, 0.05, sh) * (1.0 - smoothstep(0.05, 0.5, rain));
    night = (1.0 - day) * (1.0 - day) * (1.0 - rain);
    float sunUpC = smoothstep(-0.05, 0.15, sh);
    vec3 sunL = sunColorAt(sh) * sunUpC * 3.0;
    vec3 moonL = vec3(0.35, 0.48, 0.90) * (0.28 * smoothstep(-0.05, 0.15, moonW.y) * (1.0 - sunUpC));
    cLc = (sunL + moonL) * (1.0 - rain * 0.55);
    cLd = normalize(sunW * luma(sunL) + moonW * luma(moonL) + vec3(0.0, 0.0001, 0.0));
    cAmb = (mix(vec3(0.035, 0.045, 0.095), vec3(0.55, 0.65, 0.85), day) + vec3(0.25, 0.12, 0.08) * dusk * 0.6) * (1.0 - 0.30 * rain);
    cOff = -WIND_DIR * (windPhaseAt(time) * 0.0182);
}

// ---------------------------------------------------------------------------------------------------------------
// Stars. Direction-based (world-anchored), jittered 3D cell grid, ONE hash rejects ~99% of cells.
// px = angular size of one screen pixel (radians), from composite.vsh. Star footprints are specified in PIXELS, so they stay
// visible at any render resolution or FOV (v0.4 sized them in cell units: sub-pixel, so most stars never hit a pixel centre).
// The grid is also coarsened so a cell is never smaller than ~3 pixels, with the star probability raised to keep the same count.
// coreR / haloR = star core and glow radius in pixels (0 = no glow).
vec3 starLayer(vec3 d, float scale, float thresh, float seed, float coreR, float haloR, float twk, float px) {
    float sc = min(scale, 0.3125 / px);
    float k = scale / sc;
    thresh = 1.0 - (1.0 - thresh) * (k * k);
    vec3 g = d * sc;
    vec3 id = floor(g);
    float h = hash12(id.xz + id.y * 57.0 + seed);
    if (h < thresh) return vec3(0.0);
    float h2 = hash12(id.zx * 1.37 + id.y * 31.0 + seed + 7.0);
    vec3 f = fract(g) - 0.5 - (vec3(h2, fract(h2 * 7.31), fract(h2 * 13.7)) - 0.5) * 0.5;   // random position inside the cell
    float r = length(f);
    float pc = px * sc;                                       // one pixel, in cell units
    float rc = min(coreR * pc, 0.22);
    float core = 1.0 - smoothstep(rc * 0.35, rc, r);
    float gl = 0.0;
    if (haloR > 0.0) {
        float rh = min(haloR * pc, 0.46);
        gl = 1.0 - smoothstep(0.0, rh, r);
        gl *= gl;
    }
    float b = (h - thresh) / (1.0 - thresh);
    float tw = (twk > 0.0) ? 0.88 + 0.12 * sin(twk * 2.3 + h * 91.0) : 1.0;
    vec3 tint = mix(vec3(0.65, 0.80, 1.00), vec3(1.00, 0.82, 0.62), fract(h2 * 3.1));       // blue-white .. warm
    return tint * ((core + gl * 0.55) * (0.35 + 0.65 * b) * tw);
}

// Nebula-style night sky: broad domain-warped galactic mass, ridged teal/blue filaments, dust voids, stars crowding into the
// bright parts. 6 noise taps and none outside the band. night = 0..1 (includes rain). Returns additive radiance.
const vec3 MW_N  = vec3( 0.6222,  0.3011, -0.7226);
const vec3 MW_T1 = vec3( 0.7578,  0.0000,  0.6525);
const vec3 MW_T2 = vec3( 0.1965, -0.9536, -0.2282);

vec3 nightSky(vec3 d, float night, float time, float px) {
    float u = dot(d, MW_N);
    vec3 col = vec3(0.0);
    float dens = 0.0;
    if (u * u < 0.40) {
        vec2 P = vec2(dot(d, MW_T1), dot(d, MW_T2));
        vec2 wp = vec2(vnoise(P * 1.7 + vec2(3.7, 1.9)), vnoise(P * 1.7 + vec2(8.3, 5.2))) - 0.5;
        float us = u + wp.x * 0.35;
        float band = exp(-us * us * 6.0);
        vec2 Q = P * 2.6 + vec2(u * 4.1, u * 2.3) + wp * 1.6;
        float n = vnoise(Q) * 0.50 + vnoise(Q * 2.1 + vec2(5.3, 9.1)) * 0.30 + vnoise(Q * 4.4 + vec2(1.7, 6.2)) * 0.20;
        float rid = 1.0 - abs(2.0 * n - 1.0);
        rid *= rid;
        float dust = smoothstep(0.38, 0.62, vnoise(P * 3.1 + vec2(u * 3.3, 4.4)));
        float mask = band * mix(0.10, 1.0, dust);
        float neb = mask * (0.25 + 0.75 * n);
        float wisp = rid * mask;
        vec3 base = mix(vec3(0.03, 0.07, 0.22), vec3(0.17, 0.14, 0.46), smoothstep(0.30, 0.70, n));
        col = base * neb
            + vec3(0.04, 0.30, 0.38) * (wisp * wisp)
            + vec3(0.35, 0.55, 0.90) * (wisp * wisp * wisp * 0.5);
        // Fade to exactly zero before the branch ends. The old cut-off at u*u = 0.40 left the band ~9% bright there: that was the visible arc.
        float edgeFade = 1.0 - smoothstep(0.16, 0.40, u * u);
        col *= 0.55 * MW_BRIGHTNESS * edgeFade;
        dens = clamp(mask * (0.4 + n), 0.0, 1.0) * edgeFade;
    }
    // Three star layers, sized in pixels. Small stars everywhere, a few big glowing ones, and a dense cloud inside the nebula.
    vec3 st = starLayer(d, 260.0, 0.9965, 0.0, 0.9, 0.0, 0.0, px) * 0.85;
    st += starLayer(d, 90.0, 0.9960, 41.0, 1.5, 5.0, time, px) * 2.4;
    if (dens > 0.05) st += starLayer(d, 380.0, mix(0.9985, 0.985, dens), 83.0, 0.8, 0.0, 0.0, px) * (0.65 * dens);
    return (col + st * STAR_BRIGHTNESS) * (night * smoothstep(-0.02, 0.20, d.y));
}

// The End: dark violet gradient, one noise tap of slow haze, stars. No sun, no moon, no clouds.
vec3 endSky(vec3 d, float time, float px) {
    float a = abs(d.y);
    float t = 1.0 - a;
    t = t * t * t;
    vec3 col = vec3(0.012, 0.009, 0.028) + vec3(0.075, 0.040, 0.130) * t;
    float n = vnoise(d.xz / (a + 0.35) * 1.7 + vec2(time * 0.01, 0.0));
    col += vec3(0.030, 0.014, 0.050) * n * (1.0 - a * 0.6);
    vec3 st = starLayer(d, 240.0, 0.9955, 5.0, 0.9, 0.0, 0.0, px) * 0.9 + starLayer(d, 85.0, 0.9955, 17.0, 1.5, 4.0, time, px) * 2.0;
    return col + st * STAR_BRIGHTNESS;
}

// ---------------------------------------------------------------------------------------------------------------
// Clouds, v0.6. Idea set: a 2D cloud plane, fbm noise with a large-scale coverage map (clear patches and cloudy patches), and light that is
// marched through the cloud with Beer-Lambert extinction exp(-tau*K) (K = CLOUD_EXTINCTION) instead of faked with a gradient.
// The classic ray-marched form uses ~16 texture steps per pixel; that is far beyond this GPU, so the march is 3 steps toward the light
// on single-octave procedural noise (no noise texture exists in Horizon packs anyway). Costs 3 taps, only in clear weather.
//  - Shape: three octaves of plain value noise (no folding: the abs() fold of 0.5 produced the curly marble look), sharp-ish edge.
//  - Coverage map: one low-frequency tap shifts the threshold, so the sky has open areas and heavy areas, not uniform cotton.
//  - Light: tau from 3 taps toward the sun (spacing 0.6/1.0/1.5), lit = exp(-tau*K). Thick cores keep a grey belly, thin edges glow
//    toward the sun (silver lining). Far clouds melt into the horizon haze.
//  - Rain: blends (rk 0..1) into a stratus overcast: coverage 1, slow light/dark patches, no sun, no light march, 2 taps.
//  - Thin cirrus above, only where the main layer has gaps (clear weather only).
// q = 1 for the sky pass, 0 for water reflections (no light march, no fine octave, no cirrus: reflections are rippled anyway).
float cloudN(vec2 p, float hi) {
    float n = vnoiseq(p) * 0.55 + vnoiseq(p * 2.07 + vec2(7.7, 3.1)) * 0.30;
    n += (hi > 0.001) ? (vnoiseq(p * 4.31 + vec2(1.3, 8.9)) * 0.15 * hi + 0.075 * (1.0 - hi)) : 0.075;
    return n;
}

vec4 cloudLayer(vec3 d, vec3 camPos, vec3 ld, vec3 lc, vec3 amb, vec2 drift, float rain, vec3 hz, float q) {
    if (d.y < 0.02) return vec4(0.0);
    float inv = 1.0 / d.y;
    float t = (230.0 - camPos.y) * inv;
    if (t < 0.0) return vec4(0.0);

    vec2 p = (camPos.xz + d.xz * t) * 0.0075 + drift;            // world-anchored: no swimming with camera motion
    float rk = smoothstep(0.08, 0.65, rain);                     // 0 = clear/broken, 1 = full rain overcast
    float hi = smoothstep(0.20, 0.45, d.y) * q * (1.0 - rk);
    float n = cloudN(p, hi);
    float horizon = smoothstep(0.02, 0.22, d.y);
    float haze = 0.10 + 0.90 * smoothstep(0.02, 0.32, d.y);     // aerial perspective weight

    // ---- overcast (stratus): flat grey sheet with slow light/dark patches. Also the cheap path when rk is 1.
    vec3 gray = vec3(luma(amb) * 1.25 + luma(lc) * 0.10) * vec3(0.88, 0.94, 1.04);
    vec3 stCol = gray * mix(0.62, 1.0, smoothstep(0.30, 0.80, n));
    stCol = mix(hz, stCol, haze);
    float stA = 0.995 * horizon;
    if (rk > 0.995) return vec4(stCol, stA);

    // ---- clear / broken cumulus
    float cm = vnoiseq(p * 0.32 + vec2(11.0, 4.0));              // large-scale coverage map
    float cov = 0.54 - (CLOUD_AMOUNT - 1.0) * 0.12 + (0.5 - cm) * 0.26 - 0.12 * rk;
    float a = smoothstep(cov, cov + 0.10, n);
    float alpha = 0.0;
    vec3 col = vec3(0.0);

    if (a > 0.003) {
        float mu = max(dot(d, ld), 0.0);
        float m2 = mu * mu; float m4 = m2 * m2; float m8 = m4 * m4;
        float lit = 0.62;                                          // flat light when the march is skipped
        if (q > 0.5 && d.y > 0.10) {
            vec2 toL = normalize(ld.xz + vec2(0.0001)) * (0.03 + 0.07 * (1.0 - clamp(ld.y, 0.0, 1.0)));
            float d1 = smoothstep(cov, cov + 0.28, 0.15 + 0.70 * vnoiseq(p + toL * 0.6));
            float d2 = smoothstep(cov, cov + 0.28, 0.15 + 0.70 * vnoiseq(p + toL * 1.6));
            float d3 = smoothstep(cov, cov + 0.28, 0.15 + 0.70 * vnoiseq(p + toL * 3.1));
            float tau = d1 * 0.6 + d2 * 1.0 + d3 * 1.5;
            lit = exp(-tau * CLOUD_EXTINCTION);
            lit = mix(0.62, lit, smoothstep(0.10, 0.22, d.y));      // march fades out toward the horizon, no seam
        }
        float thick = smoothstep(cov + 0.05, cov + 0.40, n);
        float phase = 0.55 + m8 * m2;                               // forward-scatter glow toward the light
        vec3 shadowCol = amb * (0.46 + 0.30 * (1.0 - thick));
        vec3 litCol = amb * 0.95 + lc * (phase * 0.9);
        col = mix(shadowCol, litCol, lit * (1.0 - 0.30 * thick * thick));
        col += lc * (m4 * m4 * (1.0 - thick) * 0.40);               // silver lining on thin edges
        col = mix(hz, col, haze);
        alpha = a * horizon * 0.97;
    }

    // thin cirrus where the main layer leaves gaps (clear weather only), premultiplied so the two layers combine correctly
    vec3 prem = col * alpha;
    if (q > 0.5 && alpha < 0.9 && rk < 0.5) {
        float t2 = (380.0 - camPos.y) * inv;
        if (t2 > 0.0) {
            vec2 pp = (camPos.xz + d.xz * t2) * 0.0035 + drift * 1.19;
            vec2 s = vec2(dot(pp, WIND_DIR) * 0.7, dot(pp, vec2(-WIND_DIR.y, WIND_DIR.x)) * 2.4);
            float n2 = vnoiseq(s) * 0.55 + vnoiseq(s * vec2(3.1, 3.4) + vec2(3.1, 7.7)) * 0.45;
            float a2 = smoothstep(0.50, 0.95, n2) * 0.26 * horizon * (1.0 - 2.0 * rk);
            if (a2 > 0.002) {
                vec3 c2 = mix(hz, amb * 0.8 + lc * 0.45, 0.2 + 0.8 * smoothstep(0.02, 0.32, d.y));
                prem += c2 * (a2 * (1.0 - alpha));
                alpha += a2 * (1.0 - alpha);
            }
        }
    }
    // blend toward the overcast sheet as rain builds (premultiplied mix)
    prem = mix(prem, stCol * stA, rk);
    alpha = mix(alpha, stA, rk);
    return (alpha > 0.002) ? vec4(prem / alpha, alpha) : vec4(0.0);
}
