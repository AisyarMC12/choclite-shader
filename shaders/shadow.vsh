#version 330 compatibility
#include "lib/settings.glsl"
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
out vec2 vTex;
out vec4 vColor;
void main() {
    float sh = (gbufferModelViewInverse[0][1] * sunPosition.x + gbufferModelViewInverse[1][1] * sunPosition.y
              + gbufferModelViewInverse[2][1] * sunPosition.z) / length(sunPosition);
    vec4 pos = ftransform();
    float r = length(pos.xy);                       // radius around the player in the shadow plane: 1.0 = shadowDistance
    if (sh < -0.03) {
        gl_Position = vec4(0.0, 0.0, 2.0, 1.0);     // sun is down: nothing is drawn into the shadow map (all vertices identical = degenerate = free)
    } else if (r > 0.93) {
        // Beyond 93% of shadowDistance the main pass has already faded to fake shadows (fade ends at 90%), so these casters are pure waste.
        // z is pushed past the far plane instead of xy being moved: a triangle that straddles the ring is simply clipped at the ring,
        // whereas moving one vertex far away would stretch the triangle across the whole shadow map.
        gl_Position = vec4(pos.xy, 2.0, 1.0);
    } else {
        gl_Position = pos;
        gl_Position.xy /= (1.0 - SHADOW_DISTORT) + r * SHADOW_DISTORT;
    }
    vTex = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vColor = gl_Color;
}
