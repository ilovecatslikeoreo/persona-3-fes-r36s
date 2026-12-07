# Project maturity notice

> **ACTIVE WORK IN PROGRESS — NOT A FINISHED PORT, NOT A RELEASE, NOT FULLY TESTED.**

This repository records an experimental Persona 3 FES Recompiled port to one R36S-class handheld setup. The application boots and runs gameplay, and the user reports that background music and voices work. That does **not** establish full-game compatibility.

## Current reality (2026-12-07)

- **Graphics correctness is the immediate priority.** Graphical glitches have been observed; their exact scene, visual form, and trigger still need to be documented and isolated.
- **Performance:** about 20.5 FPS in one school-area test at render scale 0.75 with shadows disabled. This is a scene-specific observation, not a general benchmark.
- **Voices:** reported working in the current setup.
- **Movies:** still black; current workaround skips movie sequences rather than fixing playback.
- **Untested/incomplete:** battles, Tartarus, town areas, in-game save/load, and full progression.
- **Recent renderer optimizations:** active in the user's working tree as listed in the docs, but not all have been independently verified across scenes.

Do not call this a completed or stable port. Label new patches and unverified results **UNTESTED** until the user builds and tests them on the handheld. Do not distribute game code or game assets.
