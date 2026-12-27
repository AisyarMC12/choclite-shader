# Choclite Iris Shader

A lightweight GLSL shader pack targeting **Minecraft: Java Edition 26.3** with the Iris shader loader.

## Target compatibility

- Minecraft Java Edition: **26.3**
- Shader loader: **Iris**
- Shader source baseline: GLSL 1.20-style Iris/OptiFine shader pipeline

The GitHub Actions artifact is labeled `Choclite-Iris-Shader-MC-26.3.zip`. The build validates the pack structure and packages the shader files. It does not launch Minecraft, so in-game rendering still needs to be tested on a 26.3 installation with Iris.

## Horizon and PlayHorizon

ChocLite is published in the [PlayHorizon mod catalogue](https://playhorizon.dev/mods/choclite) as **ChocLite Shader**. The listing identifies version **1.0.0** for **Minecraft 26.3** and provides installation through Horizon's Mods catalogue or by manually placing the ZIP in the `shaderpacks/` folder.

This listing confirms that ChocLite is available for Horizon. It does not establish compatibility with every Horizon client version or every Minecraft version. The Iris build and Horizon catalogue release are separate distribution paths; check the relevant release listing for the package and version you intend to use.

## License

ChocLite is distributed under the **MIT License**. See the [LICENSE](LICENSE) file in this repository for the complete license text.

## POM Shader Options

Open the shader's **Shader Options** menu to adjust:

| Option | Default | Available values | Effect |
|---|---:|---|---|
| `POM_ENABLED` | `1` | `0`, `1` | Turns POM off or on. |
| `POM_DEPTH` | `0.0015` | `0.0`, `0.0005`, `0.001`, `0.0015`, `0.0025` | Controls apparent material depth. |
| `POM_STEPS` | `24` | `8`, `16`, `24`, `32` | Controls ray-march quality and performance cost. |
| `POM_DISTANCE` | `64` | `16`, `32`, `48`, `64`, `96` blocks | Sets the distance where POM fades out. |

For visible block depth, use a PBR resource pack whose normal texture stores per-pixel height in its alpha channel (for example, LabPBR-style material maps). Without height variation the shader leaves UVs unchanged. POM creates a surface-depth illusion; it does not change block geometry or silhouettes.

## Build

Every push to `main`, pull request to `main`, or manual workflow dispatch runs GitHub Actions. The workflow validates the shader settings and terrain POM pass, packages the 26.3-labeled ZIP, verifies the archive, and uploads it as an Actions artifact.

## Install

Download the ZIP from the successful workflow run's **Artifacts** section and place it in your Minecraft shaderpacks folder. Select it from Iris' shader menu.

## Visual direction

The project targets a cinematic day-to-night look: clear daytime, warm golden hour, pink twilight, deep blue hour, starry nights, and reflective nighttime water. Those broader sky and water effects are still future shader passes; POM is implemented in the terrain pass.
