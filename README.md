# ChocLite Shader

**A lightweight Minecraft shader pack for lower-end PCs and laptops.**

ChocLite is a community shader project by **AisyarMC12**, packaged in the standard shader-pack format for compatible loaders.

- **Current stable version:** 1.0.1
- **Development branch:** `beta`
- **Target Minecraft version:** 26.4.1
- **Format:** ZIP shader pack (`shaders/` folder)
- **License:** MIT (see [LICENSE](LICENSE))

> Compatibility is a target, not a guarantee. Rendering may vary with the Minecraft version, shader loader, GPU, and driver.

## Current features

- Lightweight lighting and atmosphere.
- Procedural clouds and night sky.
- Ambient occlusion, sun shafts, and camera motion blur.
- Water depth colouring.
- Bloom (optional).
- Silhouette outline.

## Beta development

The `beta` branch is used for experimental changes. The following features are being investigated for ChocLite:

- **LabPBR support** — material maps for roughness/smoothness, metalness, reflectance, and emission.
- **Depth of Field (DoF)** — depth-aware cinematic focus blur.
- **Wet surfaces** — rain/wetness response for suitable block materials.

These are development targets, not confirmed working features. They will be documented as available after implementation and in-game testing.

The Derivative NeuPolished PBR ON archive supplied as a visual and technical reference is **not included in ChocLite**. Its README explicitly prohibits copying or redistribution. ChocLite's implementations must therefore be independently written and must not reuse that shader's source code or assets.

Water caustics are not part of the current development plan.

## Installation

### Horizon Launcher

1. Open **Mods** in Horizon Launcher.
2. Select **Horizon** as the source.
3. Find **ChocLite Shader** and choose **Install**.
4. Open the game's shader-pack settings and select ChocLite Shader.

You can also visit the [ChocLite Shader page on PlayHorizon](https://playhorizon.dev/mods/choclite).

### Manual installation

1. Download the ZIP from the relevant GitHub Actions build.
2. Place the ZIP file in the Minecraft instance's `shaderpacks/` folder (beside `options.txt`).
3. Launch the game and open **Options → Video Settings → Shader Packs** (the exact menu may differ by loader).
4. Select **ChocLite Shader**.

Do not extract the ZIP: the archive should contain the `shaders/` folder at its root.

## Build

GitHub Actions builds the shader ZIP when relevant files are pushed to `main` or `beta`.

- `main`: stable ZIP name, for example `ChocLite-1.0.1.zip`.
- `beta`: unique build ZIP name, for example `ChocLite-1.0.1-beta-15.zip`.

To download a build, open the repository's **Actions** tab, select a successful **Build ChocLite Shader** run, and download its artifact.

## Links

- [PlayHorizon listing](https://playhorizon.dev/mods/choclite)
- [GitHub source repository](https://github.com/AisyarMC12/choclite-shader)
- [GitHub Actions builds](https://github.com/AisyarMC12/choclite-shader/actions)

## Credits

ChocLite Shader is created and maintained by **AisyarMC12**.

This is an independent community project. It is not an official Minecraft product and is not approved by or associated with Mojang or Microsoft.
