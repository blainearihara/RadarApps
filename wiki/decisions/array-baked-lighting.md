---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+ui/PatternSurface3D.m]
tags: [decision, array, performance]
---
# Array Pattern Explorer: baked lighting for the 3D surface

- **Decided:** 2026-11-22.
- **Problem:** Blaine saw ~10 s per update. Root cause: MATLAB gouraud lighting of the 181×361
  surface took ~42 s per frame on this Mac (`FaceLighting 'none'`: 35 ms). The toolbox's own
  `pattern()` figure is equally slow here.
- **Choice:** `ui.PatternSurface3D` 'baked' mode (default) computes
  parula(dB) × (0.3 + 0.8·max(0, n·L)) per vertex (outward `surfnorm` normals, the same fixed
  light) into true-colour CData and draws it unlit. Visually identical to the toolbox
  (`out/figs/baked_ref.png` vs `toolbox_ref.png`). 'native' mode keeps a real light.
- **Lesson:** when a uifigure is slow, profile the *render*, not just the math. Also, one 76 s stall
  was first blamed on labelled `xline`/`yline` (replaced by plain lines anyway) — it was the
  display being asleep ([[matlab-mcp]]).
