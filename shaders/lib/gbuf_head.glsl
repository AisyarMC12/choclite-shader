uniform sampler2D texture;
#ifdef OVERWORLD
uniform sampler2DShadow shadowtex0;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
#endif
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform float rainStrength;
uniform float wetness;
uniform int heldBlockLightValue;
uniform vec4 entityColor;

in vec4 vColor;
in vec2 vTex;
in vec2 vLm;
in vec3 vViewPos;
in vec3 cLc;
in vec3 cLv;
in vec3 cAmbTop;
in vec3 cAmbBot;
in vec3 cFill;
in vec3 cLwhV;
in vec3 cUpV;
in float cShadow;
in vec4 cLight2;
#ifdef WATER_SKY
in vec3 wZen;
in vec3 wHor;
in vec3 wDusk;
in vec3 wVio;
in vec3 wSunC;
in vec3 wSunW;
in vec3 wMoonW;
in vec3 wCAmb;
in vec3 wCLc;
in vec3 wCLd;
in vec2 wCOff;
#endif
