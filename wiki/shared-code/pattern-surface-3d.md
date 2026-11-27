---
status: active
updated: 2026-11-27
verified: 2026-11-22
files: [+ui/PatternSurface3D.m, scripts/probeToolboxPattern.m]
tags: [shared-code, ui, array]
---
# ui.PatternSurface3D

Renders a 3D directivity pattern that looks like the Phased Array System Toolbox `pattern()`.
Look measured from the toolbox by `scripts/probeToolboxPattern.m` (2026-11-21):
- surf 181×361 (1° grid), FaceColor interp, EdgeColor none, parula(256); view [135 20],
  orthographic, axis off, DataAspectRatio 1; radius = dB − (peak − 50).
- Toolbox lighting: gouraud, Ambient 0.3, Diffuse 0.8, Specular 0, BackFaceLighting unlit, one
  infinite light at [0.0712 0.6836 0.7264]. Replaced by **baked** lighting by default
  ([[array-baked-lighting]]); 'native' mode keeps the real light.
- Axis lines: x 1.44×, y/z 1.2× data extent; az/el arrows at 0.95 Lx, length 0.25·max X; text
  0.13 grey, 10 pt.
Used twice in APE: the array pattern and the element pattern.
