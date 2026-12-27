void main() {
    #ifndef MODE_PARTICLE
    vec3 N = faceNormal(vViewPos);                 // derivatives first, before any discard
    #endif

    vec4 c = texture2D(texture, vTex) * vColor;
    if (c.a < 0.1) discard;                         // Horizon does no alpha test for packs

    #ifdef MODE_ENTITY
    c.rgb = mix(c.rgb, entityColor.rgb, entityColor.a);
    #endif

    vec3 albedo = c.rgb * c.rgb;                    // sRGB -> linear, the cheap way
    #ifdef OVERWORLD
    albedo *= 1.0 - wetness * 0.25 * smoothstep(0.7, 0.95, vLm.y);
    #endif

    #ifdef NO_LIGHT
    vec3 col = albedo * 0.6;
    #elif defined(MODE_PARTICLE)
    vec3 col = albedo * weatherLight(vLm);          // same light model as the rain streaks
    #else
    vec3 col = shade(albedo, N, vViewPos, vLm, 0.0);
    #endif
    // Alpha carries skylight  for the overworld composite's fog, but ONLY for opaque terrain.
    // Hand, entities and particles may be drawn with alpha blending; skylight is 0 in the Nether (and in caves),
    // so writing it there made the player, hands and held items fade to nothing. They write their own alpha instead.
    #if defined(MODE_HAND) || defined(MODE_ENTITY) || defined(MODE_PARTICLE)
    float outA = c.a;
    #elif defined(DIM_NETHER) || defined(DIM_END)
    float outA = 1.0;
    #else
    float outA = vLm.y;
    #endif
    gl_FragData[0] = vec4(enc(col), outA);
}

/* DRAWBUFFERS:0 */
