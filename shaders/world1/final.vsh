#version 330 compatibility
#define DIM_NETHER
out vec2 texcoord;
void main() {
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.st;
}
