float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 enc(vec3 c) { return sqrt(clamp(c * 0.25, 0.0, 1.0)); }   // 8-bit storage: sqrt curve, x4 headroom
vec3 dec(vec3 e) { return e * e * 4.0; }
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm2(vec2 p) { return vnoise(p) * 0.65 + vnoise(p * 2.13 + vec2(7.7, 3.1)) * 0.35; }

// ---- Shared wind: ONE heading and ONE smooth strength curve for vegetation, rain slant and cloud drift. ----
const vec2 WIND_DIR = vec2(0.8, 0.6);   // world (x,z) the wind blows TOWARD; same heading as the vegetation sway
float windSpeedAt(float t) { return 0.55 + 0.25 * sin(t * 0.11) + 0.15 * sin(t * 0.047 + 1.3); }                  // 0.15..0.95, smooth
float windPhaseAt(float t) { return 0.55 * t - 2.2727 * cos(t * 0.11) - 3.1915 * cos(t * 0.047 + 1.3); }          // integral of windSpeedAt: drift without jumps

// Cheap lattice hash/noise (about 3x cheaper than hash12/vnoise). Good enough for cloud shapes; stars keep hash12.
float hashq(vec2 p) {
    p = fract(p * 0.3183099 + vec2(0.71, 0.113));
    p *= 17.0;
    return fract(p.x * p.y * (p.x + p.y));
}
float vnoiseq(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hashq(i);
    float b = hashq(i + vec2(1.0, 0.0));
    float c = hashq(i + vec2(0.0, 1.0));
    float d = hashq(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
