#version 330 compatibility
#define DIM_NETHER
#include "lib/settings.glsl"

uniform sampler2D colortex0;
uniform float viewWidth;
uniform float viewHeight;
#ifdef CINEMATIC_BLUR
uniform sampler2D depthtex0;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferPreviousProjection;
uniform mat4 gbufferPreviousModelView;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
#endif
#ifdef BLOOM
const bool colortex0MipmapEnabled = true;
#endif

in vec2 texcoord;

#include "lib/common.glsl"

vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

void main() {
    vec3 e = texture2D(colortex0, texcoord).rgb;

    #ifdef CINEMATIC_BLUR
    // Camera motion blur: reproject this pixel into last frame, blur along that path.
    // Costs nothing when the view is still (the branch is skipped), 4 extra reads when it moves.
    {
        float d = texture2D(depthtex0, texcoord).r;
        if (d > 0.56) {
            vec4 p = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
            vec3 feet = (gbufferModelViewInverse * vec4(p.xyz / p.w, 1.0)).xyz;
            vec3 pf = feet + ((d < 1.0) ? (cameraPosition - previousCameraPosition) : vec3(0.0));
            vec4 pc = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(pf, 1.0));
            if (pc.w > 0.0) {
                vec2 vel = (texcoord - (pc.xy / pc.w * 0.5 + 0.5)) * (0.4 * BLUR_STRENGTH);
                float l = length(vel);
                if (l > 0.0012) {
                    vel *= min(l, 0.03) / l;
                    float j = ign(gl_FragCoord.xy) - 0.5;
                    vec3 acc = e;
                    for (int i = 0; i < 4; i++) {
                        float k = (float(i) + 0.5) * 0.25 - 0.5 + j * 0.2;
                        acc += texture2D(colortex0, clamp(texcoord + vel * k, vec2(0.001), vec2(0.999))).rgb;
                    }
                    e = acc * 0.2;
                }
            }
        }
    }
    #endif

    vec3 col = dec(e);

    #ifdef BLOOM
    vec2 px = vec2(1.0 / viewWidth, 1.0 / viewHeight);
    vec3 b = dec(textureLod(colortex0, texcoord, 4.0).rgb)
           + dec(textureLod(colortex0, texcoord + px * 6.0, 5.0).rgb)
           + dec(textureLod(colortex0, texcoord - px * 6.0, 5.0).rgb);
    b *= (1.0 / 3.0);
    col += b * clamp(luma(b) * 0.6, 0.0, 1.0) * 0.45;
    #endif

    col = aces(col * (0.75 * EXPOSURE));
    col = mix(vec3(luma(col)), col, SATURATION);
    vec2 q = texcoord - 0.5;
    col *= 1.0 - dot(q, q) * 0.45;
    { vec3 s = sqrt(col); col = mix(s, sqrt(s), 0.14); }   // ~pow(col, 1/2.2), no transcendental pow
    col += (ign(gl_FragCoord.xy) - 0.5) / 255.0;
    gl_FragColor = vec4(col, 1.0);
}
