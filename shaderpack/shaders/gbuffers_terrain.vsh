#version 120

varying vec2 texcoord;
varying vec4 vertexColor;
varying vec3 viewPos;
varying vec3 viewNormal;

void main() {
    vec4 viewPosition = gl_ModelViewMatrix * gl_Vertex;

    gl_Position = gl_ProjectionMatrix * viewPosition;
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vertexColor = gl_Color;

    viewPos = viewPosition.xyz;
    viewNormal = normalize(gl_NormalMatrix * gl_Normal);
}
