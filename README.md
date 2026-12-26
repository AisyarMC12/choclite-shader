# Choclite Iris Shader

A lightweight GLSL 1.20 Iris/OptiFine-style shader pack scaffold with terrain parallax occlusion mapping (POM).

## POM material support

The terrain fragment pass ray-marches the alpha channel of the `normals` sampler and offsets the diffuse atlas UVs. For visible block depth, use a PBR resource pack that provides normal maps with per-pixel height stored in alpha (LabPBR-style height data).

POM controls are available in shader options:

- `POM_DEPTH`: apparent depth strength; default `0.035`.
- `POM_STEPS`: ray-march quality; default `24` (supported values 8, 16, 24, 32).

Without height data, the shader detects locally flat/absent height and leaves UVs unchanged. POM creates a depth illusion on the material surface; it does not change block geometry or silhouette.

## Build

Every push to `main`, pull request to `main`, or manual workflow dispatch runs GitHub Actions. The workflow validates the shader-pack layout, creates `Choclite-Iris-Shader.zip`, and uploads it as an Actions artifact.

## Install

Download the ZIP from the successful workflow run's **Artifacts** section and place it in your Minecraft shaderpacks folder. Select it from Iris' shader menu.

## Visual direction

The project targets a cinematic day-to-night look: clear daytime, warm golden hour, pink twilight, deep blue hour, starry nights, and reflective nighttime water. Those broader sky and water effects are still future shader passes; POM is currently implemented in the terrain pass.
