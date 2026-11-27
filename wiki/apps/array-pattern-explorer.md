---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [apps/ArrayPatternExplorer.m, apps/ArrayPatternScript.m, +core/+array/, +ui/PatternSurface3D.m, tests/ArrayCoreTest.m, tests/ArrayAppSmokeTest.m, docs/guides/ArrayPatternExplorer_Guide.md]
tags: [app, phased-array, array-factor]
---
# Array Pattern Explorer (App 2)

**Teaches:** 2-D phased arrays — array factor, element patterns, steering and scan loss, grating
lobes in sine space, lattices, tapers, beam squint, phase quantization, subarrays, failed
elements. Launch: `setupPaths; app = ArrayPatternExplorer;`. Controls: README "App 2" and
`docs/guides/ArrayPatternExplorer_Guide.md`.

## Why Blaine wanted it
He knows uniform linear arrays well and wanted to **learn 2-D arrays**. The 3D pattern should look
like the Phased Array System Toolbox / Sensor Array Analyzer pattern (reference images in
`ref/images/`, local only).

## Decisions (2026-11-21)
- Own math in `+core/+array`, cross-checked against the toolbox `pattern()` in tests
  ([[array-own-core-vs-toolbox]]).
- v1 extras: row/column amplitude tapers, u–v grating-lobe diagram, lattice and shape options,
  subarrays and failed elements.
- 3D colour and radius = **directivity in dBi** (absolute), as in Sensor Array Analyzer.
- Default: textbook **8×8 URA, λ/2 spacing, 300 MHz**, cosine elements (toolbox default power 1.5).
- 2026-11-27 (v3): angle boxes beside the steering sliders and a **Broadside** button.

## Behaviour and performance
- Steering, taper, bits, subarrays and failures change only the weights: ~25 ms per update for
  8×8 at a 1° grid (core only). Geometry/basis/quadrature/element grid are cached by key.
- 3D surface drawn with **baked lighting** ([[array-baked-lighting]]): visible full-grid update
  170 ms; drag mode (2° grid, `lite` simulate, deferred table) 71 ms; scan animation 10.5 fps
  (2026-11-22).
- Hidden tabs redraw only when selected (`Stale` flags).
- Main beam = the local maximum within 6 dB of the strongest one that is nearest the commanded
  direction (a grating lobe can be +3.8 dB stronger, e.g. 1 λ spacing steered 45°).
- Grating lobes: red GL markers + level on the 3D tips, red subtitle, red triangles on cuts,
  u–v trail during a scan (Scan button, Az/El, ± limit, deg/s).
- Scripting: `app.steer(az, el)`, `toggleElement(n)`, `failRandom(f)`, `applyPreset(name)`,
  `showTab(name)`, `result()`, `startScan/stopScan/scanStep`.

## Numbers
See [[array-factor-2d]], [[grating-lobes]]. Guide spot-checks against the running app (v3,
2026-11-27): 23.35 dBi and HPBW 12.62° as quoted in the guide; all nine presets load.

## Open issues
- See [[roadmap]] for M2 TODOs of unknown status.
