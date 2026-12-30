// ---- ChocLite Shader 1.0.1 options (Minecraft 26.4.1 target) ----
#define SHADOWS                 // Sun shadows (daytime only, overworld only). Off = skylight fake shadows
#define AMBIENT_OCCLUSION       // 4-tap depth AO, fades out with distance
#define CLOUDS                  // Procedural sky clouds (sky pixels only)
#define CLOUD_AMOUNT 1.0        //[0.6 0.8 1.0 1.2 1.4]
#define GODRAYS                 // 6-tap sun shafts, only when facing the sun
#define WIND                    // Vertex sway for leaves and plants (needs block IDs from Horizon; does nothing without them)
#define WIND_STRENGTH 1.0       //[0.5 1.0 1.5 2.0]
#define MILKY_WAY               // Procedural nebula night sky + stars (night sky pixels only)
#define MW_BRIGHTNESS 1.0       //[0.5 0.75 1.0 1.5 2.0]
#define STAR_BRIGHTNESS 1.0     //[0.5 1.0 1.5 2.0 3.0]
#define CINEMATIC_BLUR          // Camera motion blur, only costs anything while the view is moving
#define BLUR_STRENGTH 1.0       //[0.5 1.0 1.5 2.0]
#define WATER_DEPTH             // Depth colour and absorption for water (needs a tiny second buffer, colortex1, written only by water)
#define WATER_CAUSTICS          // Procedural sunlight patterns on submerged surfaces
//#define WATER_FOAM            // Optional thin foam where water meets blocks (off: it looked like white smears)
#define SUN_SIZE 1.0            //[0.7 1.0 1.5 2.0 3.0]  size multiplier of the round sun and moon
#define CLOUD_EXTINCTION 1.1    //[0.7 0.9 1.1 1.4 1.8]  Beer-Lambert strength of cloud self-shadowing: higher = darker bellies
#define RAIN_OPACITY 0.5        //[0.25 0.4 0.5 0.7 1.0]
#define RENDER_DIST 0           //[0 2 3 4 5 6 7 8 10 12 16 24 32]  0 = AUTO (far plane / 4, the vanilla relation). Set your real render distance in chunks if the chunk border shows or the fog ends too early
//#define BLOOM                 // Mip-chain bloom. Off by default: the mip chain is a full-screen cost
#define EXPOSURE 1.0            //[0.6 0.7 0.8 0.9 1.0 1.15 1.3 1.5]
#define SATURATION 1.10         //[0.8 0.9 1.0 1.1 1.2 1.3]
#define FOG_DENSITY 1.0         //[0.0 0.5 1.0 1.5 2.0]
#define SILHOUETTE_OUTLINE      // Soft white depth-edge outline
#define SILHOUETTE_RADIUS 1.0   //[1.0 1.5 2.0 3.0]
#define SILHOUETTE_OPACITY 0.20 //[0.10 0.15 0.20 0.28]

// Benchmark ladder: each level also applies the ones below it. Used to measure what each stage really costs.
#define BENCH 0                 //[0 1 2 3 4]
#if BENCH >= 1
  #undef AMBIENT_OCCLUSION
  #undef GODRAYS
  #undef CINEMATIC_BLUR
  #undef BLOOM
#endif
#if BENCH >= 2
  #define NO_ATMOS
  #undef CLOUDS
  #undef MILKY_WAY
  #undef WATER_DEPTH
#endif
#if BENCH >= 3
  #undef SHADOWS
#endif
#if BENCH >= 4
  #define NO_LIGHT
#endif

#if !defined(DIM_NETHER) && !defined(DIM_END)
  #define OVERWORLD
#endif
// Water gets its own per-vertex sky constants so its reflections need no per-pixel sky maths.
#if defined(PROGRAM_WATER) && defined(OVERWORLD)
  #define WATER_SKY
#endif

const int   shadowMapResolution = 1024;
const float shadowDistance      = 40.0;     // was 48: shadows beyond ~36 blocks were already faded out, so those casters were wasted work
const float sunPathRotation     = -25.0;
#define SHADOW_DISTORT 0.85
