---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+core/+array/, tests/ArrayCoreTest.m]
tags: [decision, array]
---
# Array Pattern Explorer: own math, checked against the toolbox

- **Decided:** 2026-11-21.
- **Choice:** write the array factor, element patterns, directivity etc. in `+core/+array`, and
  test them against Phased Array System Toolbox `pattern()`.
- **Why:** the app is for learning 2-D arrays; the math must be readable (and is mirrored in
  `ArrayPatternScript.m`). The toolbox is the referee, not the engine — the app itself doesn't
  need the toolbox.
- **Not used:** Blaine's `ref/ComputeArrayFactor.m` etc. directly, because of their mixed
  conventions ([[array-ref-functions]]).
- **Result:** directivity within 0.05 dB of the toolbox across URA, triangular, ULA, ring and
  circular arrays ([[testing]]).
