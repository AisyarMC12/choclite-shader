# Choclite Iris Shader

An initial Iris-compatible shader-pack scaffold, packaged automatically by GitHub Actions.

## Build

Every push to `main`, pull request to `main`, or manual workflow dispatch runs the build workflow.

The workflow validates the shader-pack layout, creates `Choclite-Iris-Shader.zip`, and uploads it as the **Choclite-Iris-Shader** Actions artifact.

## Install

Download the ZIP from the successful workflow run's **Artifacts** section and place it in your Minecraft shaderpacks folder. Select it from Iris' shader menu.

## Compatibility

This is a minimal legacy GLSL shader scaffold. Minecraft/Iris versions can differ in shader uniform and pipeline support; test it with your target game version before treating it as a finished visual shader.

## Visual target

The intended direction is a cinematic day-to-night look: bright daytime, warm golden hour, pink twilight, deep blue hour, starry nights, and reflective nighttime water.
