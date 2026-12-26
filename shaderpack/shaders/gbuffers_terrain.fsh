#version 120

/*
 * Choclite POM terrain pass
 *
 * Height source: alpha channel of the Iris/OptiFine "normals" sampler.
 * Use a PBR resource pack that stores per-pixel height in the normal-map
 * alpha channel (for example, LabPBR-style material maps).
 */

// Shader Options: POM_ENABLED is a toggle; the others are adjustable values.
#define POM_ENABLED 1 // [0 1]
#define POM_DEPTH 0.0015 // [0.0 0.0005 0.001 0.0015 0.0025]
#define POM_STEPS 24 // [8 16 24 32]
#define POM_DISTANCE 64.0 // [16.0 32.0 48.0 64.0 96.0]

uniform sampler2D texture;
uniform sampler2D normals;

varying vec2 texcoord;
varying vec4 vertexColor;
varying vec3 viewPos;
varying vec3 viewNormal;

vec2 parallaxOcclusionUV(vec2 uv, vec3 viewDirTS) {
    float viewDistance = length(viewPos);
    float distanceFade = 1.0 - smoothstep(POM_DISTANCE * 0.65, POM_DISTANCE, viewDistance);

    if (POM_DEPTH <= 0.00001 || distanceFade <= 0.001 || viewDirTS.z <= 0.05) {
        return uv;
    }

    // Detect an absent/flat height map and avoid shifting the whole atlas.
    vec2 uvDx = dFdx(uv) * 4.0;
    vec2 uvDy = dFdy(uv) * 4.0;
    float h0 = texture2D(normals, uv).a;
    float h1 = texture2D(normals, uv + uvDx).a;
    float h2 = texture2D(normals, uv + uvDy).a;
    float heightRange = max(max(h0, h1), h2) - min(min(h0, h1), h2);

    if (heightRange < 0.002) {
        return uv;
    }

    float layers = mix(float(POM_STEPS), 8.0, clamp(viewDirTS.z, 0.0, 1.0));
    float layerStep = 1.0 / layers;
    vec2 totalOffset = (viewDirTS.xy / max(viewDirTS.z, 0.08)) * POM_DEPTH * distanceFade;
    vec2 deltaUV = totalOffset / layers;

    vec2 currentUV = uv;
    float rayDepth = 0.0;
    float surfaceHeight = h0;

    // Fixed upper bound keeps the loop compatible with GLSL 1.20 drivers.
    for (int i = 0; i < 32; ++i) {
        if (float(i) >= layers || rayDepth >= surfaceHeight) {
            break;
        }

        currentUV -= deltaUV;
        rayDepth += layerStep;
        surfaceHeight = texture2D(normals, currentUV).a;
    }

    // Interpolate between the last two samples to reduce stepping.
    vec2 previousUV = currentUV + deltaUV;
    float afterDepth = surfaceHeight - rayDepth;
    float beforeHeight = texture2D(normals, previousUV).a;
    float beforeDepth = beforeHeight - (rayDepth - layerStep);
    float denom = afterDepth - beforeDepth;
    float weight = abs(denom) > 0.00001
        ? clamp(afterDepth / denom, 0.0, 1.0)
        : 0.5;

    return mix(currentUV, previousUV, weight);
}

vec3 viewToTangent(vec3 viewDirection) {
    vec3 N = normalize(viewNormal);
    vec3 dp1 = dFdx(viewPos);
    vec3 dp2 = dFdy(viewPos);
    vec2 duv1 = dFdx(texcoord);
    vec2 duv2 = dFdy(texcoord);

    float determinant = duv1.x * duv2.y - duv1.y * duv2.x;
    if (abs(determinant) < 0.000001) {
        return vec3(0.0, 0.0, 1.0);
    }

    vec3 T = normalize((dp1 * duv2.y - dp2 * duv1.y) / determinant);
    vec3 B = normalize((dp2 * duv1.x - dp1 * duv2.x) / determinant);
    mat3 TBN = mat3(T, B, N);

    return transpose(TBN) * viewDirection;
}

void main() {
    vec2 materialUV = texcoord;

#if POM_ENABLED == 1
    vec3 viewDirection = normalize(-viewPos);
    vec3 viewDirectionTS = viewToTangent(viewDirection);
    materialUV = parallaxOcclusionUV(texcoord, viewDirectionTS);
#endif

    vec4 albedo = texture2D(texture, materialUV) * vertexColor;
    gl_FragColor = albedo;
}
